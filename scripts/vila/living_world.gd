class_name LivingWorld
extends Node
## Mundo vivo: moradores passeando, carros nas ruas e brilho de postes à noite.
## Tudo é cenário — nada aqui causa dano, bloqueia tiros ou coleta itens.

const CAR_COLORS := [Color("b8433a"), Color("3a6ab8"), Color("d8d8dc"), Color("3f3f46"),
	Color("e0a33a"), Color("4a9a5a"), Color("7a4a9a")]
const RESIDENTS_PER_AREA := {"condominio": 4, "estacionamento": 2}
const DEFAULT_RESIDENTS := 3
const MAX_CARS := 2

var main: Node
var _residents: Array[Resident] = []
var _cars: Array[StreetCar] = []
var _glows: Array[Sprite2D] = []
var _lanes: Array[Dictionary] = []
var _area_size := Vector2.ZERO
var _car_timer := 2.0
var _glow_texture: Texture2D


## Recria moradores, brilhos e faixas de carro para a tela atual.
## `excluded` são os personagens dos jogadores (não viram moradores).
func on_area_loaded(excluded: Array) -> void:
	clear()
	if main == null:
		return
	var area: Dictionary = main.areas[main.current_area]
	var tex := load(String(area["bg"])) as Texture2D
	_area_size = tex.get_size() if tex != null else Vector2.ZERO
	_spawn_residents(excluded)
	_spawn_glows(area)
	_lanes = _compute_lanes(area)
	_car_timer = randf_range(1.0, 4.0)


func clear() -> void:
	for arr: Array in [_residents, _cars, _glows]:
		for n: Node in arr:
			if is_instance_valid(n):
				n.queue_free()
		arr.clear()
	_lanes.clear()


func resident_count() -> int:
	return _residents.size()


func lane_count() -> int:
	return _lanes.size()


const MAX_BUBBLES := 2


func tick(delta: float, darkness: float) -> void:
	# Balões são locais de cada aparelho (no coop, cada um vê os seus).
	var player_pos := Vector2.INF
	if main != null and bool(main.get("_playing")) and main.get("_player") != null:
		player_pos = (main.get("_player") as Node2D).position
	var bubbles := 0
	for r: Resident in _residents:
		if is_instance_valid(r) and r.bubble_visible():
			bubbles += 1
	for r: Resident in _residents:
		if is_instance_valid(r):
			if player_pos != Vector2.INF and r.update_bubble(delta, player_pos, bubbles < MAX_BUBBLES):
				bubbles += 1
			r.tick(delta)
	for g: Sprite2D in _glows:
		if is_instance_valid(g):
			g.modulate.a = 0.5 * darkness
	_car_timer -= delta
	if _car_timer <= 0.0:
		_car_timer = randf_range(6.0, 13.0)
		if _cars.size() < MAX_CARS and not _lanes.is_empty():
			_spawn_car()
	for i in range(_cars.size() - 1, -1, -1):
		var car := _cars[i]
		if not is_instance_valid(car):
			_cars.remove_at(i)
			continue
		car.tick(delta, darkness)
		var m := 90.0
		if car.position.x < -m or car.position.y < -m \
				or car.position.x > _area_size.x + m or car.position.y > _area_size.y + m:
			car.queue_free()
			_cars.remove_at(i)


func _spawn_residents(excluded: Array) -> void:
	var pool: Array = []
	for c: Dictionary in main.CHARACTERS:
		if String(c["id"]) not in excluded:
			pool.append(c)
	pool.shuffle()
	var count: int = mini(int(RESIDENTS_PER_AREA.get(main.current_area, DEFAULT_RESIDENTS)), pool.size())
	var wm: WalkMap = main.walk_map
	main.ensure_finder()
	for i in count:
		var spot := _random_walkable()
		if spot == Vector2.INF:
			continue
		var r := Resident.new()
		r.walk_map = wm
		r.finder = main._finder
		r.position = spot
		# Variação de tom para não parecer clone do personagem jogável.
		var tint: Color = [Color(1, 1, 1), Color(0.92, 0.97, 1.05), Color(1.05, 0.98, 0.9), Color(0.95, 1.02, 0.95)][i % 4]
		r.modulate = tint
		main._world.add_child(r)
		r.set_sheet(String(pool[i]["sheet"]))
		r.set_stairs(main.areas[main.current_area].get("stairs", []))
		_residents.append(r)


func _random_walkable() -> Vector2:
	var wm: WalkMap = main.walk_map
	for attempt in 60:
		var p := Vector2(randf_range(30.0, _area_size.x - 30.0), randf_range(30.0, _area_size.y - 30.0))
		if main._player != null and p.distance_to(main._player.position) < 120.0:
			continue
		if wm.is_footprint_walkable(p, Walker.FOOT_HALF):
			return p
	return Vector2.INF


func _spawn_glows(area: Dictionary) -> void:
	if _glow_texture == null:
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.85, 0.55, 0.85))
		g.set_color(1, Color(1.0, 0.85, 0.55, 0.0))
		g.add_point(0.4, Color(1.0, 0.85, 0.55, 0.35))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 192
		tex.height = 192
		_glow_texture = tex
	var spots: Array[Vector2] = []
	for e: Dictionary in area.get("exits", []):
		var r: Array = e["rect"]
		spots.append(Vector2(float(r[0]) + float(r[2]) / 2.0, float(r[1]) + float(r[3]) / 2.0))
	for key: String in (area.get("spawns", {}) as Dictionary):
		var sp: Array = area["spawns"][key]
		spots.append(Vector2(float(sp[0]), float(sp[1])))
	for p: Vector2 in spots:
		var s := Sprite2D.new()
		s.texture = _glow_texture
		s.position = p + Vector2(0, -18)
		s.z_index = 45
		s.modulate.a = 0.0
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		s.material = mat
		main._world.add_child(s)
		_glows.append(s)


## Faixas de carro no leito das ruas de cada tela (polilinhas seguindo o
## traçado real das vias internas). Explícitas porque a máscara de passeio
## agora inclui rua + calçada — derivar das saídas jogaria carro na calçada.
const LANES := {
	"oeste": [
		[Vector2(1780, 250), Vector2(1400, 520), Vector2(1050, 850), Vector2(760, 1150), Vector2(620, 1400), Vector2(590, 1700)],
	],
	"fundos": [
		[Vector2(530, -70), Vector2(650, 350), Vector2(950, 700), Vector2(1350, 1040), Vector2(1700, 1130), Vector2(2630, 1130)],
	],
	"direita": [
		[Vector2(1966, -70), Vector2(1750, 300), Vector2(1400, 650), Vector2(1000, 1050), Vector2(850, 1250), Vector2(500, 1330), Vector2(-70, 1330)],
	],
	"estacionamento": [
		[Vector2(618, -70), Vector2(520, 180), Vector2(350, 330), Vector2(180, 360), Vector2(-70, 360)],
		[Vector2(945, 1030), Vector2(700, 1400), Vector2(350, 1800), Vector2(80, 1980), Vector2(-70, 1960)],
		[Vector2(800, 880), Vector2(1200, 872), Vector2(1734, 862)],
	],
}


func _compute_lanes(_area: Dictionary) -> Array[Dictionary]:
	var lanes: Array[Dictionary] = []
	for pts: Array in LANES.get(String(main.current_area), []):
		lanes.append({"points": pts})
	return lanes


func _spawn_car() -> void:
	var lane: Dictionary = _lanes[randi() % _lanes.size()]
	var pts: Array = (lane["points"] as Array).duplicate()
	if randf() < 0.5:
		pts.reverse()
	var path: Array[Vector2] = []
	for p: Vector2 in pts:
		path.append(p)
	var dir := (path[1] - path[0]).normalized()
	# Mão de direção: desloca a faixa inteira para a direita do sentido inicial.
	var offset := Vector2(-dir.y, dir.x) * 15.0
	for i in path.size():
		path[i] += offset
	var car := StreetCar.new()
	car.body_color = CAR_COLORS[randi() % CAR_COLORS.size()]
	car.speed = randf_range(85.0, 130.0)
	car.path = path
	car.velocity = dir * car.speed
	car.position = path[0]
	car.z_index = 5
	main._world.add_child(car)
	_cars.append(car)
