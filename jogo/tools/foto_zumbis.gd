# Fila de zumbis (ou de gente, com GENTE=1) na mata, perto da câmera: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 -s res://tools/foto_zumbis.gd -- saida.png [tempo do dia]
extends SceneTree


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false  # desenha só o quadro da foto (exige --fixed-fps)
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	Config.v.qualidade = 1
	Config.v.resolucao = 1.0
	Config.v.sombras = true
	main.iniciar_solo("Foto")
	for i in 40: await process_frame
	Config.aplica(self)
	root.scaling_3d_scale = 1.0
	main.ciclo.tempo = float(args[1]) if args.size() > 1 else 100.0
	main.controles.visible = false
	for z in main.zumbis.get_children(): z.free()
	var j: Jogador = main.jogador
	j.vida = 1000000000
	var b: Bairro = main.bairro
	var ponto := func(x: float, z: float) -> Vector3: return Bairro.ORIGEM + Vector3(x, b.altura(Vector2(x, z)) + 0.1, z)
	j.global_position = ponto.call(100, 285)
	var tipos: Array = ["zumbi_policial", "zumbi_mulher", "zumbi_soldado", "zumbi_mulher", "zumbi_policial", "zumbi_mulher"]
	if OS.has_environment("GENTE"):  # Corvo (inimigo), sobrevivente (amigo) e o jogador visto de fora
		tipos = ["corvo", "corvo", "corvo", "corvo"]
		var eu := Anims.boneco(Anims.JOGADOR)
		Gente.veste(eu, "jogador")
		main.add_child(eu)
		eu.global_position = ponto.call(102.0, 282.2)
	var filhos: Array = []
	for k in tipos.size():
		var z: Node3D = main.spawner_zumbis.spawn({"chefe": k == 5, "tipo": tipos[k], "amigo": k in [1, 3], "pos": ponto.call(100.0 - 3.4 + k * 1.35, 281.6)})
		filhos.append(z)
		if OS.has_environment("CORPO") and k in [1, 3]:
			z._poe_corpo()
	for i in 60:
		j.camera.virar(0.0, float(args[2]) if args.size() > 2 else -0.08)
		for z: Node3D in filhos:
			z.set_physics_process(false)
			z.look_at(Vector3(j.global_position.x, z.global_position.y, j.global_position.z), Vector3.UP, true)
		await process_frame
	RenderingServer.render_loop_enabled = true
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(args[0])
	quit()
