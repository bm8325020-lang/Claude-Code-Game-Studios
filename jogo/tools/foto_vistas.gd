# Fotos rápidas do jogo com a câmera do jogador em pontos dados: x,z,giro(graus),olhar(rad)[,altura];... numa folha 2 por linha.
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 -s res://tools/foto_vistas.gd -- saida.png "x,z,giro,olhar;..." [qualidade] [tempo do dia] [hud=0]
extends SceneTree


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false  # desenha só os quadros da foto (exige --fixed-fps)
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	Config.v.qualidade = int(args[2]) if args.size() > 2 else 1
	Config.v.resolucao = 1.0
	Config.v.sombras = true
	Config.v.terceira = OS.has_environment("TERCEIRA")
	main.iniciar_solo("Foto")
	for i in 40: await process_frame
	Config.aplica(self)
	root.scaling_3d_scale = 1.0
	main.ciclo.tempo = float(args[3]) if args.size() > 3 else 100.0
	if OS.has_environment("CLIMA"):
		main.ciclo.clima = OS.get_environment("CLIMA")
	var j: Jogador = main.jogador
	j.vida = 1000000000
	main.controles.visible = args.size() > 4 and args[4] == "1"
	for z in main.zumbis.get_children(): z.free()
	if OS.has_environment("BUNKER"):  # porta do bunker já aberta
		get_first_node_in_group("bunker").call("_abre")
	var vs: PackedStringArray = args[1].split(";")
	var o := Image.create(1280, 360 * ((vs.size() + 1) / 2), false, Image.FORMAT_RGB8)
	for k in vs.size():
		var v: PackedStringArray = vs[k].split(",")
		var l := Vector2(float(v[0]), float(v[1]))
		j.global_position = Bairro.ORIGEM + Vector3(l.x, main.bairro.altura(l) + 0.2, l.y)
		if v.size() > 4:
			j.global_position.y = Bairro.ORIGEM.y + float(v[4])
		if Estacao.atual and Estacao.atual.dentro(j.global_position + Vector3.UP):
			j.global_position.y = Estacao.atual.global_position.y + 0.2
		for i in 100:
			j.camera.virar(deg_to_rad(float(v[2])), float(v[3]) if v.size() > 3 else 0.0)
			await process_frame
		for g in main.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Grama):  # a máscara da grama sai de outra linha de execução, em tempo real
			while not g._pronta:
				OS.delay_msec(5)
				await process_frame
			for i in 240: await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 4: await process_frame
		var im := root.get_viewport().get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		im.convert(Image.FORMAT_RGB8)
		im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		o.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(640 * (k % 2), 360 * (k / 2)))
	print("VISTAS ", o.save_png(args[0]))
	quit()
