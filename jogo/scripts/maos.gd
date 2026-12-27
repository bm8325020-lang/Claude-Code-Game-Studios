# Braços e arma na tela em primeira pessoa (viewmodel).
# Pistola: animações de animador (Sketchfab, CC BY, 1Matzh, "9mm Pistol | First Person Animations"); o pacote
# foi feito com a câmera num ponto do esqueleto (OLHO_PISTOLA), que é posto na câmera.
# Facão: como na maioria dos jogos em primeira pessoa — parado no canto de baixo à direita, cabo saindo da
# tela, lâmina para cima e para a frente; os 3 golpes são cortes (direita→esquerda, volta na diagonal, de cima
# para baixo) girando em volta do ombro, com preparação e acompanhamento, no tempo do acerto de cada golpe.
# Por cima de tudo: atraso ao virar (balanço), arma baixa correndo e subida ao mirar.
class_name Maos
extends Node3D

const OLHO_PISTOLA := Vector3(0, 1.41, 0.02)
const OLHO_SMG := Vector3(0, 1.4, -0.25)  # "FPS Animations LowPoly MP5" (ccransh, CC BY)
## pacotes de braços de cada arma (assets/sketchfab/fps/<tipo>_fp.glb) e o ponto do olho de cada um
const OLHOS: Dictionary = {"pistola": OLHO_PISTOLA, "smg": OLHO_SMG, "espingarda": Vector3(0, 0.26, 0.0),
	"fuzil": Vector3(0, 0.4715, -0.1577), "sniper": Vector3(0, 0.2408, -0.0929)}  # nó "Camera" / osso Head_Cam do pacote
## ponta do cano na tela (a partir da câmera)
const BOCA: Dictionary = {"pistola": Vector3(0.008, -0.062, -0.42), "smg": Vector3(0.031, -0.048, -0.62),
	"espingarda": Vector3(0.03, -0.05, -0.8), "fuzil": Vector3(0.03, -0.05, -0.75), "sniper": Vector3(0.03, -0.05, -0.9)}
## nomes das animações de cada pacote de arma de fogo
const ANIMS: Dictionary = {
	"pistola": {"idle": "Idle", "walk": "Walk", "run": "Run", "fire": "Fire", "reload": "Reload", "reload_vazio": "Reload_Empty", "equip": "Equip"},
	"smg": {"idle": "Arms_Idle", "walk": "Arms_Walk", "run": "Arms_Run", "fire": "Arms_Fire", "reload": "Arms_notfullreload",
		"reload_vazio": "Arms_fullreload", "equip": "Arms_Draw"},
	# ccransh (Sketchfab, CC BY): "FPS Arms remington", "FPS AK-74m animations", "FPS animations sniper rifle"
	"espingarda": {"idle": "SG_FPS_Idle", "walk": "SG_FPS_Walk", "run": "SG_FPS_Walk", "fire": "SG_FPS_Shot",
		"reload": "SG_FPS_Reload", "reload_vazio": "SG_FPS_Reload", "equip": ""},
	"fuzil": {"idle": "AK_Idle", "walk": "AK_Walk", "run": "AK_Run", "fire": "AK_Shot", "reload": "AK_Reload",
		"reload_vazio": "AK_Reload_full", "equip": "AK_Draw"},
	"sniper": {"idle": "SRifle_Idle", "walk": "SRifle_Walk", "run": "SRifle_Walk", "fire": "SRifle_Shot_nosight",
		"reload": "SRifle_Reload", "reload_vazio": "SRifle_Reload_Full", "equip": ""},
}
const MIRA_PISTOLA := Vector3(0.0, 0.02, 0.025)  # quanto a pistola vem para o centro/para perto mirando
const OMBRO := Vector3(0.36, -0.5, 0.12)         # pivô dos cortes (atrás e abaixo, à direita da câmera)
const CABO := Vector3(-0.08, 0.2, -0.62)         # onde fica o cabo, a partir do ombro (sai pela borda da tela)
const LAMINA := Vector3(-0.3, 0.85, -0.3)      # para onde a lâmina aponta parada
## pegada própria (cabo, ponta) de armas grandes: taco na diagonal, cabo embaixo no meio, ponta subindo para a direita
const POSE: Dictionary = {"taco_pregos": [Vector3(-0.1, 0.16, -0.62), Vector3(-0.12, 0.9, -0.36)],
	"taco": [Vector3(-0.1, 0.16, -0.62), Vector3(-0.12, 0.9, -0.36)], "punhos": [Vector3(-0.1, 0.24, -0.6), Vector3(-0.45, 0.75, 0.5)]}
## soco: quanto o punho vai para a frente (m, negativo = puxa) ao longo do golpe; direita, esquerda, direita forte
const SOCO: Array = [[0.0, 0.0], [0.25, -0.1], [0.42, 0.27], [0.55, 0.22], [1.0, 0.0]]
## cada golpe: [fração do golpe, onde a mão está (a partir da câmera), para onde a lâmina aponta]; começa e acaba na
## pose parada. A lâmina passa pelo meio da tela no tempo do acerto; o braço vem sempre do cotovelo (COTOVELO)
const CORTES: Array = [
	[[0.3, Vector3(0.34, -0.12, -0.44), Vector3(0.7, 0.7, 0.1)], [0.38, Vector3(0.35, -0.1, -0.42), Vector3(0.78, 0.6, 0.2)],
		[0.46, Vector3(0.12, -0.14, -0.6), Vector3(0.05, 0.45, -0.85)], [0.56, Vector3(-0.14, -0.22, -0.55), Vector3(-0.9, 0.15, -0.4)],
		[0.72, Vector3(-0.1, -0.28, -0.52), Vector3(-0.85, 0.3, -0.3)]],
	[[0.2, Vector3(-0.1, -0.12, -0.5), Vector3(-0.8, 0.6, -0.1)], [0.28, Vector3(-0.12, -0.1, -0.48), Vector3(-0.85, 0.55, 0.05)],
		[0.37, Vector3(0.08, -0.15, -0.6), Vector3(-0.1, 0.4, -0.9)], [0.48, Vector3(0.3, -0.24, -0.55), Vector3(0.85, 0.05, -0.5)],
		[0.66, Vector3(0.3, -0.28, -0.52), Vector3(0.6, 0.35, -0.5)]],
	[[0.3, Vector3(0.18, 0.02, -0.45), Vector3(0.1, 0.9, 0.3)], [0.38, Vector3(0.18, 0.05, -0.42), Vector3(0.1, 0.8, 0.55)],
		[0.45, Vector3(0.12, -0.06, -0.6), Vector3(0, 0.5, -0.85)], [0.55, Vector3(0.06, -0.24, -0.58), Vector3(-0.1, -0.12, -0.95)],
		[0.74, Vector3(0.08, -0.26, -0.55), Vector3(-0.15, 0.05, -0.9)]],
]
const COTOVELO := Vector3(0.38, -0.62, 0.05)

const MAO: Mesh = preload("res://assets/sketchfab/fps/mao_fechada.res")
const MAO_ESQ: Mesh = preload("res://assets/sketchfab/fps/mao_fechada_esq.res")
const ANTEBRACO := Vector3(0.3, -0.45, 0.85)  # para onde o cotovelo fica, a partir da mão (pose parada)

var alvo: Jogador
var _pistola: Node3D
var _ap_p: AnimationPlayer
var _rigs: Dictionary = {}  # tipo de arma de fogo -> pacote (Node3D)
var _ombro: Node3D
var _pega: Node3D        # a arma branca com a mão nela
var _parada: Transform3D  # onde ela fica sem golpe
var _esquerda: Node3D  # punho esquerdo (só no soco)
var _arma: String = ""
var _ult_tiro: float = 99.0
var _recarregando: bool = false
var _ult_yaw: float = 0.0
var _ult_pitch: float = 0.0
var _balanco := Vector2.ZERO
var _mira: float = 0.0
var _saca: float = 1.0      # 0 = arma ainda subindo (acabou de trocar), 1 = no lugar
var _respira: float = 0.0
var _parede: float = 0.0    # 0 = livre, 1 = parede colada na frente (arma recolhe e baixa)


var escondida: bool = false  # 13/11: terceira pessoa (o corpo de verdade aparece; a arma da tela some)

func _ready() -> void:
	for t: String in OLHOS:
		_rigs[t] = _carrega(t + "_fp", OLHOS[t])
	_pistola = _rigs["pistola"]
	_ap_p = _pistola.find_children("*", "AnimationPlayer", true, false)[0]
	_ombro = Node3D.new()
	_ombro.position = OMBRO
	_ombro.visible = false
	add_child(_ombro)
	_esquerda = Node3D.new()
	_esquerda.position = Vector3(-OMBRO.x, OMBRO.y, OMBRO.z)
	_esquerda.visible = false
	add_child(_esquerda)
	_monta_branca("facao")


# troca a arma branca na mão: o modelo vem pronto de Armas (pegada na origem, ponta para +Z)
func _monta_branca(tipo: String) -> void:
	for c in _ombro.get_children():
		c.queue_free()
	var pega: Node3D = Armas.modelo(tipo)
	var z: Vector3 = (POSE[tipo][1] if POSE.has(tipo) else LAMINA).normalized()
	var x: Vector3 = (Vector3.BACK - z * z.dot(Vector3.BACK)).normalized()  # lado chato da lâmina para a câmera
	pega.basis = Basis(x, z.cross(x), z)
	pega.position = POSE[tipo][0] if POSE.has(tipo) else CABO
	if tipo == "punhos":
		pega.get_child(0).free()  # a caixinha de Armas é para o corpo visto de fora
	_poe_mao(pega)
	if tipo == "punhos" and _esquerda.get_child_count() == 0:
		var esq := pega.duplicate() as Node3D
		var m := esq.get_child(0) as MeshInstance3D
		m.mesh = MAO_ESQ
		var e := Basis.from_scale(Vector3(-1, 1, 1))  # espelha as duas transformações; a malha já vem espelhada
		esq.transform = Transform3D(e * pega.basis * e, pega.position * Vector3(-1, 1, 1))
		m.transform = Transform3D(e * m.basis * e, m.position * Vector3(-1, 1, 1))
		_sem_sombra(esq)
		_esquerda.add_child(esq)
	_sem_sombra(pega)
	_ombro.add_child(pega)
	_pega = pega
	_parada = pega.transform
	for mi: MeshInstance3D in pega.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			if mi.name == "Mao":
				continue
			var m := (mi.get_surface_override_material(i) if mi.get_surface_override_material(i) else mi.mesh.surface_get_material(i)).duplicate() as BaseMaterial3D
			m.emission_enabled = true
			m.emission = Color(0.08, 0.08, 0.09)  # lâmina escura: um mínimo de brilho para ler na tela
			mi.set_surface_override_material(i, m)


# mão fechada no cabo (tools/assets/mao_fechada.gd), girada em volta dele até o antebraço sair por baixo à direita
func _poe_mao(pega: Node3D) -> void:
	var fuzil: Node3D = _rigs["fuzil"]
	var mao := MeshInstance3D.new()
	mao.mesh = MAO
	mao.name = "Mao"
	for mi: MeshInstance3D in fuzil.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh.surface_get_material(0).resource_name == "arms":
			mao.material_override = mi.mesh.surface_get_material(0)
	var quer: Vector3 = pega.basis.inverse() * ANTEBRACO
	mao.rotation.z = atan2(quer.x, -quer.y)
	pega.add_child(mao)


func _carrega(nome: String, olho: Vector3) -> Node3D:
	var r: Node3D = (load("res://assets/sketchfab/fps/%s.glb" % nome) as PackedScene).instantiate()
	for ap: AnimationPlayer in r.find_children("*", "AnimationPlayer", true, false):  # "Armature|AK_Idle" -> "AK_Idle"
		for lib_nome: StringName in ap.get_animation_library_list():
			var lib: AnimationLibrary = ap.get_animation_library(lib_nome)
			for a: StringName in lib.get_animation_list():
				if String(a).contains("|"):
					lib.rename_animation(a, String(a).get_slice("|", 1))
	_sem_sombra(r)
	add_child(r)
	for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		mi.visible = mi.skin != null  # o pacote traz céu, mira e fundo de vitrine: fica só o que tem esqueleto
		var m := mi.mesh.surface_get_material(0) as StandardMaterial3D
		if m and m.resource_name == "lambert1":  # braço da submetralhadora: sem textura, cor de boneco -> manga e luva
			m = m.duplicate()
			m.albedo_color = Color(0.17, 0.16, 0.115)
			m.roughness = 1.0
			mi.material_override = m
	var ap: AnimationPlayer = r.find_children("*", "AnimationPlayer", true, false)[0]
	for a: StringName in ap.get_animation_list():
		if "Idle" in a or "Walk" in a or "Run" in a or "Sprint" in a:
			ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	r.rotation_degrees.y = 180.0  # o pacote olha para +Z; a câmera olha para -Z
	r.position = -(Basis(Vector3.UP, PI) * olho)
	r.visible = false
	return r


func _sem_sombra(n: Node) -> void:
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.set_meta("sem_estilo", true)  # 27/12: arma e braço com a textura deles (é o que mais aparece na tela)


func _process(dt: float) -> void:
	if alvo == null:
		return
	visible = alvo.vida > 0 and alvo.fresta == null and alvo.carro == null and not luneta() and not escondida  # na fresta e no carro a arma vai para o coldre
	if alvo.arma != _arma:
		_arma = alvo.arma
		for t: String in _rigs:
			(_rigs[t] as Node3D).visible = t == _arma
		_ombro.visible = not Jogador.e_fogo(_arma)
		_esquerda.visible = _arma == "punhos"
		if Armas.e_branca(_arma):
			_monta_branca(_arma)
		_saca = 0.0
		if _rigs.has(_arma):
			_ap_p = (_rigs[_arma] as Node3D).find_children("*", "AnimationPlayer", true, false)[0]
			_toca(ANIMS[_arma].equip, true)
	_saca = move_toward(_saca, 1.0, dt * 3.5)
	var vel: float = Vector2(alvo.velocity.x, alvo.velocity.z).length()
	if _rigs.has(_arma):
		_pistola_anima(vel)
	else:
		_facao_anima(dt)
	# balanço: a arma atrasa um pouco atrás do olhar e volta (molinha)
	var cam := get_parent().get_parent() as CameraPrimeira
	if cam:
		var d := Vector2(wrapf(cam.yaw - _ult_yaw, -PI, PI), cam.pitch - _ult_pitch)
		_ult_yaw = cam.yaw
		_ult_pitch = cam.pitch
		_balanco = (_balanco + d * 0.6).limit_length(0.12).lerp(Vector2.ZERO, 1.0 - exp(-9.0 * dt))
	_mira = move_toward(_mira, 1.0 if alvo.mira_travada and Jogador.e_fogo(_arma) else 0.0, dt * 6.0)
	var baixa: float = (0.06 if alvo.correndo else 0.0) + (1.0 - _saca) * 0.35
	if alvo._pegando > Jogador.PEGAR_DUR * 0.4:
		baixa += 0.3  # pegando do chão: a arma sai da frente
	if alvo._subindo >= 0.0:
		baixa += 0.45  # escalando: as mãos estão na beirada
	_parede = move_toward(_parede, _perto_parede(cam), dt * 5.0)
	baixa += _parede * 0.22
	position = position.lerp(Vector3(_balanco.x * 0.25, -_balanco.y * 0.25 - baixa, _parede * 0.18) + MIRA_PISTOLA * _mira, 1.0 - exp(-14.0 * dt))
	rotation = Vector3(-_balanco.y * 0.5 - _parede * 0.5, _balanco.x * 0.5 + _parede * 0.35, 0.0)


## Olhando pela luneta (sniper mirando): os braços somem e o HUD põe o círculo preto.
func luneta() -> bool:
	return alvo != null and alvo.mira_travada and Jogador.e_fogo(alvo.arma) and alvo.fogo().luneta > 0.0


## Ponta do cano da arma de fogo que aparece na tela (rastro e clarão do tiro em primeira pessoa).
func boca(tipo: String) -> Vector3:
	var c := get_parent() as Node3D  # a Camera3D
	return c.global_transform * (position + BOCA.get(tipo, BOCA.pistola))


# parede/caixa a menos de 0,7 m na frente do olho: 0..1 (mais perto = mais recolhida)
func _perto_parede(cam: CameraPrimeira) -> float:
	if cam == null or cam.cam == null:
		return 0.0
	var o: Vector3 = cam.cam.global_position
	var q := PhysicsRayQueryParameters3D.create(o, o - cam.cam.global_basis.z * 0.7, 1)
	q.exclude = [alvo.get_rid()]
	var r: Dictionary = alvo.get_world_3d().direct_space_state.intersect_ray(q)
	return 0.0 if r.is_empty() else clampf(1.0 - (o.distance_to(r.position) - 0.25) / 0.45, 0.0, 1.0)


# facão/taco: parado respira de leve; correndo deita; golpe = a mão e a lâmina passam pelos pontos de CORTES
func _facao_anima(dt: float) -> void:
	_respira += dt
	if _arma == "punhos":
		_soco_anima(dt)
		return
	_ombro.position = OMBRO
	var giro := Vector3(sin(_respira * 1.6) * 1.2, 0, 0)
	if alvo.correndo:
		giro = Vector3(-14.0 + sin(_respira * 11.0) * 4.0, -6, 12)
	if alvo._golpe >= 0 and alvo._golpe_dur > 0.0:
		var t: float = clampf(alvo._golpe_t / alvo._golpe_dur, 0.0, 1.0)
		var aqui: Array = [0.0, _parada.origin + OMBRO, _parada.basis.z]
		var chaves: Array = CORTES[clampi(alvo._golpe, 0, CORTES.size() - 1)]
		for k: Array in chaves + [[1.0, aqui[1], aqui[2]]]:
			if t <= float(k[0]):
				var u: float = smoothstep(0.0, 1.0, (t - float(aqui[0])) / maxf(float(k[0]) - float(aqui[0]), 0.001))
				var dir: Vector3 = (aqui[2] as Vector3).normalized().slerp((k[2] as Vector3).normalized(), u)
				_segura((aqui[1] as Vector3).lerp(k[1], u), dir)
				break
			aqui = k
		_ombro.rotation_degrees = Vector3.ZERO  # golpe: sem suavizar, para o corte sair seco
	else:
		_pega.transform = _pega.transform.interpolate_with(_parada, 1.0 - exp(-14.0 * dt))
		_ombro.rotation_degrees = _ombro.rotation_degrees.lerp(giro, 1.0 - exp(-10.0 * dt))


# põe a mão em `onde` (a partir da câmera) com a lâmina para `dir` e o antebraço vindo do cotovelo
func _segura(onde: Vector3, dir: Vector3) -> void:
	var braco: Vector3 = COTOVELO - onde
	var y: Vector3 = -(braco - dir * braco.dot(dir)).normalized()
	var mao: Node3D = _pega.get_node("Mao")
	_pega.transform = Transform3D(Basis(y.cross(dir), y, dir) * mao.basis.inverse(), onde - OMBRO)


# soco: um punho de cada vez vai reto para a frente e para o meio da tela; correndo, os braços balançam
func _soco_anima(dt: float) -> void:
	var frente: float = 0.0
	if alvo._golpe >= 0 and alvo._golpe_dur > 0.0:
		var t: float = clampf(alvo._golpe_t / alvo._golpe_dur, 0.0, 1.0)
		for i in range(1, SOCO.size()):
			if t <= float(SOCO[i][0]):
				frente = lerpf(SOCO[i - 1][1], SOCO[i][1], smoothstep(0.0, 1.0, (t - SOCO[i - 1][0]) / (SOCO[i][0] - SOCO[i - 1][0])))
				break
		if alvo._golpe == 2:
			frente *= 1.25
	var passo: float = sin(_respira * 11.0) * 0.07 if alvo.correndo else sin(_respira * 1.6) * 0.006
	for lado: float in [1.0, -1.0]:
		var n: Node3D = _ombro if lado > 0.0 else _esquerda
		var f: float = frente if (alvo._golpe == 1) == (lado < 0.0) else minf(-frente * 0.2, 0.0)
		var quer := Vector3((OMBRO.x - maxf(f, 0.0) * 0.55) * lado, OMBRO.y + maxf(f, 0.0) * 0.5 + passo * lado, OMBRO.z - f - passo * lado)
		n.position = quer if alvo._golpe >= 0 else n.position.lerp(quer, 1.0 - exp(-14.0 * dt))
		n.rotation = Vector3.ZERO


# arma de fogo: tiro, recarga (no tempo da recarga da arma), andar/correr/parado com o pacote dela
func _pistola_anima(vel: float) -> void:
	var p: Pistola = alvo.fogo()
	var nomes: Dictionary = ANIMS[_arma]
	if alvo._tiro_t < _ult_tiro:
		_toca(nomes.fire, true, 1.0 if not p.automatica else _ap_p.get_animation(nomes.fire).length / maxf(p.cadencia * 1.6, 0.05))
	_ult_tiro = alvo._tiro_t
	if p.recarregando and not _recarregando:
		var nome: String = nomes.reload_vazio if p.balas == 0 else nomes.reload
		_toca(nome, true, _ap_p.get_animation(nome).length / p.recarga)
	_recarregando = p.recarregando
	if _ocupada(_ap_p):
		return
	_toca(nomes.run if alvo.correndo else (nomes.walk if vel > 0.6 else nomes.idle))


# animação de ação (tiro, recarga, golpe, pegar, sacar) ainda tocando: a de andar/parado espera
func _ocupada(ap: AnimationPlayer) -> bool:
	var a: String = ap.current_animation
	return ap.is_playing() and a != "" and not (a.ends_with("Idle") or a.ends_with("Walk") or a.ends_with("Run") or "Sprint" in a)


func _toca(nome: String, de_novo: bool = false, vel: float = 1.0) -> void:
	var ap: AnimationPlayer = _ap_p
	if not ap.has_animation(nome):
		return
	if ap.current_animation == nome and not de_novo:
		return
	ap.play(nome, 0.12, vel)
	if de_novo:
		ap.seek(0.0, true)
