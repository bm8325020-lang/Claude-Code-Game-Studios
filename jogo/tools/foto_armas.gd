# Cada arma na tela em primeira pessoa, 3 por linha: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 -s res://tools/foto_armas.gd -- saida.png [tempo do dia]
extends SceneTree

const QUAIS: Array[String] = ["facao", "taco_pregos", "punhos", "pistola", "smg", "espingarda", "fuzil", "sniper", "soco"]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false  # desenha só os quadros da foto (exige --fixed-fps)
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	Config.v.qualidade = 1
	Config.v.resolucao = 1.0
	main.iniciar_solo("Foto")
	for i in 40: await process_frame
	Config.aplica(self)
	root.scaling_3d_scale = 1.0
	main.ciclo.tempo = float(args[1]) if args.size() > 1 else 100.0
	main.controles.visible = false
	for z in main.zumbis.get_children(): z.free()
	var j: Jogador = main.jogador
	j.vida = 1000000000
	j.global_position = Bairro.ORIGEM + Vector3(100, main.bairro.altura(Vector2(100, 285)) + 0.2, 285)
	var o := Image.create(640 * 3, 360 * 3, false, Image.FORMAT_RGB8)
	for k in QUAIS.size():
		var qual: String = "punhos" if QUAIS[k] == "soco" else QUAIS[k]
		for i in 70:
			j.arma = qual
			if QUAIS[k] == "soco" and i == 58:
				j._golpe = 1
				j._golpe_dur = 0.5
				j._golpe_t = 0.0
			j.camera.virar(0.0, 0.0)
			await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3: await process_frame
		var im := root.get_viewport().get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		im.convert(Image.FORMAT_RGB8)
		im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		o.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(640 * (k % 3), 360 * (k / 3)))
	o.save_png(args[0])
	quit()
