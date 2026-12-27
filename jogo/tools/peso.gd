# Peso do jogo de agora (27/12: floresta + estação), na qualidade do celular: chamadas de desenho, objetos, triângulos e
# ms de processador por quadro em pontos fixos, e quanto cai desligando cada parte (o que pesa de verdade).
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 --resolution 320x180 -s res://tools/peso.gd -- [qualidade=1] [lugar | tudo] [so_total]
extends SceneTree

const LUGARES: Dictionary = {"trilha": [Vector2(-62, 150), 0.4], "mata": [Vector2(-140, 120), 2.0], "estacao_fora": [Vector2(-300, 306), 0.0], "corredor": [Vector2(-314, 278), -1.57]}


func _mede() -> Array:
	for i in 2: await process_frame
	RenderingServer.render_loop_enabled = true  # desenha só o quadro medido (rodar com --fixed-fps 60)
	for i in 2: await process_frame
	RenderingServer.render_loop_enabled = false
	return [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	Config.v.qualidade = int(args[0]) if args.size() > 0 else 1
	Config.v.sombras = Config.qualidade().sombra > 0
	main.iniciar_solo("Peso")
	for i in 40: await process_frame
	Config.aplica(self)
	main.ciclo.tempo = 100.0
	main.ciclo.set_process(false)
	var j: Jogador = main.jogador
	j.vida = 1000000000
	main.set_process(false)
	Estilo.passa()
	for z in main.zumbis.get_children(): z.free()
	var cls := {}
	for nome: String in LUGARES:
		if args.size() > 1 and args[1] != "tudo" and args[1] != nome:
			continue
		var l: Vector2 = LUGARES[nome][0]
		j.global_position = Bairro.ORIGEM + Vector3(l.x, main.bairro.altura(l) + 0.2, l.y)
		j.camera.virar(LUGARES[nome][1], 0.0)
		for i in 60: await process_frame
		var t: Array = await _mede()
		print("PESO q%d %-13s %5d chamadas %5d objetos %6.0f mil triângulos" % [int(Config.v.qualidade), nome, t[0], t[1], t[2]])
		if args.size() > 2:
			continue
		var grupos: Dictionary = {}
		for g: Node in root.find_children("*", "GeometryInstance3D", true, false):
			var n: String = String(g.name)
			var pai: Node = g.get_parent()
			while pai and pai.get_script() == null: pai = pai.get_parent()
			var k: String = (pai.get_script() as Script).resource_path.get_file() if pai else "?"
			if n.begins_with("Lote_veg"): k = "arvore perto"
			elif n.begins_with("Longe_"): k = "arvore longe"
			elif n.begins_with("Lote_"): k = "outros lotes"
			elif k == "bairro.gd": k = "bairro: " + n.rstrip("0123456789_@").left(16)
			if not grupos.has(k): grupos[k] = []
			if (g as Node3D).visible: grupos[k].append(g)
		var ganho: Array = []
		print("     grupos ", grupos.size(), " ", Time.get_ticks_msec())
		for k: String in grupos:
			if grupos[k].is_empty(): continue
			for g: Node3D in grupos[k]: g.visible = false
			var d: Array = await _mede()
			for g: Node3D in grupos[k]: g.visible = true
			if OS.has_environment("VERBOSO"): print("     . ", k, " ", grupos[k].size(), " nós, ", Time.get_ticks_msec(), " ms: -", t[0] - d[0], " chamadas -", int(t[2] - d[2]), " mil tri")
			if t[0] - d[0] >= 4 or t[2] - d[2] > 5.0:
				ganho.append([t[0] - d[0], t[2] - d[2], k, grupos[k].size()])
		main.controles.visible = false
		var h: Array = await _mede()
		main.controles.visible = true
		ganho.append([t[0] - h[0], t[2] - h[2], "TELA (HUD)", 0])
		var sol: DirectionalLight3D = get_first_node_in_group("sol")
		var s0: bool = sol.shadow_enabled
		sol.shadow_enabled = false
		var ss: Array = await _mede()
		sol.shadow_enabled = s0
		ganho.append([t[0] - ss[0], t[2] - ss[2], "SOMBRA DO SOL", 0])
		ganho.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for g: Array in ganho.slice(0, 14):
			print("     -%4d chamadas -%5.0f mil tri  %s (%d nós)" % g)
	quit()
