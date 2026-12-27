# Coisas que se mexem (plano aprovado pelo dono, 30/10): bandos de corvos rodando alto (de preferência em cima da fumaça
# das casas queimadas), corvos no chão bicando que levantam voo grasnando quando você chega perto, e folhas de papel
# rolando com o vento. Só em volta do jogador e só no aparelho que desenha (nada disso vai pela rede).
class_name Bichos
extends Node3D

const BANDOS: int = 2
const POR_BANDO: int = 6
const NO_CHAO: int = 4
const ESPANTA: float = 7.0   # m: chegou mais perto que isso, o corvo do chão voa
const PAPEIS: int = 6
const VENTO := Vector3(0.9, 0, 0.45)

var principal: Node
var _bandos: Array = []   # [{centro, raio, alto, vel, corvos: [Node3D]}]
var _chao: Array = []     # [{no, voando, vel, t}]
var _papeis: Array = []   # [{no, vel, giro}]
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()
var _lote_corvos: MultiMesh   # todos num desenho só (27/12: eram 4 peças soltas por corvo, até 64 desenhos)
var _lote_papeis: MultiMesh
var _corvos: Array[Node3D] = []
var _som_bando: AudioStreamPlayer3D


func _ready() -> void:
	if Rede.servidor_sem_tela:
		set_process(false)
		return
	_rng.randomize()
	for b in BANDOS:
		var corvos: Array = []
		for k in POR_BANDO:
			corvos.append(_corvo())
		_bandos.append({"centro": Vector3.INF, "raio": 10.0, "alto": 24.0, "vel": 0.4, "corvos": corvos})
	_poeira = _monta_poeira()
	for k in NO_CHAO:
		_chao.append({"no": _corvo(), "voando": false, "vel": Vector3.ZERO, "t": 0.0, "pos": Vector3.INF})
	for k in PAPEIS:
		var no := Node3D.new()
		add_child(no)
		_papeis.append({"no": no, "vel": 0.0, "giro": Vector3(_rng.randf_range(-3, 3), _rng.randf_range(-2, 2), _rng.randf_range(-3, 3)), "pos": Vector3.INF})
	var papel := StandardMaterial3D.new()
	papel.albedo_color = Color(0.44, 0.42, 0.36)  # jornal velho e úmido (branco brilhava como luz)
	papel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := QuadMesh.new()
	q.size = Vector2(0.24, 0.32)
	q.material = papel
	_lote_papeis = _lote(q, PAPEIS)
	_lote_corvos = _lote(_malha_corvo(), _corvos.size())
	_som_bando = AudioStreamPlayer3D.new()
	_som_bando.stream = load("res://assets/sons/amb/corvos.ogg")
	_som_bando.unit_size = 25.0
	_som_bando.max_distance = 90.0
	add_child(_som_bando)


## Um corvo é só um ponto que anda (a meta "asa" diz o ângulo da batida); quem desenha é o lote.
func _corvo() -> Node3D:
	var c := Node3D.new()
	add_child(c)
	c.set_meta("asa", 0.0)
	_corvos.append(c)
	return c


func _lote(malha: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = malha
	mm.instance_count = n
	mm.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	var no := MultiMeshInstance3D.new()
	no.multimesh = mm
	no.top_level = true
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.set_meta("sem_estilo", true)
	add_child(no)
	return mm


## Corpo, cabeça, bico, rabo e as duas asas numa malha; UV.x = de que lado é a asa (o shader gira pelo INSTANCE_CUSTOM.x).
static func _malha_corvo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)
	for g: Array in [[Vector3(0, 0, 0), Vector3(0.09, 0.08, 0.2)], [Vector3(0, 0.05, -0.21), Vector3(0.055, 0.055, 0.07)]]:
		for f in 8:
			var sg := Vector3(1 if f & 1 else -1, 1 if f & 2 else -1, 1 if f & 4 else -1)
			var t: Array[Vector3] = [Vector3(sg.x, 0, 0) * (g[1] as Vector3), Vector3(0, sg.y, 0) * (g[1] as Vector3), Vector3(0, 0, sg.z) * (g[1] as Vector3)]
			st.set_normal(sg.normalized())
			for v: Vector3 in t:
				st.add_vertex(v + g[0])
	st.set_normal(Vector3.UP)
	for v: Vector3 in [Vector3(-0.02, 0.05, -0.27), Vector3(0.02, 0.05, -0.27), Vector3(0, 0.035, -0.36), Vector3(-0.03, 0.01, 0.15), Vector3(0.03, 0.01, 0.15), Vector3(-0.08, 0.0, 0.36), Vector3(0.03, 0.01, 0.15), Vector3(0.08, 0.0, 0.36), Vector3(-0.08, 0.0, 0.36)]:
		st.add_vertex(v)
	for lado: float in [-1.0, 1.0]:
		st.set_uv(Vector2(lado, 0))
		for v: Vector3 in [Vector3(0.03, 0.02, -0.12), Vector3(0.24, 0.02, -0.15), Vector3(0.03, 0.02, 0.1), Vector3(0.24, 0.02, -0.15), Vector3(0.22, 0.02, 0.09), Vector3(0.03, 0.02, 0.1), Vector3(0.24, 0.02, -0.15), Vector3(0.46, 0.02, 0.02), Vector3(0.22, 0.02, 0.09)]:
			st.add_vertex(v * Vector3(lado, 1, 1))
	var m: ArrayMesh = st.commit()
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """shader_type spatial;
render_mode cull_disabled;
void vertex() {
	float a = INSTANCE_CUSTOM.x * sign(UV.x);
	VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
}
void fragment() {
	ALBEDO = vec3(0.03, 0.03, 0.035);
	ROUGHNESS = 0.6;
}"""
	m.surface_set_material(0, sm)
	return m


func _desenha() -> void:
	for k in _corvos.size():
		_lote_corvos.set_instance_transform(k, _corvos[k].global_transform)
		_lote_corvos.set_instance_custom_data(k, Color(float(_corvos[k].get_meta("asa")), 0, 0))
	for k in PAPEIS:
		_lote_papeis.set_instance_transform(k, (_papeis[k].no as Node3D).global_transform)


## Poeira e cinza boiando no ar em volta de quem joga (06/11, "bastante atmosfera"): pontinhos cinza que descem devagar
## com o vento; de longe somem na névoa.
var _poeira: CPUParticles3D


func _monta_poeira() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = 90
	c.lifetime = 9.0
	c.preprocess = 9.0
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(14, 5, 14)
	c.direction = VENTO.normalized()
	c.spread = 25.0
	c.gravity = Vector3(0, -0.05, 0)
	c.initial_velocity_min = 0.2
	c.initial_velocity_max = 0.7
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.4
	c.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.73, 0.7, 0.55)
	q.material = m
	c.mesh = q
	add_child(c)
	return c


func _process(dt: float) -> void:
	var j: Jogador = principal.jogador if principal and is_instance_valid(principal.jogador) else null  # jogador trocado (rede): já liberado
	if j == null or not is_instance_valid(j) or not j.is_inside_tree():
		return
	_t += dt
	var p: Vector3 = j.global_position
	_voa_bandos(p, dt)
	_corvos_do_chao(p, dt)
	_papel(p, dt)
	_desenha()
	if _poeira:
		_poeira.global_position = p + Vector3(0, 2.0, 0)


func _bate(c: Node3D, rapido: float) -> void:
	c.set_meta("asa", sin(_t * rapido + c.get_index()) * 0.9)


# bando rodando alto; longe demais do jogador, vai para outra fumaça (ou ponto) perto dele
func _voa_bandos(p: Vector3, dt: float) -> void:
	for b: Dictionary in _bandos:
		if b.centro == Vector3.INF or Vector2(b.centro.x - p.x, b.centro.z - p.z).length() > 120.0:
			b.centro = _ponto_do_bando(p)
			b.raio = _rng.randf_range(7.0, 15.0)
			b.alto = _rng.randf_range(16.0, 30.0)
			b.vel = _rng.randf_range(0.25, 0.45) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var n: int = b.corvos.size()
		for k in n:
			var c: Node3D = b.corvos[k]
			var a: float = _t * b.vel + TAU * k / n + sin(_t * 0.3 + k) * 0.4
			var r: float = b.raio * (0.8 + 0.25 * sin(_t * 0.5 + k * 1.7))
			var pos: Vector3 = b.centro + Vector3(cos(a) * r, b.alto + sin(_t * 0.7 + k) * 1.5, sin(a) * r)
			var dir: Vector3 = Vector3(-sin(a), 0, cos(a)) * signf(b.vel)
			c.global_position = pos
			c.look_at(pos + dir, Vector3.UP)
			_bate(c, 9.0 if int(_t * 0.5 + k) % 3 != 0 else 0.0)  # bate e plana
	if not _som_bando.playing and _rng.randf() < dt * 0.05:
		_som_bando.global_position = _bandos[0].centro + Vector3(0, _bandos[0].alto, 0)
		_som_bando.play()


func _ponto_do_bando(p: Vector3) -> Vector3:
	var fumacas: Array = get_tree().get_nodes_in_group("fogo_coluna").filter(func(f: Node3D) -> bool: return f.global_position.distance_to(p) < 110.0)
	if not fumacas.is_empty() and _rng.randf() < 0.7:
		return (fumacas[_rng.randi() % fumacas.size()] as Node3D).global_position
	var a: float = _rng.randf() * TAU
	return p + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(30.0, 70.0)


# corvos bicando no chão; espantados voam para cima e para longe grasnando, e depois pousam em outro lugar
func _corvos_do_chao(p: Vector3, dt: float) -> void:
	for c: Dictionary in _chao:
		var no: Node3D = c.no
		if c.pos == Vector3.INF or (not c.voando and Vector2(c.pos.x - p.x, c.pos.z - p.z).length() > 60.0):
			var a: float = _rng.randf() * TAU
			var q: Vector3 = p + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(18.0, 40.0)
			var b: Bairro = principal.bairro
			q.y = (b.altura(Vector2(q.x - Bairro.ORIGEM.x, q.z - Bairro.ORIGEM.z)) if b else 0.0) + 0.1
			c.pos = q
			c.voando = false
			no.global_position = q
			no.rotation = Vector3(0, _rng.randf() * TAU, 0)
		if not c.voando:
			no.position.y = c.pos.y + absf(sin(_t * 3.0 + no.get_index())) * 0.03  # bicando
			_bate(no, 0.0)
			if no.global_position.distance_to(p) < ESPANTA:
				c.voando = true
				c.t = 5.0
				var fuga: Vector3 = (no.global_position - p)
				fuga.y = 0.0
				c.vel = fuga.normalized() * 6.0 + Vector3(0, 4.5, 0)
				var s := AudioStreamPlayer3D.new()
				s.stream = load("res://assets/sons/amb/corvo_1.ogg")
				s.pitch_scale = _rng.randf_range(0.85, 1.1)
				s.unit_size = 8.0
				no.add_child(s)
				s.finished.connect(s.queue_free)
				s.play()
		else:
			c.t -= dt
			no.global_position += c.vel * dt
			no.look_at(no.global_position + c.vel, Vector3.UP)
			_bate(no, 16.0)
			if c.t <= 0.0:
				c.pos = Vector3.INF  # pousa em outro lugar


# papel rolando com o vento perto do chão; longe, volta para trás do jogador (contra o vento)
func _papel(p: Vector3, dt: float) -> void:
	var b: Bairro = principal.bairro
	for f: Dictionary in _papeis:
		var no: Node3D = f.no
		if f.pos == Vector3.INF or f.pos.distance_to(p) > 28.0:
			var lado := Vector3(-VENTO.z, 0, VENTO.x).normalized()
			f.pos = p - VENTO.normalized() * _rng.randf_range(12.0, 24.0) + lado * _rng.randf_range(-14.0, 14.0)
			f.vel = _rng.randf_range(1.5, 3.5)
		f.pos += VENTO.normalized() * f.vel * dt * (0.6 + 0.6 * absf(sin(_t * 0.8 + no.get_index())))  # rajadas
		var chao: float = b.altura(Vector2(f.pos.x - Bairro.ORIGEM.x, f.pos.z - Bairro.ORIGEM.z)) if b else 0.0
		f.pos.y = chao + 0.08 + absf(sin(_t * 1.7 + no.get_index() * 2.0)) * 0.9
		no.global_position = f.pos
		no.rotation += (f.giro as Vector3) * dt
