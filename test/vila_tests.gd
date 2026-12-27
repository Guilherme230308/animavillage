extends SceneTree
## Testes de fonte: passeios carregados, caminhada e bloqueio por obstáculos.

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		printerr("[vila-tests] FAIL: " + label)


## Verdadeiro se um botão, o minimapa ou outro controle com STOP cobre o ponto.
func _click_blocked(node: Node, pos: Vector2) -> bool:
	if node is Control:
		var c := node as Control
		if c.is_visible_in_tree() and c.mouse_filter == Control.MOUSE_FILTER_STOP and not (c is SubViewportContainer) and c.get_parent() != null and c.get_global_rect().has_point(pos):
			return true
	for child in node.get_children():
		if _click_blocked(child, pos):
			return true
	return false


func _run() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "cena principal carrega")
	var main := packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var map: WalkMap = main.walk_map
	_check(map.width > 100 and map.height > 100, "grade de passeios carregada")
	_check(map.walkable_count() > 10000, "rede de passeios extensa (%d)" % map.walkable_count())
	var player: Walker = main.get("_player")
	_check(map.is_footprint_walkable(player.position, Walker.FOOT_HALF), "nasce em passeio")
	# Térreo: passeios bege/terracota ao redor da grama (faixa marrom ao lado do prédio).
	var brown_ok := 0
	for p: Vector2 in [Vector2(900, 740), Vector2(920, 740), Vector2(880, 700), Vector2(942, 650), Vector2(910, 722)]:
		var q: Vector2 = map.nearest_walkable(p, Walker.FOOT_HALF)
		if map.is_footprint_walkable(q, Walker.FOOT_HALF) and q.distance_to(p) < 8.0:
			brown_ok += 1
	_check(brown_ok == 5, "passeio marrom/bege do Térreo ao redor da grama é caminhável (%d/5)" % brown_ok)
	_check(not map.is_footprint_walkable(Vector2(860, 620), Walker.FOOT_HALF), "grama do Térreo continua bloqueada")
	# Entradas das torres ficam no passeio, fora da base; o miolo da torre bloqueia.
	var tower_ok := 0
	for p: Vector2 in [Vector2(606, 346), Vector2(453, 482), Vector2(316, 624), Vector2(359, 982), Vector2(737, 1148)]:
		if map.is_footprint_walkable(p, Walker.FOOT_HALF):
			tower_ok += 1
	_check(tower_ok == 5, "entrada das torres é caminhável (%d/5)" % tower_ok)
	main.ensure_finder()
	var through: PackedVector2Array = (main.get("_finder") as PathFinder).find(Vector2(606, 346), Vector2(453, 482))
	_check(through.size() >= 2, "dá para ir de uma torre à outra pelo passeio da frente")
	_check(bool((main.get("_title_screen") as Control).visible), "abre na tela de título")
	# "Jogar com amigos" é botão toggle no estilo dos demais, não checkbox.
	var coop_b: Button = main.get("_coop_toggle")
	_check(coop_b != null and coop_b.toggle_mode and not coop_b.button_pressed and coop_b.text.contains("Jogar com amigos"), "Jogar com amigos é botão toggle desligado")
	coop_b.button_pressed = true
	_check(bool(main.get("online_mode")) and coop_b.text.ends_with("- ativo") and not coop_b.text.contains("✓") and String((main.get("_char_heading") as Label).text).contains("Jogar com amigos"), "botão aceso ativa o modo com amigos")
	coop_b.button_pressed = false
	_check(not bool(main.get("online_mode")) and String((main.get("_char_heading") as Label).text) == "Escolha com quem jogar:", "tocar de novo volta ao modo solo")
	# Escolha de personagem.
	var cbuttons: Dictionary = main.get("_character_buttons")
	_check(cbuttons.has("sophia") and cbuttons.has("luiza"), "dá para escolher Sophia ou Luiza")
	for cid: String in ["antonio", "gabriel", "vini", "guilherme"]:
		_check(cbuttons.has(cid), "dá para escolher " + cid)
		(cbuttons[cid] as Button).pressed.emit()
		_check(String(main.get("character")) == cid and player.sheet_path.ends_with(cid + ".png"), "jogar com %s usa o sprite certo" % cid)
		var adv_direct: Adventure = main.get("adventure")
		_check(not bool((main.get("_title_screen") as Control).visible) and not bool((main.get("_phase_box") as Control).visible) and adv_direct.phase == 0 and not adv_direct.is_night() and not adv_direct.is_raining(), "%s começa direto no nível 1" % cid)
		main.call("_back_to_title")
	(cbuttons["luiza"] as Button).pressed.emit()
	_check(String(main.get("character")) == "luiza" and player.sheet_path.ends_with("luiza.png"), "jogar com Luiza usa a Luiza")
	_check(bool((main.get("_title_screen") as Control).visible) and bool((main.get("_phase_box") as Control).visible) and not bool(main.get("_playing")), "Luiza escolhe a fase antes de começar")
	var pbuttons: Array = main.get("_phase_buttons")
	_check(pbuttons.size() == Adventure.PHASES.size(), "a escolha lista os níveis que existem")
	for i: int in Adventure.PHASES.size():
		_check(String((pbuttons[i] as Button).text) == String(Adventure.PHASES[i]["name"]), "botão da fase %d" % (i + 1))
	(pbuttons[2] as Button).pressed.emit()
	var adv_pick: Adventure = main.get("adventure")
	_check(not bool((main.get("_title_screen") as Control).visible) and adv_pick.phase == 2 and adv_pick.is_raining() and not adv_pick.is_night(), "Luiza começa no nível 3 com chuva de dia")
	main.call("_back_to_title")
	(cbuttons["sophia"] as Button).pressed.emit()
	_check(bool((main.get("_phase_box") as Control).visible) and String(main.get("character")) == "sophia", "Sophia também escolhe a fase")
	(pbuttons[3] as Button).pressed.emit()
	_check(adv_pick.phase == 3 and adv_pick.is_night() and adv_pick.is_raining(), "Sophia começa no nível 4 com noite e chuva")
	adv_pick.coins_got = 3
	adv_pick.health = 40
	player.position += Vector2(30, 0)
	main.call("_open_pause")
	main.call("restart_phase")
	_check(adv_pick.phase == 3 and adv_pick.coins_got == 0 and adv_pick.health == 100 and not bool(main.get("_paused")), "voltar ao início da fase recomeça o mesmo nível")
	main.call("_back_to_title")
	(cbuttons["sophia"] as Button).pressed.emit()
	(pbuttons[0] as Button).pressed.emit()
	_check(String(main.get("character")) == "sophia" and player.sheet_path.ends_with("sophia.png") and adv_pick.phase == 0 and not adv_pick.is_night() and not adv_pick.is_raining(), "jogar com Sophia usa a Sophia no nível 1")
	# Visão inicial mais próxima e personagem menor em relação aos caminhos.
	_check(is_equal_approx(float(main.get("_target_zoom")), 1.95)
		and is_equal_approx((main.get("_camera") as Camera2D).zoom.x, 1.95),
		"partida começa com zoom próximo (1.95)")
	main.call("_zoom_by", 0.01)
	_check(is_equal_approx(float(main.get("_target_zoom")), 1.25), "ainda dá para afastar até 1.25")
	main.call("_zoom_by", 100.0)
	_check(is_equal_approx(float(main.get("_target_zoom")), 4.0), "ainda dá para aproximar até 4.0")
	main.set("_target_zoom", 1.95)
	_check(is_equal_approx(Walker.SPRITE_SCALE, 0.75)
		and is_equal_approx(Walker.FRAME_H * Walker.SPRITE_SCALE, 30.0),
		"personagem com 30px de altura no mundo")

	# Caminhar em cada direção nunca sai do passeio, e em pelo menos uma direção se move.
	var total := 0.0
	for dir: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2(1, 1), Vector2(-1, 1)]:
		var moved: Vector2 = main.call("simulate_walk", dir, 1.5, true)
		total += moved.length()
		_check(map.is_footprint_walkable(player.position, Walker.FOOT_HALF), "permanece no passeio após andar " + str(dir))
	_check(total > 40.0, "o personagem se move pelos caminhos")

	# Andar muito tempo contra um lado acaba bloqueado por um obstáculo.
	var before := player.position
	main.call("simulate_walk", Vector2.LEFT, 30.0, true)
	var after_block := player.position
	var extra: Vector2 = main.call("simulate_walk", Vector2.LEFT, 1.0, true)
	_check(extra.length() < 0.5, "obstáculo bloqueia a passagem")
	_check(after_block.x < before.x or before.x - after_block.x == 0.0, "andou até a borda")
	_check(map.is_footprint_walkable(player.position, Walker.FOOT_HALF), "bloqueio mantém o personagem no passeio")

	# Torres são obstáculo: base bloqueada, entrada alcançável, caminho atrás existe.
	_check(not map.is_point_walkable(Vector2(700, 620)), "piscina bloqueada")
	_check(not map.is_point_walkable(Vector2(30, 600)), "mata externa bloqueada")
	_check(not map.is_point_walkable(Vector2(180, 260)), "quadra externa bloqueada")
	var entrances: Array[Vector2] = [Vector2(1060, 842), Vector2(891, 992), Vector2(859, 342), Vector2(737, 1148), Vector2(606, 346), Vector2(504, 1122), Vector2(453, 482), Vector2(359, 982), Vector2(316, 624), Vector2(228, 842)]
	var tower_centers: Array[Vector2] = [Vector2(1060, 777), Vector2(891, 933), Vector2(859, 278), Vector2(737, 1091), Vector2(606, 277), Vector2(504, 1068), Vector2(453, 423), Vector2(359, 923), Vector2(316, 567), Vector2(228, 782)]
	for i in entrances.size():
		_check(not map.is_point_walkable(tower_centers[i]), "miolo da Torre %d bloqueado" % (i + 1))
		_check(map.is_footprint_walkable(entrances[i], Walker.FOOT_HALF), "entrada da Torre %d caminhável" % (i + 1))
		_check(_reachable(map, Vector2(630, 790), entrances[i], Rect2()), "entrada da Torre %d alcançável do início" % (i + 1))
	_check(_all_walkable_reachable(map, Vector2(630, 790)), "Térreo sem bolsões isolados de caminho")
	var under := 0
	for gy in range(0, map.height * WalkMap.CELL, 20):
		for gx in range(0, map.width * WalkMap.CELL, 20):
			var top := Vector2(gx, gy)
			if map.is_footprint_walkable(top, Walker.FOOT_HALF) and bool(main.call("is_occluded", top)):
				under += 1
	_check(under >= 10, "passeio atrás das torres passa coberto por elas (%d)" % under)
	var behind := _first_walkable_behind(main, map)
	_check(behind != Vector2.INF, "existe chão caminhável atrás de uma torre")
	if behind != Vector2.INF:
		_check(bool(main.call("is_occluded", behind)), "torre fica na frente de quem passa atrás")
	# Caminho reto contínuo na frente das torres, nas duas fileiras — inclusive
	# trechos cobertos pelo sprite das torres (só o miolo/base bloqueia).
	var front_rows: Array = [
		[Vector2(215, 900), Vector2(290, 845), Vector2(375, 665), Vector2(510, 520), Vector2(660, 385), Vector2(885, 370), Vector2(955, 320)],
		[Vector2(300, 960), Vector2(385, 1010), Vector2(510, 1145), Vector2(735, 1170), Vector2(900, 1015), Vector2(1070, 865), Vector2(1140, 770)],
	]
	main.ensure_finder()
	var front_finder: PathFinder = main.get("_finder")
	for row_i in front_rows.size():
		var row: Array = front_rows[row_i]
		var blocked_pts := 0
		var straight := 0.0
		for seg_i in row.size() - 1:
			var a: Vector2 = row[seg_i]
			var b: Vector2 = row[seg_i + 1]
			straight += a.distance_to(b)
			var steps := int(a.distance_to(b) / 8.0)
			for s in steps + 1:
				if not map.is_footprint_walkable(a.lerp(b, float(s) / float(maxi(steps, 1))), Walker.FOOT_HALF):
					blocked_pts += 1
		_check(blocked_pts == 0, "caminho reto da frente das torres contínuo, fileira %d (%d bloqueios)" % [row_i + 1, blocked_pts])
		var route: PackedVector2Array = front_finder.find(row[0], row[row.size() - 1])
		var route_len := 0.0
		for seg_i in route.size() - 1:
			route_len += route[seg_i].distance_to(route[seg_i + 1])
		_check(route.size() >= 2 and route_len < straight * 1.25, "rota pela frente das torres sem desvio, fileira %d (%.0f vs %.0f)" % [row_i + 1, route_len, straight])
	# Vãos entre torres vizinhas: dá para passar da frente para os fundos
	# por entre cada par, mesmo onde o sprite cobre o personagem.
	var gap_rows: Array = [
		[Vector2(339, 742), Vector2(205, 607)],
		[Vector2(452, 562), Vector2(317, 428)],
		[Vector2(597, 417), Vector2(462, 283)],
		[Vector2(761, 368), Vector2(704, 187)],
		[Vector2(462, 1112), Vector2(460, 890)],
		[Vector2(630, 1174), Vector2(611, 985)],
		[Vector2(881, 1079), Vector2(747, 945)],
		[Vector2(1043, 922), Vector2(908, 788)],
	]
	for gap_i in gap_rows.size():
		var ga: Vector2 = gap_rows[gap_i][0]
		var gb: Vector2 = gap_rows[gap_i][1]
		var groute: PackedVector2Array = front_finder.find(ga, gb)
		var glen := 0.0
		for seg_i in groute.size() - 1:
			glen += groute[seg_i].distance_to(groute[seg_i + 1])
		_check(groute.size() >= 2 and glen < ga.distance_to(gb) * 1.6, "vão entre torres vizinhas %d liga frente e fundos (%.0f vs %.0f)" % [gap_i + 1, glen, ga.distance_to(gb)])
	_check(not bool(main.call("is_occluded", Vector2(630, 790))), "praça não é coberta")
	_check(not map.is_point_walkable(Vector2(84, 700)), "rua não faz parte da tela do condomínio")

	# Telas separadas: cada saída leva a uma chegada válida e todas as saídas são alcançáveis.
	var areas: Dictionary = main.get("areas")
	for id: String in ["condominio", "oeste", "fundos", "direita", "estacionamento"]:
		_check(areas.has(id), "área existe: " + id)
	for id: String in areas:
		main.call("load_area", id, (areas[id]["spawns"] as Dictionary).keys()[0])
		var amap: WalkMap = main.walk_map
		for sp_name: String in areas[id]["spawns"]:
			var sp: Array = areas[id]["spawns"][sp_name]
			var spv := Vector2(float(sp[0]), float(sp[1]))
			_check(amap.is_footprint_walkable(spv, Walker.FOOT_HALF), "chegada caminhável %s/%s" % [id, sp_name])
			_check(main.call("exit_at", spv).is_empty(), "chegada fora de saída %s/%s" % [id, sp_name])
			for e: Dictionary in areas[id]["exits"]:
				_check(_reach_rect(amap, spv, e["rect"]), "%s/%s alcança saída para %s" % [id, sp_name, e["to"]])
		for e: Dictionary in areas[id]["exits"]:
			_check(areas.has(e["to"]) and (areas[e["to"]]["spawns"] as Dictionary).has(e["spawn"]), "saída %s -> %s/%s válida" % [id, e["to"], e["spawn"]])
	# Fidelidade das outras áreas: obstáculos bloqueados, calçadas/quadras
	# caminháveis e nenhum bolsão isolado (tudo alcançável da chegada).
	var fidelity := {
		"estacionamento": {"blocked": [Vector2(560, 950), Vector2(220, 1350), Vector2(1480, 550), Vector2(430, 1900), Vector2(1300, 1500), Vector2(1400, 300)],
			"open": [Vector2(900, 560), Vector2(1540, 862), Vector2(720, 1750), Vector2(300, 900)]},
		"oeste": {"blocked": [Vector2(1700, 600), Vector2(1400, 950), Vector2(620, 480), Vector2(300, 700), Vector2(900, 80)],
			"open": [Vector2(650, 900), Vector2(900, 580), Vector2(1050, 850), Vector2(600, 1450)]},
		"fundos": {"blocked": [Vector2(1300, 400), Vector2(1900, 700), Vector2(600, 590), Vector2(300, 700), Vector2(1200, 1300)],
			"open": [Vector2(850, 880), Vector2(950, 700), Vector2(1800, 1130), Vector2(650, 350)]},
		"direita": {"blocked": [Vector2(1400, 350), Vector2(650, 850), Vector2(1210, 1130), Vector2(2300, 700), Vector2(1600, 1350)],
			"open": [Vector2(1600, 900), Vector2(1200, 900), Vector2(500, 1330), Vector2(1400, 700)]},
	}
	for fid: String in fidelity:
		var fspawn: String = (areas[fid]["spawns"] as Dictionary).keys()[0]
		main.call("load_area", fid, fspawn)
		var fmap: WalkMap = main.walk_map
		var fsp: Array = areas[fid]["spawns"][fspawn]
		_check(_all_walkable_reachable(fmap, Vector2(float(fsp[0]), float(fsp[1]))), "%s sem bolsões isolados de caminho" % fid)
		for bp: Vector2 in fidelity[fid]["blocked"]:
			_check(not fmap.is_point_walkable(bp), "%s: obstáculo bloqueado em %s" % [fid, bp])
		for op: Vector2 in fidelity[fid]["open"]:
			_check(fmap.is_footprint_walkable(op, Walker.FOOT_HALF), "%s: passeio caminhável em %s" % [fid, op])
	# Percurso real: descer a escada do condomínio leva à rua lateral.
	main.call("load_area", "condominio", "escada")
	main.call("simulate_walk", Vector2.LEFT, 3.0, false)
	_check(String(main.get("current_area")) == "oeste", "descer a escada abre a rua lateral")
	var order := ["oeste", "fundos", "direita", "estacionamento", "oeste"]
	for i in range(order.size() - 1):
		var found := false
		for e: Dictionary in areas[order[i]]["exits"]:
			if e["to"] == order[i + 1]:
				found = true
		_check(found, "%s liga com %s" % [order[i], order[i + 1]])
	# Caminhada real (mesmo movimento do jogador) até cada saída, trocando de tela.
	for route: Array in [["condominio", "inicio", "oeste"], ["oeste", "escada", "estacionamento"], ["oeste", "escada", "fundos"],
			["fundos", "norte", "direita"], ["direita", "oeste", "estacionamento"], ["estacionamento", "sul", "direita"], ["estacionamento", "sul", "oeste"],
			["direita", "norte", "fundos"], ["fundos", "leste", "oeste"], ["oeste", "leste", "condominio"]]:
		_check(await _walk_route(main, route[0], route[1], route[2]), "caminhando: %s -> %s" % [route[0], route[2]])
	# Clicar para andar: a rota contorna obstáculos e leva até a saída clicada, trocando de tela.
	for route: Array in [["direita", "oeste", "estacionamento"], ["estacionamento", "sul", "oeste"], ["estacionamento", "sul", "direita"], ["condominio", "inicio", "oeste"], ["fundos", "norte", "direita"]]:
		main.call("load_area", route[0], route[1])
		var er := Rect2()
		for e: Dictionary in (main.get("areas")[route[0]]["exits"] as Array):
			if e["to"] == route[2]:
				var r: Array = e["rect"]
				er = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
		var ok := bool(main.call("simulate_click_walk", er.get_center(), 90.0))
		_check(ok and String(main.get("current_area")) == route[2], "clique leva %s -> %s (está em %s)" % [route[0], route[2], main.get("current_area")])
	main.call("load_area", "estacionamento", "sul")
	main.call("simulate_click_walk", Vector2(1540, 862), 60.0)
	_check((main.get("_player") as Walker).position.distance_to(Vector2(1540, 862)) < 40.0, "clique chega à via leste do estacionamento")
	var mm: Minimap = main.get("_minimap")
	_check(mm != null and mm.title == "Estacionamento" and mm.size.x > 100.0, "minimapa mostra a tela atual")
	main.call("load_area", "estacionamento", "sul")
	_check(not main.walk_map.is_point_walkable(Vector2(1400, 1500)) and not main.walk_map.is_point_walkable(Vector2(1480, 550)), "casas e construção leste do estacionamento bloqueadas")
	var left_exit := false
	for ex2: Dictionary in (main.areas as Dictionary)["estacionamento"]["exits"]:
		if ex2["to"] == "oeste":
			left_exit = true
	_check(left_exit, "estacionamento liga com a rua lateral esquerda pelo topo")
	var arr: Array = (main.areas as Dictionary)["estacionamento"]["spawns"]["sul"]
	_check(Vector2(float(arr[0]), float(arr[1])).distance_to(Vector2(618, 66)) < 1.0, "pela rua lateral esquerda chega no círculo amarelo (topo)")
	var arr2: Array = (main.areas as Dictionary)["estacionamento"]["spawns"]["sudeste"]
	_check(Vector2(float(arr2[0]), float(arr2[1])).distance_to(Vector2(945, 1100)) < 1.0, "pela rua lateral direita chega no círculo vermelho (sudeste)")
	for ex3: Dictionary in (main.areas as Dictionary)["direita"]["exits"]:
		if ex3["to"] == "estacionamento":
			_check(ex3["spawn"] == "sudeste", "rua lateral direita leva ao círculo vermelho")
	main.call("load_area", "condominio", "inicio")
	map = main.walk_map

	# Controles de toque: arrastar o joystick move o personagem.
	main.call("_back_to_title")
	main.call("_start")
	main.call("_enable_touch_mode")
	await process_frame
	var joy: TouchJoystick = main.get("_joystick")
	_check(bool((main.get("_touch_layer") as Control).visible), "controles de toque visíveis")
	var vs := joy.get_viewport_rect().size
	var buttons: Dictionary = main.get("_touch_buttons")
	var shoot_b: TouchButton = buttons["shoot"]
	var weapon_b: TouchButton = buttons["weapon"]
	_check(shoot_b.size == weapon_b.size and shoot_b.size == Vector2(124, 104), "Atirar e Trocar Arma do mesmo tamanho")
	var adv_ui: Adventure = main.get("adventure")
	var stats: Control = adv_ui.get("_stats")
	_check(stats.visible and stats.position.x < 40.0 and stats.position.y < 30.0, "status no canto superior esquerdo")
	_check(not (main.get("_hud") as Control).visible, "a faixa de lugar e controles não fica na tela")
	# Botão Mapa: mostra/esconde o minimapa e salva a preferência.
	var map_b: TouchButton = main.get("_minimap_button")
	_check(map_b != null and map_b.visible and map_b.size.x >= 120.0 and map_b.size.y >= 48.0, "botão Mapa visível e grande para o toque durante a partida")
	var shown_before := mm.visible
	_check(map_b.text == ("Ocultar mapa" if shown_before else "Mostrar mapa"), "rótulo do botão Mapa reflete o estado do minimapa")
	main.call("_toggle_minimap")
	_check(mm.visible == not shown_before and bool(root.get_node("SaveStore").call("get_minimap_visible")) == mm.visible, "botão Mapa alterna o minimapa e salva a preferência")
	main.call("_toggle_minimap")
	_check(mm.visible == shown_before, "botão Mapa alterna de volta")
	if not mm.visible:
		main.call("_toggle_minimap")
	var map_r := Rect2(map_b.position, map_b.size)
	_check(not map_r.intersects(Rect2(mm.position, mm.size)) and not map_r.intersects(Rect2((buttons["pause"] as Control).position, (buttons["pause"] as Control).size)) and not map_r.intersects(Rect2((buttons["zoom_in"] as Control).position, (buttons["zoom_in"] as Control).size)) and not map_r.intersects(Rect2(shoot_b.position, shoot_b.size)), "botão Mapa não cobre minimapa, pausa, zoom nem Atirar")
	_check(mm.visible and mm.position.x < 40.0 and mm.position.y > stats.position.y, "minimapa fica à esquerda, abaixo do status, e continua visível")
	var weapon_r := Rect2(weapon_b.position, weapon_b.size)
	var shoot_r := Rect2(shoot_b.position, shoot_b.size)
	var mm_r := Rect2(mm.position, mm.size)
	var joy_r := Rect2(TouchJoystick.EDGE, vs.y - TouchJoystick.EDGE - TouchJoystick.RADIUS * 2.0, TouchJoystick.RADIUS * 2.0, TouchJoystick.RADIUS * 2.0)
	var beside := weapon_r.position.x >= joy_r.end.x + 12.0 and shoot_r.position.x > weapon_r.position.x and shoot_r.end.x >= vs.x - 30.0
	_check(beside and not weapon_r.intersects(mm_r) and not shoot_r.intersects(mm_r) and not weapon_r.intersects(joy_r) and not shoot_r.intersects(joy_r) and not weapon_r.intersects(shoot_r) and not mm_r.intersects(joy_r), "direcional à esquerda, ações à direita, sem se cobrir")
	(main.get("_area_banner") as CanvasItem).visible = false
	main.set("_tip_left", 0.0)
	main.set("_tip_wait", 0.01)
	main.call("_advance_tips", 0.02)
	var tip: Control = main.get("_tip_panel")
	_check(tip.visible and tip.mouse_filter == Control.MOUSE_FILTER_IGNORE, "dica aparece e não bloqueia o clique")
	_check(String((main.get("_tip_where") as Label).text) != "" and String((main.get("_tip_body") as Label).text) != "", "dica diz onde está e um conselho")
	_check(not Rect2(tip.position, tip.size).intersects(Rect2(stats.position, stats.size)), "dica não cobre o status")
	_check(not Rect2(tip.position, tip.size).intersects(Rect2(mm.position, mm.size)), "dica não cobre o minimapa")
	main.call("_advance_tips", 3.05)
	_check(not tip.visible and mm.visible, "dica some em 3 segundos e o minimapa fica")
	var next_wait := float(main.get("_tip_wait"))
	_check(next_wait >= 20.0 and next_wait <= 40.0, "próxima dica espera entre 20 e 40 segundos")
	var rest: Vector2 = joy.call("_rest_position")
	_check(rest.x < vs.x * 0.5, "joystick descansa à esquerda")
	var right := InputEventScreenTouch.new()
	right.index = 1
	right.position = Vector2(vs.x * 0.8, vs.y * 0.62)
	right.pressed = true
	joy._input(right)
	_check(not joy.is_held(), "joystick ignora a metade direita")
	var origin := Vector2(vs.x * 0.28, vs.y * 0.82)
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.position = origin
	press.pressed = true
	joy._input(press)
	await process_frame
	_check(joy.is_held(), "joystick capturou o toque")
	var tstart := (main.get("_player") as Walker).position
	var moved_any := 0.0
	for dir2: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = origin + dir2 * 65.0
		joy._input(drag)
		_check(joy.running, "empurrar até a borda ativa corrida")
		for i in 30:
			await process_frame
		moved_any += (main.get("_player") as Walker).position.distance_to(tstart)
		tstart = (main.get("_player") as Walker).position
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.position = origin
	up.pressed = false
	joy._input(up)
	await process_frame
	_check(not joy.is_held() and joy.vector == Vector2.ZERO, "soltar o dedo para o personagem")
	_check(moved_any > 3.0, "toque move o personagem")
	_check(map.is_footprint_walkable((main.get("_player") as Walker).position, Walker.FOOT_HALF), "toque mantém no passeio")
	var paths_btn: TouchButton = (main.get("_touch_buttons") as Dictionary)["paths"]
	paths_btn.tapped.emit()
	_check(bool((main.get("_paths_overlay") as Sprite2D).visible), "botão de caminhos funciona")

	await _adventure_tests(main)
	_coop_living_tests(main)
	_mission_tests(main)
	main.queue_free()
	await process_frame
	if _failures.is_empty():
		print("[vila-tests] PASS: caminhada, colisões e regras do jogo")
		quit(0)
	else:
		print("[vila-tests] FAILED: %d" % _failures.size())
		quit(1)


## Busca em largura na grade, opcionalmente ignorando um retângulo (ex.: a escada).
func _reachable(map: WalkMap, from: Vector2, to: Vector2, blocked: Rect2) -> bool:
	var c := WalkMap.CELL
	var start := Vector2i(int(from.x / c), int(from.y / c))
	var goal := Vector2i(int(to.x / c), int(to.y / c))
	if not map.is_cell_walkable(start.x, start.y) or not map.is_cell_walkable(goal.x, goal.y):
		return false
	var seen := PackedByteArray()
	seen.resize(map.width * map.height)
	var queue: Array[Vector2i] = [start]
	seen[start.y * map.width + start.x] = 1
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == goal:
			return true
		for dlt: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := cur + dlt
			if not map.is_cell_walkable(n.x, n.y):
				continue
			if blocked.size != Vector2.ZERO and blocked.has_point(Vector2((n.x + 0.5) * c, (n.y + 0.5) * c)):
				continue
			var idx := n.y * map.width + n.x
			if seen[idx] == 0:
				seen[idx] = 1
				queue.append(n)
	return false


func _all_walkable_reachable(map: WalkMap, from: Vector2) -> bool:
	var c := WalkMap.CELL
	var start := Vector2i(int(from.x / c), int(from.y / c))
	if not map.is_cell_walkable(start.x, start.y):
		return false
	var seen := PackedByteArray()
	seen.resize(map.width * map.height)
	var queue: Array[Vector2i] = [start]
	seen[start.y * map.width + start.x] = 1
	var head := 0
	var reached := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		reached += 1
		for dlt: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := cur + dlt
			if map.is_cell_walkable(n.x, n.y) and seen[n.y * map.width + n.x] == 0:
				seen[n.y * map.width + n.x] = 1
				queue.append(n)
	return reached == map.walkable_count()


func _first_walkable_behind(main: Node, map: WalkMap) -> Vector2:
	for y in range(100, 1150, 4):
		for x in range(120, 1150, 4):
			var p := Vector2(x + 2, y + 2)
			if map.is_footprint_walkable(p, Walker.FOOT_HALF) and bool(main.call("is_occluded", p)):
				return p
	return Vector2.INF


func _reach_rect(map: WalkMap, from: Vector2, rect: Array) -> bool:
	var r := Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
	var c := WalkMap.CELL
	var start := Vector2i(int(from.x / c), int(from.y / c))
	if not map.is_cell_walkable(start.x, start.y):
		return false
	var seen := PackedByteArray()
	seen.resize(map.width * map.height)
	var queue: Array[Vector2i] = [start]
	seen[start.y * map.width + start.x] = 1
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if r.has_point(Vector2((cur.x + 0.5) * c, (cur.y + 0.5) * c)):
			return true
		for dlt: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := cur + dlt
			if map.is_cell_walkable(n.x, n.y) and seen[n.y * map.width + n.x] == 0:
				seen[n.y * map.width + n.x] = 1
				queue.append(n)
	return false


## Traça a rota (A* simples em largura) até a saída e conduz a personagem com o movimento do jogo.
func _walk_route(main: Node, from_area: String, spawn: String, to_area: String) -> bool:
	main.call("load_area", from_area, spawn)
	var areas: Dictionary = main.get("areas")
	var exit_rect := Rect2()
	for e: Dictionary in areas[from_area]["exits"]:
		if e["to"] == to_area:
			var r: Array = e["rect"]
			exit_rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	if exit_rect.size == Vector2.ZERO:
		return false
	var map: WalkMap = main.walk_map
	var player: Walker = main.get("_player")
	var c := WalkMap.CELL
	var start := Vector2i(int(player.position.x / c), int(player.position.y / c))
	var prev := {}
	prev[start] = start
	var queue: Array[Vector2i] = [start]
	var head := 0
	var goal := Vector2i(-1, -1)
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if exit_rect.grow(2.0).has_point(Vector2((cur.x + 0.5) * c, (cur.y + 0.5) * c)):
			goal = cur
			break
		for dlt: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := cur + dlt
			if prev.has(n) or not map.is_footprint_walkable(Vector2((n.x + 0.5) * c, (n.y + 0.5) * c), Walker.FOOT_HALF):
				continue
			prev[n] = cur
			queue.append(n)
	if goal.x < 0:
		printerr("[route] sem rota %s/%s -> %s" % [from_area, spawn, to_area])
		return false
	var path: Array[Vector2] = []
	var k := goal
	while k != start:
		path.push_front(Vector2((k.x + 0.5) * c, (k.y + 0.5) * c))
		k = prev[k]
	var i := 0
	var guard := 0
	while i < path.size() and guard < 20000:
		guard += 1
		if String(main.get("current_area")) != from_area:
			break
		var target: Vector2 = path[i]
		var to := target - player.position
		if to.length() < 2.5:
			i += 1
			continue
		main.call("simulate_walk", to.normalized(), 1.0 / 60.0, false)
	if String(main.get("current_area")) == from_area:
		main.call("simulate_walk", (exit_rect.get_center() - player.position).normalized(), 0.5, false)
	if String(main.get("current_area")) != to_area:
		printerr("[route] travou %s/%s -> %s em %s (alvo %s, area %s, i=%d/%d)" % [from_area, spawn, to_area, player.position, exit_rect, main.get("current_area"), i, path.size()])
	return String(main.get("current_area")) == to_area



## Regras: moedas, armas, escorpiões, vida, tiros e fases.
func _count(adv: Adventure, dict_name: String, kind: String = "") -> int:
	var total := 0
	var d: Dictionary = adv.get(dict_name)
	for id: String in d:
		for e: Variant in d[id]:
			if kind == "" or String((e as Dictionary)["kind"]) == kind:
				total += 1
	return total


func _adventure_tests(main: Node) -> void:
	main.call("_back_to_title")
	main.call("_start", "sophia")
	await process_frame
	var adv: Adventure = main.get("adventure")
	var player: Walker = main.get("_player")
	_check(adv.active and adv.phase == 0 and adv.health == 100, "nível 1 começa com 100% de vida")
	_check(_count(adv, "coins") == 30, "nível 1: 30 moedas (%d)" % _count(adv, "coins"))
	_check(_count(adv, "guns") == 13, "nível 1: 13 lançadores")
	_check(_count(adv, "scorps", "amarelo") == 3 and _count(adv, "scorps", "vermelho") == 2, "nível 1: 3 amarelos e 2 vermelhos")
	_check(not adv.is_night() and not adv.is_raining(), "nível 1 é de dia sem chuva")
	var areas_with_coins := 0
	for id: String in adv.coins:
		if (adv.coins[id] as Array).size() > 0:
			areas_with_coins += 1
	_check(areas_with_coins == 5, "moedas em todos os cenários")
	var map: WalkMap = main.walk_map
	var all_ok := true
	for id: String in adv.coins:
		var wm := WalkMap.new()
		wm.load_mask(String((main.areas[id] as Dictionary)["walk"]))
		for p: Vector2 in adv.coins[id]:
			if not wm.is_footprint_walkable(p, Walker.FOOT_HALF):
				all_ok = false
	_check(all_ok, "moedas sempre sobre o caminho")
	# Pegar uma arma: +10 dardos.
	var area_with_gun := ""
	for id: String in adv.guns:
		if (adv.guns[id] as Array).size() > 0:
			area_with_gun = id
			break
	main.call("load_area", area_with_gun, String(((main.areas[area_with_gun] as Dictionary)["spawns"] as Dictionary).keys()[0]))
	await process_frame
	var gp: Vector2 = (adv.guns[area_with_gun] as Array)[0]
	player.position = gp
	adv._invuln = 99.0
	adv.tick(0.016)
	_check(adv.darts == 13, "nível 1: lançador dá 13 dardos (%d)" % adv.darts)
	# Picadas: amarelo -5%, vermelho -10% na fase 1.
	adv._stung("amarelo")
	_check(adv.health == 95, "picada amarela tira 5%% (%d)" % adv.health)
	adv._stung("vermelho")
	_check(adv.health == 85, "picada vermelha tira 10%% (%d)" % adv.health)
	# Escorpião persegue e pica.
	var sc := Scorpion.new()
	sc.setup("amarelo", map, main.get("_finder"), player, 1.0)
	sc.position = player.position + Vector2(40, 0)
	if not map.is_footprint_walkable(sc.position, Scorpion.HALF):
		sc.position = player.position
	main.get("_world").add_child(sc)
	await process_frame
	var stung := false
	for i in 240:
		if sc.tick(1.0 / 60.0, false):
			stung = true
			break
	_check(sc.chasing, "escorpião persegue quando a personagem chega perto")
	_check(stung, "escorpião alcança e pica")
	sc.queue_free()
	# Atirar: dardo elimina o escorpião mais próximo.
	adv._invuln = 99.0
	var before_kills := adv.kills
	var target := Scorpion.new()
	target.setup("amarelo", map, main.get("_finder"), player, 0.0)
	target.position = player.position + Vector2(0, 30)
	main.get("_world").add_child(target)
	(adv.get("_scorp_nodes") as Array).append(target)
	await process_frame
	var darts_before := adv.darts
	_check(adv.shoot(), "atirar com dardos disponíveis")
	_check(adv.darts == darts_before - 1, "cada tiro gasta 1 dardo")
	for i in 60:
		adv.tick(1.0 / 60.0)
	_check(adv.kills == before_kills + 1, "dardo elimina o escorpião amarelo")
	adv.darts = 0
	adv._fire_cd = 0.0
	_check(not adv.shoot(), "sem dardos não atira")
	# Clique no escorpião atira nele; clique no chão só caminha.
	adv.darts = 4
	adv.weapon = "nerf"
	adv._fire_cd = 0.0
	var near_sc := Scorpion.new()
	near_sc.setup("amarelo", map, main.get("_finder"), player, 0.0)
	near_sc.position = player.position + Vector2(36, 0)
	var far_sc := Scorpion.new()
	far_sc.setup("vermelho", map, main.get("_finder"), player, 0.0)
	far_sc.position = player.position + Vector2(0, 80)
	main.get("_world").add_child(near_sc)
	main.get("_world").add_child(far_sc)
	(adv.get("_scorp_nodes") as Array).append(near_sc)
	(adv.get("_scorp_nodes") as Array).append(far_sc)
	main.call("clear_move")
	main.call("click_screen", main.call("world_to_screen", far_sc.position + Vector2(0, -6)))
	var shot_nodes: Array = adv.get("_dart_nodes")
	_check(not shot_nodes.is_empty() and (main.get("move_path") as PackedVector2Array).is_empty(), "clique no escorpião atira e não caminha")
	if not shot_nodes.is_empty():
		var dart: Dart = shot_nodes[shot_nodes.size() - 1]
		var origin := player.position + Vector2(0, -12)
		var to_far := (far_sc.position + Vector2(0, -4) - origin).normalized()
		var to_near := (near_sc.position + Vector2(0, -4) - origin).normalized()
		var aim := dart.velocity.normalized()
		_check(aim.dot(to_far) > aim.dot(to_near) + 0.15, "o tiro vai para o escorpião clicado")
		dart.queue_free()
		shot_nodes.clear()
	(adv.get("_scorp_nodes") as Array).erase(near_sc)
	(adv.get("_scorp_nodes") as Array).erase(far_sc)
	near_sc.queue_free()
	far_sc.queue_free()
	var walked := false
	for step: Vector2 in [Vector2(180, 0), Vector2(-180, 0), Vector2(0, 180), Vector2(0, -180)]:
		var ground: Vector2 = map.nearest_walkable(player.position + step, Walker.FOOT_HALF)
		if ground.distance_to(player.position) < 50.0:
			continue
		main.call("click_screen", main.call("world_to_screen", ground))
		if not (main.get("move_path") as PackedVector2Array).is_empty():
			walked = true
			break
	_check(walked and not bool(main.get("_paused")), "clique no chão caminha e não abre o mapa")
	main.call("clear_move")
	var mouse_walked := false
	for step: Vector2 in [Vector2(180, 0), Vector2(-180, 0), Vector2(0, 180), Vector2(0, -180), Vector2(120, 80), Vector2(-100, 140)]:
		var spot: Vector2 = map.nearest_walkable(player.position + step, Walker.FOOT_HALF)
		if spot.distance_to(player.position) < 50.0:
			continue
		var screen: Vector2 = main.call("world_to_screen", spot)
		if _click_blocked(main, screen):
			continue
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = screen
		ev.global_position = screen
		main.get_viewport().push_input(ev, true)
		await process_frame
		if not (main.get("move_path") as PackedVector2Array).is_empty() and not bool(main.get("_paused")):
			mouse_walked = true
			break
		main.call("clear_move")
	_check(mouse_walked, "o clique do mouse atravessa a interface e caminha")
	_check(not bool(main.get("move_running")), "um clique só caminha")
	var run_ok := false
	for step2: Vector2 in [Vector2(180, 0), Vector2(-180, 0), Vector2(0, 180), Vector2(0, -180), Vector2(120, 80), Vector2(-100, 140)]:
		var spot2: Vector2 = map.nearest_walkable(player.position + step2, Walker.FOOT_HALF)
		if spot2.distance_to(player.position) < 50.0:
			continue
		var screen2: Vector2 = main.call("world_to_screen", spot2)
		if _click_blocked(main, screen2):
			continue
		var ev2 := InputEventMouseButton.new()
		ev2.button_index = MOUSE_BUTTON_LEFT
		ev2.pressed = true
		ev2.double_click = true
		ev2.position = screen2
		ev2.global_position = screen2
		main.get_viewport().push_input(ev2, true)
		await process_frame
		if not (main.get("move_path") as PackedVector2Array).is_empty() and bool(main.get("move_running")):
			run_ok = true
			break
		main.call("clear_move")
	_check(run_ok, "clique duplo no chão corre até lá")
	main.call("clear_move")
	_check(not bool(main.get("move_running")), "parar a rota para de correr")
	adv.darts = 0
	# Completar os três objetivos (moedas, gatos, encomendas): abre o próximo.
	adv.coins_got = adv.coins_goal() - 1
	adv.cats_got = adv.cats_goal()
	adv.parcels_done = adv.parcels_goal()
	var area: String = main.current_area
	if (adv.coins[area] as Array).is_empty():
		(adv.coins[area] as Array).append(player.position)
		adv.on_area_loaded()
	player.position = (adv.coins[area] as Array)[0]
	adv.tick(0.016)
	_check(adv.overlay_open and (adv.get("_phase_screen") as Control).visible, "com os três objetivos o nível termina")
	(adv.get("_phase_button") as Button).pressed.emit()
	_check(adv.phase == 1 and adv.is_night() and not adv.is_raining(), "nível 2 é noturno")
	var lt: PointLight2D = adv.get("_light")
	_check(lt != null and absf(lt.texture_scale - 1.3 * 0.7) < 0.01, "lanterna 30%% menor (%.2f)" % (lt.texture_scale if lt != null else -1.0))
	_check(_count(adv, "coins") == 50 and adv.health == 100, "nível 2: 50 moedas e vida cheia")
	_check(_count(adv, "scorps", "amarelo") == 8 and _count(adv, "scorps", "vermelho") == 5, "nível 2: 8 amarelos e 5 vermelhos")
	_check(_count(adv, "guns") == 11 and adv.darts_per_gun() == 11, "nível 2: 11 lançadores com 11 dardos")
	adv._invuln = 0.0
	adv._stung("amarelo")
	_check(adv.health == 90, "nível 2: picada amarela tira 10%")
	adv._stung("vermelho")
	_check(adv.health == 75, "nível 2: picada vermelha tira 15%")
	adv.start_phase(2)
	_check(adv.phase == 2 and adv.is_raining() and not adv.is_night(), "nível 3 é de dia com chuva")
	_check(_count(adv, "coins") == 100 and _count(adv, "guns") == 10 and adv.darts_per_gun() == 10, "nível 3: 100 moedas e 10 lançadores com 10 dardos")
	_check(_count(adv, "scorps", "amarelo") == 10 and _count(adv, "scorps", "vermelho") == 5, "nível 3: 10 amarelos e 5 vermelhos")
	# Dificuldade por nível: dardos para matar, velocidade e coração.
	var P: Array = Adventure.PHASES
	_check(int(P[0]["hp_yellow"]) < int(P[2]["hp_yellow"]) or int(P[0]["hp_red"]) < int(P[2]["hp_red"]), "níveis difíceis pedem mais dardos")
	_check(float(P[0]["speed"]) < float(P[1]["speed"]) and float(P[2]["speed"]) <= float(P[1]["speed"]) and float(P[3]["speed"]) <= float(P[1]["speed"]), "níveis 3 e 4 não deixam o escorpião mais rápido que no nível 2")
	_check(int(P[0]["heart_every"]) < int(P[2]["heart_every"]) and int(P[0]["heart_heal"]) > int(P[2]["heart_heal"]), "coração mais raro e fraco nos níveis difíceis")
	var hp_ok := true
	for scx: Scorpion in adv.get("_scorp_nodes"):
		if scx.hp != adv.scorpion_hp(scx.kind) or absf(scx.speed_mult - float(P[2]["speed"])) > 0.001:
			hp_ok = false
	_check(hp_ok, "escorpiões do nível 3 têm vida e velocidade do nível")
	# Nível 4: noite com chuva.
	adv.start_phase(3)
	_check(adv.phase == 3 and adv.is_night() and adv.is_raining(), "nível 4 é noite com chuva")
	_check(_count(adv, "coins") == 100 and _count(adv, "guns") == 12 and adv.darts_per_gun() == 12, "nível 4: 100 moedas e 12 lançadores com 12 dardos")
	_check(_count(adv, "scorps", "amarelo") == 15 and _count(adv, "scorps", "vermelho") == 10, "nível 4: 15 amarelos e 10 vermelhos")
	_check(adv.scorpion_hp("amarelo") == 3 and adv.scorpion_hp("vermelho") == 5 and adv.heart_every() == 5 and adv.heart_heal() == 10, "nível 4: 3/5 dardos e coração a cada 5 (+10%)")
	var ag_ok := true
	for scy: Scorpion in adv.get("_scorp_nodes"):
		if absf(scy.aggro_mult - 1.25) > 0.001 or absf(scy.speed_mult - 1.0) > 0.001:
			ag_ok = false
	_check(ag_ok, "nível 4: escorpiões na velocidade do nível 2 e perseguem de mais longe")
	_check(adv.get("_rain") != null and adv.get("_ambient_mod") != null and adv.darkness >= 0.75, "noite com chuva usa o ambiente único escuro e a chuva por cima")
	adv._invuln = 0.0
	var hb := adv.health
	adv._stung("vermelho")
	_check(adv.health == hb - 20, "nível 4: picada vermelha tira 20%")
	# Folga de munição diminui a cada nível.
	var prev_ratio := 1e9
	var ratio_ok := true
	for ph: Dictionary in Adventure.PHASES:
		var need := int(ph["yellow"]) * int(ph["hp_yellow"]) + int(ph["red"]) * int(ph["hp_red"])
		var ratio := float(int(ph["guns"]) * int(ph["darts"])) / float(need)
		if ratio >= prev_ratio:
			ratio_ok = false
		prev_ratio = ratio
	_check(ratio_ok and prev_ratio > 1.0, "folga de munição cai a cada nível e o nível 4 ainda dá conta (%.2f×)" % prev_ratio)
	adv.start_phase(2)
	adv.health = 50
	adv.set("_kills_to_heart", 1)
	var hearts_before := (adv.get("_heart_nodes") as Array).size()
	adv._on_kill(player.position)
	_check((adv.get("_heart_nodes") as Array).size() == hearts_before + 1, "coração aparece após as mortes necessárias")
	adv._update_minimap()
	var has_heart_dot := false
	for d: Array in (main.get("_minimap") as Minimap).dots:
		if String(d[1]) == "coracao":
			has_heart_dot = true
	_check(has_heart_dot, "minimapa mostra o coração")
	adv._invuln = 99.0
	adv.tick(0.016)
	_check(adv.health == 50 + adv.heart_heal(), "coração recupera %d%% (%d)" % [adv.heart_heal(), adv.health])
	_check((adv.get("_heart_nodes") as Array).size() == hearts_before, "coração some ao ser pego")
	adv._invuln = 0.0
	await process_frame
	adv.health = 10
	adv._stung("vermelho")
	_check(adv.health == 0 and (adv.get("_over_screen") as Control).visible, "vida em 0% mostra fim de jogo")
	var mm: Minimap = main.get("_minimap")
	adv._update_minimap()
	var kinds := {}
	for d: Array in mm.dots:
		kinds[String(d[1])] = true
	_check(mm.show_legend and int(mm.counts["moeda"]) == (adv.get("_coin_nodes") as Array).size(), "minimapa conta as moedas da tela")
	_check(int(mm.counts["moeda_total"]) == _count(adv, "coins") and int(mm.counts["arma_total"]) == _count(adv, "guns") + _count(adv, "soakers") + _count(adv, "spreaders"), "minimapa mostra o total do nível")
	var marked := 0
	for d: Array in mm.dots:
		if String(d[1]) in ["moeda", "arma", "amarelo", "vermelho"]:
			marked += 1
	_check(marked == (adv.get("_coin_nodes") as Array).size() + (adv.get("_gun_nodes") as Array).size() + (adv.get("_scorp_nodes") as Array).size(), "minimapa marca moedas, Nerfs e escorpiões")
	# Nome da tela e nova ligação estacionamento → rua direita.
	_check(String(main.areas["condominio"]["title"]) == "Térreo", "tela principal se chama Térreo")
	_check(main.floor_of("condominio") == 2 and main.floor_of("oeste") == 0 and main.floor_of("estacionamento") == 0, "Térreo fica 2 andares acima das ruas e do estacionamento")
	_check(String(main.area_hud_text("condominio")).contains("2 andares acima da rua"), "painel indica que o Térreo é 2 andares acima")
	_check(String(main.area_hud_text("fundos")).contains("nível da rua"), "painel indica o nível da rua")
	# Elevadores: vermelho e azul ligam o Térreo ao estacionamento nos dois sentidos.
	for k: String in ["vermelho", "azul"]:
		for pair: Array in [["condominio", "estacionamento"], ["estacionamento", "condominio"]]:
			var found := false
			for e2: Dictionary in main.areas[pair[0]]["exits"]:
				if String(e2.get("elevator", "")) == k and String(e2["to"]) == pair[1] and String(e2["spawn"]) == "elev_" + k:
					found = true
			_check(found, "elevador %s leva de %s para %s" % [k, pair[0], pair[1]])
			_check((main.areas[pair[1]]["spawns"] as Dictionary).has("elev_" + k), "chegada do elevador %s em %s" % [k, pair[1]])
	var lot_red: Array = main.areas["estacionamento"]["spawns"]["elev_vermelho"]
	_check(Vector2(float(lot_red[0]), float(lot_red[1])).distance_to(Vector2(53, 358)) < 90.0, "elevador vermelho do estacionamento fica na lateral esquerda")
	var lot_blue: Array = main.areas["estacionamento"]["spawns"]["elev_azul"]
	_check(Vector2(float(lot_blue[0]), float(lot_blue[1])).distance_to(Vector2(506, 533)) < 90.0, "elevador azul do estacionamento fica junto da faixa de pedestres")
	var blue_rect := Rect2()
	for e4: Dictionary in main.areas["estacionamento"]["exits"]:
		if String(e4.get("elevator", "")) == "azul":
			var r4: Array = e4["rect"]
			blue_rect = Rect2(float(r4[0]), float(r4[1]), float(r4[2]), float(r4[3]))
	_check(not blue_rect.intersects(Rect2(470, 516, 50, 30)), "entrada do elevador azul fica na calçada, fora da faixa")
	var area_before: String = main.current_area
	main.call("load_area", "estacionamento", "elev_azul")
	var lot_map: WalkMap = main.walk_map
	_check(lot_map.is_footprint_walkable(player.position, Walker.FOOT_HALF) and not blue_rect.has_point(player.position), "quem chega pelo elevador azul pisa na calçada, fora da entrada")
	main.call("simulate_click_walk", blue_rect.get_center(), 4.0)
	_check(main.current_area == "condominio", "dá para entrar no elevador azul andando pela calçada")
	main.call("load_area", area_before, "inicio")
	var t_red: Array = main.areas["condominio"]["spawns"]["elev_vermelho"]
	_check(Vector2(float(t_red[0]), float(t_red[1])).distance_to(Vector2(738, 466)) < 90.0, "elevador vermelho do Térreo fica no ponto marcado")
	var t_blue: Array = main.areas["condominio"]["spawns"]["elev_azul"]
	_check(Vector2(float(t_blue[0]), float(t_blue[1])).distance_to(Vector2(944, 700)) < 90.0, "elevador azul do Térreo fica no ponto marcado")
	var ex_ok := false
	for e: Dictionary in main.areas["estacionamento"]["exits"]:
		if String(e["to"]) == "oeste" and int((e["rect"] as Array)[1]) == 0 and int((e["rect"] as Array)[0]) > 450 and int((e["rect"] as Array)[0]) < 700:
			ex_ok = true
	_check(ex_ok, "estacionamento liga à rua esquerda pela borda de cima")
	# Troca de personagem sem reiniciar.
	adv.health = 70
	var pos_before: Vector2 = player.position
	var phase_before: int = adv.phase
	var coins_before: int = adv.coins_got
	main.swap_character("gabriel")
	_check(String(main.character) == "gabriel" and adv.phase == phase_before and adv.health == 70 and adv.coins_got == coins_before and adv.active, "troca de personagem mantém o nível")
	_check(player.position.distance_to(pos_before) < 0.1, "troca de personagem mantém a posição")
	# Mapa em tela cheia.
	adv.overlay_open = false
	main.set("_paused", false)
	main.open_map()
	var ms: MapScreen = main.get("_map_screen")
	_check(ms.is_open() and bool(main.get("_paused")), "clicar no minimapa abre o mapa em tela cheia e pausa")
	ms.show_area("estacionamento")
	var md: Dictionary = adv.markers_for("estacionamento")
	_check(ms.current_tab() == "estacionamento" and (ms.get("_map") as Minimap).dots.size() == (md["dots"] as Array).size(), "mapa troca de cenário e mostra os itens dele")
	ms.close()
	_check(not ms.is_open() and not bool(main.get("_paused")), "Voltar fecha o mapa e retoma o jogo")
	_check(mm.visible == bool(main.get("_minimap_shown")), "fechar o mapa cheio volta ao estado anterior do minimapa")
	if mm.visible:
		main.call("_toggle_minimap")
	main.open_map()
	ms.close()
	_check(not mm.visible and not bool(main.get("_minimap_shown")), "mapa cheio não força o minimapa escondido a aparecer")
	# Escada: mais devagar e a personagem desce visualmente.
	main.load_area("condominio", "inicio")
	var st_r := Rect2(100, 586, 52, 26)
	player.position = Vector2(146, 599)
	_check(player.on_stairs() and player.stair_progress() < 0.3, "topo da escada reconhecido (%.2f)" % player.stair_progress())
	var p0: Vector2 = player.position
	for i in 6:
		player.step(Vector2.LEFT, false, 1.0 / 60.0)
	var on_d := player.position.distance_to(p0)
	player.position = Vector2(630, 790)
	p0 = player.position
	for i in 6:
		player.step(Vector2.LEFT, false, 1.0 / 60.0)
	var off_d := player.position.distance_to(p0)
	_check(on_d > 0.0 and on_d < off_d * 0.7, "na escada anda mais devagar (%.1f vs %.1f)" % [on_d, off_d])
	player.position = Vector2(104, 599)
	for i in 40:
		player.step(Vector2.ZERO, false, 1.0 / 60.0)
	var spr: AnimatedSprite2D = player.get("_sprite")
	_check(player.stair_progress() > 0.8 and spr.scale.x < Walker.SPRITE_SCALE * 0.92 and spr.position.y > 3.0, "no pé da escada a personagem fica mais baixa e menor")
	player.position = Vector2(630, 790)
	for i in 40:
		player.step(Vector2.ZERO, false, 1.0 / 60.0)
	_check(absf(spr.scale.x - Walker.SPRITE_SCALE) < 0.02 and absf(spr.position.y) < 0.5, "fora da escada volta ao normal")
	# Carros do estacionamento bloqueiam.
	main.load_area("estacionamento", "sul")
	var car_ok := true
	for cp: Vector2 in [Vector2(716, 526), Vector2(766, 570), Vector2(825, 638), Vector2(902, 715)]:
		if main.walk_map.is_point_walkable(cp):
			car_ok = false
	_check(car_ok, "carros estacionados não são caminháveis")
	var gaps_ok := true
	for gpt: Vector2 in [Vector2(813.5, 624.0), Vector2(839.0, 651.5), Vector2(787.5, 590.0)]:
		if not main.walk_map.is_footprint_walkable(gpt, Walker.FOOT_HALF):
			gaps_ok = false
	_check(gaps_ok, "dá para passar entre os carros")
	_check(main.walk_map.is_footprint_walkable(Vector2(659, 525), Walker.FOOT_HALF), "entrada do estacionamento ao lado das vagas")
	_check(main.walk_map.is_footprint_walkable(Vector2(900, 560), Walker.FOOT_HALF), "corredor das vagas é caminhável")
	var bl_to := ""
	for ex: Dictionary in (main.areas as Dictionary)["estacionamento"]["exits"]:
		var r: Array = ex["rect"]
		if int(r[0]) == 0 and int(r[1]) == 1944:
			bl_to = String(ex["to"])
	_check(bl_to == "direita", "canto inferior esquerdo do estacionamento leva à rua lateral direita")
	_check(main.walk_map.is_footprint_walkable(Vector2(58, 1962), Walker.FOOT_HALF), "saída inferior esquerda é alcançável")
	main.load_area("condominio", "inicio")
	# ---------------- Armas novas
	adv.new_game()
	var tot_so := 0
	var tot_sp := 0
	var in_terreo := 0
	for aid: String in adv.soakers:
		tot_so += (adv.soakers[aid] as Array).size()
		if aid == "condominio":
			in_terreo += (adv.soakers[aid] as Array).size()
	for aid: String in adv.spreaders:
		tot_sp += (adv.spreaders[aid] as Array).size()
		if aid == "condominio":
			in_terreo += (adv.spreaders[aid] as Array).size()
	_check(tot_so == 1 and tot_sp == 0 and in_terreo == 0, "nível 1: 1 Super Soaker, 0 Espalhadora, fora do Térreo (%d/%d)" % [tot_so, tot_sp])
	adv.start_phase(3)
	tot_so = 0
	tot_sp = 0
	for aid: String in adv.soakers:
		tot_so += (adv.soakers[aid] as Array).size()
	for aid: String in adv.spreaders:
		tot_sp += (adv.spreaders[aid] as Array).size()
	_check(tot_so == 1 and tot_sp == 2, "nível 4: 1 Super Soaker e 2 Espalhadoras (%d/%d)" % [tot_so, tot_sp])
	adv.start_phase(0)
	_check(not adv.select_weapon("soaker") and adv.weapon == "nerf", "não troca para arma que ainda não pegou")
	# Pegar a Soaker em outra tela.
	var sk_area := ""
	for aid: String in adv.soakers:
		if (adv.soakers[aid] as Array).size() > 0:
			sk_area = aid
	main.load_area(sk_area, (main.areas[sk_area]["spawns"] as Dictionary).keys()[0])
	player.position = (adv.soakers[sk_area] as Array)[0]
	adv._invuln = 99.0
	adv.tick(0.016)
	_check(adv.has_soaker and adv.weapon == "soaker" and is_equal_approx(adv.water, 100.0), "pegar a Super Soaker enche o tanque e equipa")
	# Jato: molha, deixa lento, dá dano e gasta água.
	for scx: Scorpion in adv.get("_scorp_nodes"):
		scx.position = player.position + Vector2(-400, -400)
	var sc0 := Scorpion.new()
	sc0.setup("vermelho", main.walk_map, main._finder, player, 1.0)
	sc0.hp = 2
	sc0.position = player.position + Vector2(50, 0)
	main._world.add_child(sc0)
	(adv.get("_scorp_nodes") as Array).append(sc0)
	adv.aim_point = sc0.position + Vector2(0, -4)
	adv.fire_held = true
	var w0: float = adv.water
	adv.tick(0.05)
	_check(sc0.slow_t > 1.5 and sc0.hp == 1, "jato molha (lento) e tira 1 de vida")
	for i in 12:
		adv.fire_held = true
		adv.aim_point = sc0.position + Vector2(0, -4) if is_instance_valid(sc0) else Vector2.INF
		adv.tick(0.05)
	_check(not (adv.get("_scorp_nodes") as Array).has(sc0), "jato contínuo elimina o escorpião")
	_check(adv.water < w0 - 10.0, "jato gasta água (%.0f%%)" % adv.water)
	adv.fire_held = false
	adv.aim_point = Vector2.INF
	adv.tick(0.016)
	var jet: WaterJet = adv.get("_jet")
	_check(jet != null and not jet.visible, "soltar o botão para o jato")
	# Recarga perto da piscina do Térreo.
	main.load_area("condominio", "inicio")
	player.position = Vector2(700, 640)
	var wp := Vector2.INF
	for yy in range(480, 820, 8):
		for xx in range(500, 840, 8):
			if wp == Vector2.INF and adv.near_water(Vector2(xx, yy)) and main.walk_map.is_footprint_walkable(Vector2(xx, yy), Walker.FOOT_HALF):
				wp = Vector2(xx, yy)
	_check(wp != Vector2.INF and not adv.near_water(Vector2(140, 599)), "há borda de piscina caminhável para recarregar")
	player.position = wp
	adv.water = 10.0
	adv.tick(1.0)
	_check(adv.water > 40.0, "perto da água o tanque recarrega (%.0f%%)" % adv.water)
	# Chuva recarrega devagar em qualquer lugar.
	adv.start_phase(2)
	adv.has_soaker = true
	player.position = Vector2(140, 599)
	adv.water = 0.0
	adv.tick(1.0)
	_check(adv.water > 3.0 and adv.water < 8.0, "na chuva a Soaker recarrega devagar (%.1f%%)" % adv.water)
	# Espalhadora: 5 dardos, 1 cartucho, alcance curto.
	adv.has_spreader = true
	adv.cartridges = 2
	_check(adv.select_weapon("espalhadora"), "troca para a Espalhadora")
	var nd := (adv.get("_dart_nodes") as Array).size()
	adv.set("_fire_cd", 0.0)
	adv.shoot(player.position + Vector2(100, 0))
	var darts_now: Array = adv.get("_dart_nodes")
	_check(darts_now.size() - nd == 5 and adv.cartridges == 1, "Espalhadora solta 5 dardos e gasta 1 cartucho")
	var ang_ok := true
	for dd: Dart in darts_now.slice(nd):
		var base_dir := (player.position + Vector2(100, 0) - (player.position + Vector2(0, -9))).normalized()
		if absf(dd.velocity.angle_to(base_dir)) > deg_to_rad(21) or dd.max_range > 150.0:
			ang_ok = false
	_check(ang_ok, "dardos em leque de 40° e alcance curto")
	adv.set("_fire_cd", 0.0)
	adv.cartridges = 0
	_check(not adv.shoot(player.position + Vector2(100, 0)), "sem cartuchos não atira")
	# Troca com Q (ciclo) e o painel mostra a arma.
	adv.select_weapon("nerf")
	adv.cycle_weapon()
	_check(adv.weapon == "soaker", "Q passa para a próxima arma que você tem")
	_check(String((adv.get("_dart_label") as Label).text).begins_with("Água"), "painel mostra a munição da arma atual")
	var mk: Dictionary = adv.markers_for(String(main.current_area))
	_check(mk.has("dots"), "minimapa aceita as armas novas")
	_rain_rule_tests(main, adv, player)
	adv.start_phase(0)
	main.call("_back_to_title")
	_check(not adv.is_night() and not adv.is_raining() and not adv.active, "voltar ao início desliga noite, chuva e o jogo")


func _label_text(n: Node) -> String:
	var blob := ""
	if n is Label:
		blob += (n as Label).text + "\n"
	for c: Node in n.get_children():
		blob += _label_text(c)
	return blob


func _walk_dist(player: Walker, origin: Vector2, dir: Vector2, frames: int, scale: float) -> float:
	player.position = origin
	player.set_weather_move(scale, 0.0)
	var p0 := player.position
	for i in frames:
		player.step(dir, false, 1.0 / 60.0)
	return player.position.distance_to(p0)


func _rain_rule_tests(main: Node, adv: Adventure, player: Walker) -> void:
	var title := _label_text(main.get("_title_screen"))
	_check(title.find("Super Soaker") >= 0 and title.find("Espalhadora") >= 0, "título explica as armas")
	_check(title.find("poça") >= 0 and title.find("capa") >= 0 and title.find("ralos") >= 0, "título explica a chuva e os ralos")
	_check(adv.level_banner(3) == "Nível 4 — escorpiões saindo dos ralos! Tampe os bueiros", "banner do nível 4")
	adv.start_phase(0)
	_check(adv.puddles.is_empty() and adv.drains.is_empty() and not adv.is_raining(), "nível 1 não tem chuva nem ralo")
	_check((main.get("_area_banner") as Label).text == adv.level_banner(0), "faixa do nível 1 fala do Nerf")
	adv.start_phase(1)
	_check(adv.is_night() and not adv.is_raining() and (main.get("_area_banner") as Label).text == adv.level_banner(1), "faixa do nível 2 fala da noite")
	adv.start_phase(2)
	_check((main.get("_area_banner") as Label).text == adv.level_banner(2), "banner do nível 3 anuncia a chuva")
	var puddle_n := 0
	var coat_n := 0
	for id: String in adv.puddles:
		puddle_n += (adv.puddles[id] as Array).size()
	for id: String in adv.coats:
		coat_n += (adv.coats[id] as Array).size()
	_check(puddle_n > 0 and coat_n == 1 and adv.drains.is_empty(), "nível 3: poças e 1 capa, sem ralo (%d/%d)" % [puddle_n, coat_n])
	var grew: Dictionary = {}
	for gid: String in adv.puddles:
		if not (adv.puddles[gid] as Array).is_empty():
			grew = (adv.puddles[gid] as Array)[0]
			break
	var r0 := float(grew["radius"])
	adv._grow_puddles(1.0)
	_check(float(grew["radius"]) > r0 and float(grew["radius"]) <= Adventure.PUDDLE_MAX_R, "poça cresce até o limite")
	var saw_puddle := false
	for id: String in main.areas:
		for dot: Array in (adv.markers_for(id)["dots"] as Array):
			if String(dot[1]) == "poca":
				saw_puddle = true
	_check(saw_puddle, "mapa mostra as poças")
	var grass := Vector2(630, 790)
	_check(String(main.floor_kind(grass)) == "grama" and not bool(main.call("is_occluded", grass)), "praça é grama e não é abrigo")
	var wm: WalkMap = main.walk_map
	adv.puddles["condominio"] = [{"center": grass, "radius": 24.0, "max_radius": 24.0}]
	player.position = grass
	adv.coat_t = 0.0
	adv.apply_move_modifiers()
	_check(is_equal_approx(player.speed_scale, Adventure.PUDDLE_SLOW) and player.slip_brake == 0.0, "na poça da grama anda 30% mais devagar e não escorrega")
	var full := _walk_dist(player, grass, Vector2.LEFT, 8, 1.0)
	var slow := _walk_dist(player, grass, Vector2.LEFT, 8, Adventure.PUDDLE_SLOW)
	_check(full > 4.0 and slow / full > 0.62 and slow / full < 0.78, "o passo na poça fica em 70%% (%.1f/%.1f)" % [slow, full])
	var outside := grass + Vector2(36, 0)
	if not wm.is_footprint_walkable(outside, Scorpion.HALF):
		outside = grass + Vector2(-36, 0)
	var sc := Scorpion.new()
	sc.setup("amarelo", wm, main.get("_finder"), player, 1.0)
	sc.avoid = Callable(adv, "in_puddle")
	sc.position = outside
	main.get("_world").add_child(sc)
	sc._try((grass - outside).normalized() * 48.0)
	_check(not adv.in_puddle(sc.position), "escorpião não entra na poça")
	sc.queue_free()
	var bege := Vector2.INF
	var cover := Vector2.INF
	for y in range(0, wm.height * WalkMap.CELL, 12):
		for x in range(0, wm.width * WalkMap.CELL, 12):
			var p := Vector2(x, y)
			if not wm.is_footprint_walkable(p, Walker.FOOT_HALF):
				continue
			var on_stair := false
			for st: Dictionary in player.stairs:
				if (st["rect"] as Rect2).has_point(p):
					on_stair = true
			if on_stair:
				continue
			if cover == Vector2.INF and bool(main.call("is_occluded", p)):
				cover = p
			if bege == Vector2.INF and String(main.floor_kind(p)) in ["bege", "terracota"] and not bool(main.call("is_occluded", p)):
				bege = p
		if bege != Vector2.INF and cover != Vector2.INF:
			break
	_check(bege != Vector2.INF, "há piso bege ou terracota caminhável")
	_check(cover != Vector2.INF, "há abrigo sob a torre")
	if bege == Vector2.INF or cover == Vector2.INF:
		return
	adv.puddles["condominio"] = []
	player.position = bege
	adv.coat_t = 0.0
	adv.apply_move_modifiers()
	_check(player.slip_brake == Adventure.SLIP_BRAKE, "bege/terracota escorrega na chuva")
	var slid := 0.0
	for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		player.position = bege
		adv.apply_move_modifiers()
		var before := player.position
		player.step(dir, false, 0.12)
		if player.position.distance_to(before) < 3.0:
			continue
		var p0 := player.position
		for i in 18:
			player.step(Vector2.ZERO, false, 1.0 / 60.0)
		slid = maxf(slid, player.position.distance_to(p0))
	_check(slid > 4.0, "no piso escorregadio a personagem demora a parar (%.1f)" % slid)
	player.position = grass
	player.set_weather_move(1.0, 0.0)
	player.step(Vector2.LEFT, false, 0.05)
	var g0 := player.position
	player.step(Vector2.ZERO, false, 1.0 / 60.0)
	_check(player.position.distance_to(g0) < 0.2, "na grama o passo para na hora")
	player.position = bege
	adv.coat_t = Adventure.COAT_SECONDS
	adv.apply_move_modifiers()
	_check(player.slip_brake == 0.0, "a capa evita o escorregão")
	player.position = cover
	adv.coat_t = 0.0
	adv.apply_move_modifiers()
	_check(player.slip_brake == 0.0 and adv.in_dry_shelter(cover), "no abrigo não escorrega")
	adv.darts = 4
	adv.select_weapon("nerf")
	adv.set("_fire_cd", 0.0)
	player.position = grass
	_check(adv.shoot(grass + Vector2(90, 0)), "atira na chuva")
	var wet: Dart = (adv.get("_dart_nodes") as Array).back()
	_check(is_equal_approx(wet.max_range, Dart.RANGE * Adventure.DART_RAIN_RANGE), "dardo molhado perde 30% de alcance")
	adv.set("_fire_cd", 0.0)
	player.position = cover
	_check(adv.shoot(cover + Vector2(90, 0)), "atira no abrigo")
	var dry: Dart = (adv.get("_dart_nodes") as Array).back()
	_check(is_equal_approx(dry.max_range, Dart.RANGE), "no abrigo o dardo volta ao alcance normal")
	adv.health = 40
	adv.set("_shelter_known", true)
	adv.set("_in_shelter", false)
	adv._update_shelter()
	_check(adv.health == 45, "abrigo seco cura +5%")
	adv.health = 80
	adv.set("_invuln", 0.0)
	adv.coat_t = Adventure.COAT_SECONDS
	adv._stung("amarelo")
	_check(adv.health == 75, "capa reduz a picada pela metade")
	player.position = grass
	adv._update_weather(Adventure.COAT_SECONDS)
	_check(adv.coat_t == 0.0, "a capa dura 20 segundos")
	adv.start_phase(1)
	adv._phase_complete()
	var done := String((adv.get("_phase_text") as Label).text)
	_check(done.find("Super Soaker") >= 0 and done.find("chuva") >= 0, "nível concluído explica armas e a chuva")
	adv.start_phase(3)
	_check(adv.is_night() and adv.is_raining() and adv.drains.size() == Adventure.DRAIN_COUNT, "nível 4: noite, chuva e 3 ralos")
	_check((main.get("_area_banner") as Label).text == adv.level_banner(3), "banner do nível 4 fala dos ralos")
	var saw_drain := false
	for id: String in main.areas:
		for dot: Array in (adv.markers_for(id)["dots"] as Array):
			if String(dot[1]).begins_with("bueiro"):
				saw_drain = true
	_check(saw_drain, "mapa mostra os bueiros")
	for i in 10:
		adv._spawn_from_drain()
	_check(adv.drain_alive() == Adventure.DRAIN_CAP, "ralos param no limite de escorpiões (%d)" % adv.drain_alive())
	var drain: Dictionary = adv.drains[0]
	main.load_area(String(drain["area"]), (main.areas[drain["area"]]["spawns"] as Dictionary).keys()[0])
	player.position = drain["pos"]
	adv.set("_invuln", 99.0)
	adv._update_drains(Adventure.DRAIN_SEAL_TIME)
	_check(bool(drain["sealed"]), "ficar 2s no ralo tampa o bueiro")
	var bolt_sc := Scorpion.new()
	bolt_sc.setup("amarelo", main.walk_map, main.get("_finder"), player, 0.0)
	bolt_sc.position = player.position
	main.get("_world").add_child(bolt_sc)
	(adv.get("_scorp_nodes") as Array).append(bolt_sc)
	adv.set("_kills_to_heart", 99)
	adv.health = 100
	adv.coat_t = 0.0
	adv.set("_bolt", {"pos": player.position, "left": 0.01})
	adv._update_bolts(0.02)
	_check(not (adv.get("_scorp_nodes") as Array).has(bolt_sc), "o raio mata o escorpião no círculo")
	_check(adv.health == 90, "o raio tira 10% da personagem")
	adv.health = 100
	adv.coat_t = 5.0
	adv.set("_bolt", {"pos": player.position, "left": 0.01})
	adv._update_bolts(0.02)
	_check(adv.health == 95, "com a capa o raio tira metade")
	var reveal_sc := Scorpion.new()
	reveal_sc.setup("vermelho", main.walk_map, main.get("_finder"), player, 0.0)
	reveal_sc.position = player.position + Vector2(20, 0)
	main.get("_world").add_child(reveal_sc)
	(adv.get("_scorp_nodes") as Array).append(reveal_sc)
	adv.set("_reveal_t", Adventure.REVEAL_TIME)
	adv.set("_invuln", 99.0)
	adv.tick(0.02)
	_check(reveal_sc.revealed and reveal_sc.get("_sprite").material is CanvasItemMaterial, "relâmpago revela o escorpião fora da lanterna")
	adv.start_phase(2)
	adv._phase_complete()
	_check(String((adv.get("_phase_text") as Label).text).find("bueiro") >= 0, "nível concluído avisa dos ralos do nível 4")


## Coop online, mundo vivo e placar: estrutura e regras locais (rede é testada à parte).
func _coop_living_tests(main: Node) -> void:
	var adv: Adventure = main.get("adventure")
	_check(main.get("coop_client") != null, "cliente coop existe")
	_check(main.get("_room_screen") != null, "tela de sala existe")
	_check(main.get("_scores_screen") != null, "tela de recordes existe")
	_check(not bool(main.get("coop")), "solo continua sem coop")
	# Mundo vivo: moradores no condomínio, sem carros em movimento.
	main.load_area("condominio", "inicio")
	var living: LivingWorld = main.get("living")
	_check(living.resident_count() > 0, "moradores passeando no condomínio (%d)" % living.resident_count())
	_check(not living.has_method("lane_count"), "sem carros em movimento no mundo vivo")
	# Balões dos moradores: frase da lista, sem repetir em sequência, com cooldown.
	_check(Resident.PHRASES.size() >= 20, "moradores têm frases variadas (%d)" % Resident.PHRASES.size())
	var last := -1
	var no_repeat := true
	for i in 40:
		var idx := Resident.pick_phrase(last)
		if idx == last or idx < 0 or idx >= Resident.PHRASES.size():
			no_repeat = false
		last = idx
	_check(no_repeat, "frase sorteada não repete a anterior")
	var npc: Resident = (living.get("_residents") as Array)[0]
	npc.set("_was_near", false)
	npc.set("_cooldown", 0.0)
	var spoke := npc.update_bubble(0.016, npc.position + Vector2(40, 0), true)
	_check(spoke and npc.bubble_visible() and npc.bubble_text() in Resident.PHRASES, "morador fala ao jogador chegar perto")
	var first_text := npc.bubble_text()
	npc.update_bubble(Resident.BUBBLE_SECONDS + 0.1, npc.position + Vector2(40, 0), true)
	_check(not npc.bubble_visible(), "balão some sozinho")
	_check(not npc.update_bubble(0.016, npc.position + Vector2(40, 0), true), "cooldown evita repetir com o jogador perto")
	npc.update_bubble(Resident.COOLDOWN_SECONDS + 0.1, npc.position + Vector2(400, 0), true)
	_check(npc.update_bubble(0.016, npc.position + Vector2(40, 0), true) and npc.bubble_text() != first_text, "depois de afastar e voltar, fala outra frase")
	for area_id: String in ["oeste", "fundos", "direita", "estacionamento"]:
		var spawn: String = (main.areas[area_id]["spawns"] as Dictionary).keys()[0]
		main.load_area(area_id, spawn)
		_check(living.resident_count() > 0, "moradores em %s" % area_id)
	# Ciclo dia/noite: fase de dia escurece até o entardecer; noite é noite.
	adv.start_phase(0)
	adv.set("_ambient_t", Adventure.CYCLE_SECONDS * 0.5)
	adv._update_ambient(0.0)
	_check(adv.darkness > 0.3 and adv.darkness <= 0.45, "entardecer no nível de dia (%.2f)" % adv.darkness)
	_check(not adv.is_night(), "entardecer ainda não é noite")
	adv.start_phase(1)
	_check(adv.is_night() and adv.darkness >= 0.75, "nível 2 continua noite")
	# Pontuação e snapshot do anfitrião.
	adv.start_phase(0)
	adv.coins_got = 10
	adv.kills = 4
	adv.health = 80
	_check(adv.current_score(false) == 10 * 10 + 4 * 25 + 100, "pontuação soma moedas, escorpiões e nível")
	var snap := adv.world_snapshot()
	_check(String(snap["t"]) == "world" and int(snap["coins_got"]) == 10, "snapshot do mundo leva o placar")
	# Coleta confirmada pelo anfitrião.
	var area_coins: Array = adv.coins[main.current_area]
	if not area_coins.is_empty():
		var before := adv.coins_got
		adv.host_collect(String(main.current_area), area_coins[0])
		_check(adv.coins_got == before + 1, "anfitrião confirma moeda coletada por convidado")
	# Texto de compartilhar leva score e link.
	var text := ScoreClient.share_text(1234, 2, "Sophia")
	_check(text.find("1234") >= 0 and text.find("animavillage.pages.dev") >= 0, "texto de compartilhar com recorde e link")


## Missões: resgate de gatos e encomendas perdidas.
func _mission_tests(main: Node) -> void:
	var adv: Adventure = main.get("adventure")
	var player: Walker = main.get("_player")
	# Cores distintas: pelo menos 6 variantes.
	var names := VillageCat.variant_names()
	var bodies := {}
	for v: Dictionary in VillageCat.VARIANTS:
		bodies[str(v["body"])] = true
	_check(names.size() >= 6 and bodies.size() == names.size(), "gatos têm pelo menos 6 cores distintas")
	# Quantidades por nível e uma encomenda por vez.
	var expected := [[3, 2], [4, 3], [5, 4], [6, 5]]
	for i in 4:
		adv.start_phase(i)
		var total_cats := 0
		var seen_variants := {}
		for area_id: String in adv.cats:
			for c: Dictionary in adv.cats[area_id]:
				total_cats += 1
				seen_variants[int(c["variant"])] = true
		_check(adv.cats_goal() == expected[i][0] and total_cats == expected[i][0],
			"nível %d tem %d gatos" % [i + 1, expected[i][0]])
		_check(seen_variants.size() == total_cats, "gatos do nível %d têm cores diferentes" % (i + 1))
		_check(not (adv.cats.get("condominio", []) as Array).is_empty(),
			"nível %d tem pelo menos um gato no Térreo" % (i + 1))
		_check(adv.parcels_goal() == expected[i][1]
			and String(adv.parcel.get("state", "")) == "waiting"
			and int(adv.parcel.get("tower", 0)) >= 1 and int(adv.parcel.get("tower", 0)) <= 10,
			"nível %d tem %d encomendas, uma esperando" % [i + 1, expected[i][1]])
	_check(adv.towers.size() == 10, "dez torres de destino")
	# Resgate incrementa e não conta duas vezes.
	adv.start_phase(0)
	var first_cat: Dictionary = {}
	for area_id: String in adv.cats:
		if not (adv.cats[area_id] as Array).is_empty():
			first_cat = adv.cats[area_id][0]
	_check(adv._rescue_cat(String(first_cat["id"]), first_cat["pos"], false) and adv.cats_got == 1,
		"gato resgatado incrementa o contador")
	_check(not adv._rescue_cat(String(first_cat["id"]), first_cat["pos"], false) and adv.cats_got == 1,
		"mesmo gato não conta duas vezes")
	# Encomenda: pegar mostra balão com a torre; próxima só após entregar.
	adv.start_phase(0)
	var tower := int(adv.parcel["tower"])
	var parcel_area := String(adv.parcel["area"])
	var dots: Array = adv.markers_for(parcel_area)["dots"]
	_check(dots.any(func(d: Array) -> bool: return String(d[1]) == "encomenda"),
		"encomenda perdida aparece no minimapa")
	_check(adv._pick_parcel(player, "", true) and String(adv.parcel["state"]) == "carried",
		"pegar a encomenda deixa o jogador carregando")
	var bubble: SpeechBubble = adv.get("_carry_bubble")
	_check(bubble != null and bubble.visible
		and bubble.text().contains("Torre %d" % tower),
		"balão sobre o jogador diz a torre de destino")
	_check(not adv._pick_parcel(player, "", false), "não pega segunda encomenda carregando uma")
	var tower_dots: Array = adv.markers_for("condominio")["dots"]
	_check(tower_dots.any(func(d: Array) -> bool: return String(d[1]) == "torre"),
		"torre de destino marcada no minimapa do Térreo")
	# Torre errada não entrega.
	var wrong := 1 if tower != 1 else 2
	player.position = adv.tower_pos(wrong)
	adv._tick_missions(0.016)
	_check(adv.parcels_done == 0 and String(adv.parcel["state"]) == "carried",
		"torre errada não aceita a encomenda")
	# Torre certa entrega e só então a próxima aparece (outra torre).
	player.position = adv.tower_pos(tower)
	adv._tick_missions(0.016)
	_check(adv.parcels_done == 1 and String(adv.parcel["state"]) == "waiting"
		and int(adv.parcel["tower"]) != tower,
		"entregar faz a próxima encomenda aparecer")
	# Vitória exige moedas + gatos + encomendas.
	adv.start_phase(0)
	adv.banked_cats = 0
	adv.banked_parcels = 0
	adv.coins_got = adv.coins_goal()
	adv.cats_got = adv.cats_goal()
	adv.parcels_done = adv.parcels_goal() - 1
	_check(not adv.objectives_complete() and not adv._check_objectives(),
		"moedas e gatos sem encomendas não concluem o nível")
	adv.parcels_done = adv.parcels_goal()
	_check(adv.objectives_complete() and adv._check_objectives() and adv.banked_cats == adv.cats_goal(),
		"os três objetivos completos concluem o nível")
	# Pontuação das missões.
	adv.start_phase(0)
	adv.banked_coins = 0
	adv.banked_kills = 0
	adv.banked_cats = 0
	adv.banked_parcels = 0
	adv.coins_got = 0
	adv.kills = 0
	adv.cats_got = 2
	adv.parcels_done = 1
	_check(adv.current_score(false) == 2 * 50 + 75 + 100,
		"pontuação soma gato +50 e encomenda +75")
	# Coop: snapshot e confirmações do anfitrião.
	adv.start_phase(0)
	var snap := adv.world_snapshot()
	_check((snap["cats"] as Array).size() == adv.cats_goal()
		and String((snap["parcel"] as Dictionary)["state"]) == "waiting",
		"snapshot leva gatos e encomenda")
	var cat_area := ""
	var cat_row: Dictionary = {}
	for area_id: String in adv.cats:
		if not (adv.cats[area_id] as Array).is_empty():
			cat_area = area_id
			cat_row = adv.cats[area_id][0]
	adv.host_collect(cat_area, cat_row["pos"], "gato", "convidado1", {"id": String(cat_row["id"])})
	_check(adv.cats_got == 1, "anfitrião confirma gato resgatado por convidado")
	var p_area := String(adv.parcel["area"])
	var p_tower := int(adv.parcel["tower"])
	adv.host_collect(p_area, adv.parcel["pos"], "encomenda_pegar", "convidado1", {})
	_check(String(adv.parcel["state"]) == "carried" and String(adv.parcel["carrier"]) == "convidado1",
		"anfitrião confirma encomenda pega por convidado")
	adv.host_collect("condominio", adv.tower_pos(p_tower), "encomenda_entregar", "convidado1",
		{"tower": 1 if p_tower != 1 else 2})
	_check(adv.parcels_done == 0, "anfitrião recusa entrega na torre errada")
	adv.host_collect("condominio", adv.tower_pos(p_tower), "encomenda_entregar", "convidado1",
		{"tower": p_tower})
	_check(adv.parcels_done == 1 and String(adv.parcel["state"]) == "waiting",
		"anfitrião confirma entrega e sorteia a próxima")
	# Balão compacto: primeiro uso não explode e cabe em retrato/paisagem.
	var win := main.get_window()
	var longest := ""
	for phrase: String in Resident.PHRASES:
		if phrase.length() > longest.length():
			longest = phrase
	for win_size: Vector2i in [Vector2i(390, 844), Vector2i(844, 390)]:
		win.size = win_size
		main._relayout()
		var npc := Resident.new()
		main.add_child(npc)
		npc.position = Vector2(600, 600)
		npc.speak()
		var b: SpeechBubble = npc.get("_bubble")
		_check(b.bubble_size().y <= 80.0,
			"primeiro balão não vira caixa gigante (%s)" % str(b.bubble_size()))
		b.show_text(longest, 3.4)
		var canvas_w := b.bubble_size().x * b.scale.x * 1.25
		_check(canvas_w <= 0.7 * win.content_scale_size.x and b.bubble_size().y <= 80.0,
			"balão da frase mais longa cabe em %s (%s)" % [str(win_size), str(b.bubble_size())])
		npc.queue_free()
	win.size = Vector2i(1280, 720)
	main._relayout()
	adv.start_phase(0)
