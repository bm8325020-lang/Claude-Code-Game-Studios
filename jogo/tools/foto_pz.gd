# Foto do Paciente Zero no corredor da Estação: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 -s res://tools/foto_pz.gd -- saida.png
extends SceneTree


func _init() -> void:
	RenderingServer.render_loop_enabled = false  # desenha só os quadros da foto (exige --fixed-fps)
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	Config.v.qualidade = 1
	Config.v.sombras = true
	Config.v.terceira = false
	main.iniciar_solo("Foto")
	for i in 40: await process_frame
	Config.aplica(self)
	root.scaling_3d_scale = 1.0
	var j: Jogador = main.jogador
	j.vida = 1000000000
	main.controles.visible = false
	var e: Estacao = Estacao.atual
	for i in 600:  # ele nasce uns instantes depois do começo da partida
		if get_nodes_in_group("paciente_zero").size() > 0:
			break
		await process_frame
	if get_nodes_in_group("paciente_zero").is_empty():
		main.solta_paciente_zero()
		await process_frame
	var pz: Node3D = get_nodes_in_group("paciente_zero")[0]
	pz.set_physics_process(false)
	var o := Image.create(1280, 720, false, Image.FORMAT_RGB8)
	for k in 4:
		if k == 3:
			pz._queimado_fx()
		var d: float = [4.5, 2.4, 1.6, 3.0][k]
		j.global_position = e.to_global(Vector3(-4, 0.1, 0))
		pz.global_position = e.to_global(Vector3(-4 - d, 0.05, 0.1))
		pz.rotation.y = PI * 0.5 + 0.2
		for i in (80 if k < 3 else 12):
			j.camera.virar(PI * 0.5, [0.05, 0.1, 0.25, 0.05][k])
			await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 4: await process_frame
		var im := root.get_viewport().get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		im.convert(Image.FORMAT_RGB8)
		im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		o.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(640 * (k % 2), 360 * (k / 2)))
	print("PZ ", o.save_png(OS.get_cmdline_user_args()[0]))
	quit()
