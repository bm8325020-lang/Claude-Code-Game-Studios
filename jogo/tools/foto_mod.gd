# Foto "de mod": terceira pessoa, arma na mão e um bando de infectados vindo (27/12, dono: "não parece mod de GTA").
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 -s res://tools/foto_mod.gd -- saida.png "x,z,giro;..." [qualidade] [tempo] [n zumbis]
extends SceneTree


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	Config.v.qualidade = int(args[2]) if args.size() > 2 else 1
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	main.iniciar_solo("FotoMod")
	RenderingServer.render_loop_enabled = false  # só desenha perto da foto (precisa de --fixed-fps 60)
	for i in 90: await process_frame
	main.ciclo.tempo = float(args[3]) if args.size() > 3 else 100.0
	main.ciclo.set_process(true)
	for z in main.zumbis.get_children(): z.free()
	var j: Jogador = main.jogador
	Config.v.terceira = OS.get_environment("PRIMEIRA") == ""
	j.ganhar("smg", 1); j.arma = "smg"
	if OS.get_environment("ARMA") != "":
		j.ganhar(OS.get_environment("ARMA"), 1)
		j.arma = OS.get_environment("ARMA")
	j.ganhar("municao", 60)
	var imgs: Array[Image] = []
	for l: String in args[1].split(";"):
		var v: PackedStringArray = l.split(",")
		var p := Vector2(float(v[0]), float(v[1]))
		var giro: float = deg_to_rad(float(v[2]))
		j.vida = 1000000
		j.global_position = Bairro.ORIGEM + Vector3(p.x, main.bairro.altura(p) + 0.3, p.y)
		j.velocity = Vector3.ZERO
		var frente := Vector2(-sin(giro), -cos(giro))
		for z in main.zumbis.get_children(): z.free()
		for k in (int(args[4]) if args.size() > 4 else 9):
			var q: Vector2 = p + frente * (7.0 + k * 2.1) + frente.orthogonal() * (float((k * 37) % 11) - 5.0)
			main.spawner_zumbis.spawn({"pos": Bairro.ORIGEM + Vector3(q.x, main.bairro.altura(q) + 0.2, q.y)})
		j.camera.virar(giro, 0.02)
		for i in 60: await process_frame
		if OS.get_environment("LADO") != "":  # câmera ao lado do jogador, para ver a pegada da arma
			var c := Camera3D.new()
			main.add_child(c)
			c.global_position = j.global_position + Vector3(frente.orthogonal().x, 0, frente.orthogonal().y) * 2.6 + Vector3(0, 1.3, 0)
			c.look_at(j.global_position + Vector3(0, 1.1, 0))
			c.current = true
			print("CANO x MIRA graus: ", rad_to_deg(j.fogo().global_basis.z.angle_to(-j.camera.cam.global_basis.z)))
			print("ARMA ", j.arma, " vis ", j.fogo().is_visible_in_tree(), " em ", j.fogo().global_position - j.global_position, " escala ", j.fogo().global_basis.get_scale())
		if OS.get_environment("MIRA") != "":
			j.mira_travada = true
		RenderingServer.render_loop_enabled = true
		for i in 25: await process_frame
		var im: Image = root.get_viewport().get_texture().get_image()
		im.resize(960, 540)
		im.convert(Image.FORMAT_RGB8)
		imgs.append(im)
		RenderingServer.render_loop_enabled = false
	var out := Image.create(960, 540 * imgs.size(), false, Image.FORMAT_RGB8)
	for k in imgs.size():
		out.blit_rect(imgs[k], Rect2i(0, 0, 960, 540), Vector2i(0, k * 540))
	out.save_png(args[0])
	quit()
