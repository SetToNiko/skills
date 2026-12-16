@tool
class_name PsxCableAnchor
extends Node3D
## A cable anchor of a building piece (psx-pipeline, building kit; step 3c interim): a SOCKET_anchor* empty of a kit
## GLB (extra psx_anchor: pipe and conduit clamps, the junction box, the insulator bracket's two insulators) becomes
## this node, an internal child of its PsxBuildingPiece at the socket (not saved; made again from the kit at load).
## It is in the group GROUP ("psx_cable_anchors") so PsxCable (batch 7d: start + end anchors, slack, gauge, sway /
## physical) finds it by anchor_id() (PsxCable.find_anchor): get_tree().get_nodes_in_group(PsxCableAnchor.GROUP).
## Poles (PsxPole, step 5) make them too: an internal child of the pole named anchor_<arm>_<n> / anchor_side_<n>,
## `piece` = the pole.

const GROUP := "psx_cable_anchors"

## The building piece (PsxBuildingPiece) or the pole (PsxPole) this anchor belongs to.
var piece: Node3D
## Its index on the piece (socket order in the GLB: Kit_InsulatorBracket 0 = SOCKET_anchor_1, 1 = SOCKET_anchor_2).
var index := 0
## The GLB socket name (SOCKET_anchor_PipeClamp, ...).
var socket := ""


func _init() -> void:
	add_to_group(GROUP)


## A readable id: "<piece node name>/<index>" (Kit_PipeClamp3/0); on a pole "<pole name>/<anchor name>"
## (MultiPole/anchor_0_1).
func anchor_id() -> String:
	if piece is PsxPole:
		return "%s/%s" % [piece.name, name]
	return "%s/%d" % [piece.name if piece != null else "?", index]
