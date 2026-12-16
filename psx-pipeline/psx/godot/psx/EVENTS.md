# PSX game events and APIs

User rule (2026-12-16): every rule of an item or system is a game-facing contract. Each behaviour emits typed
signals on its node (past tense, snake_case) and re-emits them on the global autoload bus **`PsxEvents`**
(`res://psx/psx_events.gd`, class `PsxEventBus`):

```gdscript
PsxEvents.event.connect(func(name: StringName, source: Node, data: Dictionary) -> void:
	if name == &"crumpled":
		print(source, " zone ", data.zone, " stage ", data.stage))
```

`data` holds the signal's arguments by name. `PsxEvents.log` keeps the last 256 events, `PsxEvents.counts` a
count per name, `PsxEvents.find(name, source)` the logged ones (tests). Behaviours send with
`PsxEventBus.send(name, source, data)` or forward all their script signals with `PsxEventBus.forward(node)`.
Thresholds live in presets (`res://psx/presets/*.tres`, pristine / decrepit), never in code.
Player input calls the same API as a game would (E = `use()` / `open()`, B = `PsxImpact.apply_impact` with the
synthetic energy, throws = `throw_held`).

Source = the node a game sees: the prop (`PsxProp`), the leaf / fixture part body, the building, the fixture.

## Doors (physics QA job 2): PsxJointDoor on PsxBuildingLeaf, PsxFixturePart (hinge parts)
| Event | Args | When |
|---|---|---|
| `opened` | data: door (profile leaf / slide / fridge / lid), value | the door reached its open limit (once per opening) |
| `closed` | door, value | it came back to rest (just before `latched`) |
| `latched` | door, value | it latched shut (frozen; stops the player and props) |
| `unlatched` | door, value | it left the latch (E, a push on a sliding leaf) |
| `blocked` | by (the body in the way, or null), value | driven but stalled for blocked_s (a prop, the player) |
| `moved` | open | (leaf, old hook) on each use |
API: `open()`, `close()`, `use()` (toggle), `set_open(t)` (0..1), `get_value()` (deg / m), `is_latched()`,
`is_blocked()`, `moving()`, `close_now()` (latch at once), `push(amount)`, `push_by(v, delta, at)`;
`door` = the PsxJointDoor (`drive_to(v)`, `get_open_fraction()`, `latch_now()`, `push(impulse, at)`).
Preset `door.tres` (masses, torques, damping, spring, latch, stall); speeds in `building.tres` / `fixture.tres`.

## Crumple zones (job 3): PsxCrumple on PsxProp (`prop.crumple`)
| Event | Args | When |
|---|---|---|
| `crumpled` | zone, stage, energy (J of the hit; for a load its kg), profile | a zone crossed into a stage (once per stage; GATED since run B: 1 dented, 2 crushed, 3 pancaked) |
| `flattened` | profile | box pancaked / can flattened (once) |
API: `apply_crumple(zone, stage)`, `get_stage(zone)` (the gated stage), `damage[zone]` (the shown stage, snapping in
snap_s), `threshold(stage, "load" | "impact")` (per m^2, size and full scaled), `zone_count()`, `zone_at(point, normal)`
(body space), `apply_impact(energy, point, normal, area)` (each hit zone moves ONE stage if it passes the next
threshold), `apply_load(kg, point, down, area)` (one step: the zones snap to the highest stage passed),
`is_flattened()`, `max_stage_now()`, `reset()`, `contact_area(body, dir)`, `fold_seed` (jagged folds, per prop).
Preset `crumple.tres` (zones, snap_s, collapse_speed, size_exp, fold_creases; box / keg / can: load_t1..3,
impact_t1..3, size_ref, fold, max_stage).

## Impacts and breaking (S1): PsxImpact, PsxProp, PsxBuilding, PsxVending, PsxFixture
| Event | Source | Args | When |
|---|---|---|---|
| `impacted` | the hit body | class, energy, point, normal, broke, used, synthetic, source | every classified or used hit |
| `broke` | PsxProp | cls, energy, point | a prop shatters (bottle, pot, bowl) |
| `broke_into` | PsxProp | chunk_props, bits | a prop with pre-cut pieces (bottles) broke into its chunks + bits (after `broke`) |
| `shattered` | PsxProp | prop | (old hook) after it broke |
| `struck` | PsxProp | energy, other | a new contact of a prop with `psx_surface` (sound hook) |
| `glass_broken` | PsxBuilding | piece, kid | a pane broke |
| `glass_restored` | PsxBuilding | - | restore_glass() |
| `padlock_popped` | PsxBuilding | piece | the store-room padlock came off |
| `glass_broken` / `glass_restored` | PsxVending, PsxFixture | (part, kid) | vending glass, fridge glass |
API: `PsxImpact.apply_impact(collider, energy, point, normal, shape, source)`, `PsxProp.apply_impact(energy, point,
normal)`, `PsxProp.is_broken()`, `PsxImpact.synthetic(...)` (B), `restore_glass()`, `restore_padlocks()`.
Pre-cut pieces (`prop.pieces`, PsxBreakPieces): `plan` (chunks of piece indices), `chunk_count()`, `regroup(seed)`,
`plan_connected()`, `PsxProp.break_seed`, `PsxProp.glass_colour()`, `PsxProp.chunks` (after the break).
A HELD prop (`PsxProp.held`, between on_pickup and on_drop) measures no contact impacts: it never breaks (or breaks
things) by a bump while held; `apply_impact` (the break key) still works.
Preset `impact.tres` (Break pieces: chunks_min / max, bits_min / max, chunk_speed).

## Power, switches, lights
| Event | Source | Args | When |
|---|---|---|---|
| `power_changed` | PsxBuilding | on | set_powered (the breaker lever) |
| `toggled` | PsxFixturePart | part, on, what (power / switch) | the lever or a wall switch was used |
| `power_broke` / `power_restored` | PsxFixture | - | the breaker box broke on a hard hit / restore_power() |
| `burst` | the light (PsxFlicker's parent) | duration | a flicker burst started (decrepit) |
API: `PsxBuilding.set_powered(on)`, `is_powered()`, `PsxFixture.toggle_power()`, `toggle_switch()`, `break_power()`,
`restore_power()`, `powered()`. Presets `fluorescent.tres`, `sign_light.tres`, `fixture.tres`.

## Water, containers, tap, hose
| Event | Source | Args | When |
|---|---|---|---|
| `filled` | PsxProp (container) | litres | the water crossed a whole litre going up, or reached capacity |
| `spilled` | PsxProp (container) | litres | water poured out past the spill angle |
| `contents_changed` | PsxProp (container) | count | props captured / released (ride along) |
| `water_toggled` | PsxBuildingTap | on | the water starts / stops |
| `uncoiled_hose` / `coiled` | PsxHose | - | the hose leaves / goes back on its hook |
API: `PsxContainer.add_water(l)`, `fill_level()`, `fill_fraction()`, `pour_at(hit, l)`, `contents()`;
`PsxBuildingTap.use()`, `set_running(on)`, `is_running()`; `PsxHose.uncoil()`, `coil_back()`. Presets
`container.tres`, `building.tres` (Water), `cable.tres` (hose).

## Carrying: pick-up, drop, throw, bail
| Event | Source | Args | When |
|---|---|---|---|
| `picked_up` | the prop (and PsxPlayer: body) | by | the player picked it up |
| `dropped` | the prop (and PsxPlayer: body) | by, impulse | put down |
| `thrown` | the prop (and PsxPlayer: body, velocity) | by, velocity | thrown (launch velocity) |
| `carried` | the prop | by "bail", mass | a bucket hangs on its bail joints (job 4) |
| `put_down` | the prop | by "bail" | the bail joints are gone, the bail falls onto the rim |
API: `PsxPlayer.pick_up(body)`, `drop()`, `throw_held(speed)`, `carryable(body)`; `PsxBail.grip_world()`,
`pivot_world()`, `bail_angle()`, `swing_deg()`. Preset `player.tres`, `container.tres` (bail carry).

## Crush, soft props, drape, umbrella
| Event | Source | Args | When |
|---|---|---|---|
| `crushed` / `dented` | PsxCrush (old box crush; boxes now crumple) | squash / depth | lasting squash / dent |
| `crushed` | PsxSoftCap | amount | a hit leaves a lasting crown crush |
| `popped` | PsxSoftCap | - | the crush popped out after a pick-up |
| `dented` | PsxSoftSack | amount | a hit presses the skin in (not a brush) |
| `opened_changed` | PsxUmbrella | open | opened / folded |
| `hung` | PsxUmbrella | body | hung on a hook |
API: `PsxSoftCap.crush_amount()`, `PsxSoftSack.press(dir, amount)`, `PsxDrape.drape()` / `flatten()`,
`PsxUmbrella.set_open(on)`, `hang_on(body, point)`, `unhook()`.

## Vehicles (trolley, bicycle)
| Event | Source | Args | When |
|---|---|---|---|
| `grabbed_changed` | the prop | on | grabbed / let go |
| `bell_rung` | the prop | - | the bell |
| `kickstand_changed` | the prop | down | the stand |
| `folded_changed` | the prop | folded | the trolley handle |
| `stood_changed` | the prop | stood | the trolley stood on its end / laid down |
API: `PsxPlayer.grab_vehicle(v)`, `let_go()`; `PsxVehicle.grab(player)`, `release()`, `fold(on)`, `set_stood(on)`,
`put_stand(down)`, `ring()`, `load_kg()`, `overloaded()`. Preset `vehicle.tres`.

## Stock, lanes, crates, register, vending
| Event | Source | Args | When |
|---|---|---|---|
| `stock_woken` | the stock item | item, velocity, speed | frozen shelf stock woke (a hit faster than its preset) |
| `promoted` | PsxLookStock, PsxContentsWake | item, index (-1 for real contents) | a look-only item became a real prop / a frozen or sleeping content was knocked loose |
| `stock_disturbed` | PsxLookStock, PsxContentsWake | point, energy, promoted (Array) | a hit on the holder at or over disturb_energy (once per hit) |
| `lanes_opened` / `lanes_closed` | PsxLanes | items | the fridge lane stock became takeable / look-only |
| `spilled` | PsxCrate | count | the crate spilled its bottles |
| `bottle_taken` | PsxCrate | bottle | one bottle taken out |
| `beeped`, `drawer_toggled`, `price_shown`, `sale_made` | the register prop | (open / cents) | register hooks |
| `dispensed`, `sold_out` | the vending machine | can, row, col, price | vending |
API: `PsxStock.wake(item, v)`, `bump(...)`, `PsxLanes.set_open(on)`, `stock_count()`, `PsxCrate.spill()`,
`release(bottle)`, `bottle_count()`, `PsxRegister.toggle()`, `show_price(c)`, `sale(c)`. Presets `stock_physics.tres`,
`register.tres`.

### The container wake rule (one rule for every container; run B)
Holders: PsxGondola shelves, PsxLanes (fridge), PsxCrate bottles (PsxLookStock: look-only items) and PsxVending lanes,
counter baskets (PsxFixture holders), PsxContainer props (bucket, bike basket) and the trolley deck (PsxContentsWake:
real contents, frozen or asleep). Both classes have the same API and events:
`disturb(point, energy, dir)` (the rule from code, the same path as a hit), `promote_area(point, radius, push)`,
`promote_all(velocity)`, `threshold()` (disturb_energy now), `radius_for(energy)`; PsxLookStock also `promote(i)`,
`would_fall(indices)`, `item_at(point)`, `alive_count()`, `alive_mass()`, `price_text(i)`; PsxContentsWake
`promote_one(body)`, `contents()`. A hit routed by PsxImpact to the holder's body (or the impact API on it) at or over
`disturb_energy` (J along the normal, pristine 4 / decrepit 2) promotes the items within `disturb_radius` x
sqrt(E / disturb_energy) (max `disturb_radius_max`) and the ones that would fall (standing on / leaning against them),
pushed along the hitter's travel (`disturb_push`). A body moving into look-only stock faster than its wake speed
promotes what it touches (PsxLookStock wake area). Pick-up promotes one item (the player's E). Glass-fronted
holders (fridge, vending) protect their contents while the glass is intact and the door shut: only a hit on the body
over the threshold counts. Preset `stock_physics.tres` ("Impact on the shelf"). Stock model per level:
`PsxSceneState.look_only_stock` (multi, Gym, Zoo on).

## Cloth chains (run B, the noren panels): PsxClothChain (child of each panel mesh)
| Event | Source | Args | When |
|---|---|---|---|
| `pushed` | the panel mesh | by (the body, null for push()), amount (m) | a body starts to push the panel |
| `settled` | the panel mesh | - | it hangs still again (idle) |
API: `push(point, velocity, radius, height)` (the same path as a body), `hem_offset()`, `hem_z()`, `node_offset(k)`,
`is_moving()`, `reset()`. Preset `cloth.tres` (stiffness, coupling, damping, max_angle_deg, push_margin, side_part_m).

## World: deterioration, wind, awning
| Event | Source | Args | When |
|---|---|---|---|
| `deterioration_changed` | the PsxTuning watcher | value | the scene deterioration changed |
| `gusted` | the PsxWind driver | strength, wind | a gust began |
| `extended_changed` | PsxBuildingCrank | extended | the awning stopped after cranking / a wheel step |
API: `PsxTuning.deterioration` (0..1), `PsxSceneState`; `PsxWind.at(pos)`, `current`, `gust`; `PsxBuildingCrank.set_extended(e)`,
`use()`, `release()`, `wheel(sign)`. Presets `wind.tres`, `building.tres` (Awning).

## Material relief: PsxBrickWall (2026-12-16)
| Event | Source | Args | When |
|---|---|---|---|
| `rebuilt` | PsxBrickWall | bricks | the wall's relief mesh was (re)built: on ready, a property change, a relief.tres change or a deterioration change (once per change) |
API: `size`, `seed` (0 = random once), `bond` (TEXTURE / RUNNING / STACK), `surface`, `tint`, `layout_override`;
`get_layout()` (course_px, brick_px, mortar_px, offset_px read from the texture), `set_layout(d)`, `rebuild()`,
`brick_count()`, `cut_samples()`, `face_samples()`, `mesh()`, `box_shape()`. Helpers (no state, no events):
`PsxKit.relief_mesh(surface, size, tint, kind)`, `kerb_mesh`, `stand_mesh`, `ribbed_plate_mesh`, `slab_floor_mesh(rect)`,
`brick_wall(parent, size, pos, ...)`, `PsxRelief.layout_of(texture path)`. Preset `relief.tres` (mortar_depth,
brick_variation, joint_width, floor_joint_width / _depth, slab_variation, kerb_chamfer, stand_chamfer, bolt_head /
_recess / _height, rib_height; `enabled`).

## First-person firearm mechanism (fps_anim addon: FpMechanism, eval fps_glock G1)
Source = the `FpMechanism` node of the gun. One JSON definition per gun (`res://addons/fps_anim/mechanisms/*.json`;
skill fps-rig:fps-mechanism). Each signal goes to the bus under its own name; definition names (`emit` fields) arrive
as `mechanism_event(name, data)` and on the bus as that name.
| Event | Args | When |
|---|---|---|
| `fired` | shot, round, chamber, impulse, sample (gas, friction, spring, recoil, recoil_impulse, hand, flash) | a live round fired |
| `dry_fired` | chamber | the striker / hammer fell on an empty or spent chamber (click) |
| `extracted` | round, chamber | the case / round left the chamber on the extractor |
| `ejected` | round, spent, velocity (item space, m/s) | a case or a live round left the gun |
| `stripped` | feed, round, count | the bolt / slide took the top round off the magazine / tube |
| `chambered` | round, chamber | a round went into a chamber |
| `latched` / `unlatched` | latch, part, (position) | slide stop, sear, action lock caught / let go |
| `part_stopped` | part, end (min / max), speed | a part hit the end of its range |
| `feed_attached` / `feed_detached` | feed, count | magazine seated / released |
| `round_loaded`, `count_changed` | feed, count | a round loaded by hand; the live count of a feed changed |
| `flag_changed` | flag, value | cocked, reset, hand_engaged, locked ... |
| `fire_mode_changed` | mode | semi / burst / auto |
| `cycle_completed` | seconds | the slide / bolt is back in battery or latched after a shot |
| `frame_recoiled` | shot, displacement (m), velocity (m/s), seconds | the frame reached its rearward peak in the hand after a shot (hand coupling) |
| glock19 names | part / latch / feed data | `slide_back`, `slide_forward`, `slide_locked`, `slide_released`, `mag_seated`, `mag_released`, `trigger_reset` |
| other definitions | | revolver `sear_tripped`, `hammer_fell`; pump `action_locked`, `action_unlocked`, `pump_open`, `pump_closed`; SMG `sear_caught`, `sear_released`, `bolt_back`, `bolt_closed` |
API: `pull_trigger()`, `release_trigger()`, `set_input(name, on)` (slide_release, mag_release, pump, action_release),
`hold_part(part, pos)` / `release_part(part)` (hand constraint), `insert_feed(feed, rounds)`, `detach_feed(feed)`,
`load_round(feed)`, `eject_all(feed)`, `set_fire_mode(mode)`, `chamber_state()`, `feed_count(feed)`, `round_count()`,
`is_latched(name)`, `part_position(part)`, `shot_sample(k)`, `tuning(name)`, `step(dt)`, `advance(s)`,
`bind_from_extras(root)`, frame recoil `frame_position()`, `frame_velocity()`, `frame_hand_force()`, `momentum()`, `support_impulse()`, `bind_frame(node)`. Thresholds and spreads: the definition's `tuning` (x / x_decrepit), blended by
`deterioration` (follows `PsxTuning.deterioration`). Tests: `res://addons/fps_anim/tests/mechanism_*_test.gd`.

## Bullets (eval fps_glock G2): PsxBallistics (manager node "PsxBallistics" under the root), PsxBullet
Source = the hit body (what a game sees: the prop, the building's static body, the leaf body, the vending machine);
`bullet_fired`: the shooter node (else the manager). `bullet` in the bus data = the bullet id. Signals on the manager.
| Event | Args | When |
|---|---|---|
| `bullet_fired` | bullet, origin, velocity, energy, shot (+ bus: gas, seed) | a bullet left a muzzle (`fire`, `fire_from`, a mechanism `fired` via `attach`) |
| `bullet_hit` | bullet, kind (entry / exit / ricochet / stop), surface_type, point, normal, energy (J at that point), collider | every contact: through = entry + exit; a bounce = ricochet; stopped there = stop |
| `bullet_penetrated` | bullet, surface_type, thickness_mm, energy_in, energy_out, entry, exit, collider | it went through a part (energy_out = E_in - E_ref x t / stop) |
| `bullet_ricocheted` | bullet, surface_type, angle_deg (from the surface), energy_in, energy_out, point, collider | a hit that did not go through (penetration is checked first) and is flatter than the type's ricochet_deg bounced (ricochet_energy_keep of the energy) |
| `bullet_stopped` | bullet, surface_type, point, energy, reason (material / spent / range / lifetime), collider | the bullet is removed (its mark stays) |
| `glass_holed` | collider, cls, point, normal, holes, broke | a bullet met a pane (float_pane / tempered / vending_acrylic): holes = the count on that pane now, broke = it shattered |
Every bullet hit is ALSO an `impacted` (PsxImpact.hit, source "bullet", energy 1/2 m v^2) and its break events.
API: `PsxBallistics.fire(muzzle_xf, opts)` (gas, shot, seed, shooter, exclude, mass_g, speed, forward, round,
velocity, mask), `fire_from(muzzle_node, opts)` (forward = extras psx_dir, default +Z = Blender -Y),
`attach(mechanism, muzzle, opts)` (fires on `fired` with the shot's gas factor; returns the Callable),
`apply_bullet_hit(collider, point, normal, dir, energy)` (the same rule without a flight), `surface_at(collider,
shape, point, dir)` (type + values + how it was found), `type_values(type)`, `type_of_material(mat, uv)`,
`thickness_along(space, collider, entry, dir, max_m)`, `pane_slab(shape, p, dir)`, `glass_rule(h)`, `holes_of(shape)`,
`bullet_energy(mass_g, speed)`, `drop_over(distance, speed)` (vacuum), `flight_table(speed, distances)` (G1 drag:
time, speed, drop, energy), `g1_cd(mach)`, `drag_accel(v, air)`, `air_model()`, `gravity()`, `in_flight()`, `all_marks()`,
`clear_marks()` (marks + pane hole counts; broken panes come back with `restore_glass()`), `instance()`;
PsxBullet: `energy()`, `speed()`, `path`, `hits`, `stop_reason`, `seed_value`, `shot`, `gas`.
Thresholds: `ballistics.tres` (mass 7.45 g, muzzle speed 360, G1 drag BC 0.145, air 1.225 kg/m^3, sound 340.3 m/s,
reference energy 482.8 J, range 600 m / 3 s, min
energy 5 J, sweep substeps 4, exit deflection 2 / 4 deg, ricochet keep 0.25 / 0.2, normal keep 0.4, scatter 3 / 6
deg, marks: limit 512, exit x1.4 / 1.6, streak x5 / 6, cracks per pane class); per surface type in `materials.tres`
(`<type>/bullet_stop_mm`, `<type>/ricochet_deg`, `<type>/decal`; glTF extras psx_bullet_stop_mm / psx_ricochet_deg
on a material / node / shape / body override them); `impact.tres` `float_pane_bullet_holes` 4 / 2.
Test: `tests/ballistics_test.gd`.
