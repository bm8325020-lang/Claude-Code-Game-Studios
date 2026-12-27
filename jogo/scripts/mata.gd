# A mata desenhada em volta da câmera (27/12, dono: "corrija o lag"). Antes cada espécie ia em blocos de 125 m, cada bloco
# uma chamada de desenho com o modelo inteiro: 60% do peso do quadro, e era desenhada até de dentro da Estação fechada.
# Agora cada espécie tem poucos lotes que andam com a câmera: PERTO (modelo inteiro, em toda a volta, com sombra),
# LONGE e FUNDO (malhas simplificadas, só no campo de visão, sem sombra) e RASTEIRA (planta baixa, só pertinho). Os lotes são
# remontados quando a câmera anda PASSO m ou gira GIRO graus: é só emendar pedaços de memória já prontos por quadrado de
# CEL m (nenhum laço por planta). A colisão dos troncos continua na Planta.
class_name Mata
extends Node3D

const CEL: float = 12.5
const PASSO: float = 4.0
const GIRO: float = 14.0        # graus
const LONGE_DIR := "res://assets/mundo/vegetation/longe/"
const ARVORES: Array[String] = ["sequoia_g1", "sequoia_g2", "sequoia_g3", "sequoia_m1", "sequoia_m2", "sequoia_m3", "pinho_e"]
## por qualidade (Batata, Média, Alta, Ultra), em m
const PERTO: Array[float] = [14.0, 20.0, 34.0, 55.0]
const FUNDO: Array[float] = [45.0, 62.0, 95.0, 130.0]
const RASTEIRA: Array[float] = [22.0, 34.0, 50.0, 75.0]

var bairro: Bairro
var _esp: Dictionary = {}       # espécie -> {"cel": {Vector2i: PackedFloat32Array}, "perto": [mi], "longe": [mi], "arvore"}
var _de: Vector2 = Vector2.INF
var _ang: float = INF
var _q: int = -1
var _fechado: bool = false
var _t: float = 0.0


## Planta._lote: todas as cópias de uma espécie (transformações locais do Bairro).
func poe(especie: String, malhas: Array, ts: Array) -> void:
	if malhas.is_empty() or ts.is_empty():
		return
	var alto: float = 0.0
	for par: Array in malhas:
		alto = maxf(alto, ((par[1] as Transform3D) * (par[0] as Mesh).get_aabb()).end.y)
	var arvore: bool = alto > 4.0
	var d: Dictionary = {"cel": {}, "perto": [], "longe": [], "fundo": [], "arvore": arvore}
	for t: Transform3D in ts:
		var k := Vector2i(floori(t.origin.x / CEL), floori(t.origin.z / CEL))
		var b: Basis = t.basis
		# soma e guarda: append_array no valor do dicionário mexeria numa cópia
		d.cel[k] = (d.cel.get(k, PackedFloat32Array()) as PackedFloat32Array) + PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y,
			b.x.z, b.y.z, b.z.z, t.origin.z])
	for k in malhas.size():
		var par: Array = malhas[k]
		d.perto.append(_no(par[0], par[1], arvore))
		if arvore:
			for nivel: Array in [["", d.longe], ["f", d.fundo]]:
				var leve: Mesh = par[0]
				var arq: String = LONGE_DIR + "%s_%d%s.res" % [especie, k, nivel[0]]
				if ResourceLoader.exists(arq):
					leve = (load(arq) as Mesh).duplicate()
					for s in leve.get_surface_count():
						leve.surface_set_material(s, (par[0] as Mesh).surface_get_material(s))
				nivel[1].append(_no(leve, par[1], false))
	_esp[especie] = d


func _no(malha: Mesh, t: Transform3D, sombra: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _assada(malha, t)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # trocar o lote não é movimento
	mi.custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 300, 4000))  # quem escolhe o que aparece é aqui
	if not sombra:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## A malha já com a transformação que ela tem dentro do modelo (o lote só guarda a da planta).
static func _assada(malha: Mesh, t: Transform3D) -> Mesh:
	if t.is_equal_approx(Transform3D.IDENTITY):
		return malha
	var nova := ArrayMesh.new()
	for s in malha.get_surface_count():
		var st := SurfaceTool.new()
		st.append_from(malha, s, t)
		st.set_material(malha.surface_get_material(s))
		st.commit(nova)
	return nova


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.05
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var l3: Vector3 = to_local(cam.global_position)
	var l := Vector2(l3.x, l3.z)
	var f: Vector3 = -cam.global_basis.z
	var ang: float = rad_to_deg(atan2(f.x, f.z))
	var q: int = clampi(int(Config.v.get("qualidade", 1)), 0, 3)
	var fechado: bool = cam.global_position.y < Bairro.ORIGEM.y - 20.0 or Estacao.atual != null and is_instance_valid(Estacao.atual) and Estacao.atual.sem_vista(cam.global_position)
	if fechado != _fechado:
		_fechado = fechado
		visible = not fechado
		for g: Node3D in get_tree().get_nodes_in_group("grama"):
			g.visible = not fechado
		for g: Node3D in get_tree().get_nodes_in_group("so_fora") + get_tree().get_nodes_in_group("sol"):
			g.visible = not fechado  # chão da mata, sol e a sombra dele
	if fechado or q == _q and l.distance_to(_de) < PASSO and absf(wrapf(ang - _ang, -180.0, 180.0)) < GIRO:
		return
	_de = l
	_ang = ang
	_q = q
	_monta(l, Vector2(f.x, f.z), cam.fov * 0.5)


func _monta(l: Vector2, frente: Vector2, meio_fov: float) -> void:
	var fim: float = minf(float(Config.qualidade().longe) * 0.95, 170.0)
	var perto2: float = pow(PERTO[_q], 2.0)
	var raster2: float = pow(RASTEIRA[_q], 2.0)
	# quadrados: em volta (perto) e no campo de visão (tela larga: ~1,8x o meio ângulo vertical + folga do giro)
	var em_volta: Array[Vector2i] = []
	var a_frente: Array[Vector2i] = []
	var ao_fundo: Array[Vector2i] = []
	var baixas: Array[Vector2i] = []
	var fundo2: float = pow(FUNDO[_q], 2.0)
	var cone: float = cos(deg_to_rad(minf(meio_fov * 1.75 + GIRO + 4.0, 120.0)))
	var olha: Vector2 = frente.normalized() if frente.length() > 0.2 else Vector2.ZERO  # olhando para o chão/céu: tudo em volta
	var c := Vector2i(floori(l.x / CEL), floori(l.y / CEL))
	var r: int = ceili(fim / CEL)
	for z in range(-r, r + 1):
		for x in range(-r, r + 1):
			var k := Vector2i(c.x + x, c.y + z)
			var d: Vector2 = (Vector2(k) + Vector2(0.5, 0.5)) * CEL - l
			var d2: float = d.length_squared()
			if d2 < raster2:
				baixas.append(k)
			if d2 < perto2:
				em_volta.append(k)
			elif d2 < fim * fim and (olha == Vector2.ZERO or d2 < 900.0 or d.dot(olha) > sqrt(d2) * cone):
				(a_frente if d2 < fundo2 else ao_fundo).append(k)
	for esp: String in _esp:
		var d: Dictionary = _esp[esp]
		_enche(d.perto, d.cel, em_volta if d.arvore else baixas)
		if d.arvore:
			_enche(d.longe, d.cel, a_frente)
			_enche(d.fundo, d.cel, ao_fundo)


static func _enche(nos: Array, cel: Dictionary, quais: Array[Vector2i]) -> void:
	var buf := PackedFloat32Array()
	for k: Vector2i in quais:
		var b: Variant = cel.get(k)
		if b != null:
			buf.append_array(b)
	var n: int = buf.size() / 12
	for mi: MultiMeshInstance3D in nos:
		mi.visible = n > 0
		if n > 0:
			mi.multimesh.instance_count = n
			mi.multimesh.buffer = buf
