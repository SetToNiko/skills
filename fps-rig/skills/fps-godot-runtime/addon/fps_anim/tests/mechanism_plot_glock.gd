extends SceneTree
## Draws one Glock shot (glock19.json on FpMechanism) as a PNG with Image only (headless, no window): slide
## position (mm) and barrel tilt (deg) against time after the shot, two panels on one time axis, the mechanism
## events as vertical lines. For the user's review of the mechanism values (estimates, to tune against footage).
## Run: godot --headless --path <project> -s res://addons/fps_anim/tests/mechanism_plot_glock.gd -- --out=/abs/path.png
##      [--det=0..1] [--def=res://addons/fps_anim/mechanisms/glock19.json]

const W := 1100
const H := 1060
const L := 90          # plot left
const R := 1060        # plot right
const P1 := Vector2i(90, 300)     # panel 1 top / bottom (slide position)
const P2 := Vector2i(345, 470)    # panel 2 (barrel tilt)
const P3 := Vector2i(515, 735)    # panel 3 (slide speed)
const P4 := Vector2i(780, 960)    # panel 4 (frame displacement)
const T0 := -1.0       # ms
const T1 := 62.0
const SURFACE := Color("#fcfcfb")
const INK := Color("#0b0b0b")
const INK2 := Color("#52514e")
const GRID := Color("#e4e3df")
const SERIES := Color("#2a78d6")
const EVENT := Color("#9a9993")

const FONT := {
	"0": [0x3E, 0x51, 0x49, 0x45, 0x3E], "1": [0x00, 0x42, 0x7F, 0x40, 0x00], "2": [0x42, 0x61, 0x51, 0x49, 0x46],
	"3": [0x21, 0x41, 0x45, 0x4B, 0x31], "4": [0x18, 0x14, 0x12, 0x7F, 0x10], "5": [0x27, 0x45, 0x45, 0x45, 0x39],
	"6": [0x3C, 0x4A, 0x49, 0x49, 0x30], "7": [0x01, 0x71, 0x09, 0x05, 0x03], "8": [0x36, 0x49, 0x49, 0x49, 0x36],
	"9": [0x06, 0x49, 0x49, 0x29, 0x1E], "A": [0x7E, 0x11, 0x11, 0x11, 0x7E], "B": [0x7F, 0x49, 0x49, 0x49, 0x36],
	"C": [0x3E, 0x41, 0x41, 0x41, 0x22], "D": [0x7F, 0x41, 0x41, 0x22, 0x1C], "E": [0x7F, 0x49, 0x49, 0x49, 0x41],
	"F": [0x7F, 0x09, 0x09, 0x01, 0x01], "G": [0x3E, 0x41, 0x41, 0x51, 0x32], "H": [0x7F, 0x08, 0x08, 0x08, 0x7F],
	"I": [0x00, 0x41, 0x7F, 0x41, 0x00], "J": [0x20, 0x40, 0x41, 0x3F, 0x01], "K": [0x7F, 0x08, 0x14, 0x22, 0x41],
	"L": [0x7F, 0x40, 0x40, 0x40, 0x40], "M": [0x7F, 0x02, 0x04, 0x02, 0x7F], "N": [0x7F, 0x04, 0x08, 0x10, 0x7F],
	"O": [0x3E, 0x41, 0x41, 0x41, 0x3E], "P": [0x7F, 0x09, 0x09, 0x09, 0x06], "Q": [0x3E, 0x41, 0x51, 0x21, 0x5E],
	"R": [0x7F, 0x09, 0x19, 0x29, 0x46], "S": [0x46, 0x49, 0x49, 0x49, 0x31], "T": [0x01, 0x01, 0x7F, 0x01, 0x01],
	"U": [0x3F, 0x40, 0x40, 0x40, 0x3F], "V": [0x1F, 0x20, 0x40, 0x20, 0x1F], "W": [0x7F, 0x20, 0x18, 0x20, 0x7F],
	"X": [0x63, 0x14, 0x08, 0x14, 0x63], "Y": [0x03, 0x04, 0x78, 0x04, 0x03], "Z": [0x61, 0x51, 0x49, 0x45, 0x43],
	" ": [0, 0, 0, 0, 0], ".": [0x00, 0x60, 0x60, 0x00, 0x00], ",": [0x00, 0x50, 0x30, 0x00, 0x00],
	"-": [0x08, 0x08, 0x08, 0x08, 0x08], "+": [0x08, 0x08, 0x3E, 0x08, 0x08], ":": [0x00, 0x36, 0x36, 0x00, 0x00],
	"/": [0x20, 0x10, 0x08, 0x04, 0x02], "(": [0x00, 0x1C, 0x22, 0x41, 0x00], ")": [0x00, 0x41, 0x22, 0x1C, 0x00],
	"=": [0x14, 0x14, 0x14, 0x14, 0x14], "_": [0x40, 0x40, 0x40, 0x40, 0x40]}

var img: Image


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "user://g1_glock_cycle.png"
	var det := 0.0
	var def_path := "res://addons/fps_anim/mechanisms/glock19.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--det="):
			det = float(a.substr(6))
		elif a.begins_with("--def="):
			def_path = a.substr(6)
	var m := FpMechanism.new()
	m.auto_step = false
	m.live_reload = false
	root.add_child(m)
	m.load_definition(def_path)
	m.deterioration = det
	m.reset_state()
	m.advance(0.05)
	m.trace_enabled = true
	m.pull_trigger()
	m.advance(0.12)
	m.release_trigger()
	var t_fire := float(m.find_events("fired")[0]["t"])
	var pts_s: Array = []
	var pts_t: Array = []
	var pts_v: Array = []
	var pts_f: Array = []
	var max_f := 0.0
	var prev_tr = null
	var max_v := 0.0
	var min_v := 0.0
	var max_s := 0.0
	var max_t := 0.0
	for tr in m.trace:
		var keep = tr
		var ms := (float(tr[0]) - t_fire) * 1000.0
		if ms < T0 or ms > T1:
			prev_tr = keep
			continue
		pts_s.append(Vector2(ms, float(tr[1]["slide"]) * 1000.0))
		pts_t.append(Vector2(ms, float(tr[1]["barrel_tilt"])))
		pts_f.append(Vector2(ms, float(tr[1].get("@frame", 0.0)) * 1000.0))
		max_f = maxf(max_f, float(tr[1].get("@frame", 0.0)))
		if prev_tr != null:
			var v := (float(tr[1]["slide"]) - float(prev_tr[1]["slide"])) / (float(tr[0]) - float(prev_tr[0]))
			pts_v.append(Vector2(ms, v))
			max_v = maxf(max_v, v)
			min_v = minf(min_v, v)
		max_s = maxf(max_s, float(tr[1]["slide"]))
		max_t = maxf(max_t, float(tr[1]["barrel_tilt"]))
		prev_tr = keep
	img = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	img.fill(SURFACE)
	text(L, 14, "KLOTZ K19 (GLOCK 19 PATTERN): ONE SHOT, FPMECHANISM %s%s" % [def_path.get_file().get_basename().to_upper(),
		"" if det == 0.0 else "  DETERIORATION %.1f" % det], INK, 2)
	text(L, 36, "ANCHOR A: RECOIL 2.90 N S, SLIDE GROUP 2.89 N S. FRAME %s. REFINE WITH SLOW-MOTION FOOTAGE (F028)." % ("IN THE HAND: FRAME + ROUNDS %.3f KG, HAND %.1f KG, %.0f N/M, %.0f N S/M" % [m.tuning("frame_mass") + 0.012 * 16, m.tuning("hand_mass"), m.tuning("hand_k"), m.tuning("hand_c")] if m.frame_free() else "FIXED"), INK2, 1)
	text(L, 48, "CYCLE %.1f MS (SHOT TO IN BATTERY), SLIDE TRAVEL %.1f MM, TILT %.1f DEG, SLIDE SPEED %.2f M/S BACK, %.2f FORWARD (RELATIVE), FRAME BACK %.1f MM, SPRING %.0f N + %.0f N/M"
		% [m.last_cycle_time * 1000.0, max_s * 1000.0, max_t, max_v, -min_v, max_f * 1000.0, m.tuning("recoil_preload"), m.tuning("recoil_rate")], INK2, 1)
	panel(P1, "SLIDE POSITION (MM BEHIND BATTERY)", 0.0, 35.0, [0, 10, 20, 30], pts_s)
	panel(P2, "BARREL TILT (DEG, REAR DOWN)", 0.0, 3.5, [0, 1, 2, 3], pts_t)
	panel(P3, "SLIDE SPEED RELATIVE TO THE FRAME (M/S, + = TO THE REAR)", -3.0, 10.0, [-2, 0, 2, 4, 6, 8, 10], pts_v)
	panel(P4, "FRAME DISPLACEMENT IN THE HAND (MM, + = TO THE REAR)", -10.0, 20.0, [-10, 0, 10, 20], pts_f)
	# slide stop position (dashed) in panel 1
	var ly := yv(P1, 0.0, 35.0, m.tuning("lock_at") * 1000.0)
	for x in range(L, R, 8):
		hline(x, x + 4, ly, INK2)
	text(R - 110, ly + 5, "SLIDE STOP %.0f MM" % (m.tuning("lock_at") * 1000.0), INK2, 1)
	# events
	var labels := {"fired": "FIRE", "extracted": "EXTRACT", "ejected": "EJECT", "slide_back": "REAR STOP",
		"stripped": "STRIP ROUND", "chambered": "CHAMBER", "slide_forward": "IN BATTERY"}
	var row := 0
	var last_x := -1000
	for e in m.event_log:
		if not labels.has(e["name"]):
			continue
		var ms := (float(e["t"]) - t_fire) * 1000.0
		if ms < T0 or ms > T1:
			continue
		var x := xv(ms)
		for y in range(P1.x, P4.y, 6):
			vline(x, y, y + 3, EVENT)
		row = (row + 1) % 3 if x - last_x < 120 else 0
		last_x = x
		var lab := "%s %.1f" % [labels[e["name"]], ms]
		text(clampi(x + 3, L, R - lab.length() * 6), P1.x + 4 + row * 10, lab, INK, 1)
	# time axis
	for t in range(0, int(T1) + 1, 2):
		var x := xv(float(t))
		vline(x, P4.y, P4.y + 4, INK2)
		if t % 10 == 0:
			var s := "%d" % t
			text(x - s.length() * 6, P4.y + 8, s, INK2, 2)
	text(L + (R - L) / 2 - 150, P4.y + 30, "TIME AFTER THE SHOT (MS)", INK2, 2)
	var dir := out.get_base_dir()
	if out.begins_with("/") and not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var err := img.save_png(out)
	print("PLOT %s -> %s (cycle %.2f ms, slide %.4f m, tilt %.2f deg, speed max %.2f / min %.2f m/s)" % ["saved" if err == OK else "ERROR %d" % err, out,
		m.last_cycle_time * 1000.0, max_s, max_t, max_v, min_v])
	quit(0 if err == OK else 1)


func xv(ms: float) -> int:
	return int(round(L + (ms - T0) / (T1 - T0) * (R - L)))


func yv(p: Vector2i, lo: float, hi: float, v: float) -> int:
	return int(round(p.y - (v - lo) / (hi - lo) * (p.y - p.x)))


func panel(p: Vector2i, title: String, lo: float, hi: float, ticks: Array, pts: Array) -> void:
	text(L, p.x - 18, title, INK, 2)
	for t in ticks:
		var y := yv(p, lo, hi, float(t))
		hline(L, R, y, GRID if t != 0 else INK2)
		var s := "%d" % t
		text(L - 10 - s.length() * 12, y - 7, s, INK2, 2)
	vline(L, p.x, p.y, INK2)
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		line(xv(a.x), yv(p, lo, hi, a.y), xv(b.x), yv(p, lo, hi, b.y), SERIES)


func px(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)


func hline(x0: int, x1: int, y: int, c: Color) -> void:
	for x in range(x0, x1 + 1):
		px(x, y, c)


func vline(x: int, y0: int, y1: int, c: Color) -> void:
	for y in range(y0, y1 + 1):
		px(x, y, c)


## A 2 px line (Bresenham, doubled).
func line(x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var e := dx + dy
	while true:
		px(x0, y0, c); px(x0 + 1, y0, c); px(x0, y0 + 1, c); px(x0 + 1, y0 + 1, c)
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * e
		if e2 >= dy:
			e += dy
			x0 += sx
		if e2 <= dx:
			e += dx
			y0 += sy


func text(x: int, y: int, s: String, c: Color, scale: int) -> void:
	var cx := x
	for ch in s.to_upper():
		var g: Array = FONT.get(ch, FONT[" "])
		for col in 5:
			for r in 7:
				if (int(g[col]) >> r) & 1:
					for a in scale:
						for b in scale:
							px(cx + col * scale + a, y + r * scale + b, c)
		cx += 6 * scale
