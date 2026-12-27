# Casas da floresta: dá para entrar em todas (jogador e zumbi: caminho da frente até dentro), os cofres existem e a chave
# de cada um está numa gaveta de outra casa, e há porões.
extends SceneTree


func _init() -> void:
	var falhas: Array[String] = []
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 10: await physics_frame
	main.iniciar_solo("Teste")
	for i in 160: await physics_frame
	var b: Bairro = main.bairro
	var mapa: RID = main.get_world_3d().navigation_map
	var casas: Array = b.find_children("Casa_*", "Node3D", false, false) + b.find_children("Mansao_*", "Node3D", false, false)
	if casas.size() < 10:
		falhas.append("poucas casas (%d)" % casas.size())
	for casa: Node3D in casas:
		var c: Vector2 = b._centro(casa.get_meta("poly"))
		var alvo := Bairro.ORIGEM + Vector3(c.x, b.altura(c) + 0.2, c.y)
		var fr: Vector3 = casa.get_meta("frente")
		var chega: bool = false
		for x in range(-2, 3):
			for z in range(-2, 3):
				var q: Vector3 = NavigationServer3D.map_get_closest_point(mapa, alvo + Vector3(x, 0, z))
				if q.distance_to(alvo + Vector3(x, 0, z)) > 0.6:
					continue  # móvel ou parede bem aqui
				var par := NavigationPathQueryParameters3D.new()
				var r := NavigationPathQueryResult3D.new()
				par.map = mapa
				par.start_position = b.inicio_pos
				par.target_position = q
				par.path_search_max_polygons = 0  # sem limite: aqui interessa se está ligado, não o custo
				NavigationServer3D.query_path(par, r)
				chega = chega or (r.path.size() > 0 and r.path[-1].distance_to(q) < 0.6)
		if not chega:
			falhas.append("%s (%s): ninguém entra vindo do acampamento" % [casa.name, (fr - Bairro.ORIGEM).snapped(Vector3.ONE)])
	var cofres: Array = b.find_children("Cofre_*", "Bau", false, false)
	if cofres.size() < 3:
		falhas.append("poucos cofres (%d)" % cofres.size())
	for cf: Bau in cofres:
		if not is_instance_valid(cf.gaveta_chave) or not cf.gaveta_chave.chave:
			falhas.append("%s sem chave em gaveta" % cf.name)
	if b.poroes < 1:
		falhas.append("nenhum porão")
	for f: String in falhas:
		print("FALHA: ", f)
	print("%s: %d casas, %d cofres, %d porões, %d falhas" % ["PASS" if falhas.is_empty() else "FAIL", casas.size(), cofres.size(), b.poroes, falhas.size()])
	quit(0 if falhas.is_empty() else 1)
