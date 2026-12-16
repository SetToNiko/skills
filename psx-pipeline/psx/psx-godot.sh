#!/usr/bin/env bash
# psx-godot.sh - the Godot project of an asset pack (psx-pipeline 1.6).
# Each pack gets one project, <root>/<pack name>, with a Hub, a Zoo, a Gym and a Museum, after the idea of
# "Gyms, Zoos, and Museums: your documentation should be in-game" (Robin-Yann Storm).
#
# Commands (<pack> is the pack folder, for example ~/game-assets/retro-konbini):
#   init <pack>        Make the project from the template, if the pack has none. Record it in pack.json
#                      (godot_project). Never overwrites a project that exists.
#   sync <pack>        Copy each exported asset into assets/<name>/, write psx_manifest.json from pack.json
#                      and the plans, set the texture imports (Lossless, mipmaps, no VRAM compression),
#                      and import. Runs init first if necessary. --code also refreshes the template scripts.
#   check <pack>       Headless smoke test (tests/smoke.gd). Exit code 0 = pass.
#   zoo-shots <pack>   Zoo screenshots for each lighting setup, compared with the last run (opens a window).
#   open <pack>        Open the editor.
#   play <pack> [zoo|gym|museum|multi|hub]
#                      Run the game, from the Hub or from the given level. A game that an earlier `play`
#                      of this pack started is closed first, so the new assets load and only one game window
#                      is open. Editor windows (open) stay open. The window goes to the Godot workspace (psx-wm.sh).
#
# Environment: PSX_GODOT_ROOT (default ~/godot-projects), GODOT (default godot).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="$HERE/godot"
ROOT="${PSX_GODOT_ROOT:-$HOME/godot-projects}"
GODOT="${GODOT:-godot}"

die() { echo "psx-godot: $*" >&2; exit 1; }
command -v jq >/dev/null || die "jq is not on PATH"

cmd="${1:-}"; PACK_DIR="${2:-}"; OPT="${3:-}"
[ -n "$cmd" ] && [ -n "$PACK_DIR" ] || die "usage: psx-godot.sh init|sync [--code]|check|zoo-shots|open <pack folder> | play <pack folder> [zoo|gym|museum|multi|bench|hub]"
PACK_DIR="$(cd "$PACK_DIR" 2>/dev/null && pwd)" || die "no pack folder: $2"
PACK_JSON="$PACK_DIR/pack.json"
[ -f "$PACK_JSON" ] || die "no pack.json in $PACK_DIR"
PACK="$(jq -r '.pack' "$PACK_JSON")"
PROJ="$(jq -r --arg d "$ROOT/$PACK" '.godot_project // $d' "$PACK_JSON")"; PROJ="${PROJ/#\~/$HOME}"

# Move the Godot window (editor class "Godot", running game class = project name) to its workspace
# (psx-wm.sh, ~/.config/psx-pipeline/workspaces.conf). Runs in the background and never blocks.
place_godot() {
  local name re
  name="$(sed -n 's/^config\/name="\(.*\)"$/\1/p' "$PROJ/project.godot" 2>/dev/null | head -1)"
  re="^(Godot$(printf '%s' "$name" | sed 's/[][\.^$*+?(){}|/]/\\&/g; s/^./|&/'))\$"
  setsid "$HERE/psx-wm.sh" wait-place godot "$re" 60 >/dev/null 2>&1 < /dev/null &
}

copy_code() {
  for d in psx hub zoo gym museum tests bench; do
    [ -d "$TEMPLATE/$d" ] || continue
    mkdir -p "$PROJ/$d" && find "$TEMPLATE/$d" -maxdepth 1 -type f -exec cp {} "$PROJ/$d/" \;
  done
  # Levels (step 10b): one folder per level (levels/<name>/<name>.tscn + its script and building scene).
  [ -d "$TEMPLATE/levels" ] && mkdir -p "$PROJ/levels" && cp -r "$TEMPLATE/levels/." "$PROJ/levels/"
  # Presets (pipeline 1.17): the user tunes these in the editor, so an existing file is never overwritten.
  mkdir -p "$PROJ/psx/presets" && cp -n "$TEMPLATE/psx/presets"/*.tres "$PROJ/psx/presets/" 2>/dev/null || true
  cp "$TEMPLATE/README.md" "$PROJ/README.md"
  # Surface layers (unreleased): normal maps need per-pixel shading. The pack materials set per-vertex themselves
  # (PsxProp.fix_materials, PsxKit), so the project-wide override goes off.
  [ -f "$PROJ/project.godot" ] && sed -i 's|^shading/overrides/force_vertex_shading=true$|shading/overrides/force_vertex_shading=false|' "$PROJ/project.godot"
  # Game events (physics QA job 1): the PsxEvents autoload bus (older projects get it added).
  if [ -f "$PROJ/project.godot" ] && ! grep -q '^PsxEvents=' "$PROJ/project.godot"; then
    grep -q '^\[autoload\]' "$PROJ/project.godot" || printf '\n[autoload]\n\n' >> "$PROJ/project.godot"
    sed -i '/^\[autoload\]/a PsxEvents="*res://psx/psx_events.gd"' "$PROJ/project.godot"
  fi
  return 0
}

do_init() {
  if [ -f "$PROJ/project.godot" ]; then echo "init: project exists: $PROJ (not changed)"; return 0; fi
  [ -e "$PROJ" ] && [ -n "$(ls -A "$PROJ" 2>/dev/null)" ] && die "init: $PROJ exists and is not a Godot project. Not changed."
  mkdir -p "$PROJ/assets" "$PROJ/textures"
  copy_code
  sed -e "s|@@PACK@@|$PACK|g" -e "s|@@PACK_DIR@@|$PACK_DIR|g" "$TEMPLATE/project.godot" > "$PROJ/project.godot"
  jq --arg p "$PROJ" '.godot_project = $p' "$PACK_JSON" > "$PACK_JSON.tmp" && mv "$PACK_JSON.tmp" "$PACK_JSON"
  echo "init: made $PROJ (recorded in pack.json godot_project)"
}

patch_imports() {   # Lossless, mipmaps on, no VRAM compression when a 3D material uses the texture
  find "$PROJ/assets" "$PROJ/textures" -name "*.png.import" 2>/dev/null | while read -r f; do
    sed -i -e 's/^compress\/mode=.*/compress\/mode=0/' -e 's/^mipmaps\/generate=.*/mipmaps\/generate=true/' \
           -e 's/^detect_3d\/compress_to=.*/detect_3d\/compress_to=0/' "$f"
  done
}

import() { timeout 600 "$GODOT" --headless --import --path "$PROJ" >"$PROJ/.psx_import.log" 2>&1 || true; }

# A game that `play` started runs from the project files; changing them under it (scripts, imports) can hang it.
# sync closes that game first (the lead opens it again after an export).
stop_play() {
  local pidf old
  pidf="${XDG_CACHE_HOME:-$HOME/.cache}/psx-pipeline/godot-play-$PACK.pid"
  [ -f "$pidf" ] || return 0
  old="$(cat "$pidf")"
  if [ -n "$old" ] && kill -0 "$old" 2>/dev/null && tr '\0' ' ' < "/proc/$old/cmdline" 2>/dev/null | grep -q -- "--path $PROJ"; then
    kill "$old" 2>/dev/null && echo "sync: closed the running game (pid $old) before changing the project"
    for _ in $(seq 1 20); do kill -0 "$old" 2>/dev/null || break; sleep 0.2; done
  fi
}

do_sync() {
  stop_play
  do_init
  [ "$OPT" = "--code" ] && { copy_code; echo "sync: template scripts refreshed"; }
  local tmp; tmp="$(mktemp)"; : > "$tmp"
  local n=0
  while read -r row; do
    local name exp plan glb
    name="$(jq -r '.name' <<<"$row")"; exp="$(jq -r '.export' <<<"$row")"; plan="$(jq -r '.plan' <<<"$row")"
    [ -f "$PACK_DIR/$exp" ] || { echo "sync: skip $name: no file $exp"; continue; }
    mkdir -p "$PROJ/assets/$name"
    cp "$PACK_DIR/$exp" "$PROJ/assets/$name/$name.glb"
    glb="res://assets/$name/$name.glb"
    # Skins (pipeline 1.14): extra base-colour textures of the same model, pack.json "skins": {skin: png path}.
    local skins="{}"
    while IFS=$'\t' read -r sk src; do
      [ -n "$sk" ] || continue
      [ -f "$PACK_DIR/$src" ] || { echo "sync: $name: no skin file $src"; continue; }
      mkdir -p "$PROJ/assets/$name/skins"
      cp "$PACK_DIR/$src" "$PROJ/assets/$name/skins/$sk.png"
      skins="$(jq -c --arg k "$sk" --arg v "res://assets/$name/skins/$sk.png" '. + {($k): $v}' <<<"$skins")"
    done < <(jq -r '(.skins // {}) | to_entries[] | [.key, .value] | @tsv' <<<"$row")
    jq -n --argjson a "$row" --argjson skins "$skins" --slurpfile p "$PACK_DIR/$plan" --slurpfile k "$PACK_JSON" --arg glb "$glb" '
      ($p[0]) as $plan | ($k[0].style) as $st |
      {name: $a.name, class: ($a.class // $plan.setup.class), size_class: ($a.size_class // $plan.setup.size_class),
       family: ($plan.setup.family // null), glb: $glb,
       lighting: ($plan.paint.lighting // $st.lighting // "hybrid"),
       tris: ($a.tris // $plan.tri_budget), density: ($plan.texture.density // $st.texel_density),
       mass: ($a.mass // $plan.setup.export.mass // ({"xs": 0.3, "s": 1.0, "m": 10.0, "l": 30.0, "xl": 500.0}[($a.size_class // $plan.setup.size_class // "s")] // 1.0)),
       container: ($plan.setup.container // null),
       variants: ($a.variants // null),
       vending: ($plan.setup.vending != null),
       kit: ($plan.setup.kit.kit // null),
       soft: ($plan.setup.soft_body != null and (($plan.setup.soft_body.preset // "bag") == "bag")),
       soft_preset: (if $plan.setup.soft_body != null then ($plan.setup.soft_body.preset // "bag") else null end),
       skins: (if ($skins | length) > 0 then $skins else null end),
       tier: ($a.tier // $plan.setup.tier // null),
       grid_footprint: ($a.grid_footprint // $plan.setup.grid_footprint // null),
       static: (if $a.static != null then $a.static elif ($a.tier // $plan.setup.tier) == "fixture" then true else null end),
       component_of: ($a.component_of // null)}' >> "$tmp"
    n=$((n + 1))
  done < <(jq -c '.assets[] | select(.export != null)' "$PACK_JSON")
  jq -s --slurpfile k "$PACK_JSON" --arg pj "$PACK_JSON" --arg rd "$HERE/../README.md" '
    {pack: {name: $k[0].pack, description: $k[0].description, lighting: $k[0].style.lighting,
            texel_density: $k[0].style.texel_density, colors: $k[0].style.colors, notes: $k[0].style.notes,
            palette: ($k[0].style.palette // {}),
            grid: ($k[0].grid // null),
            materials: (($k[0].materials // {}) | with_entries(select(.value | type == "object"))),
            pack_json: $pj, plugin_readme: $rd},
     assets: .}' "$tmp" > "$PROJ/psx_manifest.json"
  rm -f "$tmp"
  import; patch_imports; import
  echo "sync: $n assets -> $PROJ/psx_manifest.json (import log: $PROJ/.psx_import.log)"
}

case "$cmd" in
  init) do_init ;;
  sync) do_sync ;;
  check) [ -f "$PROJ/project.godot" ] || die "no project: run sync first"
         timeout 300 "$GODOT" --headless --path "$PROJ" -s res://tests/smoke.gd 2>&1 | grep -E "^(PASS|FAIL|SMOKE|SCRIPT ERROR|ERROR|Parse Error)|error" ; exit "${PIPESTATUS[0]}" ;;
  zoo-shots) place_godot; timeout 300 "$GODOT" --path "$PROJ" res://zoo/zoo.tscn -- --zoo-shots 2>&1 | grep -E "^zoo shot|ERROR" ;;
  open) setsid "$GODOT" -e --path "$PROJ" >/dev/null 2>&1 < /dev/null & place_godot; echo "open: editor started for $PROJ" ;;
  play)
    scene="${OPT:-hub}"
    case "$scene" in hub|zoo|gym|museum) path="$scene/$scene.tscn" ;; multi) path="levels/multi/multi.tscn" ;; bench) path="bench/stock_bench.tscn" ;;
      *) die "play: unknown level '$scene' (zoo, gym, museum, multi, bench or hub)" ;; esac
    [ -f "$PROJ/$path" ] || die "play: no $path in $PROJ (run sync first)"
    pidf="${XDG_CACHE_HOME:-$HOME/.cache}/psx-pipeline/godot-play-$PACK.pid"
    mkdir -p "$(dirname "$pidf")"
    if [ -f "$pidf" ] && old="$(cat "$pidf")" && [ -n "$old" ] && kill -0 "$old" 2>/dev/null \
        && tr '\0' ' ' < "/proc/$old/cmdline" 2>/dev/null | grep -q -- "--path $PROJ"; then
      kill "$old" 2>/dev/null; echo "play: closed the earlier game (pid $old)"
      for _ in $(seq 1 20); do kill -0 "$old" 2>/dev/null || break; sleep 0.2; done
    fi
    setsid "$GODOT" --path "$PROJ" "res://$path" >/dev/null 2>&1 < /dev/null &
    echo $! > "$pidf"
    place_godot
    echo "play: $scene started for $PROJ (workspace: $("$HERE/psx-wm.sh" ws godot || true))" ;;
  *) die "unknown command: $cmd" ;;
esac
