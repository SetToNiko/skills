# psx-pipeline: Claude Code plugin

PS1/PSX-style low-poly game assets in Blender via Blender MCP. Built from summer 85's 3-part tutorial (see `psx/psx-methodology.md`).

## Layout (self-contained)
```
psx-pipeline/
├── .claude-plugin/plugin.json   manifest (bump "version" when you change things)
├── SKILL.md                     lead / orchestrator → /psx-pipeline
├── skills/<name>/SKILL.md       14 sub-skills → /psx-pipeline:<name>
├── agents/*.md                  psx-pipeline:modeler, :surface-artist, :lighter, :exporter
├── psx/                         helper code Blender imports + methodology
├── README.md  CHANGELOG.md
```

## Install
Put the folder in your personal skills directory. Claude Code auto-loads it as a *skills-directory plugin* (no install step):
```bash
unzip psx-pipeline-plugin.zip -d ~/.claude/skills/
claude plugin validate ~/.claude/skills/psx-pipeline   # optional check
```
Then run `/reload-plugins` in a session, or restart. It shows as `psx-pipeline@skills-dir`.

- **Skills folder somewhere else** (e.g. `~/skills`): if it isn't `~/.claude/skills`, symlink it: `ln -s ~/skills/psx-pipeline ~/.claude/skills/psx-pipeline`. If the helpers end up at a different path, set `PSX_HOME=/path/to/psx-pipeline/psx` in the environment Blender runs in.
- Remove any older loose copies (`~/.claude/skills/psx-*`, `~/.claude/agents/psx-*`, `~/.claude/psx/`) so they don't load twice.
- Blender (3.6–5.x) with the Blender MCP add-on must run on the same machine.

## First run (onboarding)
The first `/psx-pipeline` run starts the onboarding (`psx/psx-onboard.sh`, skill psx-pipeline:onboarding). It finds your OS and walks you through each missing dependency: Blender, the Blender MCP add-on and server, Aseprite, the aseprite-live MCP server, and Godot.
- **You run** the system-level commands (sudo, or a change to your NixOS config). The lead gives the exact command for your OS.
- **The lead runs** the user-level installs after you agree. They need no root and go in `~/.local`. They include the MCP registrations, the Blender add-on, Godot (the official 4.x release, SHA-512 checked), and Aseprite.
- **Aseprite** is a Nix package on NixOS (unfree licence). On each other system it is built from source with the official build script (10 to 30 minutes). The Aseprite EULA allows a build for your own use, but not sharing the binary.

You can also run it yourself:
```
~/.claude/skills/psx-pipeline/psx/psx-onboard.sh status
~/.claude/skills/psx-pipeline/psx/psx-onboard.sh install aseprite --dry-run
```

## Use
```
/psx-pipeline a 1998 CRT television on a small wooden stand
/psx-pipeline:pixel-details add a keypad to the phone texture
```

## Asset packs
Each asset is part of an asset pack. The first setup question is: a new pack, or an existing one?
```
~/game-assets/<pack>/          ($PSX_ASSETS_ROOT changes ~/game-assets)
├── pack.json                  pack style: palette, colour limit, light, grime, style notes, export defaults, asset list
├── <asset>.blend              one .blend file per asset
├── <class>/<size class>/<asset>/   one folder per asset (pipeline 1.13), for example interactive/l/vending_machine/
│   ├── <asset>.blend
│   ├── textures/              <texture>.aseprite (layered source), <texture>.png (merged), <texture>_uvguide*.png
│   ├── export/<asset>.glb     renders/<asset>.png     reference/ (copies of the reference images)
│   └── job/                   plan.json, paint.py, uv.py, scripts/, 8x texture previews, notes
├── <class>/<size class>/<family>/family.json   a family (shared mesh + atlas) is one asset folder
├── <class>/<size class>/<kit core>/kit.json    a kit core (the plate) is one asset folder; dishes reference it
```
To change the style of the whole pack, edit `pack.json`. The agents read it at each run. The plan overrides the pack, and the pack overrides the default PSX rules.

## Pixel size and size classes
Each pack has one pixel size, `style.texel_density` in `pack.json` (default 256 px/m, so 1 px is 3.9 mm). The size class comes from the largest dimension of the asset:

| Class | Largest dimension | Maximum loss |
|---|---|---|
| xs | < 0.15 m | ×1 |
| s | 0.15–0.5 m | ×1 |
| m | 0.5–1.5 m | ×2 |
| l | 1.5–3 m | ×2 |
| xl | ≥ 3 m | ×4 |

The loss multiplies the pixel size, and only when the texture does not fit 256 px at ×1. Losses are powers of two, so a large asset's pixel is exactly 2×2 or 4×4 small-asset pixels. The plan lists the details that the asset loses. For one strict pixel size, set `"size_classes": {"m": {"max_loss": 1}, "l": {"max_loss": 1}, "xl": {"max_loss": 1}}`.

## Game engine efficiency
The defaults are for a scene with many small physics props:
- **Family atlas:** all variants of a family (for example all bottle-cans) share one 256 px atlas texture and one material. At 256 px/m, a 64 px xs prop is one of 16 cells.
- **Power-of-two textures** for xs and s props, so they fit atlas cells.
- **Primitive collision:** a box, cylinder, capsule or sphere, recorded as custom properties (`psx_collision`, `psx_collision_size`, `psx_collision_offset`). Build the `CollisionShape3D` in Godot from these values. Godot is Y up: the Blender offset (x, y, z) becomes (x, z, -y). A top-level object with the extra `psx_body: "separate"` (and its own `psx_collision*`, `psx_mass`) becomes its own physics body in Godot (a pair of shoes).
- **Godot import:** Lossless compression, mipmaps on, and the material filter Nearest Mipmap. Use `MultiMeshInstance3D` for static clutter, and `RigidBody3D` only for props that the player can touch.

## Dependency check
At the start of each run, the lead runs `psx/psx-doctor.sh check` and walks you through each missing item. You can run it yourself:
```
~/.claude/skills/psx-pipeline/psx/psx-doctor.sh check
```
- Required for Blender: the helper files, Blender, and the `blender` MCP server.
- Required for Aseprite: Aseprite 1.3+, the `aseprite-live` MCP server (it must start), the bridge script, the alert setting, the relay command, and curl.
- Live (only for drawing in the Aseprite window): the relay and the bridge connection.

`psx-doctor.sh setup` does the automatic Aseprite setup. It installs the bridge script, and it turns off the modal save alerts in `aseprite.ini` (with a backup, only while Aseprite is closed). The doctor never installs packages. On NixOS, install Aseprite and the wrappers in your system config.

The `aseprite-live` MCP server: `claude mcp add -s user aseprite-live -e ASEPRITE_MCP_NO_UPDATE_CHECK=1 -- uvx --with mcp==1.30.0 aseprite-live-mcp==0.2.0`

## Layered textures (Aseprite)
Each texture has one layered source, `<asset dir>/textures/<texture>.aseprite`:

| Layer | Written by |
|---|---|
| `code:base`, `code:details` | `paint.py` |
| `hand` | you, or the hand-layer stage |
| your own layers | you |
| `code:ao` (multiply), `code:light` (overlay, hidden in the hybrid mode), `code:grime` (multiply) | `paint.py` |
| `ref:uvguide` (hidden) | `paint.py` |

A run of `paint.py` replaces only the `code:*` and `ref:*` layers, then merges the visible layers into `<asset dir>/textures/<texture>.png`. Your `hand` pixels and your own layers stay. The painted shadows also darken your hand-drawn pixels, so the lighting stays consistent. Do not edit `<texture>.png` directly. The next run of `paint.py` overwrites it.

The hand-layer stage draws logos and lettering in your Aseprite window, and you correct the pixels by hand. It starts the relay and Aseprite automatically (`psx-doctor.sh ensure`). Aseprite asks to trust the bridge script at the first start and after each change of the script: grant full trust. If Aseprite is already open without the bridge, select File > Scripts > claude-bridge. The lead stops the relay after the texture review (`psx-doctor.sh stop-relay`).

## Godot project of the pack (Hub, Zoo, Gym, Museum)
Each pack gets one Godot project, `~/godot-projects/<pack name>` (`$PSX_GODOT_ROOT` changes the root). It follows [Gyms, Zoos, and Museums: your documentation should be in-game](https://rystorm.com/blog/gyms-zoos-museums-your-documentation-should-be-in-game) by Robin-Yann Storm:
- **Zoo:** every exported asset, generated from the pack. It has one row for each family and scale references (1 m grid, 1.75 m person, 10 cm cube). Each asset has a data label, and the zoo has three lighting setups (L).
- **Gym:** how the player handles the props: reach heights, pickup distance, throw lane, stacking table, opening parts, and push and adjust (station 6) for heavy props. Green easy, orange possible, red not possible.
- **Museum:** the systems of the pack, working: lighting modes, texture filtering, collision and drop test, containers and culling, family atlas with MultiMesh, pixel size.

After each Godot export, the exporter runs `psx/psx-godot.sh sync <pack folder>` and the headless smoke test (`check`). When it passes, the lead opens the game in the Zoo on the Godot workspace. You can also run them yourself:
```
~/.claude/skills/psx-pipeline/psx/psx-godot.sh sync ~/game-assets/<pack>
~/.claude/skills/psx-pipeline/psx/psx-godot.sh check ~/game-assets/<pack>
~/.claude/skills/psx-pipeline/psx/psx-godot.sh play ~/game-assets/<pack> zoo # level: zoo, gym, museum, hub (default)
~/.claude/skills/psx-pipeline/psx/psx-godot.sh open ~/game-assets/<pack>     # the editor; also: zoo-shots
```
Keys in the project: WASD, mouse (click), Space, F fly, E pick up (up to 8 kg; walk into heavier props to push them), Q open, left mouse throw, mouse wheel or X / Z raise and lower, Shift + wheel or C turn, Tab hub. Also L lighting (zoo), R drop test (museum), P resolution (full 1920 x 1080, then 640 x 480 and 320 x 240 previews). A centre dot and a yellow border show what you can use.

## Workspaces (i3, sway, Hyprland)
`psx/psx-wm.sh` moves the windows of Blender, Aseprite and Godot to fixed workspaces. It never changes the focused workspace. Set the numbers one time (the onboarding asks):
```
~/.claude/skills/psx-pipeline/psx/psx-wm.sh set blender 4
~/.claude/skills/psx-pipeline/psx/psx-wm.sh set aseprite 5
~/.claude/skills/psx-pipeline/psx/psx-wm.sh set godot 6
~/.claude/skills/psx-pipeline/psx/psx-wm.sh status
```
They are saved in `~/.config/psx-pipeline/workspaces.conf`. `PSX_WS_BLENDER`, `PSX_WS_ASEPRITE` and `PSX_WS_GODOT` override the file. A program without a number is not moved. On other window managers the script does nothing.

## Models and tokens
Each agent file sets a default model: surface artist `opus` (the final look depends most on it), lighter and exporter `sonnet` (procedure and checks), modeler `inherit` (the lead passes `sonnet` for simple props). The lead skill (sections 3a and 3b) has the rules: small screenshots for checks, fix rounds that resume the same agent, culling and pose checks before the render, all code saved in `psx_jobs/<asset>/scripts/`, and plan updates with local Python.

## Improving it over time
- Edit files in place and run `/reload-plugins` to pick up changes in the current session.
- Keep the folder in git. Record changes in CHANGELOG.md and bump `version` in plugin.json.
- Disable without deleting: `claude plugin disable psx-pipeline@skills-dir`.
