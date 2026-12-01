#!/usr/bin/env bash
# psx-doctor.sh - dependency check and service start for the psx-pipeline plugin (pipeline 1.4).
#
# Commands:
#   check            Examine each dependency. One line per item:  STATUS<TAB>item<TAB>detail<TAB>fix
#                    STATUS is OK, WARN or FAIL. "required" items stop the pipeline (Aseprite is required).
#                    "live" items are needed only for drawing in the Aseprite window.
#                    Exit code 0 if no required item fails, else 1.
#   setup            install-bridge, then setup-aseprite. The automatic Aseprite setup.
#   setup-aseprite   Turn off the modal alerts "format doesn't support layers" and "export animation in
#                    sequence" in aseprite.ini (only while Aseprite is closed; backup kept).
#   install-bridge   Copy the bridge script into the Aseprite scripts folder. [--update] replaces an old
#                    version (backup kept). It never writes through a symlink.
#   start-relay      Start the Aseprite relay in the background if it does not run. Wait until it answers.
#   stop-relay       Stop the relay that start-relay started.
#   start-aseprite   Start Aseprite with the bridge script if the bridge is not connected. Wait until it
#                    connects. If Aseprite runs already without the bridge, tell the user what to click.
#   ensure           setup-aseprite, start-relay, then start-aseprite. Use it before live drawing.
#
# Environment: PSX_HOME (helper folder), PSX_ASSETS_ROOT (default ~/game-assets),
#              PSX_RELAY_URL (default http://127.0.0.1:9878).
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PSX_HOME="${PSX_HOME:-$HOME/.claude/skills/psx-pipeline/psx}"
ASSETS_ROOT="${PSX_ASSETS_ROOT:-$HOME/game-assets}"
RELAY_URL="${PSX_RELAY_URL:-http://127.0.0.1:9878}"
STATE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/psx-pipeline"
RELAY_LOG="$STATE_DIR/relay.log"
RELAY_PID="$STATE_DIR/relay.pid"
ASE_LOG="$STATE_DIR/aseprite.log"
PLUGIN_RELAY="$HERE/aseprite/relay_server.py"
PLUGIN_BRIDGE="$HERE/aseprite/claude-bridge.lua"
MCP_INSTALL='claude mcp add -s user aseprite-live -e ASEPRITE_MCP_NO_UPDATE_CHECK=1 -- uvx --with mcp==1.30.0 aseprite-live-mcp==0.2.0'

case "$(uname -s)" in
  Darwin) ASE_SCRIPTS="$HOME/Library/Application Support/Aseprite/scripts" ;;
  *)      ASE_SCRIPTS="${XDG_CONFIG_HOME:-$HOME/.config}/aseprite/scripts" ;;
esac
BRIDGE_DST="$ASE_SCRIPTS/claude-bridge.lua"

case "$(uname -s)" in
  Darwin) ASE_INI="$HOME/Library/Application Support/Aseprite/aseprite.ini" ;;
  *)      ASE_INI="${XDG_CONFIG_HOME:-$HOME/.config}/aseprite/aseprite.ini" ;;
esac

say() { printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "${4:-}"; }

aseprite_running() { pgrep -x aseprite >/dev/null 2>&1; }

alerts_state() {  # off | running | on
  if [ -f "$ASE_INI" ] && awk '
      /^\[/ { sec = $0 }
      sec == "[save_file]" && $1 == "show_file_format_doesnt_support_alert" && $3 == "false" { a = 1 }
      sec == "[save_file]" && $1 == "show_export_animation_in_sequence_alert" && $3 == "false" { b = 1 }
      END { exit !(a && b) }' "$ASE_INI"; then
    echo off
  elif aseprite_running; then
    echo running
  else
    echo on
  fi
}

cmd_setup_aseprite() {
  # Turn off the modal save alerts in aseprite.ini. Aseprite writes this file when it closes,
  # so the doctor edits it only while Aseprite is closed. The bridge script also sets the alerts
  # off at each start. A backup of the original file is kept as aseprite.ini.psx-backup.
  if aseprite_running; then
    echo "setup-aseprite: Aseprite runs. Not changed now: the bridge turns the alerts off at its start, and Aseprite saves the setting when it closes."
    return 0
  fi
  mkdir -p "$(dirname "$ASE_INI")"; touch "$ASE_INI"
  [ -f "$ASE_INI.psx-backup" ] || cp "$ASE_INI" "$ASE_INI.psx-backup"
  awk '
    function emit() { if (!a) print "show_file_format_doesnt_support_alert = false"; if (!b) print "show_export_animation_in_sequence_alert = false"; done = 1 }
    /^\[/ { if (insec && !done) emit(); insec = ($0 == "[save_file]"); seen = seen || insec; print; next }
    insec && $1 == "show_file_format_doesnt_support_alert" { print "show_file_format_doesnt_support_alert = false"; a = 1; next }
    insec && $1 == "show_export_animation_in_sequence_alert" { print "show_export_animation_in_sequence_alert = false"; b = 1; next }
    { print }
    END { if (insec && !done) emit(); if (!seen) { print ""; print "[save_file]"; print "show_file_format_doesnt_support_alert = false"; print "show_export_animation_in_sequence_alert = false" } }
  ' "$ASE_INI" > "$ASE_INI.psx-tmp" && mv "$ASE_INI.psx-tmp" "$ASE_INI"
  echo "setup-aseprite: alerts off in $ASE_INI (backup: $ASE_INI.psx-backup)"
}
have() { command -v "$1" >/dev/null 2>&1; }

relay_status() {  # prints the /status JSON, or nothing
  have curl || return 1
  curl -s --max-time 2 "$RELAY_URL/status" 2>/dev/null
}
bridge_connected() { relay_status | grep -q '"connected": *true'; }

mcp_command() {  # registered command of an MCP server in ~/.claude.json (user scope), or nothing
  [ -f "$HOME/.claude.json" ] || return 0
  if have jq; then
    jq -r --arg n "$1" '.mcpServers[$n].command // empty' "$HOME/.claude.json" 2>/dev/null
  else
    grep -q "\"$1\"" "$HOME/.claude.json" && echo "(registered)"
  fi
}

mcp_start_test() {  # send one MCP initialize request to the registered command; it must answer
  local c="$1" out args=()
  if [ "$c" = "(registered)" ] || ! have timeout; then
    say WARN "required:aseprite-mcp-start" "not tested (no jq or no timeout)" ""; return 0
  fi
  # The registered args too: a uvx registration is command "uvx" + the package in args.
  mapfile -t args < <(jq -r '.mcpServers["aseprite-live"].args // [] | .[]' "$HOME/.claude.json" 2>/dev/null)
  out="$(printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"psx-doctor","version":"1"}}}' \
        | ASEPRITE_MCP_NO_UPDATE_CHECK=1 timeout 90 "$c" "${args[@]}" 2>&1 | head -c 4000)"
  if printf '%s' "$out" | grep -q '"serverInfo"'; then
    say OK "required:aseprite-mcp-start" "the server answers initialize"
  else
    say FAIL "required:aseprite-mcp-start" "the server does not start: $(printf '%s' "$out" | grep -E 'Error|error' | tail -1 | cut -c1-200)" \
      "Read the error. A known cause: aseprite-live-mcp 0.2.0 needs the mcp SDK 1.x. Use: uvx --with mcp==1.30.0 aseprite-live-mcp==0.2.0"
    return 1
  fi
}

relay_cmd() {  # command line that starts the relay
  if have aseprite-relay; then
    echo "aseprite-relay"
  elif have uv && [ -f "$PLUGIN_RELAY" ]; then
    echo "uv run --no-project --with websockets==15.0.1 $PLUGIN_RELAY"
  fi
}

cmd_check() {
  local fail=0 c
  # --- required
  for f in psx_mesh.py psx_tex.py psx_render.py psx_job.py psx_game.py psx-methodology.md; do
    if [ ! -f "$PSX_HOME/$f" ]; then
      say FAIL "required:helpers" "$PSX_HOME/$f is missing" "Install the plugin again, or set PSX_HOME to the psx folder of the plugin."
      fail=1
    fi
  done
  [ $fail -eq 0 ] && say OK "required:helpers" "$PSX_HOME"
  if have blender; then say OK "required:blender" "$(command -v blender)"
  else say WARN "required:blender" "blender is not on PATH" "Install Blender 3.6-5.x. The lead confirms the Blender MCP connection with get_scene_info."; fi
  c="$(mcp_command blender)"
  if [ -n "$c" ]; then say OK "required:blender-mcp" "registered: $c" "The lead confirms the connection with get_scene_info."
  else say FAIL "required:blender-mcp" "no MCP server named blender" "Install the Blender MCP add-on, then: claude mcp add -s user blender -- <blender mcp command>"; fail=1; fi
  if [ -d "$ASSETS_ROOT" ]; then say OK "required:assets-root" "$ASSETS_ROOT"
  else say WARN "required:assets-root" "$ASSETS_ROOT does not exist" "psx_job.new_pack makes it with the first pack."; fi

  # --- Aseprite (required since pipeline 1.4: each texture is a layered .aseprite file)
  if have aseprite; then say OK "required:aseprite" "$(command -v aseprite)"
  else say FAIL "required:aseprite" "aseprite is not on PATH" "Install Aseprite 1.3+ (Steam, itch.io, or build from source). NixOS: add pkgs.aseprite (unfree licence)."; fail=1; fi
  c="$(mcp_command aseprite-live)"
  if [ -z "$c" ]; then
    say FAIL "required:aseprite-mcp" "no MCP server named aseprite-live" "Run: $MCP_INSTALL ; then restart Claude Code."; fail=1
  elif [ "$c" != "(registered)" ] && ! have "$c" && [ ! -x "$c" ]; then
    say FAIL "required:aseprite-mcp" "registered command not found: $c" "Fix the command, or remove it and run: $MCP_INSTALL"; fail=1
  else
    say OK "required:aseprite-mcp" "registered: $c" "If tools are missing in the session: run /mcp and reconnect aseprite-live."
    mcp_start_test "$c" || fail=1
  fi
  if [ ! -e "$BRIDGE_DST" ]; then
    say FAIL "required:bridge-script" "$BRIDGE_DST is missing" "Run: $HERE/psx-doctor.sh install-bridge"; fail=1
  elif ! grep -q "psx-pipeline LOCAL CHANGE" "$BRIDGE_DST"; then
    say FAIL "required:bridge-script" "$BRIDGE_DST is an old version (it does not turn off the modal alerts)" "Run: $HERE/psx-doctor.sh install-bridge --update"; fail=1
  else
    say OK "required:bridge-script" "$BRIDGE_DST"
  fi
  case "$(alerts_state)" in
    off)     say OK "required:aseprite-alerts" "format and sequence alerts are off in $ASE_INI" ;;
    running) say OK "required:aseprite-alerts" "Aseprite runs: the bridge turns the alerts off at its start" "After Aseprite closes, run: $HERE/psx-doctor.sh setup-aseprite" ;;
    *)       say FAIL "required:aseprite-alerts" "the modal alert 'format doesn't support layers' is on" "Run: $HERE/psx-doctor.sh setup-aseprite"; fail=1 ;;
  esac
  if [ -n "$(relay_cmd)" ]; then say OK "required:relay-command" "$(relay_cmd)"
  else say FAIL "required:relay-command" "no aseprite-relay and no uv" "Install uv (https://docs.astral.sh/uv/), or put aseprite-relay on PATH."; fail=1; fi
  if ! have curl; then
    say FAIL "required:curl" "curl is not on PATH" "Install curl. The doctor uses it to ask the relay for its status."; fail=1
  fi

  # --- Godot project of the pack (needed when the export engine is godot: psx-godot.sh)
  if have godot; then say OK "godot:godot" "$(godot --version 2>/dev/null | tail -1)"
  else say WARN "godot:godot" "godot is not on PATH" "Install Godot 4.4 or later. NixOS: add pkgs.godot. Needed for psx-godot.sh (the Zoo, Gym and Museum project)."; fi
  if have jq; then say OK "godot:jq" "$(command -v jq)"
  else say WARN "godot:jq" "jq is not on PATH" "Install jq. psx-godot.sh reads pack.json with it."; fi

  # --- live session (needed only when an agent or the user draws in the Aseprite window)
  if relay_up; then
    if bridge_connected; then say OK "live:relay" "running, bridge connected"
    else say WARN "live:relay" "running, bridge not connected" "Run: $HERE/psx-doctor.sh start-aseprite"; fi
  else
    say WARN "live:relay" "not running" "The hand-layer stage starts it (psx-doctor.sh ensure)."
  fi
  return $fail
}

wait_for() {  # wait_for <seconds> <test command...>
  local n="$1"; shift
  for _ in $(seq 1 "$n"); do "$@" && return 0; sleep 1; done
  "$@"
}
relay_up() { [ -n "$(relay_status)" ]; }

cmd_start_relay() {
  mkdir -p "$STATE_DIR"
  if relay_up; then echo "relay: already running at $RELAY_URL"; return 0; fi
  local rc; rc="$(relay_cmd)"
  [ -n "$rc" ] || { echo "relay: no relay command (see check)"; return 1; }
  # setsid: the relay does not stop when the calling shell stops.
  setsid bash -c "exec $rc" >"$RELAY_LOG" 2>&1 < /dev/null &
  echo $! > "$RELAY_PID"
  if wait_for 90 relay_up; then echo "relay: started (pid $(cat "$RELAY_PID"), log $RELAY_LOG)"; return 0; fi
  echo "relay: did not answer in 90 s. Log: $RELAY_LOG"; tail -5 "$RELAY_LOG"; return 1
}

cmd_stop_relay() {
  if [ -f "$RELAY_PID" ] && kill -0 "$(cat "$RELAY_PID")" 2>/dev/null; then
    kill -- -"$(cat "$RELAY_PID")" 2>/dev/null || kill "$(cat "$RELAY_PID")"
    rm -f "$RELAY_PID"; echo "relay: stopped"
  else
    echo "relay: no relay started by psx-doctor is running. Stop a relay that you started in its terminal (Ctrl+C)."
  fi
}

cmd_install_bridge() {  # [--update]: replace an old version that does not turn off the alerts
  if [ -e "$BRIDGE_DST" ]; then
    if grep -q "psx-pipeline LOCAL CHANGE" "$BRIDGE_DST"; then echo "bridge: $BRIDGE_DST is current (not changed)"; return 0; fi
    if [ "${1:-}" != "--update" ]; then echo "bridge: $BRIDGE_DST is an old version. Run: install-bridge --update"; return 1; fi
    if [ -L "$BRIDGE_DST" ]; then
      echo "bridge: $BRIDGE_DST is a symlink to $(readlink -f "$BRIDGE_DST"). Another tool manages it (for example home-manager). ASK THE USER to update that source from $PLUGIN_BRIDGE."
      return 1
    fi
    cp "$BRIDGE_DST" "$BRIDGE_DST.psx-backup" && cp "$PLUGIN_BRIDGE" "$BRIDGE_DST" \
      && echo "bridge: updated $BRIDGE_DST (backup: $BRIDGE_DST.psx-backup). Aseprite asks one time to trust the new version."
    return
  fi
  mkdir -p "$ASE_SCRIPTS" && cp "$PLUGIN_BRIDGE" "$BRIDGE_DST" && echo "bridge: installed $BRIDGE_DST"
}

cmd_start_aseprite() {
  relay_up || { echo "aseprite: start the relay first (start-relay)"; return 1; }
  if bridge_connected; then echo "aseprite: bridge already connected"; return 0; fi
  have aseprite || { echo "aseprite: not installed (see check)"; return 1; }
  [ -e "$BRIDGE_DST" ] || cmd_install_bridge || return 1
  # Move the Aseprite window to its workspace (psx-wm.sh); in the background, never blocks.
  setsid "$HERE/psx-wm.sh" wait-place aseprite "" 60 >/dev/null 2>&1 < /dev/null &
  if aseprite_running; then
    echo "aseprite: Aseprite runs without the bridge. ASK THE USER: in Aseprite, select File > Scripts > claude-bridge (grant full trust if Aseprite asks)."
  else
    mkdir -p "$STATE_DIR"
    setsid aseprite --script "$BRIDGE_DST" >"$ASE_LOG" 2>&1 < /dev/null &
    echo "aseprite: started with the bridge script. If Aseprite asks to trust the script, ASK THE USER to grant full trust."
  fi
  if wait_for 120 bridge_connected; then echo "aseprite: bridge connected"; return 0; fi
  echo "aseprite: bridge not connected after 120 s"; return 1
}

case "${1:-check}" in
  check)          cmd_check ;;
  start-relay)    cmd_start_relay ;;
  stop-relay)     cmd_stop_relay ;;
  start-aseprite) cmd_setup_aseprite && cmd_start_aseprite ;;
  install-bridge) cmd_install_bridge "${2:-}" ;;
  setup-aseprite) cmd_setup_aseprite ;;
  setup)          cmd_install_bridge && cmd_setup_aseprite ;;
  ensure)         cmd_setup_aseprite && cmd_start_relay && cmd_start_aseprite ;;
  *) echo "usage: $0 [check|setup|setup-aseprite|install-bridge [--update]|start-relay|stop-relay|start-aseprite|ensure]"; exit 2 ;;
esac
