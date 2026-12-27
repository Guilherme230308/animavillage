class_name StreetCar
extends Node2D
## Carro simples em pixel art desenhado com polígonos, circulando pela rua.
## Só cenário: não colide com o jogador nem com os dardos.

var velocity := Vector2.ZERO
var body_color := Color("b8433a")
var darkness := 0.0
## Trajeto pela rua (polilinha); vazio = anda reto com velocity.
var path: Array[Vector2] = []
var speed := 100.0
var _seg := 0


func _draw() -> void:
	var horizontal := absf(velocity.x) >= absf(velocity.y)
	var dir := velocity.normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	# Desenha apontando para +X e gira o nó para a direção do movimento.
	rotation = dir.angle()
	var w := 46.0 if horizontal else 46.0
	var h := 22.0
	# Sombra
	draw_rect(Rect2(-w / 2.0 + 2.0, -h / 2.0 + 3.0, w, h), Color(0, 0, 0, 0.3))
	# Carroceria
	draw_rect(Rect2(-w / 2.0, -h / 2.0, w, h), body_color)
	draw_rect(Rect2(-w / 2.0, -h / 2.0, w, 3.0), body_color.lightened(0.25))
	# Cabine e vidros
	draw_rect(Rect2(-10.0, -h / 2.0 + 3.0, 20.0, h - 6.0), body_color.darkened(0.18))
	draw_rect(Rect2(4.0, -h / 2.0 + 4.0, 6.0, h - 8.0), Color("9fd4e8"))
	draw_rect(Rect2(-9.0, -h / 2.0 + 4.0, 5.0, h - 8.0), Color("7fb8cc"))
	# Rodas
	for wx in [-15.0, 15.0]:
		for wy in [-h / 2.0 - 2.0, h / 2.0 - 3.0]:
			draw_rect(Rect2(wx - 4.0, wy, 8.0, 5.0), Color("1c1c22"))
	# Faróis (brilham mais à noite) e lanternas
	var lamp := Color(1.0, 0.95, 0.7, 0.55 + 0.45 * darkness)
	draw_rect(Rect2(w / 2.0 - 3.0, -h / 2.0 + 2.0, 3.0, 4.0), lamp)
	draw_rect(Rect2(w / 2.0 - 3.0, h / 2.0 - 6.0, 3.0, 4.0), lamp)
	draw_rect(Rect2(-w / 2.0, -h / 2.0 + 2.0, 3.0, 4.0), Color("ff5040"))
	draw_rect(Rect2(-w / 2.0, h / 2.0 - 6.0, 3.0, 4.0), Color("ff5040"))
	if darkness > 0.25:
		# Feixe dos faróis
		var beam := PackedVector2Array([
			Vector2(w / 2.0, -6.0), Vector2(w / 2.0 + 52.0, -16.0),
			Vector2(w / 2.0 + 52.0, 16.0), Vector2(w / 2.0, 6.0)])
		draw_colored_polygon(beam, Color(1.0, 0.95, 0.7, 0.13 * darkness))


func tick(delta: float, dark: float) -> void:
	darkness = dark
	if path.size() >= 2:
		var rest := speed * delta
		while rest > 0.0 and _seg < path.size() - 1:
			var target := path[_seg + 1]
			var d := position.distance_to(target)
			if d <= rest:
				position = target
				_seg += 1
				rest -= d
			else:
				velocity = (target - position).normalized() * speed
				position += velocity * rest
				rest = 0.0
		if _seg >= path.size() - 1:
			velocity = (path[-1] - path[-2]).normalized() * speed
			position += velocity * delta
	else:
		position += velocity * delta
	queue_redraw()
