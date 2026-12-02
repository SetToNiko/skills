class_name PsxStockPreset
extends PsxPreset
## How easily stocked items wake (psx-pipeline 1.18): items placed frozen on shelves and peg hooks
## (PsxGondola stock) stay frozen and cost nothing until something hits them faster than these speeds; then
## they become ordinary rigid bodies for good. Single values, NOT blended by deterioration (no _decrepit twins):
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
