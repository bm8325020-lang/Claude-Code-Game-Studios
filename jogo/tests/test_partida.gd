# A partida inteira jogada por um robô (27/12): nasce no acampamento, vai a pé até a Estação, pega os 3 cartões abrindo as
# portas de verdade, liga o bunker e foge. Anda pelos mesmos controles do jogador (analógico + câmera) pela malha de
# navegação: trava em móvel, porta estreita ou malha furada = falha. Sem o Paciente Zero (o perigo é outro teste).
#   godot --headless --path . --fixed-fps 60 -s res://tests/test_partida.gd
extends SceneTree

var checks: int = 0
var falhas: int = 0
var main: Node3D
var j: Jogador
var e: Estacao
var eventos: Array = []
var presos: int = 0


func ok(c: bool, msg: String) -> void:
	checks += 1
	if not c:
		falhas += 1
		print("FALHA: ", msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Anda até `alvo` (global) como gente; devolve se chegou a menos de `perto` m.
func vai(alvo: Vector3, perto: float = 0.8, limite: float = 40.0) -> bool:
	var mapa: RID = j.get_world_3d().navigation_map
	var t: float = 0.0
	var caminho: PackedVector3Array = []
	var k: int = 0
	var refaz: float = 0.0
	var onde: Vector3 = Vector3.INF
	var lado: float = 1.0
	var lado_t: float = 0.0
	while t < limite:
		t += 1.0 / 60.0
		refaz -= 1.0 / 60.0
		var p: Vector3 = j.global_position
		if Vector2(p.x - alvo.x, p.z - alvo.z).length() < perto:
			j.entrada["move"] = Vector2.ZERO
			await frames(8)
			return true
		if refaz <= 0.0 or k >= caminho.size():
			refaz = 1.0
			caminho = NavigationServer3D.map_get_path(mapa, p, alvo, true)
			k = 1
		while k < caminho.size() - 1 and Vector2(caminho[k].x - p.x, caminho[k].z - p.z).length() < 0.35:
			k += 1
		var pt: Porta = j.porta_perto()
		if pt and not pt.aberta and pt.cartao == "" and pt.centro().distance_to(p) < 1.3 and refaz < 0.9:
			j.entrada["move"] = Vector2.ZERO
			await usa()
			continue
		var d: Vector3 = (caminho[k] if k < caminho.size() else alvo) - p
		if fmod(t, 0.5) < 1.0 / 60.0:  # preso num tronco ou quina: anda de lado um pouco, como qualquer pessoa
			if onde.distance_to(p) < 0.4:
				lado_t = 0.6
				lado = -lado
				presos += 1
			onde = p
		lado_t -= 1.0 / 60.0
		j.camera.virar(atan2(-d.x, -d.z), 0.0)
		j.entrada["move"] = Vector2(lado, 0.3) if lado_t > 0.0 else Vector2(0, 1)
		await physics_frame
	j.entrada["move"] = Vector2.ZERO
	return false


func usa() -> void:
	j.entrada["pegar"] = true
	await frames(50)


func _init() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(10)
	main.iniciar_solo("Teste")
	await frames(30)
	j = main.jogador
	main.controles.jogador = null
	main.ciclo.tempo = 0.0
	main.ciclo.set_process(false)
	for z in main.zumbis.get_children():
		z.free()
	main.set_process(false)  # nada de bicho, raid nem zumbi: aqui só o caminho
	j.vida = 100
	j.item_pego.connect(func(t: String, _q: int) -> void: eventos.append(t))
	e = Estacao.atual
	for k in 600:  # a malha da cidade termina de ligar os pedaços
		await physics_frame
		if NavigationServer3D.map_get_iteration_id(j.get_world_3d().navigation_map) > 1 and k > 60:
			break
	j.global_position = main.bairro.inicio_pos + Vector3(0, 0.3, 0)
	await frames(10)

	var t0: int = Engine.get_physics_frames()
	ok(await vai(e.to_global(Vector3(-12, 0, 16)), 2.0, 200.0), "do acampamento até a entrada da estação (parou em %s, falta %.0f m)" % [str(j.global_position.round()), j.global_position.distance_to(e.global_position)])
	print("PARTIDA caminhada até a estação: %d s" % ((Engine.get_physics_frames() - t0) / 60))
	if falhas > 0:
		j.global_position = e.to_global(Vector3(-12, 0.3, 16))
	ok(await vai(e.to_global(Vector3(-12, 0, 0)), 0.8), "entra pela portaria e chega no corredor (%s)" % str(e.to_local(j.global_position).snapped(Vector3.ONE * 0.1)))
	for passo: Array in [["CartaoVerde", "PortaOkafor", Vector3(9, 0, 0.3), "cartao_verde"], ["CartaoAzul", "PortaLab", Vector3(3, 0, -0.3), "cartao_azul"],
			["FiltroUV", "", Vector3.ZERO, "filtro_uv"], ["CartaoAmarelo", "PortaSeguranca", Vector3(15, 0, -3.9), "cartao_amarelo"]]:
		if passo[1] != "":
			var pt: Porta = e.get_node(NodePath(String(passo[1])))
			ok(await vai(e.to_global(passo[2]), 0.5), "chega na %s (%s)" % [passo[1], str(e.to_local(j.global_position).snapped(Vector3.ONE * 0.1))])
			if not pt.aberta:
				await usa()
			ok(pt.aberta, "abre a " + String(passo[1]))
		var it: Item = e.get_node(NodePath(String(passo[0])))
		var chegou: bool = await vai(it.global_position, Item.ALCANCE * 0.85)
		ok(chegou, "chega no %s (%s)" % [passo[0], str(e.to_local(j.global_position).snapped(Vector3.ONE * 0.1))])
		await usa()
		ok(j.mochila.tem(String(passo[3])), "pega o " + String(passo[0]))
		if not j.mochila.tem(String(passo[3])):
			j.mochila.adicionar(String(passo[3]), 1)
	var bk: Bunker = e.get_node("Bunker")
	ok(await vai(bk.global_position + e.global_basis.z * 1.8, 0.7), "chega na porta do bunker (%s)" % str(e.to_local(j.global_position).snapped(Vector3.ONE * 0.1)))
	await usa()
	ok(bk.contagem > 0.0, "os cartões ligam o bunker")
	bk.contagem = minf(bk.contagem, 0.5)
	await frames(60)
	await vai(bk.global_position + e.global_basis.z * 0.9, 0.4, 5.0)
	ok(eventos.has("fugiu"), "foge pelo túnel")
	ok(j.fugiu and j.escondido, "quem fugiu fica fora da partida")
	# Novo Jogo+: recomeça no acampamento, sem cartões, portas trancadas, cartões em outro lugar
	var verde0: Vector3 = (e.get_node("CartaoVerde") as Item).position
	bk.pede_recomeco()
	await frames(20)
	ok(not j.fugiu and not j.escondido and j.collision_mask != 0 and j.global_position.distance_to(main.bairro.inicio_pos) < 5.0, "recomeça no acampamento")
	ok(not j.mochila.tem("cartao_verde") and not j.mochila.tem("filtro_uv"), "sem os cartões")
	ok((e.get_node("PortaLab") as Porta).cartao == "verde" and not (e.get_node("PortaLab") as Porta).aberta and not bk.aberto, "portas trancadas e bunker fechado")
	ok((e.get_node("CartaoVerde") as Item).position != verde0 and (e.get_node("CartaoVerde") as Item).ativo, "cartões em outro lugar")
	ok(get_nodes_in_group("paciente_zero").size() == 1, "o Paciente Zero está de volta")
	for pz: Node in get_nodes_in_group("paciente_zero"):
		pz.free()
	for n: String in ["PortaLab", "PortaSeguranca"]:
		(e.get_node(n) as Porta).cartao = ""
	j.global_position = e.to_global(Vector3(-12, 0.3, 0))
	await frames(5)
	# esconderijos: dá para chegar e entrar em cada um
	for h: Esconderijo in get_nodes_in_group("esconderijos"):
		var c: bool = await vai(h.ponto_saida(), 0.6, 25.0)
		ok(c and Esconderijo.perto(self, j.global_position) != null, "chega no esconderijo %s (%s)" % [h.name, str(e.to_local(j.global_position).snapped(Vector3.ONE * 0.1))])
	print("PARTIDA engates resolvidos andando de lado: ", presos)
	print("%s: %d checks, %d falhas" % ["PASS" if falhas == 0 else "FAIL", checks, falhas])
	quit(0 if falhas == 0 else 1)
