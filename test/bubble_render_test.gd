extends SceneTree
## Teste de RENDERIZAÇÃO do balão de fala: captura a tela e conta pixels
## escuros (tinta do texto) dentro do retângulo do balão. Existe porque o
## balão já passou em testes de tamanho estando vazio (texto fora da caixa).
## Rodar com display (xvfb), não --headless:
##   xvfb-run godot --path . --resolution 390x844 --rendering-driver opengl3 \
##     -s test/bubble_render_test.gd -- 390 844 /tmp/bubble.png "frase" 1.25

func _initialize() -> void:
	call_deferred("_run")

func _dark_pixels(img: Image, rect: Rect2) -> int:
	var r := rect.intersection(Rect2(Vector2.ZERO, Vector2(img.get_size())))
	var count := 0
	for y in range(int(r.position.y), int(r.position.y + r.size.y)):
		for x in range(int(r.position.x), int(r.position.x + r.size.x)):
			var c := img.get_pixel(x, y)
			if c.r < 0.45 and c.g < 0.45 and c.b < 0.45:
				count += 1
	return count

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var w := int(args[0]) if args.size() > 0 else 390
	var h := int(args[1]) if args.size() > 1 else 844
	var out := args[2] if args.size() > 2 else "/tmp/bubble.png"
	var phrase := args[3] if args.size() > 3 else "Você viu um escorpião por aqui? Eu vi dois!"
	var zoom := float(args[4]) if args.size() > 4 else 1.25
	root.size = Vector2i(w, h)
	# Mesmo content_scale do jogo (vila_main._relayout): lado menor lógico
	# 520 no celular, 720 no desktop.
	var short_side := float(mini(w, h))
	var base_short := 520.0 if short_side < 520.0 else 720.0
	var ck := base_short / short_side
	root.content_scale_size = Vector2i(int(round(w * ck)), int(round(h * ck)))
	w = root.content_scale_size.x
	h = root.content_scale_size.y
	var bg := ColorRect.new()
	bg.color = Color(0.45, 0.65, 0.4)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var cam := Camera2D.new()
	cam.position = Vector2(w, h) * 0.5
	cam.zoom = Vector2.ONE * zoom
	root.add_child(cam)
	cam.make_current()
	var holder := Node2D.new()
	holder.position = Vector2(w, h) * 0.5 + Vector2(0, 120)
	root.add_child(holder)
	# Marcador da "cabeça" sob o balão.
	var head := Polygon2D.new()
	head.color = Color(0.9, 0.6, 0.4)
	head.polygon = PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(14, 34), Vector2(-14, 34)])
	holder.add_child(head)
	var bubble := SpeechBubble.new()
	holder.add_child(bubble)
	await process_frame
	await process_frame
	bubble.show_text(phrase, 30.0)
	for i in 40: # fade-in completo
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out)
	var xf := bubble.get_global_transform_with_canvas()
	# Coordenadas de canvas (stretch 1280×720 expand) -> pixels da imagem.
	var k := float(img.get_width()) / root.get_visible_rect().size.x
	var canvas_rect := xf * bubble.bubble_rect()
	var rect := Rect2(canvas_rect.position * k, canvas_rect.size * k)
	var inside := _dark_pixels(img, rect.grow(-4.0))
	# Região abaixo do balão (onde o texto caía no bug): não pode ter tinta.
	var below := _dark_pixels(img, Rect2(rect.position.x, rect.position.y + rect.size.y + 30.0, rect.size.x, 160.0))
	print("[bubble-render] size=", bubble.bubble_size(), " canvas rect=", rect,
		" dark inside=", inside, " dark below=", below, " saved=", out)
	var ok := inside > 25 and below < 20 and bubble.bubble_size().y <= 80.0
	print("[bubble-render] ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
