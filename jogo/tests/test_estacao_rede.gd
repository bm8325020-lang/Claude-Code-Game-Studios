# Estação pela rede (27/12): dois processos. O cliente se esconde na frente do Paciente Zero e o servidor o tira do
# armário (a chamada era recusada pelo Godot: amigo escondido ficava intocável); porta de cartão, voz/estado, bunker,
# fuga e recomeço chegam nos dois.
#   godot --headless --path . --fixed-fps 60 -s res://tests/test_estacao_rede.gd -- servidor   (em segundo plano)
#   godot --headless --path . --fixed-fps 60 -s res://tests/test_estacao_rede.gd -- cliente    (~5 s depois)
extends SceneTree

var falhas: Array[String] = []
var n: int = 0


func ok(c: bool, o_que: String) -> void:
	n += 1
	if not c:
		falhas.append(o_que)


func ate(cond: Callable, ms: int) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await physics_frame
		OS.delay_msec(14)
		if cond.call():
			return true
	return false


func _init() -> void:
	var papel: String = OS.get_cmdline_user_args()[0]
	var srv: bool = papel == "servidor"
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5: await physics_frame
	if srv:
		ok(main.criar_partida("Servidor") == OK, "cria a partida")
	else:
		await ate(func() -> bool: return false, 2500)
		ok(main.entrar_partida("127.0.0.1", "Cliente") == OK, "conecta")
	ok(await ate(func() -> bool: return main.jogadores.get_child_count() == 2, 50000), "vê 2 jogadores")
	main.controles.jogador = null
	var e: Estacao = Estacao.atual
	var j: Jogador = main.jogador
	var bk: Bunker = e.get_node("Bunker")
	var lab: Porta = e.get_node("PortaLab")
	j._jogo_t = Jogador.NOVATO_T
	j.vida = 100
	var ev: Array = []
	j.item_pego.connect(func(t: String, _q: int) -> void: ev.append(t))
	if srv:
		for z: Node in main.zumbis.get_children():
			z.queue_free()
		j.global_position = e.to_global(Vector3(-16.0, 0.3, 9.0))
		var c: Jogador = main.jogadores.get_children().filter(func(o: Node) -> bool: return o != j)[0]
		ok(await ate(func() -> bool: return c.global_position.distance_to(e.to_global(Vector3(-4.5, 0, 4.0))) < 1.5, 15000), "o cliente chegou no alojamento")
		var pz: PacienteZero = main.spawner_zumbis.spawn({"pos": e.to_global(Vector3(-2.0, 0.2, 7.0)), "pz": true})
		pz._quem = c
		pz._visto = c.global_position
		pz._muda(PacienteZero.PERSEGUE)
		ok(await ate(func() -> bool: return c.escondido, 8000), "o servidor sabe que o cliente se escondeu")
		ok(await ate(func() -> bool: return c.vida <= 0, 9000), "visto entrando: tirado do armário (vida %d, %s)" % [c.vida, pz.estado_nome])
		ok(await ate(func() -> bool: return lab.cartao == "", 25000), "o cartão do cliente destranca a porta no servidor")
		pz.queue_free()
		ok(await ate(func() -> bool: return bk.contagem > 0.0, 15000), "o cliente liga o bunker")
		bk.contagem = 1.0
		ok(await ate(func() -> bool: return bk.aberto, 5000), "abre")
		await ate(func() -> bool: return false, 2500)
		j.global_position = e.to_global(Vector3(3.0, 0.2, -10.8))
		ok(await ate(func() -> bool: return j.fugiu, 3000), "o servidor também foge")
		bk.pede_recomeco()
		ok(await ate(func() -> bool: return e.volta == 1 and not j.fugiu, 9000), "todos prontos: recomeça (volta %d)" % e.volta)
		await ate(func() -> bool: return false, 2500)
	else:
		j.global_position = e.to_global(Vector3(-4.5, 0.3, 4.1))
		ok(await ate(func() -> bool: return not get_nodes_in_group("paciente_zero").is_empty(), 20000), "o cliente vê o Paciente Zero")
		var pz: PacienteZero = get_first_node_in_group("paciente_zero")
		ok(await ate(func() -> bool: return pz.estado == PacienteZero.PERSEGUE, 3000), "e sabe que ele está perseguindo")
		j.esconde(e.get_node("ArmarioAloj_1"))
		ok(await ate(func() -> bool: return j.vida <= 0, 10000), "arrancado do armário")
		ok(not j.escondido, "não fica preso no esconderijo")
		await ate(func() -> bool: return j.vida > 0, 15000)
		j.global_position = e.to_global(Vector3(3.0, 0.3, -0.4))
		j.mochila.adicionar("cartao_verde", 1)
		await ate(func() -> bool: return false, 500)
		j._tenta_pegar()
		ok(await ate(func() -> bool: return lab.aberta and lab.cartao == "", 3000), "porta do laboratório aberta com o cartão")
		j.vida = 100
		for c: String in Bunker.CARTOES:
			j.mochila.adicionar("cartao_" + c, 1)
		j.global_position = e.to_global(Vector3(3.0, 0.3, -10.2))
		await ate(func() -> bool: return false, 800)
		j._tenta_pegar()
		ok(await ate(func() -> bool: return bk.aberto, 9000), "a porta do bunker abre no cliente")
		j.global_position = e.to_global(Vector3(3.0, 0.2, -10.9))
		ok(await ate(func() -> bool: return j.fugiu, 4000), "o cliente foge")
		bk.pede_recomeco()
		ok(await ate(func() -> bool: return not j.fugiu and e.volta == 1, 12000), "recomeça no cliente (volta %d)" % e.volta)
		ok((e.get_node("CartaoVerde") as Item).position.is_equal_approx(Estacao.LUGARES.CartaoVerde[1]), "cartões no mesmo lugar novo nos dois aparelhos")
	print("ESTACAO_REDE %s: %s %d checks %s" % [papel, "PASS" if falhas.is_empty() else "FAIL", n, " | ".join(falhas)])
	quit(0 if falhas.is_empty() else 1)
