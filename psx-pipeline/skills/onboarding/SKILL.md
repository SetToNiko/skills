---
name: onboarding
description: First-run onboarding of the psx-pipeline plugin. It finds the OS and examines Blender, the Blender MCP add-on and server, Aseprite, the aseprite-live MCP server and Godot, with their versions. It walks the user through each missing item with the exact command for this OS, and runs the user-level installs after the user agrees. Use when psx-onboard.sh first-run fails, or when the user asks to set up or repair the pipeline.
---

# PSX onboarding (first run)

The tool is `<helper folder>/psx-onboard.sh`. The helper folder is `$PSX_HOME`, else `~/.claude/skills/psx-pipeline/psx/`. Supported systems: NixOS, Debian and Ubuntu (apt), Arch (pacman), Fedora (dnf), openSUSE (zypper), Void (xbps), and macOS (Homebrew). Other systems get the package names without a command.

## When
- `bash psx-onboard.sh first-run` exits with 1. There is no `~/.config/psx-pipeline/onboarded.json`, or a required item is missing or too old now.
- The user asks to set up, repair, or move the pipeline to a new machine.

## Steps
1. Run `bash psx-onboard.sh status`. Each line is `STATUS<TAB>item<TAB>level<TAB>detail<TAB>command`. Show the user a short table: each item, its status and version. Do not show the OK commands.
2. Go through the items that are MISSING, OLD or CHECK, in the order of the output. Use the level:
   - **system:** the command needs root or a change to the NixOS config. Give the command to the user. On a terminal, the user can run it with `! <command>`. Wait until the user says it is done. Do not run a `sudo` command yourself. On NixOS, give the lines for `home.packages`, and tell the user to rebuild.
   - **user:** `bash psx-onboard.sh install <item>` installs it under the home folder, with no root. Ask the user one time for all user-level items. Show the list first, then run each one. Show `--dry-run` output if the user wants to see the steps first.
   - **manual:** a step in an application (for example: in Blender, Connect to MCP server). Tell the user the step.
   - **CHECK:** the item cannot be detected. Ask the user, or run the install (it does not harm a working setup).
3. After each step, run `status` again. Continue with the next item.
4. Show the user each important INFO line too, for example `~/.local/bin` is not on PATH.

## Special items
- **Aseprite on systems other than NixOS:** the tool builds it from source (the latest stable `v1.x` release, the official `build.sh --auto --norun`, the prebuilt Skia of the Aseprite project). Install `aseprite-build-deps` first (system). The build takes 10 to 30 minutes, so run `install aseprite` in the background (`run_in_background`), and continue with the other items. Its log is `~/.cache/psx-pipeline/aseprite-build.log`. If it fails, show the last 30 lines of the log. Tell the user: the Aseprite EULA allows a build for their own use, but not to share the binary.
- **Aseprite on NixOS:** a package (`aseprite`), with `nixpkgs.config.allowUnfree = true`.
- **Godot:** only necessary for a Godot export (`psx-pipeline:godot-project`). On Debian, Ubuntu and other Linux systems, `install godot` installs the latest stable 4.x release from the Godot project. It checks the SHA-512 sum and links `~/.local/bin/godot`.
- **MCP servers** (`blender-mcp`, `aseprite-mcp`): after a registration, Claude Code must reconnect. Tell the user to run `/mcp` and reconnect the server, or to restart Claude Code. The tools of the server are not available before that.
- **Blender MCP add-on:** after `install blender-mcp-addon`, the user enables the add-on in Blender (Edit > Preferences > Add-ons). In each session, the user starts the server: 3D Viewport sidebar (N) > MCP for Blender > Connect to MCP server.

## Finish
1. Run `bash psx-doctor.sh check`. It makes deeper checks (an MCP start test, the Aseprite alert setting, the relay command). Repair each FAIL with the same method.
2. Check the Blender connection with `get_scene_info`. If the aseprite-live tools exist in the session, check Aseprite with `psx-doctor.sh ensure` and the `status` tool.
3. **Workspaces (optional):** run `bash psx-wm.sh status`. If the window manager is i3, sway or Hyprland, ask the user which workspace Blender, Aseprite and Godot each use (or none). Save each answer with `bash psx-wm.sh set <app> <n>`. The lead, `psx-doctor.sh ensure` and `psx-godot.sh play`/`open` then move each window to its workspace, without a change of the focused workspace.
4. Run `bash psx-onboard.sh record`. It writes `~/.config/psx-pipeline/onboarded.json` with the OS and the versions. On the next run, the lead makes only the quick check (`first-run`).
5. Tell the user in 3 to 5 lines what was installed and what they did themselves. Then give the next step, for example: start the first asset with `/psx-pipeline`.
