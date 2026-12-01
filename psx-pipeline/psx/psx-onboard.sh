#!/usr/bin/env bash
# psx-onboard.sh - first-run onboarding of the psx-pipeline plugin (pipeline 1.7).
# It finds the OS, examines each dependency with its version, and gives the exact install command
# for this OS. It runs only user-level installs itself (no root), and only when the lead asks for one.
# System-level installs (sudo, NixOS config) are steps for the user.
#
# Commands:
#   detect                 Print "os=<id> pkg=<manager> cpu=<x64|arm64>".
#   status                 One line per item:  STATUS<TAB>item<TAB>level<TAB>detail<TAB>command
#                          STATUS: OK, MISSING, OLD, CHECK (cannot detect, ask the user) or INFO.
#                          level: system (the user runs the command), user (install <item> runs it),
#                          manual (a step in an application), info.
#   install <item> [--dry-run]
#                          User-level install. Items: uv, blender-mcp-addon, blender-mcp, aseprite,
#                          aseprite-mcp, aseprite-setup, godot. --dry-run prints the steps only.
#   record                 Write ~/.config/psx-pipeline/onboarded.json (OS and versions).
#   first-run              Exit 0 if onboarded.json exists and no required item is MISSING or OLD, else 1.
#
# Environment: PSX_OS (override the detected OS id, for tests), ASEPRITE_TAG (default: latest stable),
#              GODOT_TAG (default: latest stable), PSX_PREFIX (default ~/.local).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX="${PSX_PREFIX:-$HOME/.local}"
STATE="${XDG_CONFIG_HOME:-$HOME/.config}/psx-pipeline"
LOGDIR="${XDG_CACHE_HOME:-$HOME/.cache}/psx-pipeline"
DRY=""
ASE_MCP='claude mcp add -s user aseprite-live -e ASEPRITE_MCP_NO_UPDATE_CHECK=1 -- uvx --with mcp==1.30.0 aseprite-live-mcp==0.2.0'

have() { command -v "$1" >/dev/null 2>&1; }
say() { printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "${5:-}"; }
run() { if [ -n "$DRY" ]; then echo "DRY-RUN: $*"; else echo "+ $*"; eval "$@"; fi; }
ver() { grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)*' | head -1; }
ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]; }   # ge A B: A >= B

# ------------------------------------------------------------------ OS
detect_os() {
  if [ -n "${PSX_OS:-}" ]; then echo "$PSX_OS"; return; fi
  case "$(uname -s)" in
    Darwin) echo macos; return ;;
  esac
  local id="" like=""
  if [ -f /etc/os-release ]; then id="$(. /etc/os-release; echo "${ID:-}")"; like="$(. /etc/os-release; echo "${ID_LIKE:-}")"; fi
  case " $id $like " in
    *" nixos "*) echo nixos ;;
    *" debian "*|*" ubuntu "*) echo debian ;;
    *" arch "*) echo arch ;;
    *" fedora "*|*" rhel "*) echo fedora ;;
    *" opensuse"*|*" suse "*) echo opensuse ;;
    *" void "*) echo void ;;
    *) echo unknown ;;
  esac
}
OS="$(detect_os)"
case "$OS" in
  nixos) PKG=nix ;; debian) PKG=apt ;; arch) PKG=pacman ;; fedora) PKG=dnf ;; opensuse) PKG=zypper ;;
  void) PKG=xbps ;; macos) PKG=brew ;; *) PKG=none ;;
esac
case "$(uname -m)" in aarch64|arm64) CPU=arm64 ;; *) CPU=x64 ;; esac

# System install command for a list of packages (names for this package manager).
syscmd() {
  case "$PKG" in
    apt) echo "sudo apt-get install -y $*" ;;
    pacman) echo "sudo pacman -S --needed $*" ;;
    dnf) echo "sudo dnf install -y $*" ;;
    zypper) echo "sudo zypper install $*" ;;
    xbps) echo "sudo xbps-install -S $*" ;;
    brew) echo "brew install $*" ;;
    nix) echo "Add to home.packages (or environment.systemPackages) in your NixOS config: $*. Then: sudo nixos-rebuild switch" ;;
    *) echo "Install with your package manager: $*" ;;
  esac
}

aseprite_build_deps() {
  case "$OS" in
    debian) echo "sudo apt-get install -y git g++ clang cmake ninja-build unzip curl libx11-dev libxcursor-dev libxi-dev libxrandr-dev libgl1-mesa-dev libfontconfig1-dev" ;;
    fedora) echo "sudo dnf install -y git gcc-c++ clang libcxx-devel cmake ninja-build unzip curl libX11-devel libXcursor-devel libXi-devel libXrandr-devel mesa-libGL-devel fontconfig-devel" ;;
    arch) echo "sudo pacman -S --needed git gcc clang cmake ninja unzip curl libx11 libxcursor libxi libxrandr mesa-libgl fontconfig libwebp" ;;
    opensuse) echo "sudo zypper install git gcc-c++ clang cmake ninja unzip curl libX11-devel libXcursor-devel libXi-devel libXrandr-devel Mesa-libGL-devel fontconfig-devel" ;;
    void) echo "sudo xbps-install -S git gcc clang cmake ninja unzip curl libx11-devel libxcursor-devel libxi-devel libxrandr-devel MesaLib-devel fontconfig-devel libwebp-devel" ;;
    macos) echo "xcode-select --install; brew install git cmake ninja" ;;
    *) echo "Install git, a C++ compiler (clang or g++), cmake, ninja, unzip, curl, and the X11, Xcursor, Xi, Xrandr, OpenGL and fontconfig development packages" ;;
  esac
}

blender_ver() { have blender && blender --version 2>/dev/null | head -1 | ver; }
aseprite_ver() { have aseprite && aseprite --version 2>/dev/null | ver; }
godot_ver() { have godot && godot --version 2>/dev/null | tail -1 | ver; }
mcp_registered() { [ -f "$HOME/.claude.json" ] && have jq && [ -n "$(jq -r --arg n "$1" '.mcpServers[$n].command // empty' "$HOME/.claude.json" 2>/dev/null)" ]; }
blender_addon_found() {
  local d
  for d in "$HOME/.config/blender" "$HOME/Library/Application Support/Blender" "$HOME/.var/app/org.blender.Blender/config/blender" "$HOME/snap/blender/current/.config/blender"; do
    [ -d "$d" ] && find "$d" -maxdepth 6 -iname "*mcp*" -not -path "*__pycache__*" 2>/dev/null | grep -q . && return 0
  done
  return 1
}

# ------------------------------------------------------------------ status
cmd_status() {
  local v
  say INFO os info "os=$OS pkg=$PKG cpu=$CPU" ""
  have claude && say OK claude-cli info "$(command -v claude)" "" || say MISSING claude-cli system "the claude CLI is needed to register MCP servers" "Install Claude Code: https://docs.claude.com/claude-code"
  local tools=""
  for t in git curl jq unzip; do have "$t" || tools="$tools $t"; done
  [ -z "$tools" ] && say OK tools system "git curl jq unzip" "" || say MISSING tools system "missing:$tools" "$(syscmd $tools)"
  if have uv; then say OK uv system "$(uv --version 2>/dev/null)" ""
  else case "$PKG" in
    pacman|dnf|brew|xbps|nix) say MISSING uv system "uv runs the MCP servers and the relay" "$(syscmd uv)" ;;
    *) say MISSING uv user "uv runs the MCP servers and the relay (no apt package)" "psx-onboard.sh install uv   (runs the official installer: curl -LsSf https://astral.sh/uv/install.sh | sh)" ;;
  esac; fi

  v="$(blender_ver || true)"
  local bcmd
  case "$OS" in
    debian) bcmd="sudo snap install blender --classic   (apt has old versions; or Flatpak: flatpak install flathub org.blender.Blender)" ;;
    macos) bcmd="brew install --cask blender" ;;
    *) bcmd="$(syscmd blender)" ;;
  esac
  if [ -z "$v" ]; then say MISSING blender system "Blender 3.6 to 5.x" "$bcmd"
  elif ge "$v" 3.6 && ! ge "$v" 6.0; then say OK blender system "Blender $v" ""
  else say OLD blender system "Blender $v (need 3.6 to 5.x)" "$bcmd"; fi
  if blender_addon_found; then say OK blender-mcp-addon user "MCP add-on found in the Blender config" ""
  else say CHECK blender-mcp-addon user "add-on not found in the Blender config folders" "psx-onboard.sh install blender-mcp-addon"; fi
  mcp_registered blender && say OK blender-mcp user "MCP server 'blender' registered" "" \
    || say MISSING blender-mcp user "no MCP server named blender" "psx-onboard.sh install blender-mcp"
  say INFO blender-connect manual "each session: in Blender, 3D Viewport sidebar (N) > MCP for Blender > Connect to MCP server" ""

  v="$(aseprite_ver || true)"
  if [ -n "$v" ] && ge "$v" 1.3; then say OK aseprite user "Aseprite $v" ""
  else
    local why="Aseprite 1.3 or later"; [ -n "$v" ] && why="Aseprite $v is too old (need 1.3 or later)"
    if [ "$OS" = nixos ]; then
      say MISSING aseprite system "$why (unfree licence: nixpkgs.config.allowUnfree = true)" "$(syscmd aseprite)"
    else
      local miss=""
      for t in git cmake ninja unzip curl; do have "$t" || miss="$miss $t"; done
      have clang || have g++ || miss="$miss c++-compiler"
      [ -n "$miss" ] && say MISSING aseprite-build-deps system "to build Aseprite from source, missing:$miss" "$(aseprite_build_deps)"
      say MISSING aseprite user "$why. Built from source (the Aseprite EULA allows a build for your own use; do not share the binary). 10 to 30 minutes" "psx-onboard.sh install aseprite"
    fi
  fi
  if mcp_registered aseprite-live; then say OK aseprite-mcp user "MCP server 'aseprite-live' registered" ""
  else say MISSING aseprite-mcp user "no MCP server named aseprite-live" "psx-onboard.sh install aseprite-mcp"; fi
  local bridge="${XDG_CONFIG_HOME:-$HOME/.config}/aseprite/scripts/claude-bridge.lua"
  [ "$OS" = macos ] && bridge="$HOME/Library/Application Support/Aseprite/scripts/claude-bridge.lua"
  if [ -e "$bridge" ] && grep -q "psx-pipeline LOCAL CHANGE" "$bridge"; then say OK aseprite-setup user "bridge script and alert setting" ""
  else say MISSING aseprite-setup user "bridge script, alert setting" "psx-onboard.sh install aseprite-setup"; fi

  v="$(godot_ver || true)"
  local gcmd
  case "$OS" in
    arch|fedora|nixos) gcmd="$(syscmd godot)" ;;
    macos) gcmd="brew install --cask godot" ;;
    *) gcmd="psx-onboard.sh install godot   (official release, SHA-512 checked, in $PREFIX)" ;;
  esac
  local glevel=system; case "$gcmd" in psx-onboard.sh*) glevel=user ;; esac
  if [ -z "$v" ]; then say MISSING godot "$glevel" "Godot 4.4 or later (only for a Godot export)" "$gcmd"
  elif ge "$v" 4.4; then say OK godot "$glevel" "Godot $v" ""
  else say OLD godot "$glevel" "Godot $v (need 4.4 or later: Jolt physics, glTF extras as metadata)" "$gcmd"; fi
  case ":$PATH:" in *":$PREFIX/bin:"*) ;; *) say INFO path info "$PREFIX/bin is not on PATH. User installs put programs there" "Add to your shell profile: export PATH=\"$PREFIX/bin:\$PATH\"" ;; esac
}

# ------------------------------------------------------------------ installs (user level)
latest_tag() {   # latest_tag owner/repo prefix: highest stable release tag that starts with prefix (version sort)
  curl -fsSL --retry 3 --retry-delay 2 "https://api.github.com/repos/$1/releases?per_page=100" \
    | jq -r --arg p "$2" '.[] | select(.prerelease == false and .draft == false) | .tag_name | select(startswith($p))' \
    | sort -V | tail -1
}

install_godot() {
  [ "$OS" = macos ] && { echo "macOS: run: brew install --cask godot"; return 1; }
  [ "$OS" = nixos ] && { echo "NixOS: add godot to your config (see status)"; return 1; }
  local tag file url dir sums
  tag="${GODOT_TAG:-$(latest_tag godotengine/godot 4.)}"; [ -n "$tag" ] || { echo "no Godot 4 release found"; return 1; }
  local arch=x86_64; [ "$CPU" = arm64 ] && arch=arm64
  file="Godot_v${tag}_linux.${arch}.zip"
  url="https://github.com/godotengine/godot/releases/download/$tag/$file"
  dir="$PREFIX/opt/godot/$tag"
  echo "Godot $tag -> $dir"
  run "mkdir -p '$dir' '$PREFIX/bin'"
  run "curl -fL --retry 3 --retry-delay 2 -o '$dir/$file' '$url'"
  run "curl -fsSL --retry 3 --retry-delay 2 -o '$dir/SHA512-SUMS.txt' 'https://github.com/godotengine/godot/releases/download/$tag/SHA512-SUMS.txt'"
  run "(cd '$dir' && grep ' $file\$' SHA512-SUMS.txt | sha512sum -c -)"
  run "unzip -o -q '$dir/$file' -d '$dir' && rm -f '$dir/$file'"
  run "ln -sf '$dir/Godot_v${tag}_linux.${arch}' '$PREFIX/bin/godot'"
}

install_aseprite() {
  [ "$OS" = nixos ] && { echo "NixOS: add aseprite to your config (see status)"; return 1; }
  local tag src log
  tag="${ASEPRITE_TAG:-$(latest_tag aseprite/aseprite v1.)}"; [ -n "$tag" ] || { echo "no Aseprite release found"; return 1; }
  src="$PREFIX/src/aseprite/$tag"
  log="$LOGDIR/aseprite-build.log"
  echo "Aseprite $tag from source -> $src (log: $log)"
  echo "Licence: the Aseprite EULA allows a build for your own use. Do not share the binary."
  for t in git cmake ninja unzip curl; do have "$t" || { echo "missing: $t. Run first: $(aseprite_build_deps)"; [ -n "$DRY" ] || return 1; }; done
  run "mkdir -p '$(dirname "$src")' '$PREFIX/bin' '$LOGDIR'"
  [ -d "$src/.git" ] || run "git clone --depth 1 --recursive --shallow-submodules --branch '$tag' https://github.com/aseprite/aseprite.git '$src'"
  # The prebuilt Skia needs libstdc++ on Linux (aseprite INSTALL.md). With clang, ask for it explicitly.
  local envs=""
  if [ "$OS" != macos ] && have clang; then envs="CC=clang CXX=clang++ CXXFLAGS=-stdlib=libstdc++ LDFLAGS=-stdlib=libstdc++"; fi
  run "(cd '$src' && $envs ./build.sh --auto --norun) > '$log' 2>&1"
  run "ln -sf '$src/build/bin/aseprite' '$PREFIX/bin/aseprite'"
  [ -n "$DRY" ] || "$PREFIX/bin/aseprite" --version
}

install_item() {
  local item="${1:-}"
  case "$item" in
    uv) run "curl -LsSf https://astral.sh/uv/install.sh | sh" ;;
    blender-mcp-addon)
      # Blender makes its user folder on the first start. Before that, the
      # installer finds no add-ons folder, so give it the folder of this version.
      if [ -z "${BLENDERMCP_ADDONS_DIR:-}" ] && ! blender_addon_found; then
        local bv; bv="$(blender_ver | cut -d. -f1,2)"
        if [ -n "$bv" ]; then
          case "$(uname -s)" in
            Darwin) export BLENDERMCP_ADDONS_DIR="$HOME/Library/Application Support/Blender/$bv/scripts/addons" ;;
            *) export BLENDERMCP_ADDONS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/blender/$bv/scripts/addons" ;;
          esac
          run "mkdir -p '$BLENDERMCP_ADDONS_DIR'" || return 1
        fi
      fi
      if have blender-mcp; then run "blender-mcp install-addon" || return 1; else run "uvx mcp-for-blender install-addon" || return 1; fi
      [ -n "$DRY" ] || blender_addon_found || { echo "add-on not installed: set BLENDERMCP_ADDONS_DIR to the Blender scripts/addons folder"; return 1; }
      echo "Then in Blender: Edit > Preferences > Add-ons: enable the MCP for Blender add-on." ;;
    blender-mcp)
      mcp_registered blender && { echo "blender: already registered"; return 0; }
      if have blender-mcp; then run "claude mcp add -s user blender -- '$(command -v blender-mcp)'" || return 1
      else run "claude mcp add -s user blender -- uvx mcp-for-blender" || return 1; fi
      echo "Restart Claude Code, or run /mcp and reconnect blender." ;;
    aseprite-mcp)
      mcp_registered aseprite-live && { echo "aseprite-live: already registered"; return 0; }
      if have aseprite-mcp; then run "claude mcp add -s user aseprite-live -- '$(command -v aseprite-mcp)'" || return 1
      else run "$ASE_MCP" || return 1; fi
      echo "Restart Claude Code, or run /mcp and reconnect aseprite-live." ;;
    aseprite-setup) run "bash '$HERE/psx-doctor.sh' setup" ;;
    godot) install_godot ;;
    aseprite) install_aseprite ;;
    *) echo "unknown item: $item"; return 2 ;;
  esac
}

cmd_record() {
  mkdir -p "$STATE"
  jq -n --arg os "$OS" --arg cpu "$CPU" --arg date "$(date -Iseconds)" \
    --arg blender "$(blender_ver || true)" --arg aseprite "$(aseprite_ver || true)" --arg godot "$(godot_ver || true)" \
    '{os: $os, cpu: $cpu, date: $date, versions: {blender: $blender, aseprite: $aseprite, godot: $godot}}' > "$STATE/onboarded.json"
  echo "recorded: $STATE/onboarded.json"; cat "$STATE/onboarded.json"
}

cmd_first_run() {
  [ -f "$STATE/onboarded.json" ] || { echo "first run: no $STATE/onboarded.json"; return 1; }
  local bad; bad="$(cmd_status | awk -F'\t' '($1=="MISSING" || $1=="OLD") && $2 != "godot" {print $2}')"
  [ -z "$bad" ] && { echo "onboarded"; return 0; }
  echo "onboarded before, but missing now: $bad"; return 1
}

case "${1:-status}" in
  detect) echo "os=$OS pkg=$PKG cpu=$CPU" ;;
  status) cmd_status ;;
  install) [ "${3:-}" = "--dry-run" ] && DRY=1; install_item "${2:-}" ;;
  record) cmd_record ;;
  first-run) cmd_first_run ;;
  *) echo "usage: psx-onboard.sh detect|status|install <item> [--dry-run]|record|first-run"; exit 2 ;;
esac
