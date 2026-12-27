# Golpes em primeira pessoa, 4 momentos por linha (facão 1-2-3, taco, soco): xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 -s res://tools/foto_golpes.gd -- saida.png
extends SceneTree


func _init() -> void:
	RenderingServer.render_loop_enabled = false  # desenha só os quadros da foto (exige --fixed-fps)
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	Config.v.qualidade = 1
	main.iniciar_solo("Foto")
	for i in 40: await process_frame
	Config.aplica(self)
	main.controles.visible = false
	for z in main.zumbis.get_children(): z.free()
	var j: Jogador = main.jogador
	j.vida = 1000000000
	j.global_position = Bairro.ORIGEM + Vector3(100, main.bairro.altura(Vector2(100, 285)) + 0.2, 285)
	var o := Image.create(480 * 4, 270 * 5, false, Image.FORMAT_RGB8)
	var k := 0
	for c: Array in [["facao", 0], ["facao", 1], ["facao", 2], ["taco_pregos", 0], ["punhos", 1]]:
		for i in 60:
			j.arma = c[0]
			await process_frame
		for f: float in [0.35, 0.44, 0.52, 0.72]:
			j.arma = c[0]
			j._golpe = c[1]
			j._golpe_dur = 1.0
			j._golpe_t = f
			j.set_physics_process(false)
			j.camera.virar(0.0, 0.0)
			RenderingServer.render_loop_enabled = true
			for i in 3: await process_frame
			var im := root.get_viewport().get_texture().get_image()
			RenderingServer.render_loop_enabled = false
			im.convert(Image.FORMAT_RGB8)
			im.resize(480, 270)
			o.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(480 * (k % 4), 270 * (k / 4)))
			k += 1
		j.set_physics_process(true)
		j._golpe = -1
	o.save_png(OS.get_cmdline_user_args()[0])
	quit()
