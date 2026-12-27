class_name LivingWorld
extends Node
## Mundo vivo: moradores passeando e brilho de postes à noite.
## Sem carros em movimento (pedido de Guilherme); só os estacionados do cenário.
## Tudo é cenário — nada aqui causa dano, bloqueia tiros ou coleta itens.

const RESIDENTS_PER_AREA := {"condominio": 4, "estacionamento": 2}
const DEFAULT_RESIDENTS := 3

var main: Node
var _residents: Array[Resident] = []
var _glows: Array[Sprite2D] = []
var _area_size := Vector2.ZERO
var _glow_texture: Texture2D


## Recria moradores e brilhos para a tela atual.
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


func clear() -> void:
	for arr: Array in [_residents, _glows]:
		for n: Node in arr:
			if is_instance_valid(n):
				n.queue_free()
		arr.clear()


func resident_count() -> int:
	return _residents.size()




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
