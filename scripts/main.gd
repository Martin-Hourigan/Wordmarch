extends Node2D
## The whole game on one screen. CAMP: buy letters from the shop onto your
## rack, tap them to spell a word, WRITE it onto the field (front on the right);
## tap a word on the field to pick it up again. Then MARCH. BATTLE: the two
## armies fight by themselves; tap when it's over.
## Dev flags (after --): --march (straight into a fight), --army=WORD,WORD
## --rack=LETTERS --stage=N --seed=N --speed=N

const Update = preload("res://scripts/update.gd")

const INK := Color("#17130f")
const SKY_TOP := Color("#e9c88c")
const SKY_LOW := Color("#f4e6bf")
const HILL := Color("#d2ad72")
const HILL_FAR := Color("#e0bf86")
const GROUND := Color("#221c16")
const OURS := Color("#f2ecdc")  # our soldiers' eyes
const THEIRS := Color("#d0604c")
const PAPER := Color("#efe3c4")
const PAPER_DARK := Color("#cdb88e")
const PICK := Color("#e0a33c")
const WOOD := Color("#7a6044")
const STEEL := Color("#b9ad94")
const FIRE := Color("#e2733a")
const TINT := {  # letter tiles, by what they become
	"sword": Color("#efe3c4"), "shield": Color("#c9a77a"), "spear": Color("#b8bfae"),
	"bow": Color("#a9c08a"), "fire": Color("#e5a070"), "horse": Color("#bba3c4"),
}

const GROUND_Y := 300.0  # screen y of the front row's feet in a fight
const ROW_Y := 15.0  # each row back stands this much higher
const FIG := 1.3  # soldiers drawn this much bigger than the field

var run: Run
var battle: Battle
var mode := "camp"  # camp, battle, over
var speed := 1
var font: Font
var seed_value := -1
var buttons: Array = []  # [Rect2, action, arg], rebuilt every draw
# Shapes are gathered into one triangle list (with their own soft edges, one
# screen pixel wide) and handed over at _flush().
var xf := Transform2D.IDENTITY  # where shapes go
var px := 1.0  # one screen pixel, in the units shapes are given in
var tri_pts := PackedVector2Array()
var tri_cols := PackedColorArray()
var tri_idx := PackedInt32Array()

# updates (phones): the latest release on GitHub, downloaded and handed to the installer
var http: HTTPRequest
var download: HTTPRequest
var update_state := ""
var update_tag := ""
var update_url := ""
var update_page := ""
var update_asked := false
var update_note := 0.0


func _ready() -> void:
	font = ThemeDB.fallback_font
	var flags := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		flags[kv[0]] = kv[1] if kv.size() > 1 else ""
	if flags.has("seed"):
		seed_value = int(flags["seed"])
	run = Run.new(seed_value)
	if flags.has("stage"):
		run.stage = int(flags["stage"])
		run.enemy = run.wave(run.stage)
	if flags.has("army"):
		var ws := str(flags["army"]).to_upper().split(",")
		for i in mini(ws.size(), Run.SLOTS):
			run.words[i] = ws[i]
	if flags.has("rack"):
		for l in str(flags["rack"]).to_upper():
			run.rack.append(l)
	if flags.has("speed"):
		speed = int(flags["speed"])
	if FileAccess.file_exists(Update.APK):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Update.APK))
	if OS.get_name() == "Android":
		_check_update()
	if flags.has("march"):
		if run.army().is_empty():
			run.words[0] = "GUARD"
			run.words[1] = "FLAME"
			run.words[2] = "BOW"
			run.words[3] = "JOKE"
		march()
	else:
		_preview()


func _preview() -> void:
	battle = Battle.new([run.army(), run.enemy], seed_value)


func march() -> void:
	if run.army().is_empty() or not run.draft.is_empty():
		return
	battle = Battle.new([run.army(), run.enemy], seed_value)
	mode = "battle"


func _process(dt: float) -> void:
	update_note = maxf(0.0, update_note - dt)
	if mode == "battle":
		for i in speed:
			battle.step(dt)
	queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = e.position
	for b in buttons:
		if (b[0] as Rect2).has_point(p):
			_act(b[1], b[2])
			return
	if mode == "battle" and battle.winner >= 0:
		_end_fight()


func _act(what: String, arg: int) -> void:
	match what:
		"buy":
			run.buy(arg)
		"reroll":
			run.reroll()
		"spell":
			run.spell(arg)
		"unspell":
			run.unspell(arg)
		"slot":
			if run.draft.is_empty():
				run.lift(arg)
			else:
				run.write(arg)
			_preview()
		"write":
			run.write()
			_preview()
		"clear":
			run.clear()
			_preview()
		"sell":
			run.sell_draft()
			_preview()
		"march":
			march()
		"speed":
			speed = {1: 2, 2: 4, 4: 1}[speed]
		"again":
			run = Run.new(seed_value)
			mode = "camp"
			_preview()
		"update":
			update_tap()


func _end_fight() -> void:
	run.result(battle.winner == 0)
	if run.over():
		mode = "over"
		return
	mode = "camp"
	_preview()


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	buttons.clear()
	_xf(Transform2D.IDENTITY)
	var S := get_viewport_rect().size
	var ox := (S.x - Battle.WIDTH) * 0.5
	var gy := GROUND_Y if mode == "battle" else 226.0
	_backdrop(S, gy)
	_army(ox, gy)
	if mode == "battle":
		_battle_hud(S)
	elif mode == "camp":
		_camp(S)
	else:
		_over(S)


func _backdrop(S: Vector2, gy: float) -> void:
	var bands := 12
	for i in bands:
		var c := SKY_TOP.lerp(SKY_LOW, float(i) / bands)
		_rect(Rect2(0, gy * i / bands, S.x, gy / bands + 1.0), c)
	# Two rows of flat hills.
	for layer in 2:
		var pts := PackedVector2Array()
		var base := gy - 2.0 * ROW_Y - (40.0 if layer == 0 else 14.0)
		var amp := 22.0 if layer == 0 else 12.0
		pts.append(Vector2(0, gy))
		var x := 0.0
		while x <= S.x + 20.0:
			pts.append(Vector2(x, base - amp * (0.5 + 0.5 * sin(x * (0.011 + layer * 0.006) + layer * 2.0))))
			x += 10.0
		pts.append(Vector2(S.x, gy))
		_poly(pts, HILL_FAR if layer == 0 else HILL, false)
	_rect(Rect2(0, gy, S.x, S.y), GROUND)


## Every soldier, back rows first, then the spears and arrows in the air.
func _army(ox: float, gy: float) -> void:
	var order := battle.units.duplicate()
	order.sort_custom(func(a, b): return a["row"] < b["row"])
	var beat := battle.beat_t / Battle.BEAT
	for u in order:
		var pos := Vector2(ox + u["x"], gy - (2.0 - u["row"]) * ROW_Y)
		_soldier(pos, u, beat)
	for s in battle.shots:
		var p: float = s["t"] / s["dur"]
		var x: float = lerpf(s["x0"], s["x1"], p)
		var y: float = gy - (2.0 - s["row"]) * ROW_Y - 16.0 * (1.0 - p) - sin(PI * p) * s["h"]
		var dx: float = (s["x1"] - s["x0"]) / s["dur"]
		var dy: float = -cos(PI * p) * PI * s["h"] / s["dur"] + 16.0 / s["dur"]
		var d := Vector2(dx, dy).normalized()
		var tip := Vector2(ox + x, y)
		if s["kind"] == "spear":
			_spear(tip - d * 28.0 * FIG, tip, STEEL, WOOD)
		elif s["kind"] == "fire":
			_disc(tip, 3.2, FIRE)
			_disc(tip - d * 3.0, 2.2, Color(FIRE, 0.6))
			_disc(tip - d * 5.5, 1.4, Color(FIRE, 0.3))
		else:
			_arrow(tip - d * 13.0 * FIG, tip, INK)
	_flush()


func _soldier(pos: Vector2, u: Dictionary, beat: float) -> void:
	var dead: float = u["dead"]
	var alpha := 1.0
	var rot := 0.0
	if dead >= 0.0:
		alpha = clampf(1.5 - dead, 0.0, 1.0)
		if alpha <= 0.0:
			return
		rot = -u["dir"] * minf(1.0, dead * 4.0) * PI * 0.5
	var bob := 0.0
	if dead < 0.0 and battle.winner < 0:
		bob = -1.5 * maxf(0.0, 1.0 - beat * 3.0)
	_xf(Transform2D(rot, Vector2(u["dir"], 1.0) * FIG, 0.0, pos + Vector2(0, bob)))
	var body := INK.lerp(PAPER, u["flash"] / 0.15)
	body.a = alpha
	var eye := (OURS if u["side"] == 0 else THEIRS)
	eye.a = alpha
	_figure(u["kind"], body, eye, u["walk"] if u["moving"] else 0.0, u["struck"])
	_xf(Transform2D.IDENTITY)
	# Its letter, on its body.
	_flush()
	if dead < 0.0:
		var c: Color = OURS if u["side"] == 0 else THEIRS
		if u["burn"] > 0:
			c = FIRE
		var head := Vector2(0, -14) if u["kind"] != "horse" else Vector2(-1, -19.5)
		var at: Vector2 = pos + Vector2(0, bob) + head * Vector2(u["dir"], 1.0) * FIG
		_text(u["letter"], at + Vector2(-6.0, 4.0), 11, c, HORIZONTAL_ALIGNMENT_CENTER, 12.0)


## One soldier facing right, feet at (0, 0): a round body on thin legs, thin
## arms, long thin weapons. walk: time spent walking (legs swing); struck:
## time since its last strike.
func _figure(kind: String, body: Color, eye: Color, walk: float, struck: float) -> void:
	var lunge := maxf(0.0, 1.0 - struck * 4.0)
	var steel := Color(STEEL, body.a)
	var wood := Color(WOOD, body.a)
	if kind == "horse":
		var leg := sin(walk * 14.0) * 2.5
		for i in 4:
			var lx: float = [-7.0, -5.0, 5.0, 7.0][i]
			var s: float = leg if i % 2 == 0 else -leg
			_ln(Vector2(lx, -9), Vector2(lx + s * 0.5, -4.5), body, 0.9)
			_ln(Vector2(lx + s * 0.5, -4.5), Vector2(lx + s, 0), body, 0.9)
		_oval(Vector2(0, -11), 9.5, 4.0, body)
		_poly(PackedVector2Array([Vector2(6, -13), Vector2(11, -20), Vector2(15.5, -19),
			Vector2(16, -17.5), Vector2(12, -17), Vector2(9, -10)]), body)
		_ln(Vector2(-9, -12), Vector2(-12, -6), body, 0.8)  # tail
		_eyed(Vector2(-1, -19.5), 4.5, body, eye)
		_ln(Vector2(1, -18), Vector2(4, -17), body, 0.7)
		_spear(Vector2(-6, -18.5), Vector2(22 + lunge * 4.0, -16), steel, wood)
		return
	var swing := sin(walk * 10.0) * 2.2
	_ln(Vector2(-1.2, -8.5), Vector2(-1.5 + swing, 0), body, 0.9)
	_ln(Vector2(1.2, -8.5), Vector2(1.5 - swing, 0), body, 0.9)
	_ln(Vector2(-1.5 + swing, 0), Vector2(0.3 + swing, 0), body, 0.9)
	_ln(Vector2(1.5 - swing, 0), Vector2(3.3 - swing, 0), body, 0.9)
	match kind:
		"sword":
			var x := 5.0 + lunge * 3.0
			_ln(Vector2(-1, -12), Vector2(x, -13), body, 0.7)
			_eyed(Vector2(0, -14), 6.0, body, eye)
			_ln(Vector2(x, -13), Vector2(x + 2.0 + lunge * 6.0, -24 + lunge * 9.0), steel, 0.9)
			_ln(Vector2(x - 1.5, -14.5), Vector2(x + 1.5, -12.5), steel, 0.7)
		"fire":
			_ln(Vector2(2, -12), Vector2(6, -15), body, 0.7)
			_ln(Vector2(6, -3), Vector2(8, -25), wood, 0.9)
			_eyed(Vector2(0, -14), 6.0, body, eye)
			var f := 1.0 + 0.4 * maxf(0.0, 1.0 - struck * 3.0)
			_disc(Vector2(8.2, -27), 2.2 * f, Color(FIRE, body.a))
			_disc(Vector2(8.4, -28.5), 1.2 * f, Color(PAPER, body.a))
		"shield":
			var x := 6.5 + lunge * 2.5
			_ln(Vector2(-1, -12), Vector2(x, -13), body, 0.7)
			_ln(Vector2(-4, -12), Vector2(-7, -18 + lunge * 6.0), body, 0.7)
			_ln(Vector2(-7, -18 + lunge * 6.0), Vector2(-4 + lunge * 14.0, -27 + lunge * 12.0), steel, 0.9)
			_eyed(Vector2(0, -14), 6.0, body, eye)
			_poly(PackedVector2Array([Vector2(x, -22), Vector2(x + 2.5, -21), Vector2(x + 2.5, -6),
				Vector2(x, -5)]), wood)
			_ln(Vector2(x + 2.5, -21), Vector2(x + 2.5, -6), steel, 0.6)
		"spear":
			_eyed(Vector2(0, -14), 6.0, body, eye)
			_ln(Vector2(3, -12), Vector2(6, -16), body, 0.7)
			if struck > 0.6:
				_spear(Vector2(-12, -10), Vector2(16, -24), steel, wood)
		"bow":
			_eyed(Vector2(0, -14), 6.0, body, eye)
			var pts := PackedVector2Array()
			for i in 9:
				var a := -1.2 + 2.4 * i / 8.0
				pts.append(Vector2(5.0 + cos(a) * 6.0, -14.0 + sin(a) * 9.0))
			for i in 8:
				_ln(pts[i], pts[i + 1], wood, 0.9)
			var pull := 3.0 if struck > 0.4 else 0.0
			var nock := Vector2(5.0 - pull, -14)
			_ln(pts[0], nock, Color(PAPER, body.a * 0.8), 0.4)
			_ln(pts[8], nock, Color(PAPER, body.a * 0.8), 0.4)
			_ln(Vector2(3, -13), Vector2(10.5, -14), body, 0.7)
			_ln(Vector2(-1, -12), nock, body, 0.7)
			if struck > 0.4:
				_arrow(nock, nock + Vector2(13, 0), body)


## The round body (its letter is written on it afterwards).
func _eyed(c: Vector2, r: float, body: Color, _eye: Color) -> void:
	_disc(c, r, body)


## A spear from its butt a to its point b: thin shaft, leaf-shaped head.
func _spear(a: Vector2, b: Vector2, head: Color, shaft: Color) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var neck := b - d * 5.0
	_ln(a, neck, shaft, 0.7)
	_poly(PackedVector2Array([b, neck + d * 1.5 + n * 1.3, neck, neck + d * 1.5 - n * 1.3]), head)


## An arrow from its nock a to its point b: thin shaft, small head, two feathers.
func _arrow(a: Vector2, b: Vector2, col: Color) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	_ln(a, b - d * 2.0, col, 0.5)
	_poly(PackedVector2Array([b, b - d * 2.5 + n * 1.0, b - d * 2.5 - n * 1.0]), col)
	_ln(a + d * 2.5, a - n * 1.3, col, 0.5)
	_ln(a + d * 2.5, a + n * 1.3, col, 0.5)



## Screen pixels per game unit.
func _screen_scale() -> float:
	return float(get_window().size.x) / get_viewport_rect().size.x


func _xf(t: Transform2D) -> void:
	xf = t
	px = 1.0 / (_screen_scale() * maxf(0.001, absf(t.get_scale().y)))


func _flush() -> void:
	if not tri_idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), tri_idx, tri_pts, tri_cols)
	tri_pts = PackedVector2Array()
	tri_cols = PackedColorArray()
	tri_idx = PackedInt32Array()


func _sides(r: float) -> int:
	return clampi(int(r / px * 1.2), 12, 32)


## A filled shape with a soft edge: it fades out over one screen pixel.
func _poly(pts: PackedVector2Array, col: Color, convex := true) -> void:
	var n := pts.size()
	if n < 3:
		return
	var area := 0.0
	for i in n:
		area += pts[i].cross(pts[(i + 1) % n])
	var out := 1.0 if area > 0.0 else -1.0  # which side of each edge is outside
	var base := tri_pts.size()
	var clear := Color(col, 0.0)
	for p in pts:
		tri_pts.append(xf * p)
		tri_cols.append(col)
	if convex:
		for i in range(1, n - 1):
			tri_idx.append_array([base, base + i, base + i + 1])
	else:
		for i in Geometry2D.triangulate_polygon(pts):
			tri_idx.append(base + i)
	var ring := tri_pts.size()
	for i in n:
		var a := pts[(i - 1 + n) % n]
		var b := pts[i]
		var c := pts[(i + 1) % n]
		var n1 := (b - a).orthogonal().normalized() * out
		var n2 := (c - b).orthogonal().normalized() * out
		var m := (n1 + n2).normalized()
		m = m / maxf(0.35, m.dot(n1)) if m.length() > 0.001 else n1
		tri_pts.append(xf * (b + m * px))
		tri_cols.append(clear)
	for i in n:
		var j := (i + 1) % n
		tri_idx.append_array([base + i, base + j, ring + j, base + i, ring + j, ring + i])


## A straight stroke. Thinner than a screen pixel, it fades instead.
func _ln(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	if a.distance_to(b) < 0.0001:
		return
	if w < px:
		col.a *= w / px
		w = px
	var d := (b - a).normalized()
	var o := d.orthogonal() * (w - px * 0.5) * 0.5
	var e := d * (w - px * 0.5) * 0.25
	_poly(PackedVector2Array([a - e + o, b + e + o, b + e - o, a - e - o]), col)


func _disc(c: Vector2, r: float, col: Color) -> void:
	_oval(c, r, r, col)


## A rectangle with hard edges (the backdrop).
func _rect(r: Rect2, col: Color) -> void:
	var base := tri_pts.size()
	for p in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		tri_pts.append(xf * p)
		tri_cols.append(col)
	tri_idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


func _oval(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var n := _sides(maxf(rx, ry))
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	_poly(pts, col)


func _text(s: String, pos: Vector2, size: int, col := INK, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, s, align, width, size, col)


func _button(r: Rect2, label: String, action: String, arg := 0, on := true, fill := PAPER) -> void:
	draw_rect(r, fill if on else PAPER_DARK)
	_text(label, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5), 13, INK if on else Color(INK, 0.45), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, action, arg])


## A letter tile: its letter, a small number in the corner, tinted by what it becomes.
func _tile(r: Rect2, l: String, action: String, arg: int, on := true, corner := "") -> void:
	var fill: Color = TINT[Letters.ROLE[l]]
	draw_rect(r, fill if on else fill.darkened(0.35))
	var size := int(r.size.y * 0.62)
	_text(l, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + size * 0.36), size, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if corner != "":
		var cs := maxi(7, int(r.size.y * 0.24))
		_text(corner, Vector2(r.end.x - cs - 1, r.end.y - 2), cs, INK, HORIZONTAL_ALIGNMENT_RIGHT, cs)
	if action != "":
		buttons.append([r, action, arg])


func _camp(S: Vector2) -> void:
	# Top line.
	_text("STAGE %d" % run.stage, Vector2(10, 18), 15, INK)
	_text("GOLD %d" % run.gold, Vector2(100, 18), 15, INK)
	_text("LIVES %d" % run.lives, Vector2(180, 18), 15, INK)
	_button(Rect2(S.x - 130, 4, 122, 20), update_label(), "update")
	# The shop: the price in the corner.
	var full := run.rack.size() >= Run.RACK
	for i in run.shop.size():
		var r := Rect2(10 + i * 46, 30, 40, 40)
		var l := run.shop[i]
		if l == "":
			draw_rect(r, Color(PAPER_DARK, 0.35))
			continue
		_tile(r, l, "buy", i, run.gold >= Letters.price(l) and not full, "%d" % Letters.price(l))
	_button(Rect2(10 + Run.SHOP_SIZE * 46, 30, 64, 40), "REROLL %d" % Run.REROLL, "reroll", 0, run.gold >= Run.REROLL)
	# What they bring.
	_text("THEY BRING", Vector2(S.x - 150, 44), 12, INK)
	var y := 60.0
	for w in run.enemy:
		_text(w, Vector2(S.x - 150, y), 12, THEIRS.darkened(0.3))
		y += 13.0
	# Your words, front on the right.
	var top := 236.0
	var sw := minf(110.0, (S.x - 20.0) / Run.SLOTS - 6.0)
	var ts := floorf((sw - 4.0) / Letters.MAX_LEN)
	for j in Run.SLOTS:
		var i := Run.SLOTS - 1 - j
		var r := Rect2(10 + j * (sw + 6), top, sw, ts + 8)
		draw_rect(r, Color(PICK, 0.35) if i == run.lifted else Color(PAPER, 0.12))
		buttons.append([r, "slot", i])
		var w: String = run.words[i]
		var x0 := r.position.x + (sw - ts * w.length()) * 0.5
		for k in w.length():
			_tile(Rect2(x0 + k * ts + 0.5, top + 4, ts - 1, ts), w[k], "", 0)
	# The word being spelled.
	var dy := top + ts + 16
	var ds := 28.0
	var ok := run.valid()
	draw_rect(Rect2(10, dy - 2, Letters.MAX_LEN * (ds + 3) + 4, ds + 4), Color(PICK, 0.5) if ok else Color(PAPER, 0.12))
	for i in run.draft.size():
		_tile(Rect2(12 + i * (ds + 3), dy, ds, ds), run.draft[i], "unspell", i)
	var bx := 22 + Letters.MAX_LEN * (ds + 3)
	if not run.draft.is_empty():
		_button(Rect2(bx, dy, 60, ds), "WRITE", "write", 0, ok and (run.lifted >= 0 or run.words.has("")), PICK)
		_button(Rect2(bx + 66, dy, 54, ds), "BACK", "clear", 0, run.rack.size() + run.draft.size() <= Run.RACK)
		var gain := 0
		for l in run.draft:
			gain += Run.refund(l)
		_button(Rect2(bx + 126, dy, 64, ds), "SELL +%d" % gain, "sell")
	# The rack: each letter's value in the corner.
	var ry := dy + ds + 10
	var rs := 36.0
	draw_rect(Rect2(10, ry - 3, Run.RACK * (rs + 4) + 2, rs + 6), WOOD)
	for i in run.rack.size():
		_tile(Rect2(12 + i * (rs + 4), ry, rs, rs), run.rack[i], "spell", i, true, "%d" % Letters.VALUE[run.rack[i]])
	_button(Rect2(S.x - 110, ry - 3, 100, rs + 6), "MARCH", "march", 0, not run.army().is_empty() and run.draft.is_empty(), PICK)


func _battle_hud(S: Vector2) -> void:
	# The drum: it swells on every beat.
	var beat := battle.beat_t / Battle.BEAT
	var r := 9.0 + 4.0 * maxf(0.0, 1.0 - beat * 3.0)
	if battle.winner < 0:
		_disc(Vector2(S.x * 0.5, 22), r, INK)
		_disc(Vector2(S.x * 0.5, 22), r - 3.0, PAPER)
		_flush()
	_text("STAGE %d" % run.stage, Vector2(10, 18), 15, INK)
	_text("%d" % battle.alive(0), Vector2(10, 40), 15, INK)
	_text("%d" % battle.alive(1), Vector2(S.x - 110, 40), 15, THEIRS.darkened(0.3), HORIZONTAL_ALIGNMENT_RIGHT, 100)
	_button(Rect2(S.x - 56, 4, 48, 22), "x%d" % speed, "speed")
	if battle.winner >= 0:
		var won := battle.winner == 0
		var msg := "VICTORY" if won else "DEFEAT"
		draw_rect(Rect2(0, S.y * 0.5 - 60, S.x, 64), Color(INK, 0.75))
		_text(msg, Vector2(0, S.y * 0.5 - 22), 30, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
		_text("+%d GOLD" % (Run.WIN_GOLD if won else Run.LOSE_GOLD), Vector2(0, S.y * 0.5 - 4), 13, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)


func _over(S: Vector2) -> void:
	draw_rect(Rect2(0, S.y * 0.5 - 70, S.x, 110), Color(INK, 0.8))
	_text("THE RUN IS OVER", Vector2(0, S.y * 0.5 - 30), 26, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	_text("STAGE %d" % run.stage, Vector2(0, S.y * 0.5 - 8), 14, PAPER, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	_button(Rect2(S.x * 0.5 - 60, S.y * 0.5 + 4, 120, 28), "AGAIN", "again", 0, true, PICK)


# ---------------------------------------------------------------- updates (phones)

func _check_update() -> void:
	if http == null:
		http = HTTPRequest.new()
		add_child(http)
		http.request_completed.connect(_on_release)
	update_state = "checking"
	if http.request(Update.API, ["User-Agent: Wordmarch", "Accept: application/vnd.github+json"]) != OK:
		update_state = "failed"


func _on_release(result_code: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var rel := {}
	if result_code == HTTPRequest.RESULT_SUCCESS and code == 200:
		rel = Update.read_release(body.get_string_from_utf8())
	if rel.is_empty():
		update_state = "failed"
		return
	update_tag = rel.tag
	update_url = rel.url
	update_page = rel.page
	update_state = "new" if Update.newer(update_tag, Update.current()) else "latest"
	if update_state == "latest" and update_asked:
		update_note = 2.0
	update_asked = false


func _download_update() -> void:
	if download == null:
		download = HTTPRequest.new()
		download.use_threads = true
		download.download_file = Update.APK
		add_child(download)
		download.request_completed.connect(_on_downloaded)
	update_state = "downloading"
	if download.request(update_url, ["User-Agent: Wordmarch"]) != OK:
		update_state = "download_failed"


func _on_downloaded(result_code: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result_code != HTTPRequest.RESULT_SUCCESS or code != 200 or not FileAccess.file_exists(Update.APK):
		update_state = "download_failed"
		return
	update_state = "ready"
	Update.install()


func update_label() -> String:
	match update_state:
		"checking":
			return "CHECKING..."
		"latest":
			return "UP TO DATE" if update_note > 0.0 else "UPDATE"
		"new":
			return "UPDATE TO " + update_tag.to_upper()
		"downloading":
			var size := download.get_body_size()
			if size > 0:
				return "DOWNLOADING %d" % (100 * download.get_downloaded_bytes() / size)
			return "DOWNLOADING..."
		"ready":
			return "INSTALL " + update_tag
		"download_failed":
			return "FAILED. RETRY"
	return "UPDATE"


func update_tap() -> void:
	match update_state:
		"new", "download_failed":
			if OS.get_name() == "Android":
				_download_update()
			else:
				OS.shell_open(update_page)
		"ready":
			Update.install()
		"checking", "downloading":
			pass
		_:
			update_asked = true
			_check_update()
