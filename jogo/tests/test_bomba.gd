# Bomba (C4): USAR arma no chão onde estiver; explode em BOMBA_T s, mata zumbi perto, fere quem não correu e não
# pega quem correu. Portão blindado perto continua sendo arrombado (Porta.blindada).
extends SceneTree

var checks: int = 0
var falhas: int = 0


func ok(c: bool, msg: String) -> void:
	checks += 1
	if not c:
		falhas += 1
		print("FALHA: ", msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _init() -> void:
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(10)
	main.iniciar_solo("Teste")
	await frames(10)
	main.controles.jogador = null
	for z in main.zumbis.get_children():
		z.free()
	var j: Jogador = main.jogador
	j.vida = 100
	var aqui: Vector3 = j.global_position
	var z := Zumbi.new()
	z.tipo_fixo = "zumbi_policial"
	z.position = aqui + Vector3(1.5, 0.1, 0)
	main.zumbis.add_child(z)
	var p := Porta.new()
	p.blindada = true
	p.position = aqui + Vector3(3.0, 0.0, 6.0)
	main.add_child(p)
	await frames(2)
	z.set_physics_process(false)
	ok(not j.mochila.tem("bomba"), "começa sem bomba")
	j.mochila.adicionar("bomba", 1)
	j.planta_bomba()
	ok(not j.mochila.tem("bomba"), "a bomba sai da mochila ao armar")
	await frames(30)
	ok(z.vida > 0 and not p.arrombada(), "não explode na hora: dá tempo de correr")
	j.global_position = aqui + Vector3(-25, 0.3, 0)
	await frames(int(60 * (Jogador.BOMBA_T + 0.3)))
	ok(not is_instance_valid(z) or z.vida <= 0, "a explosão mata o zumbi do lado")
	ok(j.vida > 60, "quem correu não se fere (vida %d)" % j.vida)
	ok(p.arrombada() and p.aberta, "arromba o portão blindado perto")
	print("%s: %d checks, %d falhas" % ["PASS" if falhas == 0 else "FAIL", checks, falhas])
	quit(0 if falhas == 0 else 1)
