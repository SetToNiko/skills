extends SceneTree
## psx:serial (a timing benchmark: psx-godot.sh test runs it alone, after the parallel batch)
## B0 physics step benchmark (physics QA pass, 2026-12-16): runs res://bench/stock_bench.tscn in auto mode (the multi
## level's stock in 3 variants: frozen real props, look-only MultiMesh with promotion, sleeping real props), prints
## its table and checks the variants are honest and the look-only promotion works.
## Headless: godot --headless --path <project> -s res://tests/bench_physics_stock.gd
## Windowed (draw calls, fps): godot --path <project> res://bench/stock_bench.tscn -- --bench-auto
## Checks: the layout is the multi level's (shelf stock, crate bottles, fridge lanes all present); every variant has
## the same item count; variant 2 has NO body or node per item (MultiMesh instances only); a promoted item becomes a
## real prop at exactly its transform (< 1 mm, < 0.1 deg) and its copy hides; the player's aim ray finds a look-only
## item and E promotes and holds it; a can thrown into the shelf promotes the items it hits (and no others far away);
## the sleeping variant is asleep after settling; the frozen variant has no awake item. The bench is placed away from
## the world origin.

const O := Vector3(31.0, 0.0, -17.0)
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var bench = (load("res://bench/stock_bench.tscn") as PackedScene).instantiate()
	bench.set("auto", true)
	bench.position = O
	root.add_child(bench)
	await bench.finished
	var c: Dictionary = bench.counts
	var n: int = bench.layout.size()
	_check(int(c.get("stock", 0)) > 900 and int(c.get("crate", 0)) > 200 and int(c.get("lanes", 0)) > 60,
		"the multi level's stock: %d items (%d shelf stock, %d crate bottles, %d fridge lanes)" % [n, c.get("stock", 0), c.get("crate", 0), c.get("lanes", 0)])
	var r: Dictionary = bench.results
	for v in [0, 1, 2, 3]:
		if not r.has(v) or not (r[v] as Dictionary).has("promote_ms"):
			_check(false, "variant %d measured" % v)
			print("BENCH PHYSICS STOCK: FAIL (%d)" % fails)
			quit(1)
			return
	_check(int(r[1]["items"]) == n and int(r[3]["items"]) == n and int(r[2]["items"]) + bench.PROMOTE_SAMPLES >= n,
		"same item count in every variant (frozen %d, look-only %d + %d promoted by the cost probe, sleeping %d)" % [r[1]["items"], r[2]["items"], bench.PROMOTE_SAMPLES, r[3]["items"]])
	_check(int(r[1]["awake"]) == 0, "frozen variant: no item awake (%d)" % r[1]["awake"])
	_check(int(r[3]["awake"]) <= n / 100, "sleeping variant: asleep after settling (%d of %d awake)" % [r[3]["awake"], n])
	# variant 2 is rebuilt by run_all(): no body or node per item
	var look: PsxLookStock = bench.look
	var item_bodies := look.find_children("*", "CollisionObject3D", true, false).filter(func(x): return not x is Area3D)
	var mmi := look.find_children("*", "MultiMeshInstance3D", true, false)
	var inst := 0
	for m in mmi:
		inst += (m as MultiMeshInstance3D).multimesh.instance_count
	_check(item_bodies.is_empty() and inst >= n and look.get_child_count() < 200,
		"look-only: no body per item (%d bodies), %d MultiMeshes with %d instances, %d child nodes for %d items" % [item_bodies.size(), mmi.size(), inst, look.get_child_count(), n])
	# promote one item: same transform, copy hidden
	var i := n / 2
	var want: Transform3D = look.item_xf(i)
	var p := look.promote(i)
	await _frames(1)
	var hidden: bool = not look.items[i]["alive"]       # (headless: the dummy renderer keeps no MultiMesh data to read back)
	var pos_err: float = p.global_position.distance_to(want.origin) if p != null else 1.0
	var ang_err: float = rad_to_deg(p.global_basis.get_rotation_quaternion().angle_to(want.basis.get_rotation_quaternion())) if p != null else 180.0
	_check(p != null and pos_err < 0.001 and ang_err < 0.1 and hidden and not p.freeze,
		"promote(): a real %s at the item's transform (%.4f m, %.3f deg), its MultiMesh copy hidden, %.3f ms" % [p.name if p else "-", pos_err, ang_err, look.last_promote_us / 1000.0])
	# the player's aim + E promotes and holds
	var player: PsxPlayer = bench.player
	var j := -1
	for k in range(n - 1, 0, -1):          # a live shelf item at 0.6..1.5 m height
		var it: Dictionary = look.items[k]
		var y: float = look.item_xf(k).origin.y - O.y
		if it["alive"] and bench.layout[k]["cat"] == "stock" and y > 0.6 and y < 1.5:
			j = k
			break
	var target: Vector3 = look.global_transform * (look.items[j]["aabb"] as AABB).get_center()
	var stand := target + Vector3(0, 0, 1.0)
	player.teleport(Vector3(stand.x, O.y + 0.02, stand.z))
	await _frames(1)
	player.cam.look_at(target)
	player._update_aim()
	_check(player.look_stock == look and player.look_index >= 0, "the player's aim finds a look-only item (index %d) 1 m away" % player.look_index)
	var ev := InputEventAction.new()
	ev.action = "pickup"
	ev.pressed = true
	var before := look.promoted_count
	var taken := player.look_index
	player._unhandled_input(ev)
	# the hand reaches it (the nearest it comes within 1 s: promoted neighbours may bump it on the way)
	var hd := -1.0
	for f in 60:
		await physics_frame
		if f >= 10 and player.held is PsxProp:
			var d: float = player.held.global_position.distance_to(player.held.hold_target(player.hold_point.global_position))
			hd = d if hd < 0.0 else minf(hd, d)
	# the taken item, plus the stock its path to the hand runs into (a held prop moving into stock wakes it, as
	# PsxStock.touching does for frozen stock; the bench has no shelf boards above the items, only supports under them)
	_check(look.promoted_count >= before + 1 and look.promoted_count <= before + 15 and player.held is PsxProp and not look.items[taken]["alive"] and hd >= 0.0 and hd < 0.2,
		"E promotes it and the player holds the real prop (promoted %d, held %s, %.3f m from the hand)" % [look.promoted_count - before, player.held, hd])
	player._drop()
	player.teleport(O + Vector3(2.1, 0.02, 3.0))
	await _frames(30)
	# a thrown can promotes the items it hits
	var k2 := -1
	for k in n:
		var it: Dictionary = look.items[k]
		if it["alive"] and bench.layout[k]["cat"] == "stock" and look.item_xf(k).origin.y - O.y > 0.9:
			k2 = k
			break
	var aim: Vector3 = look.global_transform * (look.items[k2]["aabb"] as AABB).get_center()
	var can := PsxKit.prop(PsxKit.asset("soda_can_330"))
	bench.add_child(can)
	await _frames(1)
	var front := Vector3(0, 0, 0.8)
	can.global_position = aim + front
	can.linear_velocity = -front.normalized() * 4.0
	var b2 := look.promoted_count
	var alive_before: Array[bool] = []
	for k in n:
		alive_before.append(bool(look.items[k]["alive"]))
	await _frames(40)
	var got := look.promoted_count - b2
	var far := 0.0
	for k in n:
		if alive_before[k] and not look.items[k]["alive"]:
			far = maxf(far, look.item_xf(k).origin.distance_to(aim))
	# the wake area cascades (promoted items moving fast promote what they hit): a few items 1-2 m along the shelf
	_check(got >= 1 and got <= n / 10 and not look.items[k2]["alive"] and far < 2.5,
		"a can thrown at 4 m/s into the shelf promotes the items it hits and their neighbours (%d, the aimed one too; farthest %.2f m from the hit)" % [got, far])
	print(bench.table_text())
	print("BENCH PHYSICS STOCK: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
