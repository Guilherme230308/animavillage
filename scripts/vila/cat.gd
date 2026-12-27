class_name VillageCat
extends Node2D
## Gato perdido passeando pelo condomínio, desenhado por código em pixel art.
## Vaga pelos passeios (PathFinder/WalkMap), para de vez em quando e foge
## devagar de quem se aproxima — mais lento que o jogador andando, para
## ser alcançável sem frustrar. A posição do nó é o ponto das patinhas.

const VARIANTS := [
	{"name": "laranja", "body": Color("e8913a"), "dark": Color("b8641e"), "light": Color("ffd9a8"), "pattern": "listras"},
	{"name": "preto", "body": Color("33333d"), "dark": Color("17171e"), "light": Color("6a6a78"), "pattern": "liso"},
	{"name": "branco", "body": Color("f2efe6"), "dark": Color("c9c2b2"), "light": Color("ffffff"), "pattern": "liso"},
	{"name": "cinza", "body": Color("8d97a3"), "dark": Color("5d6672"), "light": Color("c8d0d8"), "pattern": "listras"},
	{"name": "rajado", "body": Color("9a6a42"), "dark": Color("5f3d22"), "light": Color("d9b48c"), "pattern": "rajado"},
	{"name": "siamês", "body": Color("e8dcc4"), "dark": Color("4a3428"), "light": Color("fff6e2"), "pattern": "siames"},
]
const WANDER_SPEED := 30.0
const FLEE_SPEED := 52.0
const FLEE_RADIUS := 78.0
const FOOT_HALF := Vector2(3.0, 2.0)

var cat_id := ""
var variant := 0
var walk_map: WalkMap
var finder: PathFinder

var _path := PackedVector2Array()
var _path_i := 0
var _wait := 0.0
var _stuck := 0.0
var _t := 0.0
var _facing := 1.0
var _moving := false


func setup(id: String, variant_idx: int, wm: WalkMap, pf: PathFinder) -> void:
	cat_id = id
	variant = posmod(variant_idx, VARIANTS.size())
	walk_map = wm
	finder = pf
	z_index = 18


func variant_name() -> String:
	return String(VARIANTS[variant]["name"])


static func variant_names() -> Array:
	var out: Array = []
	for v: Dictionary in VARIANTS:
		out.append(String(v["name"]))
	return out


func _ready() -> void:
	# Levemente menor para acompanhar o personagem menor.
	scale = Vector2.ONE * 0.88
	_t = randf() * TAU
	_wait = randf_range(0.0, 1.5)
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat


func tick(delta: float, player_positions: Array) -> void:
	_t += delta
	_moving = false
	if walk_map == null:
		queue_redraw()
		return
	# Foge devagar do jogador mais próximo (alcançável andando: 70 > 52).
	var nearest := Vector2.INF
	var nearest_d := 1e9
	for p: Vector2 in player_positions:
		var d := position.distance_to(p)
		if d < nearest_d:
			nearest_d = d
			nearest = p
	if nearest != Vector2.INF and nearest_d < FLEE_RADIUS and nearest_d > 0.01:
		var away := (position - nearest).normalized()
		# Um toque de zigue-zague para não correr em linha reta até a parede.
		away = away.rotated(sin(_t * 2.2) * 0.35)
		_path = PackedVector2Array()
		_path_i = 0
		_wait = 0.0
		_move(away, FLEE_SPEED, delta)
		queue_redraw()
		return
	if _wait > 0.0:
		_wait -= delta
		queue_redraw()
		return
	if _path_i >= _path.size():
		_pick_destination()
		if _path_i >= _path.size():
			_wait = randf_range(1.0, 2.5)
			queue_redraw()
			return
	var target := _path[_path_i]
	if position.distance_to(target) < 4.0:
		_path_i += 1
		if _path_i >= _path.size():
			_wait = randf_range(1.2, 3.2)
			queue_redraw()
			return
		target = _path[_path_i]
	var before := position
	_move((target - position).normalized(), WANDER_SPEED, delta)
	_stuck = _stuck + delta if position.distance_to(before) < 0.1 else 0.0
	if _stuck > 0.8:
		_stuck = 0.0
		_path = PackedVector2Array()
		_path_i = 0
		_wait = randf_range(0.4, 1.2)
	queue_redraw()


func _move(dir: Vector2, speed: float, delta: float) -> void:
	if dir == Vector2.ZERO:
		return
	if absf(dir.x) > 0.05:
		_facing = signf(dir.x)
	var motion := dir * speed * delta
	var before := position
	_try_axis(Vector2(motion.x, 0))
	_try_axis(Vector2(0, motion.y))
	if position.distance_to(before) < motion.length() * 0.4:
		# Desliza ao longo da borda em vez de travar.
		for ang: float in [0.7, -0.7, 1.3, -1.3]:
			var alt := motion.rotated(ang)
			var p0 := position
			_try_axis(Vector2(alt.x, 0))
			_try_axis(Vector2(0, alt.y))
			if position.distance_to(p0) > motion.length() * 0.3:
				break
			position = p0
	_moving = position.distance_to(before) > 0.01


func _try_axis(motion: Vector2) -> void:
	if motion == Vector2.ZERO:
		return
	var steps := int(ceil(motion.length() / 2.0))
	var piece := motion / steps
	for i in steps:
		var target := position + piece
		if walk_map == null or walk_map.is_footprint_walkable(target, FOOT_HALF):
			position = target
		else:
			break


func _pick_destination() -> void:
	_path = PackedVector2Array()
	_path_i = 0
	if finder == null or not finder.is_ready():
		return
	for attempt in 24:
		var cand := position + Vector2(randf_range(-460.0, 460.0), randf_range(-460.0, 460.0))
		if cand.distance_to(position) < 80.0:
			continue
		if not walk_map.is_footprint_walkable(cand, FOOT_HALF):
			continue
		var path := finder.find(position, cand)
		if path.size() >= 2:
			_path = path
			_path_i = 1
			return


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * i / 18.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var v: Dictionary = VARIANTS[variant]
	var body: Color = v["body"]
	var dark: Color = v["dark"]
	var light: Color = v["light"]
	var pattern := String(v["pattern"])
	var f := _facing
	var bob := sin(_t * (11.0 if _moving else 2.4)) * (1.1 if _moving else 0.35)
	# Sombra no chão, como os personagens.
	_ellipse(Vector2(0, 1), 10.0, 3.4, Color(0, 0, 0, 0.32))
	# Rabo levantado, balançando (atrás do corpo).
	var tail_base := Vector2(-10.0 * f, -8.0 + bob)
	var sway := sin(_t * 3.4) * 2.4
	var tail_tip := tail_base + Vector2(-6.0 * f + sway * 0.4, -11.0)
	var tail_mid := tail_base + Vector2(-7.0 * f, -5.0 + sway * 0.3)
	draw_polyline(PackedVector2Array([tail_base, tail_mid, tail_tip]), dark, 3.6)
	draw_polyline(PackedVector2Array([tail_base, tail_mid, tail_tip]), body, 2.2)
	draw_circle(tail_tip, 1.8, dark if pattern == "siames" else body)
	# Patinhas andando (pares alternados).
	var step := sin(_t * 11.0) * 2.4 if _moving else 0.0
	for leg: Array in [[-7.0, step], [-3.0, -step], [4.0, -step], [8.0, step]]:
		var lx := float(leg[0]) * f + float(leg[1])
		var paw_col := dark if pattern == "siames" else body.darkened(0.12)
		draw_rect(Rect2(Vector2(lx - 1.4, -5.0), Vector2(2.8, 5.0)), paw_col)
		draw_rect(Rect2(Vector2(lx - 1.6, -1.2), Vector2(3.2, 1.4)), dark)
	# Corpo.
	var bc := Vector2(0, -8.0 + bob)
	_ellipse(bc, 11.5, 6.6, dark)
	_ellipse(bc + Vector2(0, -0.7), 10.8, 6.0, body)
	_ellipse(bc + Vector2(1.5 * f, 2.4), 6.5, 3.2, light)
	if pattern in ["listras", "rajado"]:
		var n := 4 if pattern == "rajado" else 3
		for i in n:
			var sx := (-6.0 + i * 4.0) * f
			draw_line(bc + Vector2(sx, -5.6), bc + Vector2(sx - 1.2 * f, -1.2), dark, 1.7)
	elif pattern == "siames":
		_ellipse(bc + Vector2(-8.5 * f, -1.0), 3.4, 4.4, dark)
	# Cabeça com orelhas.
	var hc := Vector2(10.5 * f, -13.0 + bob)
	var ear_col := dark if pattern == "siames" else body
	for sgn: float in [-1.0, 1.0]:
		var ear_base := hc + Vector2(sgn * 3.4, -4.6)
		draw_colored_polygon(PackedVector2Array([
			ear_base + Vector2(-2.4, 1.2), ear_base + Vector2(2.4, 1.2),
			ear_base + Vector2(sgn * 0.6, -4.6)]), ear_col)
		draw_colored_polygon(PackedVector2Array([
			ear_base + Vector2(-1.1, 0.6), ear_base + Vector2(1.1, 0.6),
			ear_base + Vector2(sgn * 0.5, -2.8)]), Color("f2a7b8"))
	_ellipse(hc, 6.4, 5.8, dark)
	_ellipse(hc + Vector2(0, -0.6), 5.8, 5.2, dark if pattern == "siames" else body)
	if pattern in ["listras", "rajado"]:
		for i in 3:
			var sx := (-2.6 + i * 2.6)
			draw_line(hc + Vector2(sx, -5.2), hc + Vector2(sx, -3.2), dark, 1.2)
	# Focinho claro, olhos, nariz e bigodes.
	_ellipse(hc + Vector2(2.6 * f, 2.2), 3.4, 2.5, light)
	for sgn: float in [-1.0, 1.0]:
		var eye := hc + Vector2((1.2 + sgn * 2.5) * f if sgn > 0.0 else -1.4 * f, -1.2)
		draw_circle(eye, 1.25, Color("1d2b1a"))
		draw_circle(eye + Vector2(0.35, -0.35), 0.45, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([
		hc + Vector2(4.6 * f, 1.2), hc + Vector2(6.0 * f, 1.2), hc + Vector2(5.3 * f, 2.3)]),
		Color("e86a8a"))
	for k in 3:
		var wy := 1.2 + k * 1.1
		draw_line(hc + Vector2(4.4 * f, wy), hc + Vector2(9.4 * f, wy - 0.8 + k * 0.8),
			Color(1, 1, 1, 0.75), 0.7)
	# Coleirinha com guizo: gato de estimação perdido, não de rua.
	draw_arc(hc + Vector2(-2.2 * f, 4.6), 3.6, 0.15 * PI, 0.95 * PI, 10, Color("d83a4a"), 1.8)
	draw_circle(hc + Vector2(-1.6 * f, 7.8), 1.5, Color("ffd23a"))
