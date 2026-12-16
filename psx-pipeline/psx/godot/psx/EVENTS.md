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
| `crumpled` | zone, stage, energy (J of the hit; for a load its kg), profile | a zone's whole stage rose (once per stage) |
| `flattened` | profile | box pancaked / can flattened (once) |
API: `apply_crumple(zone, stage)`, `get_stage(zone)`, `zone_count()`, `zone_at(point, normal)` (body space),
`apply_impact(energy, point, normal, area)`, `apply_load(kg, point, down, area)` (one step), `is_flattened()`,
`max_stage_now()`, `reset()`, `contact_area(body, dir)`. Preset `crumple.tres` (zones, stages, box / keg / can).

## Impacts and breaking (S1): PsxImpact, PsxProp, PsxBuilding, PsxVending, PsxFixture
| Event | Source | Args | When |
|---|---|---|---|
| `impacted` | the hit body | class, energy, point, normal, broke, used, synthetic, source | every classified or used hit |
| `broke` | PsxProp | cls, energy, point | a prop shatters (bottle, pot, bowl) |
| `shattered` | PsxProp | prop | (old hook) after it broke |
| `struck` | PsxProp | energy, other | a new contact of a prop with `psx_surface` (sound hook) |
| `glass_broken` | PsxBuilding | piece, kid | a pane broke |
| `glass_restored` | PsxBuilding | - | restore_glass() |
| `padlock_popped` | PsxBuilding | piece | the store-room padlock came off |
| `glass_broken` / `glass_restored` | PsxVending, PsxFixture | (part, kid) | vending glass, fridge glass |
API: `PsxImpact.apply_impact(collider, energy, point, normal, shape, source)`, `PsxProp.apply_impact(energy, point,
normal)`, `PsxProp.is_broken()`, `PsxImpact.synthetic(...)` (B), `restore_glass()`, `restore_padlocks()`.
Preset `impact.tres`.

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
| `promoted` | PsxLookStock | index, prop | a look-only item became a real prop |
| `lanes_opened` / `lanes_closed` | PsxLanes | items | the fridge lane stock became takeable / look-only |
| `spilled` | PsxCrate | count | the crate spilled its bottles |
| `bottle_taken` | PsxCrate | bottle | one bottle taken out |
| `beeped`, `drawer_toggled`, `price_shown`, `sale_made` | the register prop | (open / cents) | register hooks |
| `dispensed`, `sold_out` | the vending machine | can, row, col, price | vending |
API: `PsxStock.wake(item, v)`, `bump(...)`, `PsxLookStock.promote(i)`, `PsxLanes.set_open(on)`, `PsxCrate.spill()`,
`release(bottle)`, `PsxRegister.toggle()`, `show_price(c)`, `sale(c)`. Presets `stock_physics.tres`,
`register.tres`. Open (job 7): `stock_disturbed(point, energy, promoted)` and `promote_area(point, radius)` for the
look-only stock model.

## World: deterioration, wind, awning
| Event | Source | Args | When |
|---|---|---|---|
| `deterioration_changed` | the PsxTuning watcher | value | the scene deterioration changed |
| `gusted` | the PsxWind driver | strength, wind | a gust began |
| `extended_changed` | PsxBuildingCrank | extended | the awning stopped after cranking / a wheel step |
API: `PsxTuning.deterioration` (0..1), `PsxSceneState`; `PsxWind.at(pos)`, `current`, `gust`; `PsxBuildingCrank.set_extended(e)`,
`use()`, `release()`, `wheel(sign)`. Presets `wind.tres`, `building.tres` (Awning).
