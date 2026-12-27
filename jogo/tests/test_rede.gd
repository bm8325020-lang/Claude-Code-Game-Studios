# Teste da mecânica 2 com dois processos: um cria a partida, o outro entra pelo IP local.
# Rodar (em paralelo):
#   godot --headless --path . --fixed-fps 60 -s res://tests/test_rede.gd -- servidor
#   godot --headless --path . --fixed-fps 60 -s res://tests/test_rede.gd -- cliente
# Cada um imprime "REDE <papel>: PASS/FAIL ..." — cada lado tem que ver o outro chegar e andar.
extends SceneTree

var falhas: Array[String] = []


func ok(c: bool, o_que: String) -> void:
	if not c:
		falhas.append(o_que)


func _init() -> void:
	var papel: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "servidor"
	Zumbi.tipo_fixo = "zumbi_policial"  # mede o zumbi médio
	Jogador.auto_pega = false  # aqui a caixa é pega na mão
	(load("res://scripts/main.gd") as GDScript).set("nascer_no_bairro", false)  # anda em campo aberto na pista
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 5: await physics_frame
	if papel == "servidor":
		ok(main.criar_partida("Servidor") == OK, "cria a partida")
	else:
		main.rede.procurar()
		await espera_ms(2500)  # dá tempo do servidor abrir e anunciar
		ok(not main.rede.partidas.is_empty(), "acha a partida do servidor sozinho (broadcast no Wi-Fi)")
		ok(main.entrar_partida("127.0.0.1", "Cliente") == OK, "conecta")
	# espera os dois jogadores existirem neste aparelho
	var t0: int = Time.get_ticks_msec()
	while main.jogadores.get_child_count() < 2 and Time.get_ticks_msec() - t0 < 15000:
		await physics_frame
		OS.delay_msec(16)  # a rede anda em tempo real; o teste roda mais rápido que isso
	ok(main.jogadores.get_child_count() == 2, "vê 2 jogadores (viu %d)" % main.jogadores.get_child_count())
	ok(main.jogador != null and main.jogador.local, "tem o próprio jogador")
	if falhas.is_empty():
		var outro: Jogador = null
		for n in main.jogadores.get_children():
			if n != main.jogador:
				outro = n
		var ini: Vector3 = outro.global_position
		main.controles.jogador = null
		main.jogador.entrada["move"] = Vector2(0, 1)  # para a frente: ao nascer a câmera olha para o lado aberto
		var andou: float = 0.0
		for i in 240:
			await physics_frame
			OS.delay_msec(16)
			if is_instance_valid(outro):
				andou = maxf(andou, outro.global_position.distance_to(ini))
		main.jogador.entrada["move"] = Vector2.ZERO
		ok(andou > 3.0, "vê o outro andar (%.1f m)" % andou)
		await espera_ate(func() -> bool: return outro.nick != "", 4000)  # o nome chega pela sincronia (pode demorar no carregamento)
		ok(outro.clipe_rede != "" and outro.nick == ("Cliente" if papel == "servidor" else "Servidor"), "vê nome e animação do outro (nick=%s)" % outro.nick)
		ok(not outro.local and outro.camera == null, "o outro não tem câmera aqui")
		# zumbis: o servidor cria, o cliente recebe; um golpe do cliente vira dano no servidor
		ok(main.zumbis.get_child_count() == main.bairro.pontos_zumbi.size() * main.BANDO + main.bairro.pontos_raid.size() + main.PONTOS_ZUMBI.size() + main.PONTOS_TOCAIA.size() + main.PATRULHAS.size() + main.PONTOS_CHEFE.size(), "vê os zumbis (%d)" % main.zumbis.get_child_count())
		var zl: Zumbi = null
		for n in main.zumbis.get_children():
			if (n as Zumbi).casa.distance_to(Vector3(24, 0, 0)) < 0.1:
				zl = n
		ok(zl != null, "zumbi do ponto (24, 0, 0) existe aqui")
		if zl:
			zl.come = false  # o que está comendo um corpo quase não percebe ninguém: aqui ele precisa vir
		if zl and papel == "cliente":
			zl.levar_golpe(10, Vector3.FORWARD, main.jogador)  # fraco: não derruba (QUEDA_DANO)
		await espera_ate(func() -> bool: return zl == null or zl.vida != Zumbi.VIDA_MAX, 6000)
		if zl:
			ok(zl.vida in [Zumbi.VIDA_MAX - 10, Zumbi.VIDA_MAX - 10 * Zumbi.ATAQUE_FURTIVO], "golpe do cliente tira vida do zumbi nos dois (vida %d)" % zl.vida)
		# item: o cliente pega a caixa; o servidor confere, a caixa some nos dois e as balas chegam no cliente
		var caixa: Item = main.get_node("Item_0")
		var reserva: int = main.jogador.pistola.reserva
		if papel == "cliente":
			main.jogador.global_position = caixa.global_position + Vector3(0.6, 0.1, 0)
			await espera_ms(400)
			main.jogador.entrada["pegar"] = true
		await espera_ate(func() -> bool: return not caixa.ativo, 6000)
		ok(not caixa.ativo, "caixa pega pelo cliente some nos dois")
		if papel == "cliente":
			ok(main.jogador.pistola.reserva == reserva + 24, "as balas chegam no cliente (%d -> %d)" % [reserva, main.jogador.pistola.reserva])
		# dividir o peso: o cliente chega perto do zumbi e o celular dele passa a pensar o zumbi; o zumbi anda nos
		# dois aparelhos e o soco dele tira vida do cliente
		if zl and is_instance_valid(zl) and zl.vida > 0:
			var id_cli: int = main.multiplayer.get_unique_id() if papel == "cliente" else outro.get_multiplayer_authority()
			if papel == "cliente":
				main.jogador.global_position = zl.global_position + Vector3(4, 0.1, 0)
				main.jogador.vida = 100000
			else:
				main.jogador.global_position = Vector3(-60, 0.1, 60)  # longe: o zumbi só tem o cliente para pegar
			await espera_ate(func() -> bool: return zl.pensa == id_cli, 10000)
			ok(zl.pensa == id_cli, "o zumbi perto do cliente passa a ser pensado pelo celular dele (pensa=%d)" % zl.pensa)
			var p0: Vector3 = zl.global_position
			await espera_ate(func() -> bool: return zl.global_position.distance_to(p0) > 0.5 or zl.clipe_atual() == "ataque", 10000)
			ok(zl.global_position.distance_to(p0) > 0.5 or zl.clipe_atual() == "ataque", "o zumbi pensado no cliente se mexe nos dois")
			if papel == "cliente":
				await espera_ate(func() -> bool: return not is_instance_valid(main.jogador) or main.jogador.vida < 100000, 6000)
				ok(is_instance_valid(main.jogador) and main.jogador.vida < 100000, "o soco do zumbi pensado no cliente tira vida")
		# carro: o cliente entra e dirige; o servidor vê quem dirige e o carro andando; ao sair fica vazio nos dois
		var car: Carro = get_nodes_in_group("carros")[0]
		var id_mot: int = main.multiplayer.get_unique_id() if papel == "cliente" else outro.get_multiplayer_authority()
		var c0: Vector3 = car.global_position
		for it in get_nodes_in_group("itens"):  # item no chão tem prioridade no USAR
			if (it as Node3D).global_position.distance_to(car.global_position) < 6.0:
				(it as Node3D).visible = false
				it.remove_from_group("itens")
		if papel == "cliente":
			main.jogador.global_position = car.saida()
			await espera_ms(500)
			main.jogador.entrada["pegar"] = true
		await espera_ate(func() -> bool: return car.motorista == id_mot, 20000)  # o cliente ainda pode estar esperando o soco
		ok(car.motorista == id_mot, "o cliente entra no carro e o servidor sabe (motorista %d)" % car.motorista)
		if papel == "cliente":
			main.jogador.entrada["move"] = Vector2(0, -1)  # de ré: o carro largado está encostado olhando a rua
			await espera_ms(2000)
			main.jogador.entrada["move"] = Vector2.ZERO
		await espera_ate(func() -> bool: return car.global_position.distance_to(c0) > 2.0, 6000)
		ok(car.global_position.distance_to(c0) > 2.0, "o carro anda nos dois (%.1f m)" % car.global_position.distance_to(c0))
		if papel == "cliente":
			await espera_ms(1500)
			main.jogador.entrada["pegar"] = true
		await espera_ate(func() -> bool: return car.motorista == 0, 8000)
		ok(car.motorista == 0, "saiu: o carro fica vazio nos dois")
	await espera_ms(9000)  # deixa o outro lado terminar de medir (o cliente espera o soco do zumbi)
	print("REDE %s: %s %s" % [papel, "PASS" if falhas.is_empty() else "FAIL", ", ".join(falhas)])
	quit(0 if falhas.is_empty() else 1)


# espera a condição (o outro lado pode estar uns segundos atrasado ao carregar), no máximo `ms`
func espera_ate(cond: Callable, ms: int) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms and not cond.call():
		await physics_frame
		OS.delay_msec(16)
	await espera_ms(300)


func espera_ms(ms: int) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await physics_frame
		OS.delay_msec(16)
