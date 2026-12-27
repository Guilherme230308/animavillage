extends SceneTree
## Captura da visão inicial em retrato (390×844) para conferir zoom padrão e
## tamanho do personagem em relação aos caminhos. Rodar com display (xvfb):
##   xvfb-run godot --path . --resolution 390x844 --rendering-driver opengl3 \
##     -s test/zoom_capture.gd -- /tmp/zoom.png

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/zoom.png"
	root.size = Vector2i(390, 844)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.call("_relayout")
	main.call("_start", "sophia", 0)
	for i in 30:
		await process_frame
	var player: Walker = main.get("_player")
	# Morador e gato perto do jogador para a captura mostrar as proporções.
	var residents: Array = main.living.get("_residents")
	if not residents.is_empty():
		var r: Resident = residents[0]
		r.position = player.position + Vector2(46, -6)
		r.set_process(false) # fica parado para a captura
		r.speak()
	var cats: Array = main.adventure.get("_cat_nodes")
	if not cats.is_empty():
		(cats[0] as Node2D).position = player.position + Vector2(-44, 14)
	for i in 40: # fade do balão + câmera assentada
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out)
	var cam: Camera2D = main.get("_camera")
	print("[zoom-capture] zoom=", cam.zoom.x, " target=", main.get("_target_zoom"),
		" sprite_scale=", Walker.SPRITE_SCALE, " player=", player.position,
		" residents=", residents.size(), " cats=", cats.size(), " saved=", out)
	quit(0)
