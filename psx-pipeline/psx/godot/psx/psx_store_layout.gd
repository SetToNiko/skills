class_name PsxStoreLayout
extends PsxPreset
## How a store lays out its shelves (psx-pipeline 1.19): how many items stand side by side on a shelf
## (facings) and how full each facing is (fill_fraction). Single values, NOT blended by deterioration (no
## _decrepit twins): a store's planogram, not a look. Default file res://psx/presets/store_layout.tres (shared,
## live: PsxTuning.live; a running game restocks its gondolas when the file is saved). A PsxStoreArea can
## use its own layout (its `layout`) for the gondolas inside it; several areas may share one layout file.
## A PsxGondola reads it when it stocks: the layout of the store area that contains the centre of its run,
## else this default. Its stock_depth / hook_depth still force an exact row / hook count.
## Later (agreed, not built yet): the inventory-driven filling (a store's per-item quantities) will read these
## settings: facings_by_item and fill_fraction are its hooks.

@export_group("Facings")
## The most items side by side on one shelf of one bay (and on an end cap shelf). The facings are spread
## evenly over the usable shelf width, each in the middle of its own equal share (5 cans on the 0.55 m
## usable width of a 0.60 m bay: 11 cm centre to centre). Items too wide for that many get as many as fit.
@export_range(1, 16) var facings: int = 5
## Asset name -> the most facings of that item (overrides `facings`; 1 = one item, centred). Items too wide
## for that many get as many as fit.
@export var facings_by_item: Dictionary = {"chip_bag_family": 1}

@export_group("Fill")
## The share of the rows that fit behind each facing that is stocked: ceil(fit * fill_fraction), at least 1.
## Upright rows are spread from the front gap to the back panel; leaning bags stay packed against the back
## panel (they rest on each other); peg hooks: the same share of the bags that fit, spread along the hook.
@export_range(0.0, 1.0, 0.05) var fill_fraction: float = 0.5


## The most facings of an item (asset name).
func facings_of(item: String) -> int:
	return maxi(1, int(facings_by_item.get(item, facings)))
