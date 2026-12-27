extends SceneTree
## Captura do Térreo em retrato para conferir torres como obstáculo e o
## passeio atrás delas no zoom padrão. Rodar com display (xvfb):
##   xvfb-run godot --path . --resolution 390x844 --rendering-driver opengl3 \
##     -s test/terreo_capture.gd -- /tmp/terreo.png

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/terreo.png"
	root.size = Vector2i(390, 844)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.call("_relayout")
	main.call("_start", "sophia", 0)
	main.call("load_area", "estacionamento", "sul")
	for i in 30:
		await process_frame
	var player: Walker = main.get("_player")
	# Passeio atrás/ao lado da Torre 4, com a entrada e o caminho no quadro.
	player.position = Vector2(850, 650)
	var cam: Camera2D = main.get("_camera")
	cam.reset_smoothing()
	for i in 40:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("[areas-capture] zoom=", cam.zoom.x, " player=", player.position,
		" walkable=", main.walk_map.is_footprint_walkable(player.position, Walker.FOOT_HALF),
		" occluded=", main.call("is_occluded", player.position), " saved=", out)
	quit(0)
