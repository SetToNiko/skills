#!/usr/bin/env python3
# relay_server.py - local relay between an MCP/agent and a LIVE Aseprite session.
#
# Part of aseprite-live-mcp. This process is the bridge that lets tools drive the
# *running* Aseprite GUI (all open files, unsaved state) - as opposed to headless
# --batch runs against files on disk.
#
#   WS   127.0.0.1:9877  <- aseprite_client/claude-bridge.lua (File > Scripts)
#                           connects here from inside the running Aseprite GUI.
#   HTTP 127.0.0.1:9878  <- an agent POSTs raw Lua to /exec; it runs against the
#                           live app and returns the result. GET /status for health.
#
# Protocol per WS text frame:  request  = "<id>\n<lua code>"
#                              response = "<id>\nOK\n<result>"  or  "<id>\nERR\n<error>"
# Localhost only. Run: python relay_server.py   (needs: pip install websockets)
#
# LOCAL PATCH (dotfiles, 2026-11-30). Source: aseprite-live-mcp 0.2.0 sdist, bridge/relay_server.py.
# The original relay accepts each request on 127.0.0.1. A web page in a browser can send a
# simple text/plain POST to http://127.0.0.1:9878/exec, and that POST runs Lua in Aseprite
# with full trust. This patch adds two checks:
#   1. HTTP: refuse a request with an Origin header (browsers send Origin on each POST;
#      the MCP server does not). Refuse a Host header that is not 127.0.0.1 or localhost on
#      HTTP_PORT (DNS rebinding). Refuse a body larger than MAX_BODY.
#   2. WebSocket: accept only no Origin or the relay ws:// origin (WS_ORIGINS). Aseprite sends
#      Origin ws://127.0.0.1:9877. A browser page sends its http(s):// origin and is refused.
# Run with the dotfiles wrapper: aseprite-relay
import asyncio
import json
import threading
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import websockets  # pip install websockets

WS_PORT, HTTP_PORT = 9877, 9878
ALLOWED_HOSTS = {f"127.0.0.1:{HTTP_PORT}", f"localhost:{HTTP_PORT}"}  # LOCAL PATCH
MAX_BODY = 1_000_000  # LOCAL PATCH: 1 MB of Lua per request
WS_ORIGINS = [None, f"ws://127.0.0.1:{WS_PORT}", f"ws://localhost:{WS_PORT}"]  # LOCAL PATCH

loop = None  # asyncio loop (set in main)
client = None  # current Aseprite websocket connection
client_info = ""  # version string learned from the hello exec
pending = {}  # message id -> Future awaiting the Lua result


async def submit(code: str, timeout: float = 60.0) -> dict:
    """Send one Lua snippet to the connected Aseprite and await its reply."""
    if client is None:
        return {"ok": False, "error": "aseprite not connected (run File > Scripts > claude-bridge)"}
    mid = uuid.uuid4().hex[:8]
    fut = asyncio.get_running_loop().create_future()
    pending[mid] = fut
    try:
        await client.send(mid + "\n" + code)
        return await asyncio.wait_for(fut, timeout)
    except asyncio.TimeoutError:
        return {
            "ok": False,
            "error": f"timeout after {timeout}s (a modal dialog may be blocking Aseprite)",
        }
    except Exception as e:
        return {"ok": False, "error": f"send failed: {e}"}
    finally:
        pending.pop(mid, None)


async def hello():
    global client_info
    res = await submit(
        'return "aseprite " .. tostring(app.version) .. " | sprites open: " .. #app.sprites', 15
    )
    client_info = res.get("result", "") if res.get("ok") else f"hello failed: {res.get('error')}"
    print(f"[relay] aseprite connected: {client_info}", flush=True)


async def ws_handler(ws):
    global client
    client = ws
    try:
        ext = ws.request.headers.get("Sec-WebSocket-Extensions", "(none)")
        ua = ws.request.headers.get("User-Agent", "(none)")
        print(f"[relay] websocket accepted | extensions offered: {ext} | UA: {ua}", flush=True)
    except Exception:
        print("[relay] websocket accepted", flush=True)
    asyncio.create_task(hello())
    try:
        async for msg in ws:
            one_line = str(msg).replace("\n", "\\n")
            print(f"[relay] frame in: {one_line[:120]}", flush=True)
            mid, _, payload = msg.partition("\n")
            status, _, body = payload.partition("\n")
            fut = pending.get(mid)
            if fut and not fut.done():
                if status == "OK":
                    fut.set_result({"ok": True, "result": body})
                else:
                    fut.set_result({"ok": False, "error": body})
    except websockets.ConnectionClosed:
        pass
    finally:
        if client is ws:
            client = None
            print("[relay] aseprite disconnected", flush=True)


class Http(BaseHTTPRequestHandler):
    def log_message(self, *a):  # quiet
        pass

    def _json(self, code, obj):
        try:
            b = json.dumps(obj).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(b)))
            self.end_headers()
            self.wfile.write(b)
        except (ConnectionError, OSError):
            pass  # caller (curl) gave up first - harmless

    def _refused(self):  # LOCAL PATCH
        """Return a reason to refuse the request, or None."""
        if self.headers.get("Origin") is not None:
            return "refused: request has an Origin header (browser requests are not allowed)"
        if self.headers.get("Host") not in ALLOWED_HOSTS:
            return "refused: Host header must be 127.0.0.1 or localhost on port %d" % HTTP_PORT
        return None

    def do_GET(self):
        reason = self._refused()  # LOCAL PATCH
        if reason:
            print(f"[relay] {reason}", flush=True)
            self._json(403, {"ok": False, "error": reason})
            return
        if self.path == "/status":
            self._json(200, {"connected": client is not None, "info": client_info})
        else:
            self._json(404, {"ok": False, "error": "unknown path"})

    def do_POST(self):
        reason = self._refused()  # LOCAL PATCH
        if reason:
            print(f"[relay] {reason}", flush=True)
            self._json(403, {"ok": False, "error": reason})
            return
        if self.path != "/exec":
            self._json(404, {"ok": False, "error": "unknown path"})
            return
        try:  # LOCAL PATCH: bounded body
            n = int(self.headers.get("Content-Length", 0))
        except ValueError:
            n = -1
        if n < 0 or n > MAX_BODY:
            self._json(413, {"ok": False, "error": f"refused: body must be 0 to {MAX_BODY} bytes"})
            return
        code = self.rfile.read(n).decode("utf-8", "replace")
        fut = asyncio.run_coroutine_threadsafe(submit(code), loop)
        try:
            res = fut.result(70)
        except Exception as e:
            res = {"ok": False, "error": str(e)}
        self._json(200, res)


async def main():
    global loop
    loop = asyncio.get_running_loop()
    httpd = ThreadingHTTPServer(("127.0.0.1", HTTP_PORT), Http)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    print(f"[relay] HTTP on 127.0.0.1:{HTTP_PORT} (POST /exec, GET /status)", flush=True)
    # compression=None: refuse permessage-deflate outright - IXWebSocket (Aseprite's
    # client) and python-websockets disagree on it and frames silently vanish.
    # LOCAL PATCH: accept no Origin, or the ws:// origin that the Aseprite client (IXWebSocket) sends.
    # A browser page always sends its own http(s):// origin, so it cannot match.
    async with websockets.serve(ws_handler, "127.0.0.1", WS_PORT, compression=None, origins=WS_ORIGINS):
        print(
            f"[relay] WS on 127.0.0.1:{WS_PORT} - waiting for Aseprite (File > Scripts > claude-bridge)",
            flush=True,
        )
        await asyncio.Future()


if __name__ == "__main__":
    asyncio.run(main())
