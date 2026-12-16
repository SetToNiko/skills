# Godot project of an asset pack (psx-pipeline)

This project shows the assets of one pack in three levels, after the idea of
[Gyms, Zoos, and Museums: your documentation should be in-game](https://rystorm.com/blog/gyms-zoos-museums-your-documentation-should-be-in-game) by Robin-Yann Storm.

| Level | What it shows |
|---|---|
| Hub | Three doors (1 Zoo, 2 Gym, 3 Museum) and the pack data |
| Zoo | Every asset, generated from `psx_manifest.json`: one row for each family, scale references, labels, three lighting setups (L) |
| Gym | How the player handles the props: reach heights, pickup distance, throw lane, stacking table, opening parts, and push and adjust for heavy props (over 8 kg: push, lifts, swivels, casters). Green easy, orange possible, red not possible |
| Museum | The systems: lighting modes, texture filtering, collision and drop test, containers and backface culling, family atlas with MultiMesh, pixel size |

Keys: WASD, mouse (click), Esc, Space, Shift (hold) sprint, Ctrl crouch (toggle; down in fly mode), F fly, E pick up (props up to 8 kg, reach 2.2 m, a small prop near the aim point on the floor is offered too; walk into heavier props to push them), Q open (caps, lids, doors, drawers), left mouse throw, mouse wheel or X / Z raise and lower a lift, Shift + wheel or C turn a swivel, P resolution (full 1920 x 1080, 640 x 480, 320 x 240), Tab hub. The project renders at 1920 x 1080; the low settings are only a preview.
A dot marks the centre of the screen. It turns yellow, and the object gets a yellow border, when you can use it.

`psx-godot.sh sync <pack folder>` copies the exported assets in and writes the manifest. Do not edit `assets/` or `psx_manifest.json` by hand.
`psx/psx_prop.gd` (class `PsxProp`) is for the game too: it builds the collision from the glTF extras and sets the materials for the lighting mode.
