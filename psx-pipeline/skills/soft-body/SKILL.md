---
name: soft-body
description: Make soft PS1/PSX props (preset "bag": crisp bags, sweet bags, sacks; preset "cap": unstructured caps, PsxSoftCap) in Blender via Blender MCP for the Godot PsxSoftBag — a solid rigid middle with soft seals and corners animated in the shader, a "soft" weight map exported as UV2, the hold-by-the-seal behaviour, and shelf leaning. Use when plan.setup.soft_body is set.
---

# PSX soft props (pipeline 1.16)

## The "bag" preset (decided with the user, 2026-12-01)
A soft prop is **not** a physics soft body. Jolt `SoftBody3D` was tried and dropped: it flopped like a towel, folded through itself and clipped through props. The preset instead:
- **Body:** the filled middle is a normal rigid body. Its collision is a convex hull of the mesh (the pillow shape), so a lying bag rests on its curved face and a leaning bag does not poke into the shelf above. It never bends.
- **Soft areas:** only the top and bottom seals and the four corners (the empty, air-only parts) move, in the vertex shader (`psx_soft.gdshaderinc`, included by the atlas shaders):
  - Seals bend up to 20° and settle in about 0.5 s.
  - Corners pull in up to 1 cm.
  - Movement, turning, landing and the player brushing past trigger them.
  - The seal in the player's grip stays fixed.
- **Impact dent:** up to 15 % along the hit direction, scaled by the impact speed (full at 6 m/s), springing back in about 0.25 s. Picking up does not dent.
- **Held:** by the top seal (`hang_point`), hanging below the hand, almost stiff: it tilts at most 15° behind the hand's movement and faces the camera.
- **Pushed into a prop:** it pushes light props and stops at heavy or fixed ones. The player drops any held prop that is stuck more than 0.5 m from the hand after it reached the hand.
- **Resting** (frozen on a shelf or hook): no cost (the physics process is off). The player brushing past makes the seals wobble. Shelf and hook stock wakes by the stock rules (`PsxStockPreset`, 0.5 m/s by default; psx-pipeline:godot-behaviours); another frozen bag is knocked loose by a prop faster than `knock_speed` (2 m/s).
- **Shelving:** each gondola level is randomly "fit" (only items that stand upright with 2 cm of clearance) or "lean" (a tall bag tilted back, at most 45°, its top against the back panel, using the mesh to find the angle). A level where nothing leans enough falls back to "fit". Small bags hang on the peg hooks by their hang hole.

## The "cap" preset (decided with the user, 2026-12-04, first asset: cap_dad)
Unstructured caps and soft hats. The same method as the bag: a rigid body, and only the crown deforms in the vertex shader. No SoftBody3D.
- **Zones:** the crown only. UV2 `soft`: `u` = crown height weight (0 at the band ring, 1 at the apex or button), `v` = crown mask (1 crown and button, 0 brim, strap and buckle). The brim, strap and buckle never bend.
- **Mesh:** at least 3 vertex rings above the band plus the apex vertex, and 12 segments around. The inner shell is a closure (it may be coarser, and it stays inside the outer shell).
- **Impact dent:** up to 15 % (decrepit 20 %) along the hit direction, full at 6 m/s. It springs back in 0.25 s. Picking up does not dent.
- **Wobble:** the crown top sways at most 1 cm behind movement, turning, landing, holding and the player brushing past. It settles in 0.5 s (decrepit ×1.5).
- **Squash under weight:** the mass resting on the crown flattens it: none at 0.1 kg, full at 2 kg and above. Full = 40 % of the crown height (decrepit 30 %). It springs back in 0.5 s after the prop is removed. The player standing on the cap counts as full weight.
- **Collision:** a fixed thin box for the brim, plus a crown convex hull whose height scales with the current squash, so a prop on top sinks with the crown.
- **Lasting crush:** only a hit faster than 6.5 m/s causes it (a drop from hand height lands at about 5.4 m/s, so drops never crush). The dent goes up to 25 % (decrepit 35 %) along the hit direction and adds up over several hits. It pops out over 0.3 s on pickup.
- **Held:** the standard prop hold, upright, logo towards the player. The wobble stays active.
- **Godot:** `PsxSoftCap` (manifest `soft_preset: "cap"`), preset `PsxSoftCapPreset` in `res://psx/presets/soft_cap.tres` (Dent, Wobble, Squash, Crush, Held, Resting; pristine + `_decrepit`). Blender export: the crown `psx_collision` box (used for sizes only; Godot replaces it with a hull of the crown vertices) and `psx_collision_brim` + `_size` + `_offset` (the fixed brim box). The UV2 `v` arrives flipped in Godot (glTF V flip): the shader reads the mask as `1 - UV2.y`. The crown band (weight 0) never moves; the squash compresses the part above the band so the top drops by squash x the crown height (opening to apex). Gym station 10 (key 0) demonstrates squash and crush; `tests/soft_cap_test.gd`.

## The "sack" preset (decided with the user, 2026-12-15, first asset: multi C7 yellow plastic bag; built in batch 7d)
Tied plastic bags (later bin bags, rice sacks).
- **Body:** rigid lumpy middle (box collision, first asset ~0.45 x 0.35 x 0.30 m, ~2 kg contents). The outer skin is soft in the shader: dents on contact and springs back, like the bag preset.
- **Held:** by the tied knot (the handle). The bag hangs and swings below the knot, like a chip bag held by its seal.
- **Wind:** the loose knot ears flutter in the shared in-engine wind.
- **No tearing** for now (later, with the dynamic environment).
- Values chosen when the first sack was built (batch 7d, engine-dev; review with the user): dent 18 % (decrepit 25 %) at a 5 m/s change of speed, springs back in 0.35 s (0.5 s), brushing past presses 30 % of that; hanging swing damping 1.5 (1.0), at most 60 deg (70).
- Godot: `PsxSoftSack` (manifest / glTF `psx_soft_preset` "sack"), preset `PsxSoftSackPreset` in `res://psx/presets/soft_sack.tres`. Blender contract (plastic_sack): the sack mesh with a second UV map `soft` (u = skin weight: 0 at the tied neck and the base centre, 1 on the sides), `psx_soft` {preset "sack", hang_point [x, y, z] Blender = the knot top, mass}, `psx_mass`, a `psx_collision` box of the rigid middle; the knot a child mesh with `psx_hold` "knot" and `psx_wind` true (its upper part flutters; no UV2 needed). The shader mode is `soft_dims.y = 3`.

## The "drape" preset (batch 7d, engine-dev with the lead's brief: multi N4 doormat; a cheap drape, not cloth)
- A flat rigid body (the thin `psx_collision` box): picked up (carried flat), slides when pushed, rests flat where it is supported.
- Its mesh bends down over edges it lies across (a step, a kerb, the drain): ray height samples under it (a grid, `samples` along the long side); an unsupported part hangs at droop_deg (65, decrepit 78) from the nearest supported sample, down to the floor below it at most. Computed while it moves and once when it comes to rest; no cost asleep.
- Godot: `PsxDrape` (glTF / manifest `psx_soft_preset` "drape"), preset `PsxDrapePreset` in `res://psx/presets/drape.tres`. Blender: a grid on the big faces (the doormat: 7 x 5 vertices) so it has vertices to bend; no UV2.

## Other soft types: NOT decided
Plush toys, pillows and other complex soft shapes need their own design session with the user before building (the user: "plush toys have more complex shapes"). Do not assume the bag preset fits them. Ask first, and add a new preset section here.

## Blender (modeler, surface artist, exporter)
1. One closed manifold mesh (psx_job.open_edges (0, 0)), origin at the bottom centre, front -Y. Pillow shape: thickest in the middle, tapering to 1-px seals and side folds. Fullness: a small bag (13 x 19 cm) about 5.5 cm thick, a family bag (25 x 35 cm) about 11 cm.
2. A grid on the big faces (4 to 6 columns, 6 to 8 rows) so the seal and corner zones have vertices to move.
3. **Soft weights:** a vertex group `soft` for artists, and a second UV map named `soft` (exported as TEXCOORD_1, Godot UV2) that the shader reads: `u` = seal weight (0 at the root of the flap zone, 1 at the seal edge; zone = 2 x seal height), `v` = corner weight (1 at the corner, 0 at about 3.5 cm for a small bag, 6 cm for a family bag). Keep the texture UV map first, active and active_render.
4. Custom property `psx_soft` on the export object: `{"preset": "bag", "hang_point": [x, y, z] (Blender), "mass": kg, "seal_m": seal height}`. Plus the usual `psx_collision` box (used for sizes and pitch on shelves; Godot replaces the shape with the hull).
5. A hang hole in the top seal for items that hang on peg hooks.

## Godot
- **Tuning:** every number lives in `res://psx/presets/soft_bag.tres` (`PsxSoftPreset`: Seals, Corners, Dent, Held, Resting), each with a pristine and a `_decrepit` value. Edit it in the Inspector and save; a running game reloads it (PsxTuning). A bag can also get its own preset (`PsxSoftBag.preset`). Defaults (user, 2026-12-01): seals 35°/45°, sway 30°/40° with overshoot 0.3, dents 25 %/35 %, corners 2/3 cm.
- `PsxKit.prop` builds the class of the manifest `soft_preset` (`psx-godot.sh sync` writes it from `plan.setup.soft_body.preset`, default "bag"): `PsxSoftBag` for "bag", `PsxSoftCap` for "cap". `soft: true` only for "bag" (shelf leaning and Gym station 9 use it).
- `PsxPlayer` calls `on_pickup()`, `on_drop(impulse)` and `hold_target(hand)`, and `brush(velocity)` on bags near the player.
- Shader instance uniforms (set by PsxSoftBag): `soft_dent` (direction, amount), `soft_flap` (top, bottom, corner, mid height), `soft_dims` (zone length; 0 = not soft, so cans are unaffected).
- Project setting: Jolt `penetration_slop` 0.004 (the default 2 cm sinks small props visibly into floors and shelves).

## Verify
`tests/soft_bag_test.gd` (headless): held tilt <= 15°, the seal stays at the hand, a held bag stops at a wall, a 1 m drop dents (<= 15 %) and springs back, the bag rests on the floor within 4 mm, the stocked gondola has leaning family bags, no item overlaps the shelving, resting bags are idle, and no SoftBody3D exists. Test away from the world origin.
