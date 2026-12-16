@tool
class_name PsxClothPreset
extends PsxPreset
## Cloth chains (physics QA run B, job 6: the noren panels; reusable for curtains and drapes): each panel hangs from
## its top edge as a chain of `psx_chain_segments` segments (rows from psx_chain_rows_z) that swing about the top.
## Bodies that touch a panel push its rows AWAY along their travel (never toward them), the panel swings back on a
## damped spring and keeps swaying in the shared wind (PsxWind, on the GPU). Pristine / decrepit (old cloth is limper).
## Default file res://psx/presets/cloth.tres (shared, live).

@export_group("Swing back")
## Spring back toward hanging straight (1/s^2 per radian): higher = stiffer cloth.
@export_range(1.0, 200.0, 0.5) var stiffness: float = 28.0
@export_range(1.0, 200.0, 0.5) var stiffness_decrepit: float = 18.0
## How much a segment follows the one above it (1/s^2 per radian of difference).
@export_range(0.0, 200.0, 0.5) var coupling: float = 40.0
@export_range(0.0, 200.0, 0.5) var coupling_decrepit: float = 30.0
## Damping of the swing (1/s).
@export_range(0.0, 50.0, 0.1) var damping: float = 9.0
@export_range(0.0, 50.0, 0.1) var damping_decrepit: float = 7.0

@export_group("Push")
## The most a segment turns away from hanging (deg).
@export_range(5.0, 90.0, 1.0) var max_angle_deg: float = 80.0
@export_range(5.0, 90.0, 1.0) var max_angle_deg_decrepit: float = 80.0
## Extra gap kept between a pusher and the cloth (m).
@export_range(0.0, 0.2, 0.005) var push_margin: float = 0.02
@export_range(0.0, 0.2, 0.005) var push_margin_decrepit: float = 0.02
## Sideways parting of a touched panel away from the pusher's centre (m at most).
@export_range(0.0, 0.5, 0.005) var side_part_m: float = 0.08
@export_range(0.0, 0.5, 0.005) var side_part_m_decrepit: float = 0.1
## Below this travel speed (m/s) a pusher counts as standing: the cloth is pushed away from where it stands.
@export_range(0.0, 1.0, 0.01) var still_speed: float = 0.05
@export_range(0.0, 1.0, 0.01) var still_speed_decrepit: float = 0.05
## The chain stops (no process) when every segment is within this angle (deg) and slower than it per second.
@export_range(0.01, 5.0, 0.01) var rest_deg: float = 0.3
@export_range(0.01, 5.0, 0.01) var rest_deg_decrepit: float = 0.3
