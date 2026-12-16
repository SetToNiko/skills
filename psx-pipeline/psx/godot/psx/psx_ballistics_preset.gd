@tool
class_name PsxBallisticsPreset
extends PsxPreset
## Bullets (eval fps_glock G2, PsxBallistics): the projectile, its flight limits, the penetration and ricochet model
## and the placeholder marks. Pristine / decrepit values (blended by PsxTuning.deterioration); default file
## res://psx/presets/ballistics.tres (shared, live). The PER SURFACE TYPE values (stop thickness, ricochet angle,
## mark size) live in the material library (res://psx/presets/materials.tres, `<type>/bullet_stop_mm`,
## `<type>/ricochet_deg`, `<type>/decal`); the glass rules per impact class in impact.tres (float_pane_bullet_holes).
## A round may carry its own `bullet_mass_g` / `muzzle_speed` (a JHP family variant later); these are the defaults.

@export_group("Projectile")
## Bullet mass (g): 115 gr 9x19 FMJ = 7.45 g.
@export_range(0.5, 50.0, 0.01) var bullet_mass_g: float = 7.45
@export_range(0.5, 50.0, 0.01) var bullet_mass_g_decrepit: float = 7.45
## Muzzle speed (m/s) at gas factor 1 (the shot's per-shot gas sample scales it): ~360 m/s from a Glock 19.
@export_range(10.0, 1500.0, 1.0) var muzzle_speed: float = 360.0
@export_range(10.0, 1500.0, 1.0) var muzzle_speed_decrepit: float = 360.0
## The energy the stop thicknesses of the library are measured with (J): 1/2 x 7.45 g x (360 m/s)^2 = 482.8 J.
## A slower bullet stops in proportionally less material (energy-per-thickness model, see PsxBallistics).
@export_range(1.0, 5000.0, 0.1) var reference_energy: float = 482.8
@export_range(1.0, 5000.0, 0.1) var reference_energy_decrepit: float = 482.8

## The manifest asset whose GLB holds the bullet mesh (the node with extras psx_form "bullet" or psx_projectile);
## missing (not exported yet): a placeholder round-nose cylinder 9 x 15.5 mm.
@export var bullet_asset: String = "cartridge_9mm"
@export var bullet_asset_decrepit: String = "cartridge_9mm"

@export_group("Flight")
## The bullet is removed after this flight distance (m) or time (s), whichever comes first.
@export_range(1.0, 5000.0, 1.0) var max_range_m: float = 600.0
@export_range(1.0, 5000.0, 1.0) var max_range_m_decrepit: float = 600.0
@export_range(0.05, 20.0, 0.05) var lifetime_s: float = 3.0
@export_range(0.05, 20.0, 0.05) var lifetime_s_decrepit: float = 3.0
## Below this energy (J) a bullet that hits something stops there (spent).
@export_range(0.0, 100.0, 0.1) var min_energy: float = 5.0
@export_range(0.0, 100.0, 0.1) var min_energy_decrepit: float = 5.0
## Air drag (decision 41): "g1" = the standard G1 drag function (PsxBallistics.G1_CD), "none" = vacuum.
@export var drag_model: String = "g1"
@export var drag_model_decrepit: String = "g1"
## G1 ballistic coefficient (lb/in^2) of the bullet: published G1 BCs of 115 gr 9 mm round-nose FMJ bullets lie at
## 0.14-0.15 (bullet makers' catalogues); 0.145 is the middle. A round may carry its own (`bullet_bc`).
@export_range(0.01, 1.5, 0.001) var ballistic_coefficient: float = 0.145
@export_range(0.01, 1.5, 0.001) var ballistic_coefficient_decrepit: float = 0.145
## Air density (kg/m^3; ICAO standard sea level 1.225) and the speed of sound (m/s; 15 C: 340.3) for the Mach number.
@export_range(0.5, 1.5, 0.001) var air_density: float = 1.225
@export_range(0.5, 1.5, 0.001) var air_density_decrepit: float = 1.225
@export_range(250.0, 400.0, 0.1) var speed_of_sound: float = 340.3
@export_range(250.0, 400.0, 0.1) var speed_of_sound_decrepit: float = 340.3
## Gravity scale on the bullet (1 = the project gravity).
@export_range(0.0, 4.0, 0.01) var gravity_scale: float = 1.0
@export_range(0.0, 4.0, 0.01) var gravity_scale_decrepit: float = 1.0
## Physics layers the bullet sweeps against (bit mask; 1 = layer 1: world, props, panes; shards are layer 3).
@export_flags_3d_physics var collision_mask: int = 1
@export_flags_3d_physics var collision_mask_decrepit: int = 1
## Ray sweeps per physics step (each the chord of the exact parabola piece; 4 at 60 Hz: <= 0.02 mm off the curve).
@export_range(1.0, 32.0, 1.0) var sweep_substeps: float = 4.0
@export_range(1.0, 32.0, 1.0) var sweep_substeps_decrepit: float = 4.0
## Events per bullet and physics step at most (entry, exit, ricochet...; guards against loops).
@export_range(1.0, 64.0, 1.0) var max_events_per_step: float = 12.0
@export_range(1.0, 64.0, 1.0) var max_events_per_step_decrepit: float = 12.0

@export_group("Penetration")
## Random deflection of a bullet that went through (deg, 1 sigma, clamped at 2.5 sigma).
@export_range(0.0, 45.0, 0.1) var exit_deflection_deg: float = 2.0
@export_range(0.0, 45.0, 0.1) var exit_deflection_deg_decrepit: float = 4.0
## The far-side probe goes this far (mm) beyond the stop thickness (a part exactly at the stop value is measured).
@export_range(0.0, 50.0, 0.5) var probe_margin_mm: float = 5.0
@export_range(0.0, 50.0, 0.5) var probe_margin_mm_decrepit: float = 5.0

@export_group("Ricochet")
## Share of the kinetic energy a ricochet keeps ("most energy lost").
@export_range(0.0, 1.0, 0.01) var ricochet_energy_keep: float = 0.25
@export_range(0.0, 1.0, 0.01) var ricochet_energy_keep_decrepit: float = 0.2
## The bounce leaves flatter than it came in: the normal part of the direction x this before renormalising.
@export_range(0.0, 1.0, 0.01) var ricochet_normal_keep: float = 0.4
@export_range(0.0, 1.0, 0.01) var ricochet_normal_keep_decrepit: float = 0.4
## Random scatter of the bounce direction (deg, 1 sigma, clamped at 2.5 sigma; never back into the surface).
@export_range(0.0, 45.0, 0.1) var ricochet_scatter_deg: float = 3.0
@export_range(0.0, 45.0, 0.1) var ricochet_scatter_deg_decrepit: float = 6.0

@export_group("Marks (placeholder until the G3 decals)")
## Marks kept in the world at most (the oldest are removed).
@export_range(1.0, 5000.0, 1.0) var mark_limit: float = 512.0
@export_range(1.0, 5000.0, 1.0) var mark_limit_decrepit: float = 512.0
## An exit hole is this much larger than the entry mark of the type.
@export_range(0.5, 4.0, 0.05) var exit_scale: float = 1.4
@export_range(0.5, 4.0, 0.05) var exit_scale_decrepit: float = 1.6
## A ricochet streak is this many mark sizes long (along the travel), one mark wide.
@export_range(1.0, 20.0, 0.5) var streak_length: float = 5.0
@export_range(1.0, 20.0, 0.5) var streak_length_decrepit: float = 6.0
## Glass cracks around a bullet hole: count and length (m) per pane class (tempered shatters: no cracks).
@export_range(0.0, 24.0, 1.0) var float_pane_cracks: float = 7.0
@export_range(0.0, 24.0, 1.0) var float_pane_cracks_decrepit: float = 9.0
@export_range(0.0, 1.0, 0.005) var float_pane_crack_m: float = 0.09
@export_range(0.0, 1.0, 0.005) var float_pane_crack_m_decrepit: float = 0.14
@export_range(0.0, 24.0, 1.0) var vending_acrylic_cracks: float = 5.0
@export_range(0.0, 24.0, 1.0) var vending_acrylic_cracks_decrepit: float = 6.0
@export_range(0.0, 1.0, 0.005) var vending_acrylic_crack_m: float = 0.025
@export_range(0.0, 1.0, 0.005) var vending_acrylic_crack_m_decrepit: float = 0.035
## Mark colour (snapped to the pack palette).
@export var mark_colour: Color = Color(0.06, 0.05, 0.05)
@export var mark_colour_decrepit: Color = Color(0.06, 0.05, 0.05)

@export_group("Surface fallback")
## The type of a hit part with no type (no material extras, no meta, no impact class), e.g. code-made boxes.
@export var fallback_type: String = "concrete"
@export var fallback_type_decrepit: String = "concrete"
