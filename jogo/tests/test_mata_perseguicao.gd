# Perseguição na mata fechada (27/12): os troncos são sólidos e não estão na malha de navegação. Zumbis e lobos soltos a
# ~35 m têm que chegar no jogador desviando das árvores; e o jogador não atravessa tronco.
#   godot --headless --path . --fixed-fps 60 -s res://tests/test_mata_perseguicao.gd
extends SceneTree

var checks: int = 0
var falhas: int = 0


func ok(c: bool, msg: String) -> void:
	checks += 1
	if not c:
		falhas += 1
		print("FALHA: ", msg)


func _init() -> void:
	seed(7)
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 10: await physics_frame
	main.iniciar_solo("Teste")
	for i in 120: await physics_frame
	var j: Jogador = main.jogador
	main.controles.jogador = null
	main.ciclo.tempo = 0.0
	main.ciclo.set_process(false)
	main.set_process(false)
	for z in main.zumbis.get_children():
		z.free()
	var b: Bairro = main.bairro
	# tronco sólido no lugar da árvore: anda reto contra uma sequoia
	var arv := Vector2.INF
	for p: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string("res://assets/mapa/cidade.json")) as Dictionary).props:
		if String(p.m).begins_with("veg:sequoia_g") and absf(p.p[0]) < 300 and absf(p.p[1]) < 300 and not b._perto_de_rua(Vector2(p.p[0], p.p[1]), 12.0):
			arv = Vector2(p.p[0], p.p[1])
			break
	var a3: Vector3 = Bairro.ORIGEM + Vector3(arv.x, b.altura(arv), arv.y)
	j.global_position = a3 + Vector3(0, 0.3, 3.0)
	for i in 10: await physics_frame
	j.camera.virar(0.0, 0.0)
	j.entrada["move"] = Vector2(0, 1)
	for i in 90: await physics_frame
	j.entrada["move"] = Vector2.ZERO
	ok(j.global_position.z > a3.z + 0.3, "o tronco segura o jogador (parou a %.1f m do meio)" % (j.global_position.z - a3.z))
	# perseguição
	j.vida = 1000000
	var esp: PhysicsDirectSpaceState3D = j.get_world_3d().direct_space_state
	for lobo: bool in [true, false]:
		j.vida = 1000000
		await physics_frame
		var soltos: Array = []
		for k in 12:
			var g: float = TAU * k / 12.0
			var l: Vector2 = arv + Vector2(cos(g), sin(g)) * 35.0
			var p: Vector3 = Bairro.ORIGEM + Vector3(l.x, b.altura(l) + 0.3, l.y)
			if b.beira_dagua(p) or b.altura(l) < Bairro.AGUA_Y + 0.4:
				continue
			var n: Node3D = main.spawner_bichos.spawn({"tipo": "lobo", "pos": p}) if lobo else main.spawner_zumbis.spawn({"pos": p, "tipo": "zumbi_policial"})
			soltos.append(n)
		var chegou: Dictionary = {}
		var limite: int = 60 * (16 if lobo else 55)  # zumbi 1,2 m/s de longe e 3 de perto; lobo 6 m/s: folga de ~2x
		for i in limite:
			await physics_frame
			j.vida = 1000000
			for n: Node3D in soltos:
				if lobo:
					(n as Bicho)._alvo = j
				elif (n as Zumbi).alvo == null:
					(n as Zumbi)._ouvido = j.global_position
					(n as Zumbi).alvo = j
				if n.global_position.distance_to(j.global_position) < 2.6:
					chegou[n] = i
		var longe: Array = soltos.filter(func(n: Node3D) -> bool: return not chegou.has(n)).map(func(n: Node3D) -> float: return snappedf(n.global_position.distance_to(j.global_position), 0.1))
		ok(chegou.size() >= ceili(soltos.size() * 0.8), "%s: %d de %d chegam pela mata (os outros a %s m)" % ["lobos" if lobo else "zumbis", chegou.size(), soltos.size(), str(longe)])
		print("MATA %s: %d de %d em até %d s" % ["lobos" if lobo else "zumbis", chegou.size(), soltos.size(), (chegou.values().max() if not chegou.is_empty() else 0) / 60])
		for n: Node3D in soltos:
			n.free()
	print("%s: %d checks, %d falhas" % ["PASS" if falhas == 0 else "FAIL", checks, falhas])
	quit(0 if falhas == 0 else 1)
