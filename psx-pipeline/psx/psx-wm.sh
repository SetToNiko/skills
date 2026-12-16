#!/usr/bin/env bash
# psx-wm.sh: put the pipeline programs on fixed workspaces (Blender, Aseprite, Godot).
#
# Usage:
#   psx-wm.sh place <app> [class-regex]               move the open windows of <app> to its workspace
#   psx-wm.sh wait-place <app> [class-regex] [secs]   wait (default 30 s) for a window, then move it
#   psx-wm.sh ws <app>                                print the workspace of <app> (empty: not set)
#   psx-wm.sh status                                  show the window manager and the configured workspaces
#   psx-wm.sh set <app> <workspace>                   write the workspace of <app> to the config file
#   psx-wm.sh watch [godot-game-class-regex]          move each NEW pipeline window to its workspace when it opens (i3, sway)
# <app>: blender | aseprite | godot
#
# Config: ~/.config/psx-pipeline/workspaces.conf, lines "blender=4". Env PSX_WS_BLENDER, PSX_WS_ASEPRITE,
# PSX_WS_GODOT override the file. An app without a workspace is not moved.
# Window managers: i3, sway, Hyprland. On other systems each command does nothing and exits 0.
# The commands move windows only. They do not change the focused workspace.
set -u
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/psx-pipeline/workspaces.conf"

default_class() {
  case "$1" in
    blender)  echo '^[Bb]lender$' ;;
    aseprite) echo '^[Aa]seprite$' ;;
    godot)    echo '^Godot$' ;;   # editor; psx-godot.sh adds the project name for the running game
    *) return 1 ;;
  esac
}

ws_of() {
  local app="$1" var v
  var="PSX_WS_$(echo "$app" | tr '[:lower:]' '[:upper:]')"
  v="${!var:-}"
  if [ -z "$v" ] && [ -f "$CONF" ]; then
    v="$(sed -n "s/^[[:space:]]*$app[[:space:]]*=[[:space:]]*\([^[:space:]#]*\).*/\1/p" "$CONF" | tail -1)"
  fi
  echo "$v"
}

wm() {
  if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null; then echo hyprland
  elif [ -n "${SWAYSOCK:-}" ] && command -v swaymsg >/dev/null; then echo sway
  elif command -v i3-msg >/dev/null && i3-msg -t get_version >/dev/null 2>&1; then echo i3
  else echo none; fi
}

# Move matching windows. Exit 0 if at least one window moved.
move() {
  local re="$1" n="$2" out
  case "$(wm)" in
    i3|sway)
      local c=i3-msg; [ "$(wm)" = sway ] && c=swaymsg
      out="$($c "[class=\"$re\"] move container to workspace number $n" 2>&1)"
      # sway uses app_id for Wayland windows
      if [ "$c" = swaymsg ] && ! echo "$out" | grep -q '"success": *true'; then
        out="$($c "[app_id=\"$re\"] move container to workspace number $n" 2>&1)"
      fi
      echo "$out" | grep -q '"success": *true' ;;
    hyprland)
      local addr moved=1
      for addr in $(hyprctl clients -j | jq -r --arg re "$re" '.[] | select(.class | test($re)) | .address'); do
        hyprctl dispatch movetoworkspacesilent "$n,address:$addr" >/dev/null && moved=0
      done
      return $moved ;;
    *) return 1 ;;
  esac
}

app="${2:-}"
case "${1:-}" in
  ws) ws_of "$app" ;;
  status)
    echo "window manager: $(wm)"; echo "config: $CONF"
    for a in blender aseprite godot; do echo "$a=$(ws_of "$a")"; done ;;
  set)
    [ -n "$app" ] && [ -n "${3:-}" ] || { echo "usage: psx-wm.sh set <app> <workspace>" >&2; exit 2; }
    default_class "$app" >/dev/null || { echo "unknown app: $app" >&2; exit 2; }
    mkdir -p "$(dirname "$CONF")"; touch "$CONF"
    sed -i "/^[[:space:]]*$app[[:space:]]*=/d" "$CONF"; echo "$app=$3" >> "$CONF"
    echo "$app=$3 ($CONF)" ;;
  watch)
    # Move each NEW pipeline window to its workspace when it opens (i3 and sway only).
    # $2: an extra class regex for the Godot game window (the project name, e.g. '^test-room$').
    # Runs until it is stopped. It never changes the focused workspace.
    case "$(wm)" in i3|sway) ;; *) echo "watch: needs i3 or sway"; exit 0 ;; esac
    command -v jq >/dev/null || { echo "watch: jq is not on PATH" >&2; exit 1; }
    c=i3-msg; [ "$(wm)" = sway ] && c=swaymsg
    extra="${2:-}"
    echo "watch: blender=$(ws_of blender) aseprite=$(ws_of aseprite) godot=$(ws_of godot) extra-godot=${extra:-none}"
    $c -t subscribe -m '["window"]' | jq --unbuffered -r \
      'select(.change == "new") | "\(.container.id)\t\(.container.window_properties.class // .container.app_id // "")"' |
    while IFS=$'\t' read -r id cls; do
      for a in blender aseprite godot; do
        re="$(default_class "$a")"; [ "$a" = godot ] && [ -n "$extra" ] && re="$re|$extra"
        n="$(ws_of "$a")"
        if [ -n "$n" ] && echo "$cls" | grep -Eq "$re"; then
          $c "[con_id=$id] move container to workspace number $n" >/dev/null && echo "watch: $cls -> workspace $n"
          break
        fi
      done
    done ;;
  place|wait-place)
    default_class "$app" >/dev/null || { echo "usage: psx-wm.sh $1 blender|aseprite|godot [class-regex]" >&2; exit 2; }
    n="$(ws_of "$app")"
    [ -n "$n" ] || { echo "$app: no workspace set (psx-wm.sh set $app <n>)"; exit 0; }
    [ "$(wm)" = none ] && { echo "$app: no supported window manager, not moved"; exit 0; }
    re="${3:-$(default_class "$app")}"
    if [ "$1" = place ]; then
      move "$re" "$n" && echo "$app -> workspace $n" || echo "$app: no window matches $re"
    else
      end=$(( $(date +%s) + ${4:-30} ))
      while [ "$(date +%s)" -lt "$end" ]; do
        move "$re" "$n" && { echo "$app -> workspace $n"; exit 0; }
        sleep 0.5
      done
      echo "$app: no window matched $re in ${4:-30} s"
    fi ;;
  *) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
exit 0
