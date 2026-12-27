# Porta do bunker (14/11, ESTACAO.md etapa 1): a saída do jogo. Com os cartões (verde, azul e amarelo; o vermelho entra na
# etapa 2) e USAR perto, o servidor liga a abertura: CONTAGEM s de alarme, o Paciente Zero em fúria e o barulho chama
# tudo. Quando abre, quem entra na área da porta foge (Jogador "fugiu" -> tela de fim).
class_name Bunker
extends Node3D

const CARTOES: Array[String] = ["verde", "azul", "amarelo"]
const CONTAGEM: float = 90.0
const ALCANCE: float = 2.6
const ESPERA: float = 60.0    # em grupo: s depois do primeiro fugir até recomeçar
var _fugiram: Dictionary = {}  # servidor: peer -> true
var _espera: float = -1.0
var contagem: float = -1.0    # servidor: s até abrir (< 0 = parada)
var aberto: bool = false
var _aviso_t: float = 0.0
var _disco: MeshInstance3D
var _luz: OmniLight3D


func _ready() -> void:
	add_to_group("bunker")
	var a := Area3D.new()  # quem pisa aqui com a porta aberta desce no túnel
	a.collision_mask = 2
	a.monitorable = false
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.4, 2.0, 1.6)
	cs.shape = b
	cs.position = Vector3(0, 1.0, 0.9)
	a.add_child(cs)
	add_child(a)
	a.body_entered.connect(_entrou)
	set_process(false)
	if Rede.servidor_sem_tela:
		return
	var tunel := MeshInstance3D.new()  # o que a porta esconde: túnel de concreto (só desenhado, ver TUNEL)
	var q := QuadMesh.new()
	q.size = Vector2(2.2, 2.2)
	tunel.mesh = q
	var tm := ShaderMaterial.new()
	tm.shader = Shader.new()
	tm.shader.code = TUNEL
	tunel.material_override = tm
	tunel.position = Vector3(0, 1.3, 0.02)
	tunel.set_meta("sem_estilo", true)
	add_child(tunel)
	_disco = MeshInstance3D.new()
	_disco.mesh = _porta_cofre()
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = ACO_VELHO
	m.set_shader_parameter("sujo", load("res://assets/texturas/sujeira.jpg"))
	_disco.material_override = m
	_disco.position = Vector3(0, 1.3, 0.08)
	_disco.set_meta("sem_estilo", true)
	add_child(_disco)
	for k in CARTOES.size():  # uma luz por cartão no leitor do lado
		var l := MeshInstance3D.new()
		var caixa := BoxMesh.new()
		caixa.size = Vector3(0.12, 0.12, 0.05)
		l.mesh = caixa
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Estacao.CORES[CARTOES[k]]
		lm.emission_enabled = true
		lm.emission = Estacao.CORES[CARTOES[k]]
		lm.emission_energy_multiplier = 1.5
		l.material_override = lm
		l.position = Vector3(1.7, 1.0 + k * 0.2, 0.05)
		add_child(l)
	_luz = OmniLight3D.new()
	_luz.light_color = Color(1.0, 0.15, 0.1)
	_luz.light_energy = 0.0
	_luz.omni_range = 9.0
	_luz.position = Vector3(0, 2.8, 1.0)
	add_child(_luz)


## Porta de cofre (raio 1,2 m, de frente para +Z): disco, aro com parafusos, faixas de perigo, raios e volante, numa malha só.
static func _porta_cofre() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var aco := Color(0.27, 0.29, 0.3)
	var escuro := Color(0.13, 0.14, 0.15)
	var amarelo := Color(0.62, 0.47, 0.08)
	_disco_em(st, 1.2, 0.16, 0.0, aco, 32)
	_disco_em(st, 0.86, 0.06, 0.16, escuro, 32)
	_disco_em(st, 0.74, 0.05, 0.2, aco * 1.15, 32)
	for k in 32:  # faixa amarela e preta no aro
		var cor: Color = amarelo if k % 2 == 0 else Color(0.05, 0.05, 0.05)
		var a0: float = TAU * k / 32.0
		var a1: float = TAU * (k + 1) / 32.0
		var g: float = 0.09  # inclinada
		_quad(st, [Vector3(cos(a0) * 0.93, sin(a0) * 0.93, 0.165), Vector3(cos(a1) * 0.93, sin(a1) * 0.93, 0.165),
			Vector3(cos(a1 + g) * 1.04, sin(a1 + g) * 1.04, 0.165), Vector3(cos(a0 + g) * 1.04, sin(a0 + g) * 1.04, 0.165)], cor)
	for k in 16:  # parafusos
		var a2: float = TAU * (k + 0.5) / 16.0
		_disco_em(st, 0.045, 0.05, 0.16, aco * 1.4, 6, Vector2(cos(a2), sin(a2)) * 1.12)
	for k in 6:  # travas que entram na parede
		_barra(st, TAU * k / 6.0, 0.2, 1.17, 0.07, 0.25, 0.09, aco * 1.3)
	for k in 5:  # volante
		_barra(st, TAU * k / 5.0 + 0.3, 0.0, 0.4, 0.022, 0.42, 0.04, Color(0.42, 0.1, 0.07))
	for k in 20:
		var c0: float = TAU * k / 20.0
		var c1: float = TAU * (k + 1) / 20.0
		_quad(st, [Vector3(cos(c0) * 0.36, sin(c0) * 0.36, 0.46), Vector3(cos(c1) * 0.36, sin(c1) * 0.36, 0.46),
			Vector3(cos(c1) * 0.43, sin(c1) * 0.43, 0.46), Vector3(cos(c0) * 0.43, sin(c0) * 0.43, 0.46)], Color(0.42, 0.1, 0.07))
	_disco_em(st, 0.11, 0.24, 0.24, aco * 1.3, 12)
	st.index()
	return st.commit()


static func _quad(st: SurfaceTool, q: Array, cor: Color) -> void:
	var n: Vector3 = (q[2] - q[0]).cross(q[1] - q[0]).normalized()
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(cor)
		st.set_normal(-n if n.z < -0.5 else n)
		st.add_vertex(q[k])


## Cilindro deitado (tampa em z + alto) com o lado.
static func _disco_em(st: SurfaceTool, raio: float, alto: float, z: float, cor: Color, lados: int, c: Vector2 = Vector2.ZERO) -> void:
	for k in lados:
		var a := Vector2.from_angle(TAU * k / lados) * raio + c
		var b := Vector2.from_angle(TAU * (k + 1) / lados) * raio + c
		st.set_color(cor)
		st.set_normal(Vector3.BACK)
		for v: Vector2 in [c, a, b]:
			st.add_vertex(Vector3(v.x, v.y, z + alto))
		_quad(st, [Vector3(a.x, a.y, z), Vector3(a.x, a.y, z + alto), Vector3(b.x, b.y, z + alto), Vector3(b.x, b.y, z)], cor * 0.8)


## Barra no raio `ang`, de r0 a r1, meia largura `l`, do fundo (z - alto) ao topo z.
static func _barra(st: SurfaceTool, ang: float, r0: float, r1: float, l: float, z: float, alto: float, cor: Color) -> void:
	var u := Vector2.from_angle(ang)
	var v: Vector2 = u.orthogonal() * l
	var c: Array[Vector2] = [u * r0 - v, u * r1 - v, u * r1 + v, u * r0 + v]
	_quad(st, [Vector3(c[0].x, c[0].y, z), Vector3(c[1].x, c[1].y, z), Vector3(c[2].x, c[2].y, z), Vector3(c[3].x, c[3].y, z)], cor)
	for k in 4:
		var a: Vector2 = c[k]
		var b: Vector2 = c[(k + 1) % 4]
		_quad(st, [Vector3(a.x, a.y, z - alto), Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(b.x, b.y, z - alto)], cor * 0.75)


const ACO_VELHO := """shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D sujo : filter_linear_mipmap, repeat_enable;
varying vec3 l;
void vertex() { l = VERTEX; }
void fragment() {
	float s = texture(sujo, l.xy * 0.45).r * 0.6 + texture(sujo, l.xy * 1.3 + 0.3).r * 0.4;
	vec3 c = COLOR.rgb * (0.6 + 0.5 * s);
	ALBEDO = mix(c, vec3(0.2, 0.09, 0.04), smoothstep(0.8, 0.55, s) * 0.8);
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
}"""

## Túnel falso: o raio do olho entra num cilindro atrás do disco (anéis de concreto e uma luz fraca lá no fundo).
const TUNEL := """shader_type spatial;
render_mode unshaded;
varying vec3 l;
varying vec3 olho;
void vertex() {
	l = VERTEX;
	olho = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
void fragment() {
	if (length(l.xy) > 1.09) discard;
	vec3 d = normalize(l - olho);
	float a = max(dot(d.xy, d.xy), 1e-5);
	float b = dot(l.xy, d.xy);
	float t = (-b + sqrt(max(b * b - a * (dot(l.xy, l.xy) - 1.2), 0.0))) / a;
	float z = min(-(d.z * t), 30.0);
	float anel = step(0.88, fract(z * 0.55));
	vec3 c = vec3(0.11, 0.115, 0.11) * (1.0 - anel * 0.5);
	c *= exp(-z * 0.28);
	c += vec3(0.5, 0.62, 0.55) * exp(-pow(z - 13.0, 2.0) * 0.25) * 0.25;
	ALBEDO = c;
}"""


## Jogador perto com todos os cartões: liga a abertura (servidor).
func comeca() -> void:
	if contagem >= 0.0 or aberto:
		return
	contagem = CONTAGEM
	set_process(true)
	_alarme.rpc()
	var pz := get_tree().get_first_node_in_group("paciente_zero")
	if pz:
		pz.furia = true
	Zumbi.barulho(get_tree(), global_position, 250.0)  # o alarme chama tudo
	var principal := get_tree().get_first_node_in_group("principal")
	if principal:
		principal.aviso_todos.rpc("ALARME DE CONTENÇÃO: A PORTA DO BUNKER ABRE EM %d s. AGUENTE!" % int(CONTAGEM))


func _process(dt: float) -> void:
	if _luz:
		_luz.light_energy = 2.0 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)) if contagem >= 0.0 else 0.0
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	if _espera >= 0.0:
		_espera -= dt
		if _espera <= 0.0:
			_recomeca.rpc()
	if contagem < 0.0:
		return
	contagem -= dt
	_aviso_t -= dt
	if _aviso_t <= 0.0 and contagem > 1.0:
		_aviso_t = 15.0
		var principal := get_tree().get_first_node_in_group("principal")
		if principal:
			principal.aviso_todos.rpc("BUNKER ABRE EM %d s" % int(contagem))
	if contagem <= 0.0:
		contagem = -1.0
		_abre.rpc()


@rpc("authority", "call_local", "reliable")
func _alarme() -> void:
	contagem = maxf(contagem, 0.0)
	set_process(true)


@rpc("authority", "call_local", "reliable")
func _abre() -> void:
	aberto = true
	contagem = -1.0
	if _disco:
		var tw := create_tween().set_parallel()  # a porta rola para o lado
		tw.tween_property(_disco, "position:x", 2.45, 2.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_disco, "rotation:z", -2.45 / 1.2, 2.5).set_trans(Tween.TRANS_SINE)
	var principal := get_tree().get_first_node_in_group("principal")
	if principal and principal.controles:
		principal.controles.aviso("A PORTA DO BUNKER ABRIU! CORRA PARA O TÚNEL!", Color(0.4, 1.0, 0.5), 5.0)
	for n: Node3D in get_tree().get_nodes_in_group("jogadores"):
		if (n as Jogador).local and n.global_position.distance_to(global_position) < 2.5:
			_entrou(n)


func _entrou(corpo: Node3D) -> void:
	var j := corpo as Jogador
	if aberto and j and j.local and j.vida > 0:
		j.foge()


## Botão da tela de fuga.
func pede_recomeco() -> void:
	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		_quer_recomecar()
	else:
		_quer_recomecar.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _quer_recomecar() -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server() or not aberto:
		return
	var id: int = multiplayer.get_remote_sender_id()
	_fugiram[id if id != 0 else multiplayer.get_unique_id()] = true
	if get_tree().get_nodes_in_group("jogadores").size() <= _fugiram.size():
		_recomeca.rpc()
	elif _espera < 0.0:
		_espera = ESPERA
		set_process(true)
		var principal := get_tree().get_first_node_in_group("principal")
		if principal:
			principal.aviso_todos.rpc("UM DE VOCÊS FUGIU! O TÚNEL FECHA EM %d s" % int(ESPERA))


## Todos: Novo Jogo+: porta fechada, cartões em outro lugar, portas trancadas e todo mundo no acampamento.
@rpc("authority", "call_local", "reliable")
func _recomeca() -> void:
	Tarefas.ng += 1  # cada um guarda as suas voltas (Tarefas salva); o lugar dos cartões é o da sala (Estacao.volta)
	_fugiram.clear()
	_espera = -1.0
	contagem = -1.0
	aberto = false
	set_process(false)
	if _disco:
		_disco.position.x = 0.0
		_disco.rotation.z = 0.0
		_luz.light_energy = 0.0
	var est := get_parent() as Estacao
	if est and est.is_multiplayer_authority():
		est.recomeca()
	var principal := get_tree().get_first_node_in_group("principal")
	if principal == null:
		return
	var j: Jogador = principal.jogador
	if j and is_instance_valid(j) and principal.bairro:
		j.recomeca(principal.bairro.inicio_pos + Vector3(randf_range(-1.5, 1.5), 0.3, randf_range(-1.5, 1.5)))
	if principal.controles:
		principal.controles.fecha_fuga()
	if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		for pz: Node in get_tree().get_nodes_in_group("paciente_zero"):
			pz.queue_free()
		principal.solta_paciente_zero()
