class_name PsxStockPreset
extends PsxPreset
## How easily stocked items wake (psx-pipeline 1.18): items placed frozen on shelves and peg hooks
## (PsxGondola stock) stay frozen and cost nothing until something hits them faster than these speeds; then
## they become ordinary rigid bodies for good. The wake speeds are single values, NOT blended by deterioration:
## a separate system. Default file res://psx/presets/stock_physics.tres; a PsxStoreArea can use its own preset
## for the stock inside it. Read the values with f("wake_speed_prop") like every preset (live reload).

@export_group("Wake speeds")
## A thrown or falling prop, or a prop the player holds, hitting stock at least this fast (m/s, relative speed
## at contact) wakes it.
@export_range(0.05, 20.0, 0.05) var wake_speed_prop: float = 0.5
## A woken stock item hitting frozen stock at least this fast (m/s) wakes it: a cascade along the shelf.
@export_range(0.05, 20.0, 0.05) var wake_speed_cascade: float = 0.5
## The player walking or bumping into stock at least this fast (m/s, the walking speed toward the item) wakes
## it. Slower brushing only wobbles bags (PsxSoftBag.brush).
@export_range(0.05, 20.0, 0.05) var wake_speed_player: float = 0.5

@export_group("Impact on the shelf (look-only stock, physics QA run B)")
## The impact rule of look-only stock (PsxLookStock: shelves, fridge lanes, crates): a hit on the holder (the
## gondola, the fridge, the crate) with at least this energy ALONG THE CONTACT NORMAL (J, 1/2 m v_n^2: PsxImpact)
## disturbs the stock: the items near the hit and the ones that would fall become real props. These settings ARE
## blended by deterioration (an old shelf wobbles more easily). A future game mechanic depends on this rule:
## signals PsxLookStock.stock_disturbed / promoted (also on PsxEvents), API promote_area / promote_all / disturb.
@export_range(0.1, 500.0, 0.1) var disturb_energy: float = 4.0
@export_range(0.1, 500.0, 0.1) var disturb_energy_decrepit: float = 2.0
## Items within this distance (m) of the hit point are promoted at exactly disturb_energy; the radius grows with
## sqrt(energy / disturb_energy) up to disturb_radius_max.
@export_range(0.01, 2.0, 0.01) var disturb_radius: float = 0.15
@export_range(0.01, 2.0, 0.01) var disturb_radius_decrepit: float = 0.2
@export_range(0.01, 5.0, 0.01) var disturb_radius_max: float = 0.6
@export_range(0.01, 5.0, 0.01) var disturb_radius_max_decrepit: float = 0.8
## The promoted items near the hit get this speed (m/s) along the hitter's travel at the hit point, less with
## distance (a knock, not a throw).
@export_range(0.0, 5.0, 0.05) var disturb_push: float = 0.6
@export_range(0.0, 5.0, 0.05) var disturb_push_decrepit: float = 0.8
