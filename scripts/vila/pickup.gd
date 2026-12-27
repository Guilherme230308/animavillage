class_name Pickup
extends Node2D
## Item no chão: moeda (desenhada em pixel art, girando) ou lançador Nerf.
## Brilha também à noite (não é afetado pela escuridão).

var kind := "moeda"
var index := -1
var _t := 0.0
var _sprite: Sprite2D


func _ready() -> void:
	_t = randf() * TAU
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	if kind in ["arma", "soaker", "espalhadora"]:
		_sprite = Sprite2D.new()
		_sprite.texture = load({"arma": "res://assets/game/nerf.png", "soaker": "res://assets/game/soaker.png", "espalhadora": "res://assets/game/spread.png"}[kind]) as Texture2D
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.use_parent_material = true
		add_child(_sprite)


func _process(delta: float) -> void:
	_t += delta
	if _sprite != null:
		_sprite.position = Vector2(0, -9 + sin(_t * 3.0) * 1.5)
	queue_redraw()


func _draw() -> void:
	if kind == "encomenda":
		_draw_parcel()
		return
	if kind == "capa":
		_draw_coat()
		return
	if kind == "coracao":
		_draw_heart()
		return
	if kind in ["arma", "soaker", "espalhadora"]:
		var r := 11.0 + sin(_t * 4.0) * 1.0
		var gc: Color = {"arma": Color(1.0, 0.88, 0.35), "soaker": Color(0.4, 0.8, 1.0), "espalhadora": Color(0.5, 1.0, 0.35)}[kind]
		draw_circle(Vector2(0, 0), r, Color(gc, 0.2))
		draw_arc(Vector2(0, 0), r, 0, TAU, 20, Color(gc, 0.75), 1.0)
		return
	# Moeda girando: largura varia com o cosseno do giro.
	var bob := sin(_t * 3.0) * 1.0
	var c := Vector2(0, -6 + bob)
	draw_circle(Vector2(0, 1), 3.5, Color(0, 0, 0, 0.25))
	var w := maxf(1.0, absf(cos(_t * 2.6)) * 5.0)
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(c + Vector2(cos(a) * w, sin(a) * 5.0))
	draw_colored_polygon(pts, Color("f2b632"))
	var inner := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		inner.append(c + Vector2(cos(a) * w * 0.62, sin(a) * 3.2))
	draw_colored_polygon(inner, Color("ffd85a"))
	pts.append(pts[0])
	draw_polyline(pts, Color("8a5a12"), 1.0)
	if w > 2.5:
		draw_rect(Rect2(c + Vector2(-0.5, -2.0), Vector2(1, 4)), Color("fff3b0"))


## Coração em pixel art pulsando, com brilho.
func _draw_heart() -> void:
	var beat := 1.0 + 0.12 * maxf(0.0, sin(_t * 6.0))
	var c := Vector2(0, -8 + sin(_t * 2.5) * 1.0)
	draw_circle(Vector2(0, 1), 4.0, Color(0, 0, 0, 0.25))
	draw_circle(c, 11.0 * beat, Color(1.0, 0.3, 0.45, 0.16))
	var rows := ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]
	var px := 1.6 * beat
	var o := c - Vector2(3.5 * px, 3.0 * px)
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "1":
				draw_rect(Rect2(o + Vector2(x, y) * px - Vector2(0.6, 0.6), Vector2(px + 1.2, px + 1.2)), Color("5a0d1a"))
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "1":
				draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), Color("ff3b5c"))
	draw_rect(Rect2(o + Vector2(1, 1) * px, Vector2(px, px)), Color("ffc2cc"))


## Capa de chuva amarela, balançando no chão.
func _draw_coat() -> void:
	var bob := sin(_t * 3.0) * 1.2
	var c := Vector2(0, -8 + bob)
	draw_circle(Vector2(0, 2), 4.0, Color(0, 0, 0, 0.25))
	draw_circle(c, 11.0, Color(1.0, 0.85, 0.2, 0.16))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -2), c + Vector2(6, -2), c + Vector2(5, 8), c + Vector2(-5, 8)]), Color("f0c43a"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -1), c + Vector2(-4, -1), c + Vector2(-5, 6), c + Vector2(-8, 5)]), Color("e0a820"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(4, -1), c + Vector2(7, -1), c + Vector2(8, 5), c + Vector2(5, 6)]), Color("e0a820"))
	draw_rect(Rect2(c + Vector2(-2.5, -6), Vector2(5, 4)), Color("ffe27a"))
	draw_arc(c + Vector2(0, -6), 3.2, PI, TAU, 8, Color("5b4630"), 1.4)


## Encomenda perdida: caixa de papelão com fita, etiqueta e brilho pulsante.
## Também é usada sobre a cabeça de quem está carregando.
func _draw_parcel() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 4.2)
	var bob := sin(_t * 3.0) * 1.1
	var c := Vector2(0, -8 + bob)
	draw_circle(Vector2(0, 1), 7.0, Color(0, 0, 0, 0.28))
	draw_circle(c, 15.0 + pulse * 2.0, Color(1.0, 0.8, 0.35, 0.13 + pulse * 0.08))
	draw_arc(c, 15.0 + pulse * 2.0, 0, TAU, 24, Color(1.0, 0.85, 0.4, 0.35 + pulse * 0.3), 1.2)
	# Caixa em leve perspectiva: tampa, frente e lateral.
	var top := PackedVector2Array([c + Vector2(-9, -3), c + Vector2(-5, -8), c + Vector2(9, -8), c + Vector2(5, -3)])
	var front := PackedVector2Array([c + Vector2(-9, -3), c + Vector2(5, -3), c + Vector2(5, 7), c + Vector2(-9, 7)])
	var side := PackedVector2Array([c + Vector2(5, -3), c + Vector2(9, -8), c + Vector2(9, 2), c + Vector2(5, 7)])
	draw_colored_polygon(front, Color("b98a52"))
	draw_colored_polygon(side, Color("966f3e"))
	draw_colored_polygon(top, Color("d3a568"))
	# Fita adesiva cruzando a tampa e descendo na frente.
	draw_line(c + Vector2(-2, -8), c + Vector2(-2, 7), Color("e8dcc0"), 3.0)
	draw_line(c + Vector2(-7, -5.5), c + Vector2(7, -5.5), Color("e8dcc0", 0.85), 2.4)
	# Etiqueta branca com linhas de endereço.
	draw_rect(Rect2(c + Vector2(-7.5, 0.5), Vector2(7, 5.4)), Color("fff8ea"))
	draw_line(c + Vector2(-6.4, 2.2), c + Vector2(-1.8, 2.2), Color("7a6a55"), 0.9)
	draw_line(c + Vector2(-6.4, 3.8), c + Vector2(-3.0, 3.8), Color("7a6a55"), 0.9)
	# Contorno.
	var outline := PackedVector2Array([c + Vector2(-9, 7), c + Vector2(-9, -3), c + Vector2(-5, -8),
		c + Vector2(9, -8), c + Vector2(9, 2), c + Vector2(5, 7), c + Vector2(-9, 7)])
	draw_polyline(outline, Color("5f4126"), 1.2)
