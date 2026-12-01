# psx_ase.py - layered texture sources in Aseprite (pipeline 1.4).
#
# Each texture has one source file <tex dir>/<texture name>.aseprite with these layers, bottom to top:
#   code:base, code:details, hand, [user layers], code:ao, code:light (overlay), code:grime, ref:uvguide (hidden)
# paint.py paints the code:* layers with psx_tex.Stack. sync() puts them into the .aseprite file and
# never changes "hand" or the user layers. flatten() returns the merged visible layers as a Tex.
#
# Mode: if the file is open in the live Aseprite window and the bridge is connected, the module works
# through the relay (unsaved edits of the user stay). Else it runs Aseprite in batch mode on the file.
# If Aseprite runs but the bridge is not connected, the module stops (PsxAseError): a batch write could
# conflict with a copy of the file that is open in that window.
#
# No step saves a layered sprite as PNG (that opens a modal alert in the window). Flat images are
# saved with Image:saveAs. Stdlib only, so it runs in Blender and in plain Python.
import json, os, shutil, subprocess, tempfile, urllib.request

ORDER_BELOW = ["code:base", "code:details", "hand"]          # user layers go above "hand"
ORDER_ABOVE = ["code:ao", "code:shadows", "code:light", "code:grime", "ref:uvguide"]   # code:shadows: legacy (1.4), acts as code:ao
RELAY = os.environ.get("PSX_RELAY_URL", "http://127.0.0.1:9878").rstrip("/")


class PsxAseError(RuntimeError):
    pass


def aseprite_bin():
    return os.environ.get("ASEPRITE_PATH") or shutil.which("aseprite") or "aseprite"


def lua_str(s):
    """Lua string literal. Non-ASCII bytes become \\ddd escapes."""
    out = []
    for b in str(s).encode("utf-8"):
        c = chr(b)
        if c in '\\"':
            out.append("\\" + c)
        elif 32 <= b < 127:
            out.append(c)
        else:
            out.append("\\%03d" % b)
    return '"' + "".join(out) + '"'


def lua_value(v):
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return lua_str(v)
    if isinstance(v, dict):
        return "{" + ", ".join("[%s] = %s" % (lua_str(k), lua_value(x)) for k, x in v.items()) + "}"
    if isinstance(v, (list, tuple)):
        return "{" + ", ".join(lua_value(x) for x in v) + "}"
    raise TypeError(type(v))


# ------------------------------------------------------------------------------------------ runners
def _live(code, timeout=60):
    """Run Lua in the live window through the relay. Returns (ok, text), or None if no bridge."""
    try:
        with urllib.request.urlopen(RELAY + "/status", timeout=2) as r:
            if not json.loads(r.read().decode()).get("connected"):
                return None
        req = urllib.request.Request(RELAY + "/exec", data=code.encode("utf-8"), method="POST",
                                     headers={"Content-Type": "text/plain; charset=utf-8"})
        with urllib.request.urlopen(req, timeout=timeout + 15) as r:
            p = json.loads(r.read().decode())
        return bool(p.get("ok")), (p.get("result") if p.get("ok") else p.get("error")) or ""
    except OSError:
        return None


def _batch(code, timeout=120):
    """Run Lua in Aseprite batch mode. The script writes its result to a file. Returns (ok, text)."""
    d = tempfile.mkdtemp(prefix="psx_ase_")
    script, res = os.path.join(d, "op.lua"), os.path.join(d, "result.txt")
    wrapper = ("local __ok, __v = pcall(function()\n%s\nend)\n"
               "local __f = io.open(%s, 'w')\n"
               "if __f then __f:write((__ok and 'OK\\n' or 'ERR\\n') .. tostring(__v)); __f:close() end\n"
               % (code, lua_str(res)))
    with open(script, "w", encoding="utf-8") as f:
        f.write(wrapper)
    try:
        p = subprocess.run([aseprite_bin(), "-b", "--script", script], capture_output=True, text=True,
                           timeout=timeout)
    except subprocess.TimeoutExpired:
        return False, "aseprite batch timed out"
    if not os.path.isfile(res):
        return False, "no result (exit %s): %s" % (p.returncode, (p.stderr or p.stdout)[-400:])
    with open(res, encoding="utf-8") as f:
        status, _, body = f.read().partition("\n")
    shutil.rmtree(d, ignore_errors=True)
    return status == "OK", body


def _aseprite_window_running():
    try:
        return subprocess.run(["pgrep", "-x", "aseprite"], capture_output=True).returncode == 0
    except FileNotFoundError:
        return False


def open_in_live():
    """Filenames of the sprites open in the live window, or None if the bridge is not connected."""
    r = _live("local t = {} for _, s in ipairs(app.sprites) do t[#t + 1] = s.filename end "
              "return table.concat(t, '\\n')")
    if r is None:
        return None
    ok, text = r
    return [x for x in text.split("\n") if x] if ok else None


def _start_relay_and_wait(seconds=45):
    """Start the relay with psx-doctor.sh and wait until the bridge in the open Aseprite reconnects.
    The bridge panel retries the connection by itself. Returns True if the bridge is connected."""
    import time
    doctor = os.path.join(os.path.dirname(os.path.abspath(__file__)), "psx-doctor.sh")
    try:
        subprocess.run(["bash", doctor, "start-relay"], capture_output=True, text=True, timeout=150)
    except (OSError, subprocess.TimeoutExpired):
        return False
    for _ in range(seconds):
        if open_in_live() is not None:
            return True
        time.sleep(1)
    return False


def mode_for(path):
    path = os.path.abspath(os.path.expanduser(path))
    live = open_in_live()
    if live is None and _aseprite_window_running() and _start_relay_and_wait():
        live = open_in_live()
    if live is not None and path in live:
        return "live"
    if live is None and _aseprite_window_running():
        raise PsxAseError("Aseprite runs, but the bridge did not connect after a relay start. ASK THE USER: "
                          "in Aseprite, select File > Scripts > claude-bridge (or close Aseprite).")
    return "batch"


def run(code, path, timeout=120):
    """Run Lua for the file `path` in the correct mode. Returns the text result or raises PsxAseError."""
    mode = mode_for(path)
    ok, text = _live(code, timeout) if mode == "live" else _batch(code, timeout)
    if not ok:
        raise PsxAseError("%s: %s" % (mode, text))
    return text, mode


# ------------------------------------------------------------------------------------------ Lua parts
_PRELUDE = r"""
local function findLayer(s, name)
  for _, l in ipairs(s.layers) do if l.name == name then return l end end
  return nil
end
local function getSprite(path, w, h, create)
  for _, sp in ipairs(app.sprites) do if sp.filename == path then return sp, false end end
  if app.fs.isFile(path) then return app.open(path), false end
  if not create then error("no file " .. path) end
  return Sprite(w, h, ColorMode.RGB), true
end
"""

_SYNC = r"""
local s, new = getSprite(PATH, W, H, true)
if s.width ~= W or s.height ~= H then error("size of " .. PATH .. " is " .. s.width .. "x" .. s.height) end
local defaultLayer = new and s.layers[1] or nil
local function apply()
  for _, L in ipairs(LAYERS) do
    local l = findLayer(s, L.name)
    if not l then l = s:newLayer(); l.name = L.name end
    local img = Image{ fromFile = L.png }
    if not img then error("cannot read " .. L.png) end
    local cel = l:cel(1)
    if cel then cel.image = img; cel.position = Point(0, 0) else s:newCel(l, 1, img, Point(0, 0)) end
    l.blendMode = BlendMode[string.upper(L.blend)] or BlendMode.NORMAL
    l.opacity = L.opacity
    l.isVisible = L.visible
  end
  if not findLayer(s, "hand") then local h = s:newLayer(); h.name = "hand" end
  if defaultLayer and defaultLayer.name ~= "hand" then
    local c = defaultLayer:cel(1)
    if (not c) or c.image:isEmpty() then s:deleteLayer(defaultLayer) end
  end
  -- order: ORDER_BELOW, user layers, ORDER_ABOVE, other code/ref layers
  local known, list = {}, {}
  for _, n in ipairs(BELOW) do known[n] = true end
  for _, n in ipairs(ABOVE) do known[n] = true end
  for _, n in ipairs(BELOW) do local l = findLayer(s, n); if l then list[#list + 1] = l end end
  for _, l in ipairs(s.layers) do
    if not known[l.name] and not l.name:match("^code:") and not l.name:match("^ref:") then list[#list + 1] = l end
  end
  for _, n in ipairs(ABOVE) do local l = findLayer(s, n); if l then list[#list + 1] = l end end
  for _, l in ipairs(s.layers) do
    if not known[l.name] and (l.name:match("^code:") or l.name:match("^ref:")) then list[#list + 1] = l end
  end
  for i, l in ipairs(list) do l.stackIndex = i end
end
if app.isUIAvailable then app.transaction("psx sync code layers", apply) else apply() end
s:saveAs(PATH)
local names = {}
for _, l in ipairs(s.layers) do names[#names + 1] = l.name end
return table.concat(names, ",")
"""

_FLATTEN = r"""
local s = getSprite(PATH, 0, 0, false)
local img = Image(s.spec)
img:drawSprite(s, 1)
img:saveAs(OUT)
return OUT
"""

_COPY_LAYER = r"""
local src = getSprite(SRC, 0, 0, false)
local dst = getSprite(PATH, 0, 0, false)
local a = findLayer(src, SRC_LAYER)
if not a then error("no layer " .. SRC_LAYER .. " in " .. SRC) end
local b = findLayer(dst, DST_LAYER)
if not b then error("no layer " .. DST_LAYER .. " in " .. PATH) end
local img = Image(dst.width, dst.height, dst.colorMode)
local c = a:cel(1)
if c then img:drawImage(c.image, c.position) end
local d = b:cel(1)
if d then d.image = img; d.position = Point(0, 0) else dst:newCel(b, 1, img, Point(0, 0)) end
dst:saveAs(PATH)
return "copied"
"""


# ------------------------------------------------------------------------------------------ API
def sync(stack, path, work_dir=None):
    """Put the code layers of a psx_tex.Stack into the .aseprite file `path` (made if missing).
    "hand" and user layers do not change. Returns (layer names bottom to top, mode)."""
    path = os.path.abspath(os.path.expanduser(path))
    own_dir = work_dir is None                    # a temporary folder, deleted after the sync
    work_dir = work_dir or tempfile.mkdtemp(prefix="psx_layers_")
    try:
        layers = stack.save_pngs(work_dir)
        code = (_PRELUDE + "local PATH, W, H = %s, %d, %d\nlocal LAYERS = %s\nlocal BELOW, ABOVE = %s, %s\n"
                % (lua_str(path), stack.w, stack.h, lua_value(layers), lua_value(ORDER_BELOW), lua_value(ORDER_ABOVE))
                + _SYNC)
        text, mode = run(code, path)
    finally:
        if own_dir:
            shutil.rmtree(work_dir, ignore_errors=True)
    return text.split(","), mode


def flatten(path, out_png=None):
    """Merged visible layers of the .aseprite file as a psx_tex.Tex (live: includes unsaved edits)."""
    import psx_tex
    path = os.path.abspath(os.path.expanduser(path))
    tmp = None
    if out_png is None:
        tmp = tempfile.mkdtemp(prefix="psx_flat_"); out_png = os.path.join(tmp, "flat.png")
    try:
        run(_PRELUDE + "local PATH, OUT = %s, %s\n" % (lua_str(path), lua_str(out_png)) + _FLATTEN, path)
        a = psx_tex._load_png(out_png)
    finally:
        if tmp:
            shutil.rmtree(tmp, ignore_errors=True)
    t = psx_tex.Tex(a.shape[1], a.shape[0]); t.a[...] = a
    return t


def copy_layer(src_path, src_layer, path, dst_layer="hand"):
    """Copy one layer image from another .aseprite file (for example an old <texture>_hand.aseprite)."""
    code = (_PRELUDE + "local SRC, SRC_LAYER, PATH, DST_LAYER = %s, %s, %s, %s\n"
            % (lua_str(os.path.abspath(src_path)), lua_str(src_layer), lua_str(os.path.abspath(path)), lua_str(dst_layer))
            + _COPY_LAYER)
    return run(code, path)


_REMOVE = r"""
local s = getSprite(PATH, 0, 0, false)
local gone = {}
for _, n in ipairs(NAMES) do
  local l = findLayer(s, n)
  if l then s:deleteLayer(l); gone[#gone + 1] = n end
end
s:saveAs(PATH)
return table.concat(gone, ",")
"""


def remove_layers(path, names):
    """Delete old code layers (for example the legacy code:shadows). Only code:* and ref:* names are
    allowed, so "hand" and user layers can never be deleted. Returns (deleted names, mode)."""
    bad = [n for n in names if not (n.startswith("code:") or n.startswith("ref:"))]
    if bad:
        raise PsxAseError("remove_layers deletes only code:* and ref:* layers, not %s" % bad)
    path = os.path.abspath(os.path.expanduser(path))
    text, mode = run(_PRELUDE + "local PATH = %s\nlocal NAMES = %s\n" % (lua_str(path), lua_value(list(names))) + _REMOVE, path)
    return [n for n in text.split(",") if n], mode
