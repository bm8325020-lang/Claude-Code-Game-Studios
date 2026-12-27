# O Paciente Zero (14/11, ESTACAO.md seção 4): o Dr. Varga tomado pelo fungo. Um só no mapa; o servidor decide e os
# outros veem pela sincronia do Zumbi (corpo, animação, caminho e rede vêm do Zumbi; aqui só o cérebro). Corpo do
# "parasita" do chefe, esticado, com crescimentos de fungo nas costas (protótipo até o modelo próprio).
# Estados: PATRULHA -> INVESTIGA (ouviu) -> CAÇA (viu de relance) -> PERSEGUE (visão firme) -> BUSCA (perdeu) e
# RECUA (luz UV na cara: Jogador._passa_uv). No escuro é mais rápido e vê mais longe; na luz, o contrário.
# Bala não mata: só faz tropeçar (e não em sequência). Quem ele viu entrar no esconderijo ele tira de lá.
# 27/12: não vê nem ataca através da parede; o crachá dele abre porta de cartão (que se fecha e segue trancada); para na
# beira da luz (portaria, fogueira, abrigo) e desiste, menos na fúria; tem voz (respira, rosna, grita) em todo aparelho.
class_name PacienteZero
extends Zumbi

enum {PATRULHA, INVESTIGA, CACA, PERSEGUE, RECUA, BUSCA}
const NOMES: Array[String] = ["patrulha", "investiga", "caca", "persegue", "recua", "busca"]
const PZ_VISAO: float = 22.0
const PZ_VISAO_ESCURO: float = 30.0   # e você de lanterna acesa no escuro: ele vê de longe
const PZ_VISAO_LUZ: float = 12.0
const CONE: float = 55.0           # graus para cada lado (110 no total)
const FIRME: float = 0.5           # s vendo para perseguir
const PERDE: float = 4.0           # s sem ver para desistir e buscar
const RECUA_T: float = 6.0
const IMUNE_T: float = 8.0         # depois de queimado: a UV não pega de novo nesse tempo
const BUSCA_T: float = 25.0
const FAREJA_T: float = 6.0
const VEL_ANDA: float = 1.4
const VEL_INVESTIGA: float = 2.6
const VEL_CORRE: float = 5.0       # jogador: trote 4,6, correr 7,2 (com fôlego dá para fugir)
const ESCURO_MAIS: float = 1.2
const LUZ_MENOS: float = 0.76
const PZ_OUVE: float = 7.0            # base do Zumbi.ouve_de (correr dobra, agachado corta)
const COMECO_CALMO: float = 180.0  # s: no começo ele fica perto da estação (você vê de longe)
const TROPECA: float = 1.0
const TROPECA_CADA: float = 5.0    # s entre um tropeço e outro (a metralhadora travava ele no lugar)
const IRRITA_CADA: float = 6.0     # s entre uma virada de rosto e outra (a luz branca parada na cara travava ele)
const LUZ_ESPERA: float = 8.0      # s parado na beira da luz antes de desistir
const VIAGEM_MAX: float = 30.0     # s tentando chegar num ponto (caminho fechado): desiste
const CRACHA_FECHA: float = 4.0    # s até a porta de cartão se fechar atrás dele

var estado: int = PATRULHA:         # vai pela rede (voz e coração em cada aparelho)
	set(v):
		estado = v
		estado_nome = NOMES[v]
var imune_pz: bool = false             # vai pela rede: o jogador não gasta pilha à toa
var furia: bool = false            # bunker abrindo: mais rápido e quase não recua
var estado_nome: String = "patrulha"
var _t: float = 0.0
var _ponto: Vector3 = Vector3.INF
var _visto: Vector3 = Vector3.INF
var _firme: float = 0.0
var _sem_ver: float = 0.0
var _imune_t: float = 0.0
var _sente_t: float = 0.0
var _tropeco: float = 0.0
var _vira_t: float = 0.0
var _jogo: float = 0.0
var _busca_n: int = 0
var _recua_t: float = 0.0
var _viagem: float = 0.0
var _luz_t: float = 0.0
var _voz: AudioStreamPlayer3D
var _voz_t: float = 3.0
var _voz_estado: int = PATRULHA
var _quem: Jogador                 # quem ele está seguindo agora
var _viu_esconder: Jogador         # viu entrar no esconderijo: vai abrir


func _ready() -> void:
	chefe = true  # corpo e animações do parasita, colisor maior; o resto é daqui
	super._ready()
	add_to_group("paciente_zero")
	remove_from_group("zumbis")  # não conta como zumbi (horda, cerca da base, população)
	_vida_max = 999999
	vida = _vida_max
	chance_grito = 0.0
	# colisor de gente: o do chefe (2,43 m, raio 0,47) batia no alto da porta (2,15 m) e ele não passava por nenhuma
	var cap := _forma.shape as CapsuleShape3D
	cap.radius = RAIO
	cap.height = ALTURA
	_forma.position.y = ALTURA * 0.5
	if modelo:
		modelo.scale *= Vector3(0.82, 1.12, 0.82)  # mais alto e magro que o chefe
	altura_cabeca *= 1.12
	var cfg := SceneReplicationConfig.new()
	for p: String in [".:estado", ".:imune_pz"]:
		cfg.add_property(NodePath(p))
		cfg.property_set_replication_mode(NodePath(p), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sp := MultiplayerSynchronizer.new()
	sp.name = "SincPZ"
	sp.root_path = NodePath("..")
	sp.replication_config = cfg
	add_child(sp)
	if not Rede.servidor_sem_tela:
		_pele_doente()
		_fungo()


var _pele: Array[ShaderMaterial] = []


## A textura de verdade do modelo (peito aberto, veias), cinza e doente, com fungo; o Estilo deixava em cor lisa e ele
## parecia um manequim. `queima` acende as veias em roxo (UV).
func _pele_doente() -> void:
	var sh := Shader.new()
	sh.code = PELE
	for mi: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("sem_estilo", true)
		for k in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(k) as BaseMaterial3D
			if orig == null or orig.albedo_texture == null:
				continue
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("tex", orig.albedo_texture)
			m.set_shader_parameter("sujo", load("res://assets/texturas/sujeira.jpg"))
			mi.set_surface_override_material(k, m)
			_pele.append(m)


const PELE := """shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D sujo : filter_linear_mipmap, repeat_enable;
uniform float queima = 0.0;
varying vec3 l;
void vertex() {
	l = VERTEX;
}
void fragment() {
	vec3 t = texture(tex, UV).rgb;
	float cinza = dot(t, vec3(0.3, 0.55, 0.15));
	float carne = smoothstep(0.08, 0.35, t.r - t.g);          // veia e carne viva
	vec3 c = mix(vec3(cinza) * vec3(0.78, 0.86, 0.8), t * vec3(0.75, 0.3, 0.3), carne * 0.85);
	c = pow(c, vec3(1.35)) * 0.95;
	float f1 = texture(sujo, l.xy * 1.7 + l.z).r;
	float f2 = texture(sujo, l.zy * 3.1).r;
	float f = smoothstep(0.86, 0.6, f1 * 0.6 + f2 * 0.4) * smoothstep(0.5, 1.5, l.y);  // mofo do peito para cima
	c = mix(c, vec3(0.17, 0.16, 0.18), f * 0.8);
	ALBEDO = c;
	ROUGHNESS = mix(0.5, 1.0, f);
	SPECULAR = 0.35;
	RIM = 0.25;
	EMISSION = vec3(0.5, 0.15, 1.0) * queima * (carne + f * 0.6);
}"""


func _fungo() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.4, 0.36, 0.3)
	m.roughness = 1.0
	var m2 := StandardMaterial3D.new()  # veios do fungo: brilham roxo na UV (queima)
	m2.albedo_color = Color(0.35, 0.3, 0.38)
	m2.emission_enabled = true
	m2.emission = Color(0.55, 0.2, 1.0)
	m2.emission_energy_multiplier = 0.0
	m2.resource_name = "veio"
	var sk: Skeleton3D = modelo.find_children("*", "Skeleton3D", true, false)[0]
	var r := RandomNumberGenerator.new()
	r.seed = 117
	var chapeu := SphereMesh.new()  # orelha-de-pau: meia esfera achatada
	chapeu.is_hemisphere = true
	chapeu.radius = 1.0
	chapeu.height = 0.55
	chapeu.radial_segments = 10
	chapeu.rings = 3
	# osso -> [deslocamento (m, no corpo), quantos, espalha, tamanho]: preso no osso, acompanha o corpo (27/12: eram bolas
	# soltas no modelo, que ficavam no ar quando ele se curvava)
	for q: Array in [["mixamorig_Spine2", Vector3(0, 0.05, -0.14), 14, Vector3(0.2, 0.24, 0.05), 0.085],
			["mixamorig_Head", Vector3(0.06, 0.1, -0.02), 9, Vector3(0.08, 0.1, 0.09), 0.06],
			["mixamorig_LeftArm", Vector3(0, 0.05, -0.03), 8, Vector3(0.1, 0.04, 0.05), 0.06],
			["mixamorig_RightForeArm", Vector3(0, 0.03, -0.02), 5, Vector3(0.1, 0.03, 0.04), 0.045]]:
		var osso: int = sk.find_bone(q[0])
		if osso < 0:
			continue
		var preso := BoneAttachment3D.new()
		preso.bone_name = q[0]
		sk.add_child(preso)
		var no_corpo: Transform3D = Planta._rel(sk, modelo) * sk.get_bone_global_rest(osso)
		for tipo in 2:
			var st := SurfaceTool.new()
			for k in int(q[2]):
				if (k % 3 == 0) != (tipo == 0):
					continue
				var e: Vector3 = q[3]
				var pos: Vector3 = no_corpo.origin + q[1] + Vector3(r.randf_range(-e.x, e.x), r.randf_range(-e.y, e.y), r.randf_range(-e.z, e.z))
				var tam: float = q[4] * r.randf_range(0.5, 1.35)
				var b := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.7, 0.35))
				st.append_from(chapeu, 0, no_corpo.affine_inverse() * Transform3D(b.scaled(Vector3.ONE * tam), pos))
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = m2 if tipo == 0 else m
			mi.set_meta("sem_estilo", true)
			mi.add_to_group("pz_veio" if tipo == 0 else "pz_fungo")
			preso.add_child(mi)


func _muda(e: int) -> void:
	estado = e
	_t = 0.0
	_viagem = 0.0
	_luz_t = 0.0


## Luz do lugar: -1 escuro (noite, dentro da estação), 0 normal, 1 claro (portaria, fogueira, refúgio, base acesa).
func luz_em(p: Vector3) -> int:
	var est: Estacao = Estacao.atual
	if est and est.seguro(p):
		return 1
	for f: Node3D in get_tree().get_nodes_in_group("fogueiras"):
		if f.global_position.distance_to(p) < 6.0:
			return 1
	for c: Node3D in get_tree().get_nodes_in_group("camas_refugio"):
		if c.global_position.distance_to(p) < 4.0:
			return 1
	if (est and est.dentro(p)) or Ciclo.noite_de(get_tree()) > 0.5:
		return -1
	return 0


func _fator() -> float:
	var l: int = luz_em(global_position)
	return (ESCURO_MAIS if l < 0 else (LUZ_MENOS if l > 0 else 1.0)) * (1.25 if furia else 1.0)


## Vê `j` agora? (cone, alcance pela luz, parede no meio: sempre)
func ve(j: Jogador) -> bool:
	if j == null or j.vida <= 0 or j.escondido:
		return false
	var d: Vector3 = j.global_position - global_position
	var dist: float = d.length()
	if dist < 2.5:
		return _ve(j)
	var alcance: float = PZ_VISAO
	var luz_dele: int = luz_em(j.global_position)
	if luz_dele < 0:
		alcance = PZ_VISAO_ESCURO if j.lanterna_acesa else PZ_VISAO * 0.6
	elif luz_dele > 0:
		alcance = PZ_VISAO_LUZ
	if j.agachado and not j.lanterna_acesa:
		alcance *= 0.5
	if dist > alcance:
		return false
	var frente: Vector3 = modelo.global_basis.z
	frente.y = 0.0
	d.y = 0.0
	if rad_to_deg(frente.angle_to(d)) > CONE:
		return false
	return _ve(j)


func _vivos() -> Array:
	return get_tree().get_nodes_in_group("jogadores").filter(func(n: Node) -> bool: return (n as Jogador).vida > 0)


func _mais_perto_de_mim(js: Array) -> Jogador:
	var melhor: Jogador = null
	for j: Jogador in js:
		if melhor == null or j.global_position.distance_squared_to(global_position) < melhor.global_position.distance_squared_to(global_position):
			melhor = j
	return melhor


func _sente() -> void:
	if estado == RECUA:
		return
	var vivos: Array = _vivos()
	var melhor: Jogador = _mais_perto_de_mim(vivos.filter(func(j: Jogador) -> bool: return ve(j)))
	if melhor:
		_quem = melhor
		_visto = melhor.global_position
		_sem_ver = 0.0
		if estado in [PATRULHA, INVESTIGA, BUSCA]:
			_firme = 0.0
			_muda(CACA)
		return
	if estado in [PATRULHA, BUSCA, INVESTIGA]:  # ouvir: correr, andar perto (escondido não faz barulho)
		for j: Jogador in vivos:
			if j.escondido or Vector2(j.velocity.x, j.velocity.z).length() < 0.5 and j.is_multiplayer_authority():
				continue
			var dist: float = j.global_position.distance_to(global_position)
			if dist < Zumbi.ouve_de(j, PZ_OUVE):
				ouve(j.global_position, dist + 1.0)
				return


## Barulho (Zumbi.barulho: tiro, alarme, porta, cartão...): vai ver.
func ouve(ponto: Vector3, raio: float) -> void:
	if vida <= 0 or global_position.distance_to(ponto) > raio or estado in [PERSEGUE, RECUA, CACA]:
		return
	if estado == INVESTIGA and _ponto.is_finite() and _ponto.distance_to(ponto) < 3.0:
		_ponto = ponto  # o mesmo barulho continuando: não recomeça a conta
		return
	_ponto = ponto
	_muda(INVESTIGA)


## UV na cara (servidor). O jogador chama `pede_queima`.
func queima() -> void:
	if _imune_t > 0.0 or estado == RECUA:
		return
	_imune_t = IMUNE_T
	imune_pz = true
	_ataque_t = -1.0
	_foge_de(_quem.global_position if is_instance_valid(_quem) else global_position + modelo.global_basis.z, 2.0 if furia else RECUA_T)
	_queimado_fx.rpc()
	for n: Node in get_tree().get_nodes_in_group("zumbis"):  # o grito acorda os infectados em volta
		(n as Zumbi).ouve(global_position, 25.0)


## Recua por `tempo` s para o ponto andável mais longe de `de` (de preferência no escuro).
func _foge_de(de: Vector3, tempo: float) -> void:
	_muda(RECUA)
	_recua_t = tempo
	var mapa: RID = get_world_3d().navigation_map
	var nota: float = -INF
	_ponto = global_position
	for k in 6:
		var a: float = TAU * k / 6.0
		var p: Vector3 = NavigationServer3D.map_get_closest_point(mapa, global_position + Vector3(cos(a), 0, sin(a)) * 12.0)
		var n: float = p.distance_to(de) - (8.0 if luz_em(p) > 0 else 0.0)
		if n > nota:
			nota = n
			_ponto = p


func pede_queima() -> void:
	if _manda():
		queima()
	else:
		_pede_queima.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _pede_queima() -> void:
	if not multiplayer.is_server():
		return
	var principal := get_tree().get_first_node_in_group("principal")
	var j: Jogador = principal.jogadores.get_node_or_null(str(multiplayer.get_remote_sender_id())) if principal else null
	if j and j.vida > 0 and j.global_position.distance_to(global_position) < Jogador.UV_ALCANCE + 3.0:
		_quem = j
		queima()


## Luz branca na cara: vira o rosto um instante (uma vez a cada IRRITA_CADA).
func irrita() -> void:
	if not _manda():
		_pede_irrita.rpc_id(1)
	elif estado == PERSEGUE and _vira_t < -IRRITA_CADA:
		_vira_t = 1.0


@rpc("any_peer", "call_remote", "unreliable")
func _pede_irrita() -> void:
	if multiplayer.is_server():
		irrita()


@rpc("authority", "call_local", "unreliable")
func _queimado_fx() -> void:
	if Rede.servidor_sem_tela or modelo == null:
		return
	for v: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		if v.is_in_group("pz_veio"):
			var m := (v as MeshInstance3D).material_override as StandardMaterial3D
			m.emission_energy_multiplier = 3.0
			create_tween().tween_property(m, "emission_energy_multiplier", 0.0, 2.5)
	for m: ShaderMaterial in _pele:
		create_tween().tween_method(func(q: float) -> void: m.set_shader_parameter("queima", q), 2.0, 0.0, 2.5)
	var p := CPUParticles3D.new()  # fumaça branca chiando do fungo
	p.amount = 40
	p.lifetime = 1.6
	p.one_shot = true
	p.explosiveness = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4
	p.direction = Vector3.UP
	p.gravity = Vector3(0, 1.5, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.5
	p.scale_amount_min = 0.04
	p.scale_amount_max = 0.13
	var q := SphereMesh.new()
	q.radius = 0.5
	q.height = 1.0
	q.radial_segments = 6
	q.rings = 3
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.75, 0.7, 0.85, 0.28)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = mt
	p.mesh = q
	p.position = Vector3(0, altura_cabeca, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)
	if _som:
		_grita()


## Bala e golpe: não morre; tropeça um instante (não em sequência).
func _aplica(dano: int, _dir: Vector3) -> void:
	_desperta()
	if dano >= 15 and estado != RECUA and _tropeco < -TROPECA_CADA:
		_tropeco = TROPECA
	if estado in [PATRULHA, BUSCA] and is_instance_valid(_ultimo):
		_visto = _ultimo.global_position
		_ponto = _visto
		_muda(INVESTIGA)


func _ataca() -> void:
	super._ataca()
	_pancada = false  # agarra, não soca o chão


func _destino_patrulha() -> Vector3:
	var est: Estacao = Estacao.atual
	var perto: Jogador = _mais_perto_de_mim(_vivos())
	var centro: Vector3 = est.global_position if est else global_position
	var raio: float = 14.0
	if perto and _jogo > COMECO_CALMO:
		centro = perto.global_position  # perto de você, sem cair em cima: 20-35 m
		raio = 28.0
	var mapa: RID = get_world_3d().navigation_map
	for tent in 6:
		var a: float = randf() * TAU
		var p: Vector3 = NavigationServer3D.map_get_closest_point(mapa, centro + Vector3(cos(a), 0, sin(a)) * randf_range(raio * 0.7, raio * 1.25))
		if luz_em(p) > 0:
			continue
		if perto == null or p.distance_to(perto.global_position) > 18.0 or _jogo <= COMECO_CALMO:
			return p
	return global_position


func _physics_process(dt: float) -> void:
	if not _pensa_aqui():
		global_position = global_position.lerp(pos_rede, 1.0 - exp(-14.0 * dt))
		if global_position.distance_to(pos_rede) > 4.0:
			global_position = pos_rede
		modelo.rotation.y = lerp_angle(modelo.rotation.y, rot_rede, 1.0 - exp(-14.0 * dt))
		_toca(clipe_rede, 0.2)
		return
	_jogo += dt
	_t += dt
	_imune_t -= dt
	imune_pz = _imune_t > 0.0
	_vira_t -= dt
	_tropeco -= dt
	if not is_on_floor():
		velocity.y -= GRAVIDADE * dt
	_sente_t -= dt
	if _sente_t <= 0.0:
		_sente_t = 0.2
		_sente()
	var desejada := Vector3.ZERO
	if _ataque_t >= 0.0:
		_atualiza_ataque(dt)
	elif _tropeco <= 0.0 and _vira_t <= 0.0:
		desejada = _na_beira_da_luz(_pensa(dt, _fator()), dt)
	if desejada.length() > 0.1:
		_viagem += dt
		_abre_porta(desejada)
	var plano := Vector3(velocity.x, 0, velocity.z).move_toward(desejada, 18.0 * dt)
	velocity.x = plano.x
	velocity.z = plano.z
	move_and_slide()
	if _ataque_t < 0.0:
		var v: float = plano.length()
		_toca("parado" if v < 0.2 else ("correr" if v > 2.2 else "andar"), 0.25)
		var base_v: float = float(Anims.VELOCIDADE_ZUMBI.get(_real(_clipe), 0.0))
		anim.speed_scale = clampf(v / base_v, 0.6, 2.2) if base_v > 0.0 and v > 0.2 else 1.0
	_publica()


## O que o estado pede agora: velocidade desejada (e as trocas de estado).
func _pensa(dt: float, f: float) -> Vector3:
	match estado:
		PATRULHA:
			if not _ponto.is_finite() or _plano(_ponto - global_position) < 1.2 or _viagem > VIAGEM_MAX * 3.0:
				if _t > 2.5:  # para e escuta antes do próximo ponto
					_ponto = _destino_patrulha()
					_muda(PATRULHA)
				return Vector3.ZERO
			_t = 0.0
			return _caminho(_ponto, VEL_ANDA * f, dt)
		INVESTIGA:
			if _plano(_ponto - global_position) < 1.5:
				modelo.rotation.y += dt * 1.4 * signf(sin(_t * 1.3))  # fareja virando a cabeça
				if _t > FAREJA_T:
					_comeca_busca(_ponto)
				return Vector3.ZERO
			if _viagem > VIAGEM_MAX * 2.0:
				_comeca_busca(global_position)
				return Vector3.ZERO
			_t = 0.0
			return _caminho(_ponto, VEL_INVESTIGA * f, dt)
		CACA:
			_firme = _firme + dt if _sem_ver < 0.25 and is_instance_valid(_quem) and ve(_quem) else 0.0
			if _firme >= FIRME:
				_firme = 0.0
				_muda(PERSEGUE)
			elif _t > 5.0:
				_comeca_busca(_visto)
			else:
				return _caminho(_visto, VEL_INVESTIGA * 0.8 * f, dt)
		PERSEGUE:
			return _persegue(dt, f)
		RECUA:
			_recua_t -= dt
			if _recua_t <= 0.0:
				_comeca_busca(_visto)
			elif _plano(_ponto - global_position) > 1.0:
				return _caminho(_ponto, VEL_CORRE * 1.1, dt)
		BUSCA:
			if _t > BUSCA_T or _busca_n > 4:
				_ponto = Vector3.INF
				_muda(PATRULHA)
				return Vector3.ZERO
			if not _ponto.is_finite() or _plano(_ponto - global_position) < 1.5 or _viagem > 8.0:
				_busca_n += 1
				_viagem = 0.0
				var base: Vector3 = _visto if _visto.is_finite() else global_position
				_ponto = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, base + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8)))
			return _caminho(_ponto, VEL_INVESTIGA * f, dt)
	return Vector3.ZERO


## Não entra na luz (portaria, fogueira, abrigo): para na beira, encara e, cansado de esperar, vai embora. Se acendem
## uma fogueira em cima dele, recua. Na fúria a luz não segura.
func _na_beira_da_luz(quer: Vector3, dt: float) -> Vector3:
	if furia or estado == RECUA or quer.length() < 0.1:
		return quer
	if luz_em(global_position) > 0:
		_foge_de(global_position + quer, 3.0)
		return Vector3.ZERO
	if luz_em(global_position + quer.normalized() * 1.2) <= 0:
		return quer
	_luz_t += dt
	_vira_para(quer, dt)
	if _luz_t > LUZ_ESPERA:
		_ponto = Vector3.INF
		_muda(PATRULHA)
	return Vector3.ZERO


## Porta fechada na frente: ele abre. De cartão também (o crachá do Dr. Varga), mas ela se fecha e continua trancada.
func _abre_porta(rumo: Vector3) -> void:
	var porta: Porta = _porta_na_frente(rumo)
	if porta == null or porta.blindada or porta.barricada:
		return
	porta.abre_de(global_position)
	if porta.cartao != "":
		porta.fecha_em(CRACHA_FECHA)


func _comeca_busca(onde: Vector3) -> void:
	_busca_n = 0
	_ponto = onde
	_muda(BUSCA)


func _persegue(dt: float, f: float) -> Vector3:
	if not is_instance_valid(_quem) or _quem.vida <= 0:
		_comeca_busca(_visto)
		return Vector3.ZERO
	if _quem.escondido:
		if _sem_ver < 0.5:
			_viu_esconder = _quem  # estava vendo quando entrou (vale também para quem joga em outro aparelho)
		if _viu_esconder != _quem or _viagem > VIAGEM_MAX:
			_viu_esconder = null
			_comeca_busca(_visto)
			return Vector3.ZERO
		if _plano(_quem.global_position - global_position) < ALCANCE + 0.6:  # vai lá e tira
			_viu_esconder = null
			_quem.arranca_do_esconderijo()
			_comeca_busca(global_position)
			return Vector3.ZERO
		return _caminho(_quem.global_position, VEL_CORRE * f, dt)
	_viu_esconder = null
	if ve(_quem):
		_visto = _quem.global_position
		_sem_ver = 0.0
	else:
		_sem_ver += dt
		if _sem_ver > PERDE:
			_comeca_busca(_visto)
			return Vector3.ZERO
	_viagem = 0.0
	var d: Vector3 = _quem.global_position - global_position
	d.y = 0.0
	alvo = _quem  # o ataque do Zumbi usa `alvo`
	if d.length() < ALCANCE and absf(_quem.global_position.y - global_position.y) < ALTURA_ATAQUE and _ve(_quem):
		_vira_para(d, dt * 3.0)
		_ataca()
		return Vector3.ZERO
	return _caminho(_visto, VEL_CORRE * f, dt)


# --- voz (todo aparelho; o estado vem pela rede) ---
func _process(dt: float) -> void:
	super._process(dt)
	if Rede.servidor_sem_tela:
		return
	_voz_t -= dt
	var bravo: bool = estado in [CACA, PERSEGUE]
	if bravo and _voz_estado not in [CACA, PERSEGUE]:
		_voz_t = 0.0  # achou alguém: rosna na hora
	_voz_estado = estado
	if _voz_t > 0.0 or (_voz and _voz.playing):
		return
	if _voz == null:
		_voz = AudioStreamPlayer3D.new()
		_voz.unit_size = 9.0
		_voz.max_distance = 48.0
		_voz.position.y = altura_cabeca
		add_child(_voz)
	_voz_t = randf_range(1.0, 2.2) if bravo else randf_range(3.5, 8.0)
	_voz.stream = load("res://assets/sons/amb/rosnado_%d.ogg" % randi_range(1, 16)) if bravo else load("res://assets/sons/amb/gemido_%d.ogg" % randi_range(0, 5))
	_voz.pitch_scale = randf_range(0.48, 0.6)  # grave e arrastado: não se confunde com zumbi
	_voz.volume_db = 3.0 if bravo else -2.0
	_voz.play()
