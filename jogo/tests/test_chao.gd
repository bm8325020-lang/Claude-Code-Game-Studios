# Ninguém cai do mundo (27/12): largado em qualquer ponto do mapa, até dentro de barraca, o jogador fica no chão.
#   godot --headless --path . --fixed-fps 60 -s res://tests/test_chao.gd
extends SceneTree


func _init() -> void:
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 10:
		await physics_frame
	main.iniciar_solo("Teste")
	for i in 20:
		await physics_frame
	var j: Jogador = main.jogador
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var pts: Array[Vector2] = [Vector2(-300, -90), Vector2(376, 180)]  # dentro de barraca: caía para sempre
	for k in 40:
		pts.append(Vector2(rng.randf_range(-450, 450), rng.randf_range(-450, 450)))
	var falhas: int = 0
	for p: Vector2 in pts:
		var y: float = Bairro.ORIGEM.y + main.bairro.altura(p)
		j.global_position = Vector3(Bairro.ORIGEM.x + p.x, y + 0.2, Bairro.ORIGEM.z + p.y)
		j.velocity = Vector3.ZERO
		for i in 50:
			await physics_frame
		if j.global_position.y < y - 2.1:
			falhas += 1
			print("FALHA: caiu do mundo em ", p, " (", j.global_position.y - y, " m)")
	print("TESTE CHAO ", "FALHOU" if falhas else "OK", " (", pts.size(), " pontos)")
	quit(1 if falhas else 0)
