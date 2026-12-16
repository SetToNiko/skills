@tool
class_name PsxImpactPreset
extends PsxPreset
## The impact classes (psx-pipeline S1, PsxImpact): how hard a hit must be to break each class, and how it breaks.
## A hit is measured as the kinetic energy along the surface normal at the contact, E = 1/2 * m * v_n^2 (joules;
## m = the hitter's mass against a fixed target, the reduced mass m1*m2/(m1+m2) between two loose props).
## <class>_break: one hit with at least this energy breaks the part (0 = never). <class>_damage: hits between it and
## <class>_break leave damage that adds up until the sum reaches <class>_break (0 = off; for later: vehicle glass,
## bullet holes). Pristine / decrepit values (blended by PsxTuning.deterioration). Default file
## res://psx/presets/impact.tres (shared, live). The B key sends synthetic_energy through the same path.

@export_group("Synthetic hit")
## The energy of the player's B key (a synthetic hit at the aimed point; joules). Breaks every class.
@export_range(1.0, 10000.0, 1.0) var synthetic_energy: float = 1000.0

@export_group("float_pane")
## Float glass (shop window, transoms, upper windows): a few large jagged shards.
@export_range(0.0, 2000.0, 0.5) var float_pane_break: float = 20.0
@export_range(0.0, 2000.0, 0.5) var float_pane_break_decrepit: float = 12.0
@export_range(0.0, 2000.0, 0.5) var float_pane_damage: float = 0.0
@export_range(0.0, 2000.0, 0.5) var float_pane_damage_decrepit: float = 0.0
## Shards per square metre of pane (at least 3 per pane), and their mean size (m).
@export_range(0.0, 200.0, 1.0) var float_pane_shards: float = 3.0
@export_range(0.0, 200.0, 1.0) var float_pane_shards_decrepit: float = 4.0
@export_range(0.01, 1.0, 0.005) var float_pane_shard_size: float = 0.3
@export_range(0.01, 1.0, 0.005) var float_pane_shard_size_decrepit: float = 0.25
## Bullets (source "bullet", PsxBallistics; G2 decision 3): each bullet makes a hole + radial cracks and the pane
## stays; the hole that reaches this count breaks it into the large jagged shards above. Thrown props and B keep the
## energy rule. (tempered: one bullet shatters the whole pane; vending_acrylic: holes only, never shatters.)
@export_range(1.0, 50.0, 1.0) var float_pane_bullet_holes: float = 4.0
@export_range(1.0, 50.0, 1.0) var float_pane_bullet_holes_decrepit: float = 2.0

@export_group("tempered")
## Tempered glass (sliding door leaves, fridge door): many small cubes, the whole pane at once.
@export_range(0.0, 2000.0, 0.5) var tempered_break: float = 60.0
@export_range(0.0, 2000.0, 0.5) var tempered_break_decrepit: float = 36.0
@export_range(0.0, 2000.0, 0.5) var tempered_damage: float = 0.0
@export_range(0.0, 2000.0, 0.5) var tempered_damage_decrepit: float = 0.0
## Cubes per square metre of pane.
@export_range(0.0, 400.0, 1.0) var tempered_shards: float = 60.0
@export_range(0.0, 400.0, 1.0) var tempered_shards_decrepit: float = 60.0
@export_range(0.005, 1.0, 0.005) var tempered_shard_size: float = 0.03
@export_range(0.005, 1.0, 0.005) var tempered_shard_size_decrepit: float = 0.03

@export_group("vending_acrylic")
## The vending machine front: medium shards.
@export_range(0.0, 2000.0, 0.5) var vending_acrylic_break: float = 40.0
@export_range(0.0, 2000.0, 0.5) var vending_acrylic_break_decrepit: float = 24.0
@export_range(0.0, 2000.0, 0.5) var vending_acrylic_damage: float = 0.0
@export_range(0.0, 2000.0, 0.5) var vending_acrylic_damage_decrepit: float = 0.0
## Shards per square metre of pane.
@export_range(0.0, 200.0, 1.0) var vending_acrylic_shards: float = 12.0
@export_range(0.0, 200.0, 1.0) var vending_acrylic_shards_decrepit: float = 12.0
@export_range(0.01, 1.0, 0.005) var vending_acrylic_shard_size: float = 0.09
@export_range(0.01, 1.0, 0.005) var vending_acrylic_shard_size_decrepit: float = 0.09

@export_group("padlock")
## The store-room padlock pops off (PsxBuildingPiece.pop_padlock).
@export_range(0.0, 2000.0, 0.5) var padlock_break: float = 150.0
@export_range(0.0, 2000.0, 0.5) var padlock_break_decrepit: float = 150.0
@export_range(0.0, 2000.0, 0.5) var padlock_damage: float = 0.0
@export_range(0.0, 2000.0, 0.5) var padlock_damage_decrepit: float = 0.0

@export_group("breaker_box")
## The breaker box: the power goes off for good (PsxFixture.break_power) with a spark burst.
@export_range(0.0, 2000.0, 0.5) var breaker_box_break: float = 80.0
@export_range(0.0, 2000.0, 0.5) var breaker_box_break_decrepit: float = 80.0
@export_range(0.0, 2000.0, 0.5) var breaker_box_damage: float = 0.0
@export_range(0.0, 2000.0, 0.5) var breaker_box_damage_decrepit: float = 0.0
## Sparks of the burst (0 = none): pristine none, a small burst when decrepit.
@export_range(0.0, 200.0, 1.0) var spark_amount: float = 0.0
@export_range(0.0, 200.0, 1.0) var spark_amount_decrepit: float = 24.0
## Spark colour (snapped to the pack palette).
@export var spark_colour: Color = Color(1.0, 0.85, 0.4)
@export var spark_colour_decrepit: Color = Color(1.0, 0.85, 0.4)

@export_group("bottle_glass")
## Glass bottles: shards, a short splash of the drink when full, the neck left as a small prop.
@export_range(0.0, 2000.0, 0.5) var bottle_glass_break: float = 8.0
@export_range(0.0, 2000.0, 0.5) var bottle_glass_break_decrepit: float = 5.0
@export_range(0.0, 2000.0, 0.5) var bottle_glass_damage: float = 0.0
@export_range(0.0, 2000.0, 0.5) var bottle_glass_damage_decrepit: float = 0.0
## Shards of one broken prop (count) and their mean size (m).
@export_range(0.0, 100.0, 1.0) var bottle_glass_shards: float = 8.0
@export_range(0.0, 100.0, 1.0) var bottle_glass_shards_decrepit: float = 8.0
@export_range(0.005, 0.5, 0.005) var bottle_glass_shard_size: float = 0.03
@export_range(0.005, 0.5, 0.005) var bottle_glass_shard_size_decrepit: float = 0.03

@export_group("Break pieces")
## Pre-cut pieces (PsxBreakPieces: bottles): chunks per prop when the GLB has no psx_break_chunks [min, max].
@export_range(1.0, 12.0, 1.0) var chunks_min: float = 3.0
@export_range(1.0, 12.0, 1.0) var chunks_min_decrepit: float = 3.0
@export_range(1.0, 12.0, 1.0) var chunks_max: float = 6.0
@export_range(1.0, 12.0, 1.0) var chunks_max_decrepit: float = 6.0
## Small bits in the prop's own glass colour besides the chunks (a random count in min..max, from the break seed).
@export_range(0.0, 40.0, 1.0) var bits_min: float = 8.0
@export_range(0.0, 40.0, 1.0) var bits_min_decrepit: float = 8.0
@export_range(0.0, 40.0, 1.0) var bits_max: float = 12.0
@export_range(0.0, 40.0, 1.0) var bits_max_decrepit: float = 12.0
## The chunks fly apart from the prop's centre at up to this speed (m/s).
@export_range(0.0, 5.0, 0.05) var chunk_speed: float = 0.8
@export_range(0.0, 5.0, 0.05) var chunk_speed_decrepit: float = 0.8

@export_group("terracotta")
@export_range(0.0, 2000.0, 0.5) var terracotta_break: float = 15.0
@export_range(0.0, 2000.0, 0.5) var terracotta_break_decrepit: float = 10.0
@export_range(0.0, 2000.0, 0.5) var terracotta_damage: float = 0.0
@export_range(0.0, 2000.0, 0.5) var terracotta_damage_decrepit: float = 0.0
@export_range(0.0, 100.0, 1.0) var terracotta_shards: float = 6.0
@export_range(0.0, 100.0, 1.0) var terracotta_shards_decrepit: float = 6.0
@export_range(0.005, 0.5, 0.005) var terracotta_shard_size: float = 0.06
@export_range(0.005, 0.5, 0.005) var terracotta_shard_size_decrepit: float = 0.06
## The soil clump a broken pot leaves (with its plant lying in it): mass (kg) and colour (snapped to the pack palette).
@export_range(0.05, 10.0, 0.05) var terracotta_soil_mass: float = 1.2
@export_range(0.05, 10.0, 0.05) var terracotta_soil_mass_decrepit: float = 1.0
@export var terracotta_soil_colour: Color = Color(0.2, 0.11, 0.06)
@export var terracotta_soil_colour_decrepit: Color = Color(0.2, 0.11, 0.06)

@export_group("ceramic")
@export_range(0.0, 2000.0, 0.5) var ceramic_break: float = 6.0
@export_range(0.0, 2000.0, 0.5) var ceramic_break_decrepit: float = 4.0
@export_range(0.0, 2000.0, 0.5) var ceramic_damage: float = 0.0
@export_range(0.0, 2000.0, 0.5) var ceramic_damage_decrepit: float = 0.0
@export_range(0.0, 100.0, 1.0) var ceramic_shards: float = 7.0
@export_range(0.0, 100.0, 1.0) var ceramic_shards_decrepit: float = 7.0
@export_range(0.005, 0.5, 0.005) var ceramic_shard_size: float = 0.04
@export_range(0.005, 0.5, 0.005) var ceramic_shard_size_decrepit: float = 0.04

@export_group("Shards")
## Shards fly off at up to this speed (m/s), mostly back toward the side the hit came from.
@export_range(0.0, 10.0, 0.05) var shard_speed: float = 1.4
@export_range(0.0, 10.0, 0.05) var shard_speed_decrepit: float = 1.4
## The share of shards that fall on the side the hit came from (1 = all; the rest go through).
@export_range(0.0, 1.0, 0.05) var shard_back_fraction: float = 1.0
@export_range(0.0, 1.0, 0.05) var shard_back_fraction_decrepit: float = 1.0
## Mass of the glass per square metre of shard face (kg/m^2; 6 mm float glass = 15).
@export_range(0.1, 50.0, 0.1) var shard_density: float = 15.0
@export_range(0.1, 50.0, 0.1) var shard_density_decrepit: float = 15.0

## A poster behind a broken pane falls as a thin loose prop of this mass (kg).
@export_range(0.005, 2.0, 0.005) var poster_mass: float = 0.05
@export_range(0.005, 2.0, 0.005) var poster_mass_decrepit: float = 0.05

@export_group("Liquid splash")
## Drops of the short splash of a full container that breaks (in the drink's colour, psx_liquid_colour).
@export_range(0.0, 200.0, 1.0) var splash_amount: float = 30.0
@export_range(0.0, 200.0, 1.0) var splash_amount_decrepit: float = 30.0
## How long the drops fly (s) and how fast (m/s).
@export_range(0.05, 3.0, 0.05) var splash_time: float = 0.5
@export_range(0.05, 3.0, 0.05) var splash_time_decrepit: float = 0.5
@export_range(0.0, 10.0, 0.05) var splash_speed: float = 1.5
@export_range(0.0, 10.0, 0.05) var splash_speed_decrepit: float = 1.5

@export_group("Neck piece")
## A broken bottle leaves its neck (the mesh above psx_neck_height, default this share of the height) as a small prop.
@export_range(0.1, 0.95, 0.01) var neck_from: float = 0.62
@export_range(0.1, 0.95, 0.01) var neck_from_decrepit: float = 0.62
## The neck's share of the bottle's empty mass.
@export_range(0.01, 1.0, 0.01) var neck_mass_share: float = 0.25
@export_range(0.01, 1.0, 0.01) var neck_mass_share_decrepit: float = 0.25

@export_group("Crates")
## A crate spills its bottles when it tips past this angle (deg from upright).
@export_range(5.0, 90.0, 1.0) var crate_spill_tilt: float = 45.0
@export_range(5.0, 90.0, 1.0) var crate_spill_tilt_decrepit: float = 45.0
## ... or when one hit on it (or on a bottle in it) has at least this energy (J).
@export_range(1.0, 2000.0, 1.0) var crate_spill_energy: float = 60.0
@export_range(1.0, 2000.0, 1.0) var crate_spill_energy_decrepit: float = 40.0
## Interlock rim (engine-made, from psx_stack_rim): thickness into the cells and the gap to the wall face (m).
@export_range(0.002, 0.03, 0.001) var crate_rim_thickness: float = 0.006
@export_range(0.002, 0.03, 0.001) var crate_rim_thickness_decrepit: float = 0.006
@export_range(0.0, 0.01, 0.0005) var crate_rim_gap: float = 0.002
@export_range(0.0, 0.01, 0.0005) var crate_rim_gap_decrepit: float = 0.002
## A crate with at least this mass (empty + bottles, kg) cannot be carried, only pushed.
@export_range(1.0, 50.0, 0.5) var crate_carry_max: float = 8.0
@export_range(1.0, 50.0, 0.5) var crate_carry_max_decrepit: float = 8.0


## Every impact class this preset knows.
const CLASSES := ["float_pane", "tempered", "vending_acrylic", "padlock", "breaker_box", "bottle_glass", "terracotta", "ceramic"]
## Classes that shatter into shards (the others break in their own way: padlock pops off, breaker box loses power).
const SHATTER := ["float_pane", "tempered", "vending_acrylic", "bottle_glass", "terracotta", "ceramic"]
## Cubes (tempered: the whole pane at once) instead of flat jagged shards.
const CUBES := ["tempered"]
## Default shard colours (glass: see-through; pots: opaque; snapped to the pack palette when it has one).
const SHARD_COLOURS := {"float_pane": Color(0.85, 0.93, 0.97, 0.45), "tempered": Color(0.8, 0.92, 0.9, 0.5),
	"vending_acrylic": Color(0.85, 0.93, 0.97, 0.45), "bottle_glass": Color(0.35, 0.18, 0.06, 0.8),
	"terracotta": Color(0.62, 0.32, 0.2, 1.0), "ceramic": Color(0.9, 0.9, 0.86, 1.0)}


func break_energy(cls: String) -> float:
	return f(cls + "_break") if get(cls + "_break") != null else 0.0


func damage_energy(cls: String) -> float:
	return f(cls + "_damage") if get(cls + "_damage") != null else 0.0
