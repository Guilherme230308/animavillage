class_name SpeechBubble
extends Node2D
## Balão de fala compartilhado (moradores e encomenda): caixa bege compacta
## sobre a cabeça, com setinha, desenhada direto no Node2D.
##
## NÃO usar Panel+Label aqui: com autowrap, atribuir o texto enquanto o
## Label ainda tem ~1px de largura faz o tamanho mínimo explodir (texto
## quebrado quase letra a letra, centenas de px de altura) e o `size`
## fica preso nesse mínimo mesmo depois de corrigir a largura. Foi assim
## que o balão virou primeiro uma caixa gigante e depois uma caixa vazia
## (texto centralizado no meio da caixa invisível, fora do balão).
## Desenhando com draw_style_box + draw_multiline_string, o que é medido
## é exatamente o que é desenhado.
##
## Largura limitada a ~62% da tela visível, escala compensada pelo zoom da
## câmera e posição clampada dentro do viewport.

const FONT: Font = preload("res://assets/template/fonts/ui_regular.tres")
const FONT_SIZE := 13
const MAX_W := 168.0
const PAD := 8.0
## Altura da cabeça do personagem menor (30px) + folga para a setinha.
const HEAD_OFFSET := 42.0
const BG := Color(1.0, 0.97, 0.9, 0.97)
const BORDER := Color("e9a15b")
const INK := Color("2b2118")

var _style: StyleBoxFlat
var _text := ""
var _text_size := Vector2.ZERO
var _size := Vector2.ZERO
var _rect_pos := Vector2.ZERO
var _tail_x := 0.0
var _left := 0.0
var _age := 0.0


func _ready() -> void:
	z_index = 62
	_style = StyleBoxFlat.new()
	_style.bg_color = BG
	_style.border_color = BORDER
	_style.set_border_width_all(2)
	_style.set_corner_radius_all(10)
	visible = false


func text() -> String:
	return _text


## Tamanho da caixa em px de mundo (antes da compensação de zoom).
func bubble_size() -> Vector2:
	return _size


## Retângulo da caixa em coordenadas locais (para testes de renderização).
func bubble_rect() -> Rect2:
	return Rect2(_rect_pos, _size)


func _zoom() -> float:
	var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
	return cam.zoom.x if cam != null else 1.25


func show_text(t: String, seconds: float = 3.4) -> void:
	_text = t
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var zoom := _zoom()
	# No máximo ~62% da largura visível, com teto em px de mundo.
	var max_w := clampf(view.x * 0.62 / minf(zoom, 1.25) - PAD * 2.0, 70.0, MAX_W)
	_text_size = FONT.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, max_w, FONT_SIZE)
	_text_size.x = minf(ceilf(_text_size.x), max_w)
	_text_size.y = ceilf(_text_size.y)
	_size = _text_size + Vector2(PAD, PAD) * 2.0
	_left = seconds
	_age = 0.0
	visible = true
	modulate.a = 0.0
	_layout()
	queue_redraw()


## Posiciona sobre a cabeça, compensa o zoom e mantém dentro da tela.
func _layout() -> void:
	var zoom := _zoom()
	var s := clampf(1.25 / zoom, 0.32, 1.0)
	scale = Vector2.ONE * s
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var w := _size.x * s
	var h := _size.y * s
	var head := HEAD_OFFSET * s
	# Posição do dono em coordenadas de canvas (tela do jogo).
	var origin := get_global_transform_with_canvas().origin if is_inside_tree() else Vector2.ZERO
	var x := -w * 0.5
	var y := -head - h
	# Clamp nas bordas do viewport (margem de 4px de canvas).
	var left := origin.x + x * zoom
	var top := origin.y + y * zoom
	if left < 4.0:
		x += (4.0 - left) / zoom
	elif left + w * zoom > view.x - 4.0:
		x -= (left + w * zoom - (view.x - 4.0)) / zoom
	if top < 4.0:
		y += (4.0 - top) / zoom
	_rect_pos = Vector2(x / s, y / s)
	_tail_x = clampf(0.0, x + 10.0, x + w - 10.0) / s


func _draw() -> void:
	if _text.is_empty() or _size == Vector2.ZERO:
		return
	var rect := Rect2(_rect_pos, _size)
	# Setinha primeiro (atrás da caixa), apontando para a cabeça.
	var bottom := rect.position.y + rect.size.y
	draw_colored_polygon(PackedVector2Array([
		Vector2(_tail_x - 5.0, bottom - 1.0),
		Vector2(_tail_x + 5.0, bottom - 1.0),
		Vector2(_tail_x, bottom + 7.0),
	]), BG)
	draw_style_box(_style, rect)
	var baseline := rect.position.y + (rect.size.y - _text_size.y) * 0.5 + FONT.get_ascent(FONT_SIZE)
	draw_multiline_string(FONT, Vector2(rect.position.x + PAD, baseline), _text,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - PAD * 2.0, FONT_SIZE, -1, INK)


func hide_now() -> void:
	_left = 0.0
	visible = false


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	_age += delta
	modulate.a = clampf(minf(_age * 4.0, _left * 2.0), 0.0, 1.0)
	_layout()
	queue_redraw()
	if _left <= 0.0:
		visible = false
