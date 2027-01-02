extends Control
## Anima Village: caminhada livre pelo condomínio em pixel art.

const AREAS_PATH := "res://assets/game/areas.json"
const START_AREA := "condominio"
const START_SPAWN := "inicio"
const CHARACTERS := [
	{"id": "sophia", "name": "Sophia", "sheet": "res://assets/game/sophia.png", "sheet_hd": "res://assets/game/sophia_hd.png"},
	{"id": "luiza", "name": "Luiza", "sheet": "res://assets/game/luiza.png", "sheet_hd": "res://assets/game/luiza_hd.png"},
	{"id": "antonio", "name": "Antônio", "sheet": "res://assets/game/antonio.png", "sheet_hd": "res://assets/game/antonio_hd.png"},
	{"id": "gabriel", "name": "Gabriel", "sheet": "res://assets/game/gabriel.png", "sheet_hd": "res://assets/game/gabriel_hd.png"},
	{"id": "vini", "name": "Vini", "sheet": "res://assets/game/vini.png", "sheet_hd": "res://assets/game/vini_hd.png"},
	{"id": "guilherme", "name": "Guilherme", "sheet": "res://assets/game/guilherme.png", "sheet_hd": "res://assets/game/guilherme_hd.png"},
]
const ZOOM_MIN := 1.25
## Visão inicial mais próxima do personagem (pedido do Guilherme); o jogador
## ainda pode afastar até ZOOM_MIN e aproximar até ZOOM_MAX.
const ZOOM_DEFAULT := 1.95
const ZOOM_MAX := 4.0
## Trocar Arma e Atirar usam o mesmo retângulo no toque.
const TOUCH_ACTION_SIZE := Vector2(124, 104)
const ACCENT := Color("e9a15b")
const PANEL_BG := Color(0.07, 0.09, 0.08, 0.88)

var walk_map := WalkMap.new()
var _viewport_container: SubViewportContainer
var _sub_viewport: SubViewport
var _world: Node2D
var _player: Walker
var _camera: Camera2D
var _paths_overlay: Sprite2D
var _title_screen: Control
var _pause_screen: Control
var _hud: Control
var _hint_label: Label
var _start_button: Button
var _resume_button: Button
var _playing := false
var _paused := false
var _target_zoom := ZOOM_DEFAULT
var distance_walked := 0.0
var _towers: Array[Dictionary] = []
var areas: Dictionary = {}
var current_area := ""
var _ground: Node2D
var _area_nodes: Array[Node] = []
var _fade: ColorRect
var _area_banner: Label
var _area_banner_tween: Tween
var _transitioning := false

## Andares acima do nível da rua (o Térreo fica 2 andares acima das ruas e do estacionamento).
const FLOORS := {"condominio": 2}
var _area_label: Label
var character := "sophia"
var _character_buttons: Dictionary = {}
var _char_grid: GridContainer
var _char_block: VBoxContainer
var _title_rules: Label
var _phase_box: VBoxContainer
var _phase_heading: Label
var _phase_buttons: Array[Button] = []
var _char_previews: Array[TextureRect] = []
var touch_mode := false
var _joystick: TouchJoystick
var _touch_layer: Control
var _touch_buttons: Dictionary = {}
var _wrap_labels: Array[Label] = []
var _panels: Array[PanelContainer] = []
var _controls_label: Label
var _finder := PathFinder.new()
var _finder_area := ""
var move_path := PackedVector2Array()
## Rota do clique duplo: segue correndo.
var move_running := false
var _path_i := 0
var _stuck_t := 0.0
var _marker: Node2D
var _minimap: Minimap
var _map_screen: MapScreen
## Minimapa escondido por padrão; o botão Mapa mostra/esconde e a escolha fica salva.
var _minimap_shown := false
var _minimap_button: TouchButton
const MINIMAP_BUTTON_SIZE := Vector2(140, 56)
## Dica temporária: onde a personagem está e um conselho, por cerca de 3 segundos.
var _tip_panel: Panel
var _tip_where: Label
var _tip_body: Label
var _tip_left := 0.0
var _tip_wait := 0.0
var _tip_last := -1
var _swap_buttons: Dictionary = {}
var adventure: Adventure
var _floor_img: Image
## Coop online: cada um no seu celular, sala com código (host simula o mundo).
var coop := false
var online_mode := false
var coop_client: CoopClient
var _coop_toggle: Button
var _scores_button: Button
var _char_heading: Label
var _ring1: Line2D
var _remotes: Dictionary = {}
var _room_screen: Control
var _room_status: Label
var _room_players_label: Label
var _room_code_input: LineEdit
var _room_start_button: Button
var _room_share_button: Button
var _state_timer := 0.0
var _world_timer := 0.0
var _pending_room_code := ""
const REMOTE_COLORS := [Color("4ab8e8"), Color("7ae88a"), Color("e88ad8")]
var living: LivingWorld
var score_client: ScoreClient
var _scores_screen: Control
var _scores_online_label: Label
var _scores_local_label: Label


func _ready() -> void:
	# O clique no chão tem de chegar em _unhandled_input. Com o filtro padrão
	# (STOP) o Control raiz consome o mouse no GUI e o personagem não anda.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_actions()
	areas = JSON.parse_string(FileAccess.get_file_as_string(AREAS_PATH))
	living = LivingWorld.new()
	living.main = self
	add_child(living)
	score_client = ScoreClient.new()
	add_child(score_client)
	score_client.scores_loaded.connect(_on_scores_loaded)
	score_client.scores_failed.connect(_on_scores_failed)
	coop_client = CoopClient.new()
	add_child(coop_client)
	coop_client.room_created.connect(_on_room_created)
	coop_client.joined.connect(_on_coop_joined)
	coop_client.players_updated.connect(_on_coop_players)
	coop_client.game_started.connect(_on_coop_game_started)
	coop_client.message_received.connect(_on_coop_message)
	coop_client.error_message.connect(_on_coop_error)
	coop_client.disconnected.connect(_on_coop_disconnected)
	_pending_room_code = CoopClient.room_code_from_url()
	_build_world()
	touch_mode = DisplayServer.is_touchscreen_available()
	_build_ui()
	_build_touch_ui()
	adventure = Adventure.new()
	adventure.main = self
	add_child(adventure)
	get_tree().root.size_changed.connect(_relayout)
	_relayout()
	_show_title()


func _ensure_actions() -> void:
	var extra := {"shoot": [KEY_SPACE, KEY_F], "run": [KEY_SHIFT], "toggle_paths": [KEY_M], "zoom_in": [KEY_EQUAL, KEY_KP_ADD], "zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT]}
	for action: String in extra:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for key: int in extra[action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = key
				InputMap.action_add_event(action, ev)


func _build_world() -> void:
	_viewport_container = SubViewportContainer.new()
	_viewport_container.stretch = true
	_viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_viewport_container)
	_sub_viewport = SubViewport.new()
	_sub_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_sub_viewport.snap_2d_transforms_to_pixel = true
	_viewport_container.add_child(_sub_viewport)

	_world = Node2D.new()
	_sub_viewport.add_child(_world)

	_ground = Node2D.new()
	_ground.z_index = -10
	_world.add_child(_ground)
	_world.y_sort_enabled = true

	_player = Walker.new()
	_player.walk_map = walk_map
	_world.add_child(_player)
	_ring1 = _make_ring(Color("e9a15b"), "Você")
	_player.add_child(_ring1)
	_ring1.visible = false

	_camera = Camera2D.new()
	_camera.zoom = Vector2.ONE * ZOOM_DEFAULT
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 7.0
	_player.add_child(_camera)
	_camera.make_current()
	load_area(START_AREA, START_SPAWN)


func _make_ring(color: Color, text: String) -> Line2D:
	var ring := Line2D.new()
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(cos(a) * 10.0, sin(a) * 4.0))
	ring.points = pts
	ring.width = 2.0
	ring.default_color = color
	ring.z_index = 30
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.position = Vector2(-8, -40)
	ring.add_child(label)
	return ring


## Troca a tela atual: cenário, máscara de caminhos, torres e posição de chegada.
func load_area(id: String, spawn: String) -> void:
	var a: Dictionary = areas[id]
	if adventure != null:
		adventure.on_area_leaving()
	for n in _area_nodes:
		n.queue_free()
	_area_nodes.clear()
	_towers.clear()
	current_area = id
	var tex := load(String(a["bg"])) as Texture2D
	_floor_img = tex.get_image()
	if _floor_img != null and _floor_img.is_compressed():
		_floor_img.decompress()
	var bg := Sprite2D.new()
	bg.texture = tex
	bg.centered = false
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground.add_child(bg)
	_area_nodes.append(bg)
	walk_map.load_mask(String(a["walk"]))
	_player.set_stairs(a.get("stairs", []))
	var was_visible := _paths_overlay != null and _paths_overlay.visible
	_paths_overlay = Sprite2D.new()
	_paths_overlay.texture = _build_paths_texture()
	_paths_overlay.centered = false
	_paths_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_paths_overlay.scale = Vector2(WalkMap.CELL, WalkMap.CELL)
	_paths_overlay.visible = was_visible
	_ground.add_child(_paths_overlay)
	_area_nodes.append(_paths_overlay)
	if String(a.get("towers", "")) != "":
		_build_towers(String(a["towers"]))
	var size := tex.get_size()
	_build_exit_signs(a, size)
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = int(size.x)
	_camera.limit_bottom = int(size.y)
	var sp: Array = (a["spawns"] as Dictionary)[spawn]
	_player.position = walk_map.nearest_walkable(Vector2(float(sp[0]), float(sp[1])), Walker.FOOT_HALF)
	_camera.reset_smoothing()
	clear_move()
	if _minimap != null:
		var mm_path := String(a["walk"]).get_base_dir() + "/minimap.png"
		_minimap.set_area(load(mm_path) as Texture2D, size, a["exits"], String(a["title"]))
		_relayout()
	if _area_label != null:
		_area_label.text = area_hud_text(id)
	if _hint_label != null:
		_update_hint()
	if adventure != null:
		adventure.on_area_loaded()
	if living != null:
		var excluded: Array = [character]
		for rid: String in _remotes:
			excluded.append(String(_remotes[rid]["character"]))
		living.on_area_loaded(excluded)


## Garante o buscador de rotas da tela atual (clique para andar e escorpiões).
func ensure_finder() -> void:
	if _finder_area != current_area:
		_finder.build(walk_map)
		_finder_area = current_area


## Placa no chão de cada saída: seta para fora e o nome da tela seguinte.
func _build_exit_signs(a: Dictionary, size: Vector2) -> void:
	for e: Dictionary in a["exits"]:
		var r: Array = e["rect"]
		var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
		if e.has("elevator"):
			_build_elevator_marker(e, rect, size)
			continue
		var c := rect.get_center()
		var dir := Vector2.LEFT
		if e.has("dir"):
			var d: Array = e["dir"]
			dir = Vector2(float(d[0]), float(d[1])).normalized()
		elif rect.position.x <= 1.0:
			dir = Vector2.LEFT
		elif rect.end.x >= size.x - 1.0:
			dir = Vector2.RIGHT
		elif rect.position.y <= 1.0:
			dir = Vector2.UP
		elif rect.end.y >= size.y - 1.0:
			dir = Vector2.DOWN
		var sign := Node2D.new()
		sign.position = c - dir * 22.0
		sign.z_index = 30
		var arrow := Polygon2D.new()
		arrow.polygon = PackedVector2Array([Vector2(14, 0), Vector2(-6, -11), Vector2(-2, 0), Vector2(-6, 11)])
		arrow.rotation = dir.angle()
		arrow.color = Color(1.0, 0.86, 0.35, 0.95)
		var outline := Line2D.new()
		outline.points = arrow.polygon
		outline.add_point(arrow.polygon[0])
		outline.width = 1.5
		outline.default_color = Color(0.15, 0.1, 0.05, 0.9)
		outline.rotation = arrow.rotation
		sign.add_child(arrow)
		sign.add_child(outline)
		var lbl := Label.new()
		lbl.text = String((areas[String(e["to"])] as Dictionary)["title"])
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color("fff1c9"))
		lbl.add_theme_constant_override("outline_size", 5)
		lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.size = Vector2(170, 20)
		lbl.position = Vector2(-85, 14) if dir.y >= 0.0 else Vector2(-85, -34)
		if abs(dir.y) < 0.5:
			lbl.position = Vector2(-85, -32)
		# Mantém o texto dentro do mapa nas saídas de borda.
		lbl.position.x = clampf(lbl.position.x, 4.0 - sign.position.x, size.x - 4.0 - sign.position.x - lbl.size.x)
		lbl.position.y = clampf(lbl.position.y, 4.0 - sign.position.y, size.y - 24.0 - sign.position.y)
		sign.add_child(lbl)
		_ground.add_child(sign)
		_area_nodes.append(sign)
		var tw := sign.create_tween().set_loops()
		tw.tween_property(arrow, "position", dir * 6.0, 0.5).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(outline, "position", dir * 6.0, 0.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(arrow, "position", Vector2.ZERO, 0.5).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(outline, "position", Vector2.ZERO, 0.5).set_trans(Tween.TRANS_SINE)


## Marcador de elevador: brilho pulsante no local e o nome do destino.
func _build_elevator_marker(e: Dictionary, rect: Rect2, size: Vector2) -> void:
	var node := Node2D.new()
	node.position = rect.get_center()
	node.z_index = 30
	var radius := maxf(rect.size.x, rect.size.y) * 0.9 + 14.0
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.97, 0.78, 0.85), Color(0.75, 0.93, 1.0, 0.35), Color(0.75, 0.93, 1.0, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var glow := Sprite2D.new()
	glow.texture = tex
	glow.scale = Vector2.ONE * (radius * 2.0 / 128.0)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat
	node.add_child(glow)
	var lbl := Label.new()
	var dest := String((areas[String(e["to"])] as Dictionary)["title"])
	lbl.text = "Elevador %s" % dest
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.97, 0.85))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.size = Vector2(190, 22)
	lbl.position = Vector2(-95, -radius - 22)
	lbl.position.x = clampf(lbl.position.x, 4.0 - node.position.x, size.x - 4.0 - node.position.x - lbl.size.x)
	lbl.position.y = clampf(lbl.position.y, 4.0 - node.position.y, size.y - 24.0 - node.position.y)
	node.add_child(lbl)
	_ground.add_child(node)
	_area_nodes.append(node)
	var base := glow.scale
	var tw := node.create_tween().set_loops()
	tw.tween_property(glow, "scale", base * 1.18, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(glow, "scale", base * 0.9, 0.8).set_trans(Tween.TRANS_SINE)


## Saída em que o personagem está pisando, se houver.
func exit_at(p: Vector2) -> Dictionary:
	for e: Dictionary in (areas[current_area] as Dictionary)["exits"]:
		var r: Array = e["rect"]
		if Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])).has_point(p):
			return e
	return {}


func floor_of(id: String) -> int:
	return int(FLOORS.get(id, 0))


## Título da tela com a indicação de andar, usado no painel superior.
func area_hud_text(id: String) -> String:
	var title := String((areas[id] as Dictionary)["title"])
	var f := floor_of(id)
	if f > 0:
		return "%s · %d andares acima da rua" % [title, f]
	return "%s · nível da rua" % title


func _go_through(e: Dictionary, animate: bool = true) -> void:
	if not animate:
		load_area(String(e["to"]), String(e["spawn"]))
		return
	_transitioning = true
	var delta := floor_of(String(e["to"])) - floor_of(current_area)
	var tw := create_tween()
	if delta != 0:
		# Escada entre o Térreo e a rua: escurece mais devagar e avisa quantos andares.
		var word := "Descendo" if delta < 0 else "Subindo"
		if e.has("elevator"):
			word = "Elevador descendo" if delta < 0 else "Elevador subindo"
		var n := absi(delta)
		tw.tween_property(_fade, "color:a", 1.0, 0.45)
		tw.tween_callback(func() -> void:
			if _area_banner_tween != null:
				_area_banner_tween.kill()
			_area_banner.text = "%s %s…" % [word, "dois andares" if n == 2 else "%d andares" % n]
			_area_banner.modulate.a = 1.0
			_area_banner.visible = true)
		tw.tween_interval(0.7)
		tw.tween_callback(func() -> void:
			load_area(String(e["to"]), String(e["spawn"]))
			_show_banner(String((areas[current_area] as Dictionary)["title"])))
		tw.tween_property(_fade, "color:a", 0.0, 0.55)
	else:
		tw.tween_property(_fade, "color:a", 1.0, 0.22)
		tw.tween_callback(func() -> void:
			load_area(String(e["to"]), String(e["spawn"]))
			_show_banner(String((areas[current_area] as Dictionary)["title"])))
		tw.tween_property(_fade, "color:a", 0.0, 0.28)
	tw.tween_callback(func() -> void: _transitioning = false)


func _show_banner(text: String, hold: float = 1.6) -> void:
	_area_banner.text = text
	_area_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_area_banner.offset_left = 28
	_area_banner.offset_right = -28
	_area_banner.offset_top = 84
	_area_banner.offset_bottom = 150
	# Texto longo (início de nível) menor, para caber em 2 linhas sem
	# sobrepor o HUD nem o toast (que começa em 156).
	_area_banner.add_theme_font_size_override("font_size", 24 if text.length() > 42 else 34)
	if _area_banner_tween != null:
		_area_banner_tween.kill()
	_area_banner.modulate.a = 1.0
	_area_banner.visible = true
	_area_banner_tween = create_tween()
	_area_banner_tween.tween_interval(hold)
	_area_banner_tween.tween_property(_area_banner, "modulate:a", 0.0, 0.6)


## Piso sob o pé, lido do cenário: grama, bege, terracota ou outro.
func floor_kind(p: Vector2) -> String:
	if _floor_img == null:
		return "outro"
	var x := clampi(int(p.x), 0, _floor_img.get_width() - 1)
	var y := clampi(int(p.y), 0, _floor_img.get_height() - 1)
	return classify_floor(_floor_img.get_pixel(x, y))


static func classify_floor(c: Color) -> String:
	var r := c.r
	var g := c.g
	var b := c.b
	if g > r + 0.08 and g > b + 0.05 and g > 0.22:
		return "grama"
	if r > 0.45 and g > 0.28 and r >= g - 0.02 and g >= b and (r - b) > 0.12 and (r - b) < 0.72 and b < r * 0.85:
		if r > 0.9 and g > 0.9 and b > 0.85:
			return "outro"
		if r > 0.82 and g > 0.70 and (r - g) < 0.22:
			return "bege"
		return "terracota"
	return "outro"


func _build_towers(path: String) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_ARRAY:
		push_error("towers.json inválido")
		return
	for t: Dictionary in data:
		var tex := load(path.get_base_dir() + "/" + String(t["file"])) as Texture2D
		var holder := Node2D.new()
		holder.position = Vector2(0, float(t["sort_y"]))
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.position = Vector2(float(t["x"]), float(t["y"]) - float(t["sort_y"]))
		holder.add_child(sprite)
		_world.add_child(holder)
		_area_nodes.append(holder)
		var img := tex.get_image()
		if img != null and img.is_compressed():
			img.decompress()
		_towers.append({"origin": Vector2(float(t["x"]), float(t["y"])), "sort_y": float(t["sort_y"]), "image": img})


## Verdadeiro se alguma torre à frente cobre o corpo do personagem.
func is_occluded(feet: Vector2) -> bool:
	for t: Dictionary in _towers:
		if feet.y >= float(t["sort_y"]):
			continue
		var img: Image = t["image"]
		if img == null:
			continue
		for probe: Vector2 in [Vector2(0, -6), Vector2(0, -18), Vector2(0, -30)]:
			var local := feet + probe - (t["origin"] as Vector2)
			if local.x >= 0 and local.y >= 0 and local.x < img.get_width() and local.y < img.get_height():
				if img.get_pixel(int(local.x), int(local.y)).a > 0.5:
					return true
	return false


func _build_paths_texture() -> ImageTexture:
	var img := Image.create(walk_map.width, walk_map.height, false, Image.FORMAT_RGBA8)
	for y in walk_map.height:
		for x in walk_map.width:
			if walk_map.is_cell_walkable(x, y):
				img.set_pixel(x, y, Color(1.0, 0.92, 0.35, 0.38))
			else:
				img.set_pixel(x, y, Color(0.05, 0.0, 0.1, 0.32))
	return ImageTexture.create_from_image(img)


func _panel_style(radius: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = ACCENT
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(28)
	return sb


func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(280, 52)
	b.add_theme_font_size_override("font_size", 22)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("2b3a2c")
	normal.border_color = ACCENT
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("4a6243")
	var focus := hover.duplicate() as StyleBoxFlat
	focus.border_color = Color("fff1c9")
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_color_override("font_color", Color("fff1c9"))
	return b


func _centered_panel() -> Array:
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)
	_panels.append(panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	add_child(screen)
	return [screen, box]


func _label(text: String, size: int, color: Color = Color("fff1c9")) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wrap_labels.append(l)
	return l


func _build_ui() -> void:
	# HUD
	_hud = MarginContainer.new()
	_hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_hud.add_theme_constant_override("margin_left", 16)
	_hud.add_theme_constant_override("margin_top", 14)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	var hud_panel := PanelContainer.new()
	var hs := _panel_style(10)
	hs.set_content_margin_all(12)
	hs.set_border_width_all(2)
	hud_panel.add_theme_stylebox_override("panel", hs)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(hud_panel)
	_hint_label = _label("", 16)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_wrap_labels.erase(_hint_label)
	var hud_box := VBoxContainer.new()
	hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_child(hud_box)
	_area_label = _label(area_hud_text(current_area), 18, ACCENT)
	_area_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_area_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_wrap_labels.erase(_area_label)
	hud_box.add_child(_area_label)
	hud_box.add_child(_hint_label)
	_update_hint()

	_area_banner = _label("", 34, Color("fff1c9"))
	_wrap_labels.erase(_area_banner)
	_area_banner.autowrap_mode = TextServer.AUTOWRAP_OFF
	_area_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_area_banner.offset_top = 90
	_area_banner.add_theme_constant_override("outline_size", 8)
	_area_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_area_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_area_banner.visible = false
	_area_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_area_banner)

	# Título
	var t := _centered_panel()
	_title_screen = t[0]
	var tbox: VBoxContainer = t[1]
	tbox.add_child(_label("ANIMA VILLAGE", 56, ACCENT))
	tbox.add_child(_label("Junte as moedas, resgate os gatos perdidos e entregue as encomendas na torre certa para passar de nível.", 20))
	tbox.add_child(_label("Armas: Nerf (dardos), Super Soaker (molha e deixa lento) e Espalhadora (cinco dardos em leque).", 16, Color("cfd8c4")))
	_title_rules = _label("Em cada nível: moedas, gatos para resgatar e encomendas para entregar na torre do balão (uma por vez). Nível 1 · dia fácil: escorpiões e o Nerf. Nível 2 · noite: a lanterna ilumina pouco e entra a Espalhadora. Nível 3 · chuva de dia: poças deixam 30% mais lento, o chão bege e terracota escorrega (a grama não), dardos molhados perdem alcance, e sob a marquise ou a torre coberta não chove (+5% de vida). Uma capa de chuva. Nível 4 · noite de chuva: escorpiões saem dos ralos — tampe os bueiros. O relâmpago revela os escorpiões e o raio cai no círculo. A escada oeste leva às ruas.", 15, Color("cfd8c4"))
	tbox.add_child(_title_rules)
	_controls_label = _label("", 15, Color("cfd8c4"))
	tbox.add_child(_controls_label)
	_char_block = VBoxContainer.new()
	_char_block.add_theme_constant_override("separation", 16)
	tbox.add_child(_char_block)
	_char_heading = _label("Escolha com quem jogar:", 20, ACCENT)
	_char_block.add_child(_char_heading)
	var coop_row := HBoxContainer.new()
	coop_row.alignment = BoxContainer.ALIGNMENT_CENTER
	coop_row.add_theme_constant_override("separation", 18)
	_char_block.add_child(coop_row)
	# Mesmo estilo dos demais botões; toggle aceso mostra o modo com amigos ativo.
	_coop_toggle = _make_button("Jogar com amigos (online)")
	_coop_toggle.toggle_mode = true
	_coop_toggle.custom_minimum_size = Vector2(330, 52)
	_coop_toggle.add_theme_font_size_override("font_size", 20)
	var coop_active := StyleBoxFlat.new()
	coop_active.bg_color = Color("8a5a2b")
	coop_active.border_color = Color("fff1c9")
	coop_active.set_border_width_all(3)
	coop_active.set_corner_radius_all(8)
	_coop_toggle.add_theme_stylebox_override("pressed", coop_active)
	_coop_toggle.add_theme_color_override("font_pressed_color", Color("ffffff"))
	_coop_toggle.toggled.connect(_on_coop_toggled)
	coop_row.add_child(_coop_toggle)
	_scores_button = _make_button("Recordes")
	_scores_button.custom_minimum_size = Vector2(170, 52)
	_scores_button.pressed.connect(_open_scores)
	coop_row.add_child(_scores_button)
	var row := GridContainer.new()
	row.columns = 3
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 10)
	var grid_center := CenterContainer.new()
	grid_center.add_child(row)
	_char_block.add_child(grid_center)
	_char_grid = row
	for c: Dictionary in CHARACTERS:
		var card := VBoxContainer.new()
		card.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_theme_constant_override("separation", 8)
		row.add_child(card)
		var prev := TextureRect.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = load(String(c["sheet_hd"])) as Texture2D
		atlas.region = Rect2(0, 0, Walker.HD_FRAME_W, Walker.HD_FRAME_H)
		prev.texture = atlas
		prev.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		prev.custom_minimum_size = Vector2(Walker.HD_FRAME_W, Walker.HD_FRAME_H)
		card.add_child(prev)
		_char_previews.append(prev)
		var b := _make_button(String(c["name"]))
		b.custom_minimum_size = Vector2(140, 46)
		var cid := String(c["id"])
		b.pressed.connect(_on_title_character.bind(cid))
		card.add_child(b)
		_character_buttons[cid] = b
	_start_button = _character_buttons["sophia"]
	_build_phase_picker(tbox)

	# Pausa
	var p := _centered_panel()
	_pause_screen = p[0]
	var pbox: VBoxContainer = p[1]
	pbox.add_child(_label("Pausado", 40, ACCENT))
	_resume_button = _make_button("Continuar")
	_resume_button.pressed.connect(_resume)
	pbox.add_child(_resume_button)
	pbox.add_child(_label("Trocar de personagem (o nível continua):", 18, Color("cfd8c4")))
	var swap := GridContainer.new()
	swap.columns = 3
	swap.add_theme_constant_override("h_separation", 8)
	swap.add_theme_constant_override("v_separation", 8)
	var swap_center := CenterContainer.new()
	swap_center.add_child(swap)
	pbox.add_child(swap_center)
	for c: Dictionary in CHARACTERS:
		var sb := _make_button(String(c["name"]))
		sb.custom_minimum_size = Vector2(120, 40)
		var sid := String(c["id"])
		sb.pressed.connect(func() -> void: swap_character(sid))
		swap.add_child(sb)
		_swap_buttons[sid] = sb
	var restart := _make_button("Voltar ao início da fase")
	restart.pressed.connect(restart_phase)
	pbox.add_child(restart)
	var to_menu := _make_button("Menu inicial")
	to_menu.pressed.connect(_back_to_title)
	pbox.add_child(to_menu)

	_build_scores_screen()
	_build_room_screen()

	_minimap_shown = SaveStore.get_minimap_visible()
	_minimap = Minimap.new()
	_minimap.open_requested.connect(open_map)
	add_child(_minimap)
	# Botão Mapa fora da camada touch: precisa funcionar também no desktop.
	_minimap_button = TouchButton.new("", MINIMAP_BUTTON_SIZE)
	_minimap_button.font_size = 18
	_minimap_button.tapped.connect(_toggle_minimap)
	add_child(_minimap_button)
	_update_minimap_button()
	_build_tip_panel()
	_map_screen = MapScreen.new()
	_map_screen.main = self
	_map_screen.closed.connect(_on_map_closed)
	add_child(_map_screen)
	var a0: Dictionary = areas[current_area]
	_minimap.set_area(load(String(a0["walk"]).get_base_dir() + "/minimap.png") as Texture2D,
		(load(String(a0["bg"])) as Texture2D).get_size(), a0["exits"], String(a0["title"]))
	_marker = Node2D.new()
	_marker.z_index = 40
	_marker.visible = false
	_marker.set_script(load("res://scripts/vila/move_marker.gd"))
	_world.add_child(_marker)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	if _area_banner != null:
		move_child(_area_banner, get_child_count() - 1)


func _build_scores_screen() -> void:
	var sc: Array = _centered_panel()
	_scores_screen = sc[0]
	var box: VBoxContainer = sc[1]
	box.add_child(_label("Recordes", 40, ACCENT))
	box.add_child(_label("Placar online", 20, ACCENT))
	_scores_online_label = _label("Carregando…", 16)
	box.add_child(_scores_online_label)
	box.add_child(_label("Neste aparelho", 20, ACCENT))
	_scores_local_label = _label("—", 16)
	box.add_child(_scores_local_label)
	var share_btn := _make_button("Compartilhar recorde")
	share_btn.pressed.connect(_share_best_record)
	box.add_child(share_btn)
	var back := _make_button("Voltar")
	back.pressed.connect(func() -> void: _scores_screen.visible = false)
	box.add_child(back)
	_scores_screen.visible = false


func _open_scores() -> void:
	_scores_screen.visible = true
	_scores_online_label.text = "Carregando placar online…"
	var store := get_node_or_null(^"/root/SaveStore")
	var rows: Array = store.get_leaderboard() if store != null else []
	if rows.is_empty():
		_scores_local_label.text = "Nenhuma partida registrada ainda. Jogue e faça seu recorde!"
	else:
		var lines: Array[String] = []
		for i in mini(rows.size(), 5):
			var r: Dictionary = rows[i]
			lines.append("%d. %s — %d pontos (nível %d)" % [i + 1, String(r.get("name", "?")), int(r.get("score", 0)), int(r.get("stage", 1))])
		_scores_local_label.text = "\n".join(lines)
	score_client.fetch_scores(10)


func _on_scores_loaded(rows: Array) -> void:
	if rows.is_empty():
		_scores_online_label.text = "Ninguém no placar ainda — seja o primeiro!"
		return
	var lines: Array[String] = []
	for i in mini(rows.size(), 10):
		var r: Dictionary = rows[i]
		var coop_mark := " (coop)" if bool(r.get("coop", false)) else ""
		lines.append("%d. %s — %d pontos (nível %d)%s" % [i + 1, String(r.get("name", "?")), int(r.get("score", 0)), int(r.get("stage", 1)), coop_mark])
	_scores_online_label.text = "\n".join(lines)


func _on_scores_failed(message: String) -> void:
	_scores_online_label.text = message + " O placar deste aparelho continua valendo."


func _share_best_record() -> void:
	var store := get_node_or_null(^"/root/SaveStore")
	var rows: Array = store.get_leaderboard() if store != null else []
	if rows.is_empty():
		_scores_local_label.text = "Jogue uma partida primeiro para ter um recorde para compartilhar."
		return
	var best: Dictionary = rows[0]
	ScoreClient.share_record(int(best.get("score", 0)), int(best.get("stage", 1)), _character_name(character))


func _on_coop_toggled(on: bool) -> void:
	online_mode = on
	_coop_toggle.text = "Jogar com amigos (online) - ativo" if on else "Jogar com amigos (online)"
	_char_heading.text = "Jogar com amigos: escolha seu personagem" if on else "Escolha com quem jogar:"
	_update_hint()


# ---------------------------------------------------------------- coop online (salas)

func _build_room_screen() -> void:
	var sc: Array = _centered_panel()
	_room_screen = sc[0]
	var box: VBoxContainer = sc[1]
	box.add_child(_label("Jogar com amigos", 40, ACCENT))
	box.add_child(_label("Crie uma sala e mande o código (ou o link) para até 3 amigos entrarem, cada um no seu celular.", 16, Color("cfd8c4")))
	var create_btn := _make_button("Criar sala")
	create_btn.pressed.connect(_create_room)
	box.add_child(create_btn)
	box.add_child(_label("— ou entre com um código —", 15, Color("cfd8c4")))
	_room_code_input = LineEdit.new()
	_room_code_input.placeholder_text = "Código da sala (ex.: ABC234)"
	_room_code_input.max_length = 6
	_room_code_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_code_input.add_theme_font_size_override("font_size", 22)
	_room_code_input.custom_minimum_size = Vector2(280, 48)
	box.add_child(_room_code_input)
	var join_btn := _make_button("Entrar na sala")
	join_btn.pressed.connect(_join_room_from_input)
	box.add_child(join_btn)
	_room_status = _label("", 16, ACCENT)
	box.add_child(_room_status)
	_room_players_label = _label("", 16)
	box.add_child(_room_players_label)
	_room_share_button = _make_button("Compartilhar convite")
	_room_share_button.visible = false
	_room_share_button.pressed.connect(_share_room_invite)
	box.add_child(_room_share_button)
	_room_start_button = _make_button("Iniciar partida (nível 1)")
	_room_start_button.visible = false
	_room_start_button.pressed.connect(func() -> void: coop_client.start_game(0))
	box.add_child(_room_start_button)
	var back := _make_button("Voltar")
	back.pressed.connect(_leave_room)
	box.add_child(back)
	_room_screen.visible = false


func _open_room_screen() -> void:
	_room_screen.visible = true
	if _pending_room_code != "":
		_room_code_input.text = _pending_room_code
		_room_status.text = "Você foi convidado para a sala %s. Toque em Entrar na sala!" % _pending_room_code
	else:
		_room_status.text = "Jogando com %s. Crie uma sala ou entre com um código." % _character_name(character)


func _create_room() -> void:
	_room_status.text = "Criando sala…"
	coop_client.create_room(_character_name(character), character)


func _join_room_from_input() -> void:
	var code := _room_code_input.text.strip_edges().to_upper()
	if code.length() < 4:
		_room_status.text = "Digite o código da sala que seu amigo mandou."
		return
	_room_status.text = "Entrando na sala %s…" % code
	coop_client.join_room(code, _character_name(character), character)


func _leave_room() -> void:
	coop_client.leave()
	coop = false
	_room_screen.visible = false
	_room_start_button.visible = false
	_room_share_button.visible = false
	_room_players_label.text = ""


func _share_room_invite() -> void:
	var link := "https://animavillage.softwareforge.com.br/?sala=" + coop_client.room_code
	var text := "Vem jogar Anima Village comigo! Entre na sala %s: %s" % [coop_client.room_code, link]
	if OS.has_feature("web"):
		var js := "(function(){var text=" + JSON.stringify(text) + ";var url=" + JSON.stringify(link) \
			+ ";if(navigator.share){navigator.share({title:'Anima Village',text:text,url:url}).catch(function(){});}" \
			+ "else{if(navigator.clipboard){navigator.clipboard.writeText(text).catch(function(){});}" \
			+ "window.open('https://wa.me/?text='+encodeURIComponent(text),'_blank');}})()"
		JavaScriptBridge.eval(js)
	else:
		DisplayServer.clipboard_set(text)
		OS.shell_open("https://wa.me/?text=" + text.uri_encode())


func _on_room_created(code: String) -> void:
	_room_status.text = "Sala %s criada! Compartilhe o convite e aguarde os amigos." % code


func _on_coop_joined(welcome: Dictionary) -> void:
	_refresh_room_ui()
	_sync_remote_avatars()
	if bool(welcome.get("started", false)):
		_on_coop_game_started(int(welcome.get("phase", 0)))


func _on_coop_players(_players: Array, _started: bool, _phase: int) -> void:
	_refresh_room_ui()
	_sync_remote_avatars()


func _refresh_room_ui() -> void:
	if _room_screen == null:
		return
	var lines: Array[String] = []
	for p: Dictionary in coop_client.players:
		var mark := " (anfitrião)" if bool(p.get("host", false)) else ""
		var me := " — você" if String(p.get("id", "")) == coop_client.my_id else ""
		lines.append("• %s%s%s" % [String(p.get("name", "?")), mark, me])
	_room_players_label.text = "Na sala %s:\n%s" % [coop_client.room_code, "\n".join(lines)] if not lines.is_empty() else ""
	_room_share_button.visible = coop_client.my_id != ""
	_room_start_button.visible = coop_client.is_host and not coop_client.started
	if coop_client.my_id != "" and not coop_client.is_host and not coop_client.started:
		_room_status.text = "Você entrou! Aguardando o anfitrião iniciar a partida…"
	elif coop_client.is_host and not coop_client.started:
		_room_status.text = "Sala %s: quando todos entrarem, toque em Iniciar partida." % coop_client.room_code


func _on_coop_game_started(phase_idx: int) -> void:
	_room_screen.visible = false
	coop = true
	_sync_remote_avatars()
	_start(character, phase_idx)


func _on_coop_error(message: String) -> void:
	if _room_screen != null and _room_screen.visible:
		_room_status.text = message
	elif adventure != null and _playing:
		adventure._show_toast(message, 2.6)


func _on_coop_disconnected() -> void:
	if _playing and coop:
		adventure._show_toast("Conexão com a sala encerrada. Você continua jogando sozinho.", 3.0)
	coop = false
	_clear_remotes()


func remote_walkers() -> Array:
	var out: Array = []
	for id: String in _remotes:
		var w: Walker = _remotes[id]["walker"]
		if is_instance_valid(w) and w.visible:
			out.append(w)
	return out


func _clear_remotes() -> void:
	for id: String in _remotes:
		var w: Walker = _remotes[id]["walker"]
		if is_instance_valid(w):
			w.queue_free()
	_remotes.clear()


func _sync_remote_avatars() -> void:
	var seen := {}
	for p: Dictionary in coop_client.players:
		var id := String(p.get("id", ""))
		if id == "" or id == coop_client.my_id:
			continue
		seen[id] = true
		if not _remotes.has(id):
			var w := Walker.new()
			w.walk_map = walk_map
			w.position = _player.position + Vector2(30, 0)
			w.visible = false
			_world.add_child(w)
			for c: Dictionary in CHARACTERS:
				if String(c["id"]) == String(p.get("character", "")):
					w.set_sheet(String(c["sheet"]))
			var color: Color = REMOTE_COLORS[_remotes.size() % REMOTE_COLORS.size()]
			w.add_child(_make_ring(color, String(p.get("name", "Amigo"))))
			_remotes[id] = {"walker": w, "character": String(p.get("character", "")),
				"name": String(p.get("name", "Amigo")), "area": "", "target": w.position,
				"facing": "down", "moving": false}
			adventure.attach_coop_light(w)
	for id: String in _remotes.keys():
		if not seen.has(id):
			(_remotes[id]["walker"] as Walker).queue_free()
			_remotes.erase(id)


func _on_coop_message(msg: Dictionary) -> void:
	var from_id := String(msg.get("from", ""))
	match String(msg.get("t", "")):
		"state":
			if _remotes.has(from_id):
				var r: Dictionary = _remotes[from_id]
				r["area"] = String(msg.get("area", ""))
				r["target"] = Vector2(float(msg.get("x", 0.0)), float(msg.get("y", 0.0)))
				r["facing"] = String(msg.get("facing", "down"))
				r["moving"] = bool(msg.get("moving", false))
		"world":
			if adventure != null and coop and not coop_client.is_host:
				adventure.apply_world_snapshot(msg)
		"shoot":
			if adventure != null and coop and coop_client.is_host and _remotes.has(from_id):
				adventure.shoot(Vector2(float(msg.get("tx", 0.0)), float(msg.get("ty", 0.0))),
					_remotes[from_id]["walker"])
		"collect":
			if adventure != null and coop and coop_client.is_host:
				adventure.host_collect(String(msg.get("area", "")),
					Vector2(float(msg.get("x", 0.0)), float(msg.get("y", 0.0))),
					String(msg.get("kind", "moeda")), from_id, msg)
		"event":
			if adventure != null and coop and not coop_client.is_host:
				adventure.apply_host_event(msg)


func _build_phase_picker(tbox: VBoxContainer) -> void:
	_phase_box = VBoxContainer.new()
	_phase_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_phase_box.add_theme_constant_override("separation", 12)
	_phase_box.visible = false
	tbox.add_child(_phase_box)
	_phase_heading = _label("Escolha a fase:", 20, ACCENT)
	_phase_box.add_child(_phase_heading)
	var previous: Button = null
	for i: int in Adventure.PHASES.size():
		var ph: Dictionary = Adventure.PHASES[i]
		var pb := _make_button(String(ph["name"]))
		pb.pressed.connect(_start_picked_phase.bind(i))
		_phase_box.add_child(pb)
		_phase_buttons.append(pb)
		if previous != null:
			previous.focus_neighbor_bottom = previous.get_path_to(pb)
			pb.focus_neighbor_top = pb.get_path_to(previous)
		previous = pb
	var back := _make_button("Voltar")
	back.pressed.connect(_close_phase_picker)
	_phase_box.add_child(back)
	if previous != null:
		previous.focus_neighbor_bottom = previous.get_path_to(back)
		back.focus_neighbor_top = back.get_path_to(previous)


func _phase_picker_open() -> bool:
	return _phase_box != null and _phase_box.visible and _title_screen != null and _title_screen.visible and not _playing


func _set_phase_picker(on: bool) -> void:
	if _phase_box == null:
		return
	_phase_box.visible = on
	if _char_block != null:
		_char_block.visible = not on
	if _title_rules != null:
		_title_rules.visible = not on
	if _controls_label != null:
		_controls_label.visible = not on


func _open_phase_picker() -> void:
	_phase_heading.text = "Escolha a fase — %s" % _character_name(character)
	_set_phase_picker(true)
	if not _phase_buttons.is_empty():
		_phase_buttons[0].call_deferred("grab_focus")


func _close_phase_picker() -> void:
	_set_phase_picker(false)
	var b: Button = _character_buttons.get(character) as Button
	if b != null:
		b.call_deferred("grab_focus")


func _on_title_character(cid: String) -> void:
	AudioDirector.unlock_audio()
	if online_mode:
		select_character(cid)
		_open_room_screen()
		return
	if cid == "sophia" or cid == "luiza":
		select_character(cid)
		_open_phase_picker()
		return
	_start(cid)


func _start_picked_phase(idx: int) -> void:
	AudioDirector.unlock_audio()
	_start(character, idx)


func _update_hint() -> void:
	var on := _paths_overlay != null and _paths_overlay.visible
	var paths := "ligado" if on else "desligado"
	if touch_mode:
		_hint_label.text = "Toque no chão para andar · no escorpião para atirar"
	else:
		_hint_label.text = "Clique no chão para andar · no escorpião para atirar · 1/2/3 ou Q: arma · Shift correr · M caminhos (%s)" % paths
	if _touch_buttons.has("paths"):
		var b: TouchButton = _touch_buttons["paths"]
		b.text = "Ocultar" if on else "Caminhos"
		b.queue_redraw()
	if _controls_label != null:
		if touch_mode:
			_controls_label.text = "No celular: toque no chão para ir até lá (dois toques: correr), ou toque num escorpião para atirar nele. Arraste na metade esquerda para andar com o direcional; os botões de ação ficam à direita. O botão Atirar mira no escorpião mais próximo. O botão Mapa mostra e esconde o minimapa."
		elif online_mode:
			_controls_label.text = "Com amigos: crie uma sala, compartilhe o código/link e cada um joga no seu celular. Moedas, vida e placar são compartilhados."
		else:
			_controls_label.text = "Clique no chão para andar (duplo: correr)  ·  Clique num escorpião para atirar nele  ·  Setas/WASD: andar  ·  Shift: correr\nEspaço ou F: atirar no escorpião mais próximo  ·  Botão direito: atirar para onde apontar\nM: caminhos  ·  Botão Mapa: minimapa  ·  Roda do mouse ou +/−: zoom  ·  Esc: pausar"


func _build_touch_ui() -> void:
	_touch_layer = Control.new()
	_touch_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_touch_layer)
	move_child(_touch_layer, _hud.get_index() + 1)
	_joystick = TouchJoystick.new()
	_joystick.touched.connect(_enable_touch_mode)
	_touch_layer.add_child(_joystick)
	var defs := [["paths", "Caminhos", Vector2(124, 64)], ["zoom_in", "+", Vector2(64, 64)], ["zoom_out", "−", Vector2(64, 64)], ["pause", "II", Vector2(60, 60)]]
	for d: Array in defs:
		var b := TouchButton.new(d[1], d[2])
		b.font_size = 30 if d[0] in ["zoom_in", "zoom_out"] else 20
		_touch_layer.add_child(b)
		_touch_buttons[d[0]] = b
	(_touch_buttons["paths"] as TouchButton).tapped.connect(_toggle_paths)
	(_touch_buttons["zoom_in"] as TouchButton).tapped.connect(func() -> void: _zoom_by(1.2))
	(_touch_buttons["zoom_out"] as TouchButton).tapped.connect(func() -> void: _zoom_by(1.0 / 1.2))
	(_touch_buttons["pause"] as TouchButton).tapped.connect(_open_pause)
	var shoot := TouchButton.new("Atirar", TOUCH_ACTION_SIZE)
	shoot.font_size = 22
	_touch_layer.add_child(shoot)
	_touch_buttons["shoot"] = shoot
	shoot.tapped.connect(func() -> void: adventure.shoot())
	var swap_w := TouchButton.new("Trocar Arma", TOUCH_ACTION_SIZE)
	swap_w.font_size = 16
	_touch_layer.add_child(swap_w)
	_touch_buttons["weapon"] = swap_w
	swap_w.tapped.connect(func() -> void: adventure.cycle_weapon())


func _enable_touch_mode() -> void:
	if not touch_mode:
		touch_mode = true
		_relayout()


func _relayout() -> void:
	var win := get_window()
	var ws := Vector2(win.size)
	if ws.x <= 0 or ws.y <= 0:
		return
	# Mantém o lado menor da tela com tamanho lógico confortável para o dedo.
	var short_side := minf(ws.x, ws.y)
	var base_short := 520.0 if touch_mode or short_side < 520.0 else 720.0
	var k := base_short / short_side
	win.content_scale_size = Vector2i(int(round(ws.x * k)), int(round(ws.y * k)))
	var vs := Vector2(win.content_scale_size)
	var panel_w := minf(600.0, vs.x - 76.0)
	for l in _wrap_labels:
		l.custom_minimum_size.x = panel_w
	for pc in _panels:
		var sb := pc.get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.set_content_margin_all(28.0 if vs.x > 700.0 else 16.0)
	_hint_label.add_theme_font_size_override("font_size", 14 if vs.x < 700.0 else 16)
	if _char_grid != null:
		# Seis colunas na tela larga; três (em duas linhas) em tablet e celular.
		var wide := vs.x >= 1000.0
		_char_grid.columns = 6 if wide else 3
		var narrow := vs.x < 600.0
		var btn_w: float = 140.0 if not narrow else floorf((panel_w - 2.0 * 8.0) / 3.0)
		var tall := vs.y < 760.0 and not wide
		_char_grid.add_theme_constant_override("h_separation", 14 if not narrow else 8)
		for prev in _char_previews:
			var hgt: float = float(Walker.HD_FRAME_H) if not (narrow or tall) else 80.0
			prev.custom_minimum_size = Vector2(Walker.HD_FRAME_W * hgt / Walker.HD_FRAME_H, hgt)
		for b: Button in _character_buttons.values():
			b.custom_minimum_size = Vector2(btn_w, 46 if not narrow else 42)
			b.add_theme_font_size_override("font_size", 22 if not narrow else 18)
	if _coop_toggle != null and _scores_button != null:
		# Amigos + Recordes cabem lado a lado também no celular em pé.
		var row_w := minf(518.0, panel_w)
		var coop_w := floorf((row_w - 18.0) * 0.64)
		_coop_toggle.custom_minimum_size = Vector2(coop_w, 52)
		_coop_toggle.add_theme_font_size_override("font_size", 20 if coop_w >= 300.0 else 16)
		_scores_button.custom_minimum_size = Vector2(row_w - 18.0 - coop_w, 52)
		_scores_button.add_theme_font_size_override("font_size", 22 if row_w >= 500.0 else 17)
	if adventure != null:
		adventure.relayout(vs, 0.0)
	_place_area_below_stats()
	if touch_mode:
		_layout_touch_buttons(vs)
		_settle_touch_minimap(vs)
	else:
		if _minimap != null:
			_minimap.apply_max_side(200.0)
			_minimap.position = vs - _minimap.size - Vector2(18.0, 18.0)
		_layout_touch_buttons(vs)
	_layout_minimap_button(vs)
	if _tip_panel != null and _tip_panel.visible:
		_place_tip(vs)
	_update_hint()
	_refresh_touch_visibility()


## Botão Mapa no canto superior direito: abaixo da pausa no toque, no canto no desktop.
## Nunca fica atrás do minimapa (embaixo à esquerda no toque, embaixo à direita no desktop).
func _layout_minimap_button(vs: Vector2) -> void:
	if _minimap_button == null:
		return
	var m := 24.0
	var y := m + 60.0 + 12.0 if touch_mode else m
	_minimap_button.position = Vector2(vs.x - m - _minimap_button.size.x, y)


func _update_minimap_button() -> void:
	if _minimap_button == null:
		return
	_minimap_button.text = "Ocultar mapa" if _minimap_shown else "Mostrar mapa"
	_minimap_button.queue_redraw()


func _toggle_minimap() -> void:
	_minimap_shown = not _minimap_shown
	SaveStore.set_minimap_visible(_minimap_shown)
	_update_minimap_button()
	_refresh_touch_visibility()


func _layout_touch_buttons(vs: Vector2) -> void:
	if _touch_buttons.is_empty():
		return
	var m := 24.0
	if touch_mode:
		_layout_mobile_controls(vs, m)
	else:
		_layout_desktop_controls(vs, m)
	for b in _touch_buttons.values():
		(b as TouchButton).queue_redraw()
	_joystick.queue_redraw()


func _layout_desktop_controls(vs: Vector2, m: float) -> void:
	var ox := (_minimap.size.x + 16.0) if _minimap != null else 0.0
	var paths: TouchButton = _touch_buttons["paths"]
	var zin: TouchButton = _touch_buttons["zoom_in"]
	var zout: TouchButton = _touch_buttons["zoom_out"]
	var pause: TouchButton = _touch_buttons["pause"]
	paths.position = Vector2(vs.x - m - ox - paths.size.x, vs.y - m - paths.size.y)
	zin.position = Vector2(vs.x - m - ox - zin.size.x, paths.position.y - 16 - zin.size.y)
	zout.position = Vector2(zin.position.x - 14 - zout.size.x, zin.position.y)
	pause.position = Vector2(vs.x - m - pause.size.x, m)
	if _touch_buttons.has("shoot"):
		var shoot: TouchButton = _touch_buttons["shoot"]
		var mm_top := (_minimap.position.y if _minimap != null else vs.y) - 16.0
		shoot.position = Vector2(vs.x - m - shoot.size.x, mm_top - shoot.size.y)
		if _touch_buttons.has("weapon"):
			var sw: TouchButton = _touch_buttons["weapon"]
			sw.position = Vector2(shoot.position.x - 12 - sw.size.x, shoot.position.y + shoot.size.y - sw.size.y)


## Toque: direcional à esquerda; Trocar Arma e Atirar à direita, para o outro polegar.
func _layout_mobile_controls(vs: Vector2, m: float) -> void:
	var gap := 16.0
	var weapon: TouchButton = _touch_buttons["weapon"]
	var shoot: TouchButton = _touch_buttons["shoot"]
	shoot.position = Vector2(vs.x - m - shoot.size.x, vs.y - m - shoot.size.y)
	weapon.position = Vector2(shoot.position.x - gap - weapon.size.x, shoot.position.y)
	var paths: TouchButton = _touch_buttons["paths"]
	var zin: TouchButton = _touch_buttons["zoom_in"]
	var zout: TouchButton = _touch_buttons["zoom_out"]
	var pause: TouchButton = _touch_buttons["pause"]
	paths.position = Vector2(vs.x - m - paths.size.x, shoot.position.y - gap - paths.size.y)
	zin.position = Vector2(vs.x - m - zin.size.x, paths.position.y - gap - zin.size.y)
	zout.position = Vector2(zin.position.x - 14.0 - zout.size.x, zin.position.y)
	pause.position = Vector2(vs.x - m - pause.size.x, m)


## Toque: minimapa no topo à esquerda, abaixo do status (embaixo à esquerda fica o
## direcional). Encolhe até caber entre o status e o direcional.
func _settle_touch_minimap(vs: Vector2) -> void:
	if _minimap == null:
		return
	var top := 8.0
	if adventure != null and adventure._stats != null and adventure._stats.visible:
		top = adventure._stats.position.y + adventure._stats.size.y + 8.0
	if _hud != null and _hud.visible:
		top = maxf(top, _hud.get_combined_minimum_size().y + 8.0)
	var stick_top := vs.y - TouchJoystick.EDGE - TouchJoystick.RADIUS * 2.0
	var room_h := maxf(110.0, stick_top - 8.0 - top)
	var chrome_y := 34.0 + Minimap.LEGEND_H
	_minimap.apply_max_side(clampf(room_h - chrome_y, 72.0, 200.0))
	_minimap.position = Vector2(18.0, top)
	var guard := 0
	while _minimap_hits_controls() and _minimap.max_side > 72.0 and guard < 10:
		_minimap.apply_max_side(_minimap.max_side - 14.0)
		_minimap.position = Vector2(18.0, top)
		guard += 1


func _action_row_top() -> float:
	var vs := Vector2(get_window().content_scale_size)
	var y := vs.y
	for key in ["weapon", "shoot"]:
		if _touch_buttons.has(key):
			y = minf(y, (_touch_buttons[key] as Control).position.y)
	return y


func _minimap_hits_controls() -> bool:
	if _minimap == null:
		return false
	var box := Rect2(_minimap.position, _minimap.size).grow(6.0)
	for key in ["weapon", "shoot", "paths", "zoom_in", "zoom_out", "pause"]:
		if not _touch_buttons.has(key):
			continue
		var b: Control = _touch_buttons[key]
		if box.intersects(Rect2(b.position, b.size)):
			return true
	if _minimap_button != null and box.intersects(Rect2(_minimap_button.position, _minimap_button.size)):
		return true
	var vs := Vector2(get_window().content_scale_size)
	var stick := Rect2(
		TouchJoystick.EDGE,
		vs.y - TouchJoystick.EDGE - TouchJoystick.RADIUS * 2.0,
		TouchJoystick.RADIUS * 2.0,
		TouchJoystick.RADIUS * 2.0)
	return box.intersects(stick)


func _place_area_below_stats() -> void:
	if _hud == null:
		return
	var top := 14
	if adventure != null and adventure._stats != null and adventure._stats.visible:
		top = int(ceil(adventure._stats.position.y + adventure._stats.size.y + 8.0))
	_hud.add_theme_constant_override("margin_top", top)
	if adventure != null and adventure._toast != null:
		adventure._toast.offset_top = maxf(120.0, _hud.get_combined_minimum_size().y + 12.0)


func _build_tip_panel() -> void:
	_tip_panel = Panel.new()
	var sb := _panel_style(10)
	sb.set_content_margin_all(12)
	sb.set_border_width_all(2)
	_tip_panel.add_theme_stylebox_override("panel", sb)
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.clip_contents = true
	_tip_panel.visible = false
	_tip_where = Label.new()
	_tip_where.add_theme_font_size_override("font_size", 16)
	_tip_where.add_theme_color_override("font_color", ACCENT)
	_tip_where.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_panel.add_child(_tip_where)
	_tip_body = Label.new()
	_tip_body.add_theme_font_size_override("font_size", 15)
	_tip_body.add_theme_color_override("font_color", Color("fff1c9"))
	_tip_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_panel.add_child(_tip_body)
	add_child(_tip_panel)


## Primeira dica pouco depois de o nível começar; as seguintes esperam mais.
func arm_play_tips() -> void:
	_tip_left = 0.0
	_tip_wait = randf_range(6.0, 10.0)
	_tip_last = -1
	if _tip_panel != null:
		_tip_panel.visible = false


func _tip_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if touch_mode:
		lines.append("Toque no chão para caminhar até lá; toque duas vezes para correr. Toque num escorpião para atirar nele.")
	else:
		lines.append("Clique no chão para caminhar até lá; clique duas vezes para correr. Clique num escorpião para atirar nele.")
	lines.append("Junte as moedas, resgate os gatos e entregue as encomendas. Os contadores ficam no canto superior esquerdo.")
	lines.append("Pegou uma encomenda? O balão diz a torre: entregue no Térreo para a próxima aparecer.")
	lines.append("O Nerf dispara um dardo. Pegue outro lançador no mapa para recarregar.")
	lines.append("A Super Soaker molha e deixa o escorpião lento. Encha o tanque na piscina ou na fonte do Térreo.")
	var phase := 0 if adventure == null else adventure.phase
	if phase >= 1:
		lines.append("A Espalhadora solta cinco dardos em leque. Cada tiro gasta um cartucho.")
	if adventure != null and adventure.is_raining():
		lines.append("Poça de chuva deixa você 30% mais lento.")
		lines.append("Na chuva, o chão bege e o terracota escorregam. A grama não.")
		lines.append("Sob a marquise ou a torre coberta não chove: sem escorregar, alcance normal e +5% de vida.")
		lines.append("A capa de chuva dura 20 segundos: você não escorrega e leva metade do dano.")
		lines.append("Na chuva, o dardo do Nerf perde alcance fora do abrigo.")
	if phase >= 3:
		lines.append("Escorpiões saem dos ralos. Fique 2 segundos perto para tampar o bueiro.")
		lines.append("O relâmpago mostra os escorpiões. O raio cai no círculo — saia de cima dele.")
	return lines


func _show_tip() -> void:
	var lines := _tip_lines()
	if lines.is_empty() or _tip_panel == null:
		_tip_wait = 20.0
		return
	var pick := randi() % lines.size()
	if lines.size() > 1 and pick == _tip_last:
		pick = (pick + 1) % lines.size()
	_tip_last = pick
	_tip_where.text = area_hud_text(current_area)
	_tip_body.text = lines[pick]
	_tip_left = 3.0
	_tip_panel.visible = true
	_place_tip(Vector2(get_window().content_scale_size))


func _place_tip(vs: Vector2) -> void:
	if _tip_panel == null or _tip_body == null:
		return
	var w := minf(280.0, vs.x - 28.0)
	var h := 124.0
	if adventure != null and adventure._stats != null and adventure._stats.visible and _touch_buttons.has("pause"):
		var pause: Control = _touch_buttons["pause"]
		var gap := pause.position.x - (adventure._stats.position.x + adventure._stats.size.x) - 20.0
		if gap > 150.0:
			w = minf(w, gap)
	_tip_panel.size = Vector2(w, h)
	_tip_where.position = Vector2(12.0, 8.0)
	_tip_where.size = Vector2(w - 24.0, 24.0)
	_tip_body.position = Vector2(12.0, 34.0)
	_tip_body.size = Vector2(w - 24.0, h - 46.0)
	var spots: Array[Vector2] = []
	var stats_r := Rect2()
	if adventure != null and adventure._stats != null and adventure._stats.visible:
		stats_r = Rect2(adventure._stats.position, adventure._stats.size)
		spots.append(Vector2(stats_r.end.x + 10.0, stats_r.position.y))
		spots.append(Vector2(stats_r.end.x + 10.0, stats_r.end.y + 8.0))
	if _hud != null:
		spots.append(Vector2((vs.x - w) * 0.5, _hud.get_combined_minimum_size().y + 8.0))
	if _minimap != null and _minimap.visible:
		spots.append(Vector2(_minimap.position.x + _minimap.size.x + 10.0, stats_r.end.y + 8.0))
	spots.append(Vector2((vs.x - w) * 0.5, stats_r.end.y + 8.0))
	spots.append(Vector2(14.0, stats_r.end.y + 8.0))
	spots.append(Vector2(vs.x - w - 14.0, 14.0))
	spots.append(Vector2(14.0, vs.y * 0.38))
	for spot in spots:
		var p := Vector2(
			clampf(spot.x, 8.0, maxf(8.0, vs.x - w - 8.0)),
			clampf(spot.y, 8.0, maxf(8.0, vs.y - h - 8.0)))
		_tip_panel.position = p
		if not _tip_blocked():
			return
	# Tela apertada: varre a grade atrás de um canto livre antes de desistir.
	var scan_y := 8.0
	while scan_y <= vs.y - h - 8.0:
		var scan_x := 8.0
		while scan_x <= vs.x - w - 8.0:
			_tip_panel.position = Vector2(scan_x, scan_y)
			if not _tip_blocked():
				return
			scan_x += 16.0
		scan_y += 16.0
	_tip_panel.position = Vector2(clampf((vs.x - w) * 0.5, 8.0, maxf(8.0, vs.x - w - 8.0)), clampf(vs.y * 0.34, 8.0, maxf(8.0, vs.y - h - 8.0)))


func _tip_blocked() -> bool:
	var tip := Rect2(_tip_panel.position, _tip_panel.size)
	if adventure != null and adventure._stats != null and adventure._stats.visible:
		if tip.intersects(Rect2(adventure._stats.position, adventure._stats.size).grow(6.0)):
			return true
	if _minimap != null and _minimap.visible and tip.intersects(Rect2(_minimap.position, _minimap.size).grow(6.0)):
		return true
	if _minimap_button != null and _minimap_button.visible and tip.intersects(Rect2(_minimap_button.position, _minimap_button.size).grow(4.0)):
		return true
	if _hud != null and _hud.visible and tip.intersects(Rect2(_hud.position, _hud.get_combined_minimum_size()).grow(4.0)):
		return true
	for key in ["weapon", "shoot", "pause"]:
		if not _touch_buttons.has(key):
			continue
		var b: Control = _touch_buttons[key]
		if b.visible and tip.intersects(Rect2(b.position, b.size).grow(4.0)):
			return true
	return false


func _advance_tips(delta: float) -> void:
	if _tip_panel == null:
		return
	var overlay := adventure != null and adventure.overlay_open
	if not _playing or _paused or overlay:
		_tip_panel.visible = false
		return
	if _tip_left > 0.0:
		_tip_left = maxf(_tip_left - delta, 0.0)
		_tip_panel.visible = _tip_left > 0.0
		if _tip_left == 0.0:
			_tip_wait = randf_range(20.0, 40.0)
		return
	if _area_banner != null and _area_banner.visible and _area_banner.modulate.a > 0.25:
		return
	_tip_wait = maxf(_tip_wait - delta, 0.0)
	if _tip_wait == 0.0:
		_show_tip()


func _refresh_touch_visibility() -> void:
	if _touch_layer == null:
		return
	var overlay := adventure != null and adventure.overlay_open
	_touch_layer.visible = touch_mode and _playing and not _paused and not overlay
	if _minimap != null:
		_minimap.visible = _playing and not _paused and not overlay and _minimap_shown
	if _minimap_button != null:
		_minimap_button.visible = _playing and not _paused and not overlay
	if adventure != null and adventure._stats != null:
		adventure._stats.visible = _playing and adventure.active
	if not _touch_layer.visible and _joystick != null:
		_joystick.release()


func _toggle_paths() -> void:
	_paths_overlay.visible = not _paths_overlay.visible
	_update_hint()


func _zoom_by(f: float) -> void:
	_target_zoom = clamp(_target_zoom * f, ZOOM_MIN, ZOOM_MAX)


func _open_pause() -> void:
	if not _playing or _paused:
		return
	_paused = true
	_pause_screen.visible = true
	for sid: String in _swap_buttons:
		(_swap_buttons[sid] as Button).disabled = sid == character
	_resume_button.grab_focus()
	_refresh_touch_visibility()


func _show_title() -> void:
	_playing = false
	_paused = false
	if _ring1 != null:
		_ring1.visible = false
	_clear_remotes()
	if _scores_screen != null:
		_scores_screen.visible = false
	if _room_screen != null:
		_room_screen.visible = false
	_title_screen.visible = true
	_pause_screen.visible = false
	_hud.visible = false
	_target_zoom = ZOOM_DEFAULT
	_camera.zoom = Vector2.ONE * ZOOM_DEFAULT
	_set_phase_picker(false)
	if _tip_panel != null:
		_tip_panel.visible = false
		_tip_left = 0.0
	_refresh_touch_visibility()
	_start_button.call_deferred("grab_focus")


## Recomeça o nível atual do zero (moedas, vida e itens), voltando ao ponto de partida.
func restart_phase() -> void:
	if adventure == null or not _playing:
		return
	_resume()
	clear_move()
	adventure.restart_phase()


func _start(char_id: String = "", phase_idx: int = 0) -> void:
	if not online_mode:
		coop = false
	if char_id != "":
		select_character(char_id)
	_set_phase_picker(false)
	_playing = true
	_paused = false
	_title_screen.visible = false
	_pause_screen.visible = false
	_hud.visible = false
	_target_zoom = ZOOM_DEFAULT
	_camera.zoom = Vector2.ONE * ZOOM_DEFAULT
	_setup_coop_visuals()
	adventure.new_game(phase_idx)
	_refresh_touch_visibility()


## Anel "Você" no coop online; câmera segue só o seu personagem.
func _setup_coop_visuals() -> void:
	_ring1.visible = coop
	if _camera.get_parent() != _player:
		_camera.reparent(_player)
		_camera.position = Vector2.ZERO


func select_character(char_id: String) -> void:
	for c: Dictionary in CHARACTERS:
		if String(c["id"]) == char_id:
			character = char_id
			_player.set_sheet(String(c["sheet"]))
			return


## Troca a personagem no meio do jogo, mantendo posição, vida, moedas e dardos.
func swap_character(char_id: String) -> void:
	var pos := _player.position
	select_character(char_id)
	_player.position = pos
	if adventure != null and adventure.active:
		adventure._show_toast("Agora você joga com %s" % _character_name(char_id), 1.6)
	_resume()


func _character_name(char_id: String) -> String:
	for c: Dictionary in CHARACTERS:
		if String(c["id"]) == char_id:
			return String(c["name"])
	return char_id


func open_map() -> void:
	if not _playing or _paused or _map_screen == null:
		return
	if adventure != null and adventure.overlay_open:
		return
	_paused = true
	clear_move()
	_map_screen.open()
	_refresh_touch_visibility()


func _on_map_closed() -> void:
	_paused = false
	_refresh_touch_visibility()


func _resume() -> void:
	_paused = false
	_pause_screen.visible = false
	_refresh_touch_visibility()


func _back_to_title() -> void:
	if coop_client != null:
		coop_client.leave()
	coop = false
	adventure.stop()
	load_area(START_AREA, START_SPAWN)
	distance_walked = 0.0
	_show_title()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		AudioDirector.unlock_audio()
	if event is InputEventScreenTouch and not touch_mode:
		_enable_touch_mode()


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or event.is_action_pressed("ui_accept") or event.is_action_pressed("shoot"):
		AudioDirector.unlock_audio()
	if _phase_picker_open() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		_close_phase_picker()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		if _playing and not adventure.overlay_open:
			if _paused:
				_resume()
			else:
				_open_pause()
			get_viewport().set_input_as_handled()
		return
	if not _playing or _paused:
		if event.is_action_pressed("ui_accept") and _title_screen.visible:
			var focused := get_viewport().gui_get_focus_owner()
			if focused is Button:
				return
			if _phase_picker_open():
				if not _phase_buttons.is_empty():
					_phase_buttons[0].grab_focus()
				get_viewport().set_input_as_handled()
				return
			_start(character)
			get_viewport().set_input_as_handled()
		return
	if adventure.overlay_open:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode in [KEY_1, KEY_2, KEY_3, KEY_KP_1, KEY_KP_2, KEY_KP_3]:
		var kc := (event as InputEventKey).keycode
		var idx := 0 if kc in [KEY_1, KEY_KP_1] else (1 if kc in [KEY_2, KEY_KP_2] else 2)
		adventure.select_weapon(Adventure.WEAPONS[idx])
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_Q:
		adventure.cycle_weapon()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("shoot"):
		adventure.shoot()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_paths"):
		_toggle_paths()
	elif event.is_action_pressed("zoom_in"):
		_target_zoom = clamp(_target_zoom * 1.2, ZOOM_MIN, ZOOM_MAX)
	elif event.is_action_pressed("zoom_out"):
		_target_zoom = clamp(_target_zoom / 1.2, ZOOM_MIN, ZOOM_MAX)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and not _transitioning:
			click_screen(event.position, (event as InputEventMouseButton).double_click)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT and not _transitioning:
			adventure.shoot(screen_to_world(event.position))
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_zoom = clamp(_target_zoom * 1.1, ZOOM_MIN, ZOOM_MAX)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_zoom = clamp(_target_zoom / 1.1, ZOOM_MIN, ZOOM_MAX)
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed and not _transitioning:
		click_screen(event.position, (event as InputEventScreenTouch).double_tap)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_advance_tips(delta)
	if adventure != null:
		var rmb := not touch_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		var tb = _touch_buttons.get("shoot")
		var held: bool = _playing and not _paused and (Input.is_action_pressed("shoot") or rmb or (tb != null and (tb as TouchButton).is_held()))
		adventure.fire_held = held
		if rmb:
			adventure.aim_point = screen_to_world(get_viewport().get_mouse_position())
		elif not (adventure.weapon == "soaker" and adventure._burst > 0.0 and adventure.aim_point != Vector2.INF):
			adventure.aim_point = Vector2.INF
	var z := lerpf(_camera.zoom.x, _target_zoom, clamp(delta * 8.0, 0.0, 1.0))
	_camera.zoom = Vector2(z, z)
	if living != null and not _paused:
		living.tick(delta, adventure.darkness if adventure != null and _playing else 0.0)
	_update_remotes(delta)
	if coop and _playing and not _paused:
		_state_timer -= delta
		if _state_timer <= 0.0:
			_state_timer = 0.1
			coop_client.send({"t": "state", "x": _player.position.x, "y": _player.position.y,
				"area": current_area, "facing": _player.facing, "moving": _player.moving})
		if coop_client.is_host:
			_world_timer -= delta
			if _world_timer <= 0.0:
				_world_timer = 0.2
				coop_client.send(adventure.world_snapshot())
	if not _playing or _paused:
		_player.set_weather_move(1.0, 0.0)
		_player.step(Vector2.ZERO, false, delta)
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var running := Input.is_action_pressed("run")
	if _joystick != null and _joystick.is_held():
		dir = _joystick.vector
		running = _joystick.running
	if _transitioning or adventure.overlay_open:
		_player.set_weather_move(1.0, 0.0)
		_player.step(Vector2.ZERO, false, delta)
		return
	if adventure != null and adventure.active:
		adventure.apply_move_modifiers()
	else:
		_player.set_weather_move(1.0, 0.0)
	if dir.length() > 0.2:
		clear_move()
	elif not move_path.is_empty():
		running = running or move_running
		dir = _follow_dir()
	var moved := _player.step(dir, running, delta)
	if not move_path.is_empty():
		_stuck_t = _stuck_t + delta if moved.length() < 0.15 else 0.0
		if _stuck_t > 0.5:
			clear_move()
	if _minimap != null:
		_minimap.player_pos = _player.position
	distance_walked += moved.length()
	adventure.tick(delta)
	if adventure.overlay_open:
		return
	var e := exit_at(_player.position)
	if not e.is_empty():
		_go_through(e)


## Amigos na sala: aparecem só na mesma tela, deslizando até a posição recebida.
func _update_remotes(delta: float) -> void:
	for id: String in _remotes:
		var r: Dictionary = _remotes[id]
		var w: Walker = r["walker"]
		if not is_instance_valid(w):
			continue
		w.visible = coop and _playing and String(r["area"]) == current_area
		if not w.visible:
			continue
		var target: Vector2 = r["target"]
		var to_target := target - w.position
		w.facing = String(r["facing"])
		if to_target.length() > 2.0:
			w.step(to_target.normalized(), to_target.length() > 60.0, delta)
			w.position = w.position.lerp(target, clamp(delta * 10.0, 0.0, 1.0))
		else:
			w.step(Vector2.ZERO, false, delta)


## Converte uma posição da tela para o mapa da tela atual.
func screen_to_world(screen_pos: Vector2) -> Vector2:
	return _sub_viewport.get_canvas_transform().affine_inverse() * screen_pos


func world_to_screen(world_pos: Vector2) -> Vector2:
	return _sub_viewport.get_canvas_transform() * world_pos


## Escorpião sob o clique ou toque. O raio acompanha o sprite (24×26).
func scorpion_at_screen(screen_pos: Vector2) -> Scorpion:
	if adventure == null or not adventure.active:
		return null
	var world := screen_to_world(screen_pos)
	var best: Scorpion = null
	var best_d := 22.0
	for s: Scorpion in adventure._scorp_nodes:
		if not is_instance_valid(s):
			continue
		var d := world.distance_to(s.position + Vector2(0, -6))
		if d <= best_d:
			best = s
			best_d = d
	return best


## Clique ou toque: no chão caminha (clique duplo corre); num escorpião atira nele. O mapa só abre pelo minimapa.
func click_screen(screen_pos: Vector2, run: bool = false) -> void:
	if not _playing or _paused or _transitioning:
		return
	if adventure != null and adventure.overlay_open:
		return
	var sc := scorpion_at_screen(screen_pos)
	if sc != null:
		clear_move()
		adventure.shoot(sc.position + Vector2(0, -4))
		return
	if go_to(screen_to_world(screen_pos)):
		move_running = run


## Anda até o ponto (clique, toque ou minimapa) por um caminho que contorna obstáculos.
func go_to(world_pos: Vector2) -> bool:
	ensure_finder()
	# Clique numa saída: mira o ponto caminhável dentro dela mais próximo do clique.
	var ex := exit_at(world_pos)
	if not ex.is_empty() and not walk_map.is_footprint_walkable(world_pos, Walker.FOOT_HALF):
		var r: Array = ex["rect"]
		var best := Vector2.INF
		for yy in range(int(r[1]), int(r[1]) + int(r[3]) + 1, 3):
			for xx in range(int(r[0]), int(r[0]) + int(r[2]) + 1, 3):
				var q := Vector2(xx, yy)
				if walk_map.is_footprint_walkable(q, Walker.FOOT_HALF) and (best == Vector2.INF or q.distance_to(world_pos) < best.distance_to(world_pos)):
					best = q
		if best != Vector2.INF:
			world_pos = best
	var path := _finder.find(_player.position, world_pos)
	if path.size() < 2:
		clear_move()
		return false
	# Termina no ponto clicado (se for chão caminhável ou uma saída), não só no centro da célula.
	if walk_map.is_footprint_walkable(world_pos, Walker.FOOT_HALF):
		path.append(world_pos)
	move_path = path
	_path_i = 1
	_stuck_t = 0.0
	_marker.position = path[path.size() - 1]
	_marker.visible = true
	if _minimap != null:
		_minimap.target_pos = _marker.position
	return true


func clear_move() -> void:
	move_path = PackedVector2Array()
	move_running = false
	_path_i = 0
	if _marker != null:
		_marker.visible = false
	if _minimap != null:
		_minimap.target_pos = Vector2.INF


func _follow_dir() -> Vector2:
	while _path_i < move_path.size() and _player.position.distance_to(move_path[_path_i]) < 3.0:
		_path_i += 1
	if _path_i >= move_path.size():
		clear_move()
		return Vector2.ZERO
	return (move_path[_path_i] - _player.position).normalized()


## Usado pelos testes: segue a rota do clique por alguns segundos, como no jogo.
func simulate_click_walk(world_pos: Vector2, seconds: float) -> bool:
	if not go_to(world_pos):
		return false
	var t := 0.0
	var start_area := current_area
	while t < seconds and not move_path.is_empty() and current_area == start_area:
		_player.step(_follow_dir(), false, 1.0 / 60.0)
		var e := exit_at(_player.position)
		if not e.is_empty():
			_go_through(e, false)
		t += 1.0 / 60.0
	return true


## Usado pelos testes automatizados.
func simulate_walk(direction: Vector2, seconds: float, running: bool = false) -> Vector2:
	var start := _player.position
	var t := 0.0
	while t < seconds:
		_player.step(direction, running, 1.0 / 60.0)
		var e := exit_at(_player.position)
		if not e.is_empty():
			_go_through(e, false)
		t += 1.0 / 60.0
	return _player.position - start
