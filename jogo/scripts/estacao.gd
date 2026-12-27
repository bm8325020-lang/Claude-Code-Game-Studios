# Estação de Pesquisa Halverson (14/11, ESTACAO.md etapa 1): o prédio térreo no meio da mata, onde o surto começou.
# Montado em código, igual em todo aparelho (Bairro lê "estacao" do cidade.json): paredes e chão juntos numa malha por
# material (poucas chamadas de desenho no celular), colisão em caixas (entra na malha de navegação: grupo "cenario"),
# portas (Porta; as de cartão travadas pela cor), luzes frias que piscam, móveis de bloco, esconderijos (Esconderijo),
# os 3 cartões e o filtro UV (Item do mapa) e a porta do bunker (Bunker). O teto não tem colisão (não entra na malha).
#
# Planta (local, metros; +Z = frente, para a estrada):
#   z  +12 ┌ PORTARIA (-18..-6) │ ALOJAMENTO (-6..6) │ QUARTO OKAFOR (6..12) │ REFEITÓRIO (12..18) ┐
#   z +1.5 ├──────────────────── corredor principal (luz piscando) ─────────────────────────────────┤
#   z -1.5 ├ ENFERMARIA (-18..-6) │ LABORATÓRIO (-6..18) [porta VERDE]  ┌ SEGURANÇA (12..18) [AZUL]  ┤
#   z  -12 └──────────────────────┴──────── porta do BUNKER (x 3) ──────┴─────────────────────────────┘
class_name Estacao
extends Node3D

const LARG: float = 36.0
const FUNDO: float = 24.0
const ALTO: float = 3.2
const ESP: float = 0.3      # parede
const VAO: float = 1.4      # porta
const PAREDE := Color(0.74, 0.74, 0.68)
const PISO := Color(0.5, 0.53, 0.5)
const TETO := Color(0.42, 0.43, 0.41)
const ACO := Color(0.56, 0.59, 0.61)
const ESCURO := Color(0.16, 0.17, 0.18)
const VERDE_ARM := Color(0.36, 0.45, 0.41)   # armário de aço pintado
const COLCHAO := Color(0.62, 0.6, 0.52)
## tipo de superfície (vai no alfa da cor do vértice; o shader MATERIAL decide azulejo, piso, metal...)
const LISO: float = 1.0
const T_PAREDE: float = 0.8
const T_PISO: float = 0.6
const T_METAL: float = 0.4
const T_LUZ: float = 0.1
const CORES: Dictionary = {"verde": Color(0.25, 0.68, 0.35), "azul": Color(0.23, 0.47, 0.82), "amarelo": Color(0.9, 0.76, 0.18)}

## onde cada coisa pode estar (sempre na mesma área: a ordem das portas não muda); a volta (Novo Jogo+) escolhe
const LUGARES: Dictionary = {
	"CartaoVerde": [Vector3(7.2, 0.82, 10.8), Vector3(15.0, 0.82, 9.0), Vector3(4.3, 0.6, 10.2)],
	"CartaoAzul": [Vector3(7.0, 0.92, -4.5), Vector3(-1.0, 0.92, -9.0), Vector3(2.5, 0.92, -4.5)],
	"FiltroUV": [Vector3(-2.0, 0.92, -4.5), Vector3(7.8, 0.92, -4.3), Vector3(-1.0, 0.92, -8.4)],
	"CartaoAmarelo": [Vector3(14.2, 0.82, -10.9), Vector3(13.0, 0.03, -6.2), Vector3(16.6, 0.03, -10.6)],
}
const TRANCAS: Dictionary = {"PortaLab": "verde", "PortaSeguranca": "azul"}

static var atual: Estacao   # a do mapa (só uma)
var _st: SurfaceTool        # o prédio inteiro numa malha só (uma chamada de desenho)
var _mat: ShaderMaterial
var _corpo: StaticBody3D
var _luzes: Array = []      # [OmniLight3D, energia, pisca]
var _t: float = 0.0


func _ready() -> void:
	atual = self
	add_to_group("estacao")
	_corpo = StaticBody3D.new()
	_corpo.name = "Corpo"
	add_child(_corpo)
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: float = LARG * 0.5
	var f: float = FUNDO * 0.5
	_caixa(Vector3(0, -0.5, 0), Vector3(LARG, 1.0, FUNDO), PISO, true, 0.0, T_PISO)   # laje (desce 1 m: cobre o terreno torto)
	# telhado mais largo que as paredes: rente, o sol vazava por uma fresta no alto delas
	_caixa(Vector3(0, ALTO + 0.18, 0), Vector3(LARG + 1.0, 0.36, FUNDO + 1.0), TETO, false)
	for z: float in [-1.0, 1.0]:
		_caixa(Vector3(0, ALTO + 0.55, z * (f + 0.35)), Vector3(LARG + 1.0, 0.4, 0.3), PAREDE.darkened(0.35), false)
	for x: float in [-1.0, 1.0]:
		_caixa(Vector3(x * (h + 0.35), ALTO + 0.55, 0), Vector3(0.3, 0.4, FUNDO + 1.0), PAREDE.darkened(0.35), false)
	# paredes de fora (frente com a entrada da portaria em x -12)
	_parede_x(f, -h, h, [-12.0], true)
	_parede_x(-f, -h, h, [], true)
	_parede_z(-h, -f, f, [])
	_parede_z(h, -f, f, [])
	# corredor
	_parede_x(1.5, -h, h, [-12.0, 0.0, 9.0, 15.0])
	_parede_x(-1.5, -h, h, [-12.0, 3.0])
	for x: float in [-6.0, 6.0, 12.0]:
		_parede_z(x, 1.5, f, [])
	_parede_z(-6.0, -f, -1.5, [])
	_parede_z(12.0, -f, -5.0, [])
	_parede_x(-5.0, 12.0, h, [15.0])
	# portas (as do lado de dentro; a entrada e o refeitório ficam sem folha)
	_porta("PortaAlojamento", Vector3(0.0, 0, 1.5), "")
	_porta("PortaOkafor", Vector3(9.0, 0, 1.5), "")
	_porta("PortaEnfermaria", Vector3(-12.0, 0, -1.5), "")
	_porta("PortaLab", Vector3(3.0, 0, -1.5), TRANCAS.PortaLab)
	_porta("PortaSeguranca", Vector3(15.0, 0, -5.0), TRANCAS.PortaSeguranca)
	_faixas()
	_moveis()
	_fachada()
	_acabamento()
	_luzes_monta()
	var b := Bunker.new()  # porta redonda na parede do fundo do laboratório
	b.name = "Bunker"
	b.position = Vector3(3.0, 0, -f + ESP)
	add_child(b)
	_fecha_malhas()
	var cfg := SceneReplicationConfig.new()
	cfg.add_property(NodePath(".:volta"))
	cfg.property_set_replication_mode(NodePath(".:volta"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sincronia"
	sync.root_path = NodePath("..")
	sync.replication_config = cfg
	add_child(sync)


## Volta da sala (Novo Jogo+ de quem criou): vai pela rede e escolhe o lugar dos cartões, igual em todo aparelho.
var volta: int = 0:
	set(v):
		volta = v
		for nome: String in LUGARES:
			var it := get_node_or_null(NodePath(nome)) as Item
			if it:
				it.position = (LUGARES[nome] as Array)[v % (LUGARES[nome] as Array).size()]


## Servidor: portas trancadas de novo e cartões em outro lugar.
func recomeca() -> void:
	volta += 1
	for nome: String in LUGARES:
		(get_node(NodePath(nome)) as Item).ativo = true
	for p: Node in get_children():
		if p is Porta:
			(p as Porta).aberta = false
			(p as Porta).vida = Porta.VIDA_MAX
			(p as Porta).cartao = TRANCAS.get(String(p.name), "")


## Está dentro do prédio? (escuro: a lanterna acende; o Paciente Zero fica mais forte)
func dentro(p: Vector3) -> bool:
	var l: Vector3 = to_local(p)
	return absf(l.x) < LARG * 0.5 and absf(l.z) < FUNDO * 0.5 and l.y > -1.0 and l.y < ALTO + 1.0


## De `p` não dá para ver o lado de fora? (Mata: não desenha a floresta de dentro da estação fechada). A única abertura é
## a entrada da portaria; do corredor só se vê por ela bem em frente ao vão.
func sem_vista(p: Vector3) -> bool:
	var l: Vector3 = to_local(p)
	return dentro(p) and l.y < ALTO and not (l.x < -6.0 and l.z > 1.4) and not (absf(l.x + 12.0) < 4.0 and l.z > -7.0)


## Portaria acesa: o único canto seguro do prédio.
func seguro(p: Vector3) -> bool:
	var l: Vector3 = to_local(p)
	return l.x < -6.0 and l.z > 1.5 and dentro(p)


## Caixa: desenho (na malha única) e, se `solida`, colisão. `tipo`: LISO, T_PAREDE...
func _caixa(pos: Vector3, tam: Vector3, cor: Color, solida: bool = true, rot_y: float = 0.0, tipo: float = LISO, inclina: float = 0.0) -> void:
	if not Rede.servidor_sem_tela:
		var b := Basis(Vector3.UP, rot_y) * Basis(Vector3.RIGHT, inclina)
		_st.set_color(Color(cor.r, cor.g, cor.b, tipo))
		for eixo in 3:
			for s: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[eixo] = s
				var u := Vector3.ZERO
				u[(eixo + 1) % 3] = 1.0
				var v: Vector3 = n.cross(u)
				var m: Vector3 = tam * 0.5
				_st.set_normal(b * n)
				for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					_st.add_vertex(pos + b * ((n + u * c.x + v * c.y) * m))
	if solida:
		var cs := CollisionShape3D.new()
		var f := BoxShape3D.new()
		f.size = tam
		cs.shape = f
		cs.position = pos
		cs.rotation.y = rot_y
		_corpo.add_child(cs)


func _fecha_malhas() -> void:
	if Rede.servidor_sem_tela:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = MATERIAL
	_mat.set_shader_parameter("sujo", load("res://assets/texturas/sujeira.jpg"))
	var mi := MeshInstance3D.new()
	mi.name = "Predio"
	mi.mesh = _st.commit()
	mi.material_override = _mat
	mi.set_meta("sem_estilo", true)
	add_child(mi)
	_st = null


## A lanterna do jogador local está em UV: o fungo e o rastro dele acendem em roxo (Jogador._atualiza_lanterna).
func luz_uv(ligada: bool) -> void:
	if _mat:
		_mat.set_shader_parameter("uv", 1.0 if ligada else 0.0)


## Parede ao longo de X na altura `z`, de `x0` a `x1`, com vãos de porta centrados em `vaos`.
func _parede_x(z: float, x0: float, x1: float, vaos: Array, _fora: bool = false) -> void:
	_parede(x0, x1, vaos, func(m: float, y: float, l: float, a: float) -> void: _caixa(Vector3(m, y, z), Vector3(l, a, ESP), PAREDE, true, 0.0, T_PAREDE))
	for v: float in vaos:  # batente de aço
		for s: float in [-1.0, 1.0]:
			_caixa(Vector3(v + s * (VAO * 0.5 + 0.03), Porta.ALTURA * 0.5, z), Vector3(0.08, Porta.ALTURA, ESP + 0.06), ESCURO, false, 0.0, T_METAL)
		_caixa(Vector3(v, Porta.ALTURA + 0.05, z), Vector3(VAO + 0.14, 0.1, ESP + 0.06), ESCURO, false, 0.0, T_METAL)


func _parede_z(x: float, z0: float, z1: float, vaos: Array) -> void:
	_parede(z0, z1, vaos, func(m: float, y: float, l: float, a: float) -> void: _caixa(Vector3(x, y, m), Vector3(ESP, a, l), PAREDE, true, 0.0, T_PAREDE))


static func _parede(p0: float, p1: float, vaos: Array, poe: Callable) -> void:
	var cortes: Array = [p0]
	for v: float in vaos:
		cortes.append_array([v - VAO * 0.5, v + VAO * 0.5])
		poe.call(v, (ALTO + Porta.ALTURA) * 0.5 + 0.05, VAO, ALTO - Porta.ALTURA - 0.1)  # verga
	cortes.append(p1)
	for k in range(0, cortes.size(), 2):
		if cortes[k + 1] - cortes[k] > 0.05:
			poe.call((cortes[k] + cortes[k + 1]) * 0.5, ALTO * 0.5, cortes[k + 1] - cortes[k], ALTO)


func _porta(nome: String, meio: Vector3, cartao: String) -> void:
	var p := Porta.new()
	p.name = nome
	p.cartao = cartao
	p.cor = Color(0.55, 0.57, 0.58) if cartao == "" else (CORES[cartao] as Color).darkened(0.35)
	p.position = meio - Vector3(Porta.LARGURA * 0.5, 0, 0)  # dobradiça na ponta esquerda do vão
	add_child(p)
	if cartao != "":  # leitor de cartão do lado: luz da cor da tranca
		_caixa(meio + Vector3(VAO * 0.5 + 0.25, 1.3, 0.19), Vector3(0.2, 0.3, 0.06), ESCURO, false, 0.0, T_METAL)
		_caixa(meio + Vector3(VAO * 0.5 + 0.25, 1.36, 0.22), Vector3(0.12, 0.08, 0.03), CORES[cartao], false, 0.0, T_LUZ)


## Faixas de cor no chão do corredor até cada porta de cartão (o lugar mostra o caminho, sem seta na tela).
func _faixas() -> void:
	_caixa(Vector3(-4.5, 0.01, 0.6), Vector3(15.0, 0.02, 0.18), CORES.verde, false)
	_caixa(Vector3(3.0, 0.01, -1.0), Vector3(0.18, 0.02, 1.2), CORES.verde, false)
	_caixa(Vector3(15.0, 0.01, -3.25), Vector3(0.18, 0.02, 3.3), CORES.azul, false)
	_caixa(Vector3(9.0, 0.01, -2.0), Vector3(12.0, 0.02, 0.18), CORES.azul, false)
	_caixa(Vector3(3.0, 0.01, -7.0), Vector3(0.18, 0.02, 9.6), CORES.amarelo, false)


func _item(nome: String, tipo: String, pos: Vector3) -> void:
	var it := Item.new()
	it.name = nome
	it.tipo = tipo
	it.quantidade = 1
	it.position = pos
	add_child(it)


func _esconde(nome: String, pos: Vector3, saida: Vector3, tipo: String) -> void:
	var e := Esconderijo.new()
	e.name = nome
	e.tipo = tipo
	e.position = pos
	e.saida = saida
	add_child(e)


## Modelo pronto (assets/moveis, CC0) apoiado em `pos`; colisão em caixa do tamanho dele se `solido`.
func _modelo(nome: String, pos: Vector3, giro: float = 0.0, escala: float = 1.0, solido: bool = true, tomba: float = 0.0) -> void:
	var cena: PackedScene = Moveis._cena(nome)
	if cena == null:
		return
	var m: Node3D = cena.instantiate()
	var a: AABB = Moveis._aabb(m)
	if solido:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = a.size * escala
		cs.shape = b
		cs.position = pos + Basis(Vector3.UP, giro) * (a.get_center() * escala)
		cs.rotation.y = giro
		_corpo.add_child(cs)
	if Rede.servidor_sem_tela:
		m.free()
		return
	m.transform = Transform3D(Basis(Vector3.UP, giro) * Basis(Vector3.RIGHT, tomba) * Basis.from_scale(Vector3.ONE * escala), pos + Vector3(0, 0.25 if tomba != 0.0 else 0.0, 0))
	for g: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = 22.0
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


## Armário de aço de duas portas, de costas para a parede; `giro` = para onde as portas olham (0 = +Z).
func _armario(nome: String, p: Vector3, giro: float) -> void:
	var b := Basis(Vector3.UP, giro)
	_caixa(p + Vector3(0, 1.0, 0), Vector3(1.0, 2.0, 0.6), VERDE_ARM, true, giro, T_METAL)
	for s: float in [-1.0, 1.0]:
		_caixa(p + b * Vector3(s * 0.245, 1.02, 0.31), Vector3(0.46, 1.86, 0.03), VERDE_ARM.lightened(0.08), false, giro, T_METAL)
		_caixa(p + b * Vector3(s * 0.05, 1.05, 0.34), Vector3(0.03, 0.16, 0.03), ESCURO, false, giro, T_METAL)
		for k in 4:  # frestas
			_caixa(p + b * Vector3(s * 0.245, 1.6 + k * 0.06, 0.328), Vector3(0.26, 0.018, 0.01), Color(0.05, 0.05, 0.05), false, giro)
	_esconde(nome, p, p + b * Vector3(0, 0, 0.95), "armario")


func _maca(p: Vector3, giro: float) -> void:
	var b := Basis(Vector3.UP, giro)
	_caixa(p + Vector3(0, 0.75, 0), Vector3(0.8, 0.06, 2.0), ACO, true, giro, T_METAL)
	_caixa(p + Vector3(0, 0.83, 0), Vector3(0.74, 0.12, 1.92), COLCHAO, false, giro)
	_caixa(p + b * Vector3(0, 0.92, -0.75), Vector3(0.5, 0.1, 0.32), COLCHAO.lightened(0.25), false, giro)
	for x: float in [-0.34, 0.34]:
		for z: float in [-0.9, 0.9]:
			_caixa(p + b * Vector3(x, 0.4, z), Vector3(0.04, 0.7, 0.04), ACO, false, giro, T_METAL)
			_caixa(p + b * Vector3(x, 0.05, z), Vector3(0.05, 0.1, 0.1), ESCURO, false, giro)


## Bancada de laboratório: tampo de aço, gavetas e a tralha em cima.
func _bancada(p: Vector3) -> void:
	_caixa(p + Vector3(0, 0.42, 0), Vector3(2.8, 0.84, 0.86), PAREDE.darkened(0.25), true, 0.0, T_METAL)
	_caixa(p + Vector3(0, 0.87, 0), Vector3(3.0, 0.06, 1.0), ACO, true, 0.0, T_METAL)
	for k in 4:
		_caixa(p + Vector3(-1.05 + k * 0.7, 0.5, 0.44), Vector3(0.62, 0.62, 0.02), PAREDE.darkened(0.15), false, 0.0, T_METAL)
		_caixa(p + Vector3(-1.05 + k * 0.7, 0.7, 0.46), Vector3(0.2, 0.03, 0.03), ESCURO, false, 0.0, T_METAL)
	_caixa(p + Vector3(1.1, 1.02, -0.2), Vector3(0.18, 0.24, 0.24), ESCURO, false, 0.3, T_METAL)      # microscópio
	_caixa(p + Vector3(1.1, 1.2, -0.12), Vector3(0.07, 0.24, 0.07), ESCURO, false, 0.3, T_METAL, 0.5)
	for k in 5:  # frascos
		_caixa(p + Vector3(-1.25 + k * 0.13, 0.98, -0.3), Vector3(0.06, 0.16 + 0.05 * (k % 2), 0.06), [Color(0.5, 0.35, 0.15), Color(0.3, 0.5, 0.45)][k % 2], false)


func _mesa(p: Vector3, tam: Vector3, cor: Color, giro: float = 0.0) -> void:
	var b := Basis(Vector3.UP, giro)
	_caixa(p + Vector3(0, tam.y * 0.5, 0), Vector3(tam.x, tam.y, tam.z), cor, true, giro, 0.0)  # tipo 0: só colisão (o shader descarta)
	_caixa(p + Vector3(0, tam.y - 0.03, 0), Vector3(tam.x, 0.06, tam.z), cor, false, giro)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_caixa(p + b * Vector3(x * (tam.x * 0.5 - 0.06), (tam.y - 0.06) * 0.5, z * (tam.z * 0.5 - 0.06)), Vector3(0.06, tam.y - 0.06, 0.06), ESCURO, false, giro, T_METAL)


func _freezer(p: Vector3) -> void:
	_caixa(p + Vector3(0, 1.0, 0), Vector3(1.4, 2.0, 0.8), Color(0.78, 0.81, 0.82), true, 0.0, T_METAL)
	for s: float in [-1.0, 1.0]:
		_caixa(p + Vector3(s * 0.345, 1.03, 0.41), Vector3(0.66, 1.84, 0.04), Color(0.84, 0.87, 0.88), false, 0.0, T_METAL)
		_caixa(p + Vector3(s * 0.07, 1.1, 0.45), Vector3(0.04, 0.6, 0.04), ESCURO, false, 0.0, T_METAL)
	_caixa(p + Vector3(0.35, 1.75, 0.435), Vector3(0.2, 0.08, 0.01), Color(0.9, 0.2, 0.1), false, 0.0, T_LUZ)


func _moveis() -> void:
	# PORTARIA (acesa: canto seguro): balcão com monitor, bancos, quadro de avisos
	_caixa(Vector3(-12, 0.5, 6.5), Vector3(4.0, 1.0, 0.6), PAREDE.darkened(0.35), true, 0.0, T_METAL)
	_caixa(Vector3(-12, 1.03, 6.5), Vector3(4.2, 0.07, 0.75), Color(0.35, 0.27, 0.2))
	_caixa(Vector3(-13.0, 1.25, 6.4), Vector3(0.5, 0.36, 0.05), ESCURO, false, 0.25)
	for x: float in [-16.2, -14.6]:
		_caixa(Vector3(x, 0.42, 11.2), Vector3(1.4, 0.08, 0.45), Color(0.4, 0.32, 0.24))
		for dx: float in [-0.55, 0.55]:
			_caixa(Vector3(x + dx, 0.2, 11.2), Vector3(0.06, 0.4, 0.4), ESCURO, false, 0.0, T_METAL)
	_modelo("Sofa_01", Vector3(-17.2, 0, 7.5), PI * 0.5)
	_modelo("SchoolChair_01", Vector3(-11.4, 0, 5.4), 2.6, 1.0, false)
	_caixa(Vector3(-17.8, 1.7, 3.8), Vector3(0.05, 1.0, 1.6), Color(0.45, 0.33, 0.2), false)
	# ALOJAMENTO: camas de ferro (debaixo de duas dá para se esconder), criados e 3 armários
	for k in 4:
		var x: float = -4.4 + k * 2.9
		_modelo("old_bed_frame", Vector3(x, 0, 10.7), PI, 1.05)
		_caixa(Vector3(x, 0.5, 10.65), Vector3(0.82, 0.14, 1.85), COLCHAO, false)
		_caixa(Vector3(x, 0.6, 11.3), Vector3(0.55, 0.1, 0.35), COLCHAO.lightened(0.25), false, 0.15 * (k - 1))
		if k % 2 == 0:
			_esconde("Beliche_%d" % k, Vector3(x, 0.0, 10.6), Vector3(x, 0, 8.9), "beliche")
		if k < 3:
			_modelo("painted_wooden_nightstand", Vector3(x + 1.45, 0, 11.4), PI)
	for k in 3:
		_armario("ArmarioAloj_%d" % k, Vector3(-5.5, 0.0, 3.0 + k * 1.1), PI * 0.5)
	# QUARTO DA OKAFOR: cama, mesa (cartão verde), estante, armário
	_modelo("old_bed_frame", Vector3(11.2, 0, 9.6), 0.0, 1.1)
	_caixa(Vector3(11.2, 0.52, 9.6), Vector3(0.85, 0.16, 1.95), Color(0.42, 0.25, 0.24), false)
	_mesa(Vector3(7.2, 0, 10.9), Vector3(1.4, 0.8, 0.75), Color(0.36, 0.27, 0.19))
	_modelo("dining_chair_02", Vector3(7.3, 0, 9.9), PI + 0.4, 1.0, false)
	_modelo("wooden_bookshelf_worn", Vector3(9.3, 0, 11.5), PI, 0.9)
	_modelo("painted_wooden_nightstand", Vector3(10.2, 0, 11.4), PI)
	_modelo("wall_clock", Vector3(6.2, 2.1, 6.0), PI * 0.5, 1.2, false)
	_item("CartaoVerde", "cartao_verde", LUGARES.CartaoVerde[0])
	_armario("ArmarioOkafor", Vector3(11.4, 0.0, 3.2), -PI * 0.5)
	# REFEITÓRIO: mesas compridas com cadeiras (umas caídas)
	for k in 2:
		var mz: float = 5.0 + k * 4.0
		_mesa(Vector3(15.0, 0, mz), Vector3(3.0, 0.8, 1.0), Color(0.5, 0.48, 0.43))
		for c in 3:
			_modelo("SchoolChair_01", Vector3(14.0 + c, 0, mz + 0.85), PI + 0.3 * (c - 1), 1.0, false)
	_modelo("SchoolChair_01", Vector3(13.4, 0, 7.0), 0.8, 1.0, false, PI * 0.5)
	_modelo("vintage_microwave", Vector3(16.9, 0.8, 5.0), -PI * 0.5, 0.55, false)
	# ENFERMARIA: macas (debaixo esconde), cortinas em trilho, prateleiras de remédio
	for k in 4:
		var x: float = -16.5 + k * 3.0
		_maca(Vector3(x, 0, -9.5), 0.06 * (k - 1))
		_caixa(Vector3(x + 1.45, 1.15, -9.9), Vector3(0.03, 2.1, 1.9 if k % 2 else 3.0), Color(0.45, 0.6, 0.55), false)
		_caixa(Vector3(x + 1.45, 2.25, -9.3), Vector3(0.04, 0.04, 3.4), ACO, false, 0.0, T_METAL)
		if k % 2 == 1:
			_esconde("Maca_%d" % k, Vector3(x, 0.0, -9.5), Vector3(x, 0, -7.9), "maca")
	_maca(Vector3(-8.2, 0, -4.4), 1.1)  # largada no meio do caminho
	for x: float in [-17.4, -16.6]:
		_modelo("steel_frame_shelves_02", Vector3(x, 0, -2.1), 0.0)
	# LABORATÓRIO: bancadas, tanques de amostra, freezers, mesa de necropsia; cartão azul e filtro UV
	for k in 3:
		_bancada(Vector3(-2.0 + k * 4.5, 0, -4.5))
	_item("CartaoAzul", "cartao_azul", LUGARES.CartaoAzul[0])
	_item("FiltroUV", "filtro_uv", LUGARES.FiltroUV[0])
	for k in 3:
		_tanque(Vector3(-4.6, 0, -6.5 - k * 2.0))
	_freezer(Vector3(10.6, 0, -10.8))
	_esconde("Freezer", Vector3(10.6, 0.0, -10.8), Vector3(10.6, 0, -9.8), "freezer")
	_freezer(Vector3(7.0, 0, -10.8))
	_caixa(Vector3(-1.0, 0.86, -9.0), Vector3(0.9, 0.08, 2.1), ACO, true, 0.0, T_METAL)  # mesa de necropsia
	_caixa(Vector3(-1.0, 0.42, -9.0), Vector3(0.3, 0.82, 0.5), ACO.darkened(0.2), true, 0.0, T_METAL)
	_caixa(Vector3(-0.1, 1.9, -9.0), Vector3(0.06, 2.6, 0.06), ACO, false, 0.0, T_METAL)               # foco cirúrgico
	_caixa(Vector3(-0.7, 2.3, -9.0), Vector3(0.6, 0.1, 0.6), ACO, false, 0.4, T_METAL)
	_modelo("steel_frame_shelves_02", Vector3(11.5, 0, -7.0), -PI * 0.5)
	_modelo("SchoolChair_01", Vector3(4.4, 0, -6.6), 2.0, 1.0, false, PI * 0.5)
	# SEGURANÇA: mesa com monitores, estante, armário; cartão amarelo
	_mesa(Vector3(15.0, 0, -11.0), Vector3(2.4, 0.8, 0.8), Color(0.3, 0.31, 0.33))
	for k in 3:
		_modelo("Television_01", Vector3(14.9 + k * 0.62, 0.8, -11.2), 0.12 * (1 - k), 0.85, false)
	_caixa(Vector3(15.52, 1.05, -10.98), Vector3(0.3, 0.22, 0.02), Color(0.25, 0.75, 0.5), false, 0.0, T_LUZ)
	_modelo("dining_chair_02", Vector3(15.3, 0, -9.9), PI + 0.7, 1.0, false)
	_item("CartaoAmarelo", "cartao_amarelo", LUGARES.CartaoAmarelo[0])
	_armario("ArmarioSeg", Vector3(17.3, 0.0, -7.5), -PI * 0.5)
	_modelo("wooden_bookshelf_worn", Vector3(12.6, 0, -9.0), PI * 0.5, 0.85)


## Do lado de fora: janelas gradeadas (chumbadas), placa, marquise da entrada, caixas de ar e antena no telhado.
func _fachada() -> void:
	var h: float = LARG * 0.5
	var f: float = FUNDO * 0.5
	for lado: float in [-1.0, 1.0]:
		for k in 11:
			var x: float = -15.0 + k * 3.0
			if lado > 0.0 and absf(x + 12.0) < 1.6:
				continue
			_janela(Vector3(x, 1.75, lado * (f + 0.16)), 0.0)
		for k in 6:
			_janela(Vector3(lado * (h + 0.16), 1.75, -8.75 + k * 3.5), PI * 0.5)
	_caixa(Vector3(-12, 2.55, f + 1.0), Vector3(3.4, 0.14, 1.9), ESCURO, false, 0.0, T_METAL)     # marquise
	for x: float in [-13.55, -10.45]:
		_caixa(Vector3(x, 1.2, f + 1.8), Vector3(0.1, 2.6, 0.1), ESCURO, true, 0.0, T_METAL)
	_caixa(Vector3(-12, -0.02, f + 1.2), Vector3(3.6, 0.1, 2.2), PISO.darkened(0.2), false)         # calçada da entrada
	_caixa(Vector3(-3.0, 2.72, f + 0.2), Vector3(9.0, 0.62, 0.1), Color(0.14, 0.24, 0.22), false)
	_letra("ESTAÇÃO DE PESQUISA HALVERSON", Vector3(-3.0, 2.72, f + 0.27), 0.0, 76, Color(0.85, 0.85, 0.76), 60.0)
	for q: Vector3 in [Vector3(-6, 0, -4), Vector3(8, 0, 3)]:
		_caixa(Vector3(q.x, ALTO + 0.85, q.z), Vector3(2.0, 1.0, 1.4), ACO.darkened(0.2), false, 0.0, T_METAL)
	_caixa(Vector3(14.0, ALTO + 3.2, -8.0), Vector3(0.12, 6.0, 0.12), ESCURO, false, 0.0, T_METAL)
	for k in 3:
		_caixa(Vector3(14.0, ALTO + 3.8 + k * 0.9, -8.0), Vector3(1.5 - k * 0.35, 0.06, 0.06), ESCURO, false, 0.6 * k, T_METAL)


func _janela(p: Vector3, giro: float) -> void:
	var b := Basis(Vector3.UP, giro)
	_caixa(p, Vector3(1.4, 1.1, 0.06), ESCURO.lightened(0.1), false, giro, T_METAL)
	_caixa(p, Vector3(1.24, 0.94, 0.1), Color(0.05, 0.07, 0.08), false, giro, T_METAL)
	for k in 5:
		_caixa(p + b * Vector3(-0.5 + k * 0.25, 0, 0), Vector3(0.035, 1.0, 0.18), ESCURO, false, giro, T_METAL)


func _letra(t: String, p: Vector3, giro: float, tam: int, cor: Color, some: float = 13.0) -> void:
	if Rede.servidor_sem_tela:
		return
	var l := Label3D.new()
	l.text = t
	l.font = UiTema.fonte_titulo()
	l.font_size = tam
	l.pixel_size = 0.0065
	l.modulate = cor
	l.outline_size = 0
	l.double_sided = false
	l.position = p
	l.rotation.y = giro
	l.visibility_range_end = some
	add_child(l)


## Canos, luminárias, placas nas portas, papel espalhado.
func _acabamento() -> void:
	for z: float in [-1.15, 1.2]:
		_caixa(Vector3(0, 2.98, z), Vector3(LARG - 0.4, 0.13, 0.13), Color(0.4, 0.26, 0.18) if z > 0.0 else ACO.darkened(0.25), false, 0.0, T_METAL)
	_caixa(Vector3(0, 3.02, 0.9), Vector3(LARG - 0.4, 0.05, 0.05), ESCURO, false)
	for l: Array in LUMINARIAS:
		_caixa(l[0] + Vector3(0, 0.22, 0), Vector3(1.2, 0.08, 0.28), ACO, false, l[1], T_METAL)
	for pl: Array in [["LABORATÓRIO", Vector3(3.0, 2.42, -1.33), 0.0, CORES.verde], ["ENFERMARIA", Vector3(-12.0, 2.42, -1.33), 0.0, Color(0.9, 0.9, 0.85)],
			["ALOJAMENTO", Vector3(0.0, 2.42, 1.33), PI, Color(0.9, 0.9, 0.85)], ["DRA. OKAFOR", Vector3(9.0, 2.42, 1.33), PI, Color(0.9, 0.9, 0.85)],
			["REFEITÓRIO", Vector3(15.0, 2.42, 1.33), PI, Color(0.9, 0.9, 0.85)], ["PORTARIA  -  SAÍDA", Vector3(-12.0, 2.42, 1.33), PI, Color(0.45, 0.95, 0.55)],
			["SEGURANÇA", Vector3(15.0, 2.42, -4.83), 0.0, CORES.azul], ["BUNKER", Vector3(3.0, 2.85, -FUNDO * 0.5 + ESP), 0.0, CORES.amarelo],
			["ELE NÃO DORME", Vector3(-5.82, 1.7, -4.2), PI * 0.5, Color(0.45, 0.06, 0.05)], ["LUZ  LUZ  LUZ  LUZ", Vector3(8.0, 1.8, -5.0 + 3.33), PI, Color(0.45, 0.06, 0.05)]]:
		_letra(pl[0], pl[1], pl[2], 44, pl[3])
	var r := RandomNumberGenerator.new()
	r.seed = 1961
	for k in 46:
		_caixa(Vector3(r.randf_range(-17, 17), 0.004 + 0.0006 * (k % 5), r.randf_range(-11, 11)), Vector3(0.21, 0.003, 0.29), Color(0.72, 0.7, 0.62), false, r.randf() * TAU)


## [posição, giro] das luminárias de teto
const LUMINARIAS: Array = [[Vector3(-12, 2.9, 7), 0.0], [Vector3(-12, 2.9, 0), 0.0], [Vector3(-4, 2.9, 0), 0.0], [Vector3(3, 2.9, 0), 0.0], [Vector3(14, 2.9, 0), 0.0],
	[Vector3(1, 2.9, 7), 0.0], [Vector3(9, 2.9, 7), 0.0], [Vector3(15, 2.9, 7), 0.0], [Vector3(-12, 2.9, -7), 0.0], [Vector3(3, 2.9, -7), 0.0]]


func _tanque(p: Vector3) -> void:
	_caixa(p + Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.9), ESCURO)
	if Rede.servidor_sem_tela:
		return
	var mi := MeshInstance3D.new()  # vidro com líquido verde fraco (luz dos tanques)
	var c := CylinderMesh.new()
	c.top_radius = 0.38
	c.bottom_radius = 0.38
	c.height = 1.5
	c.radial_segments = 12
	c.rings = 1
	mi.mesh = c
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.8, 0.55, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.2, 0.7, 0.45)
	m.emission_energy_multiplier = 0.6
	mi.material_override = m
	mi.position = p + Vector3(0, 1.35, 0)
	mi.set_meta("sem_estilo", true)
	add_child(mi)


func _luzes_monta() -> void:
	if Rede.servidor_sem_tela:
		return
	# [posição, cor, energia, alcance, pisca]
	for l: Array in [[Vector3(-12, 2.8, 7), Color(1.0, 0.85, 0.65), 1.7, 9.0, false],   # portaria: segura
			[Vector3(-12, 2.3, FUNDO * 0.5 + 1.2), Color(1.0, 0.8, 0.55), 1.2, 7.0, false],     # marquise (chama de longe)
			[Vector3(-12, 2.9, 0), Color(0.62, 0.85, 0.8), 1.0, 7.0, true],
			[Vector3(3, 2.9, 0), Color(0.62, 0.85, 0.8), 1.0, 7.0, true],
			[Vector3(14, 2.9, 0), Color(0.62, 0.85, 0.8), 0.9, 7.0, true],
			[Vector3(-4.6, 1.5, -8.5), Color(0.3, 0.9, 0.55), 0.7, 5.0, false],          # tanques
			[Vector3(15, 2.8, -8.5), Color(1.0, 0.15, 0.1), 1.2, 6.0, true]]:            # emergência
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = l[3]
		o.shadow_enabled = false
		o.distance_fade_enabled = true
		o.distance_fade_begin = 30.0
		add_child(o)
		_luzes.append([o, l[2], l[4]])
	set_process(true)


func _process(dt: float) -> void:  # fluorescente velha: pisca de vez em quando, às vezes apaga um tempo
	_t += dt
	for l: Array in _luzes:
		if not l[2]:
			continue
		var o: OmniLight3D = l[0]
		var falha: bool = fmod(_t * 0.37 + o.position.x * 0.13, 7.0) < 0.6
		o.light_energy = 0.0 if falha and randf() < 0.7 else float(l[1]) * (0.85 + randf() * 0.15)


## Uma malha, um material: o alfa da cor do vértice diz o que é a superfície (T_*); a posição faz azulejo, piso, sujeira
## que escorre, mancha de sangue e o fungo cinza que cresce do laboratório (roxo aceso com a lanterna em UV).
const MATERIAL := """shader_type spatial;
render_mode specular_disabled, diffuse_lambert;
uniform sampler2D sujo : filter_linear_mipmap, repeat_enable;
uniform float uv = 0.0;
varying vec3 l;
varying vec3 nl;
varying vec3 olho;
void vertex() {
	l = VERTEX;
	nl = NORMAL;
	olho = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
void fragment() {
	float tipo = COLOR.a;
	if (tipo < 0.05) discard;
	vec3 c = COLOR.rgb;
	vec3 n = abs(nl);
	vec2 p = n.y > 0.5 ? l.xz : (n.x > 0.5 ? l.zy : l.xy);
	float s1 = texture(sujo, p * 0.21).r;
	float s2 = texture(sujo, p * 0.07 + 0.37).r;
	bool fora = abs(l.x) > 18.02 || abs(l.z) > 12.02 || l.y > 3.3;
	float brilho = 0.0;
	if (tipo > 0.7 && tipo < 0.9) {
		if (fora) {  // placas de concreto manchadas de água
			vec2 g = abs(fract(p * vec2(0.5, 0.625)) - 0.5);
			c *= mix(1.0, 0.72, smoothstep(0.485, 0.5, max(g.x, g.y)));
			c *= mix(vec3(0.44, 0.47, 0.46), vec3(0.72, 0.73, 0.69), s2);
			c = mix(c, vec3(0.13, 0.17, 0.11), smoothstep(0.9, -0.1, l.y + s1 * 0.8) * 0.75);
		} else if (l.y < 1.42) {  // azulejo
			vec2 q = p * 5.0;
			vec2 g = abs(fract(q) - 0.5);
			float id = fract(sin(dot(floor(q), vec2(12.98, 78.23))) * 43758.5);
			c = vec3(0.5, 0.62, 0.56) * (0.9 + id * 0.16);
			c = mix(c, vec3(0.2, 0.24, 0.21), smoothstep(0.44, 0.49, max(g.x, g.y)) * 0.75);
			c = id > 0.965 ? vec3(0.27, 0.25, 0.22) : c;  // azulejo caído
			c *= l.y > 1.36 ? 0.55 : 1.0;
		} else {  // tinta descascando
			c = mix(c, vec3(0.42, 0.38, 0.31), smoothstep(0.56, 0.62, s2 * 0.6 + s1 * 0.45));
		}
		if (!fora) {
			c *= mix(1.0, 0.45, smoothstep(0.55, 0.0, l.y + (s1 - 0.5) * 0.5));      // rodapé encardido
			c *= mix(1.0, 0.5, smoothstep(2.5, 3.25, l.y + (s2 - 0.5) * 1.6));       // mofo no alto
			c *= 0.72 + 0.4 * texture(sujo, vec2(p.x * 0.9, p.y * 0.08)).r;          // escorrido
		}
	} else if (tipo > 0.5 && tipo < 0.7) {  // piso vinílico em placas
		vec2 q = p * 1.6667;
		vec2 g = abs(fract(q) - 0.5);
		float id = fract(sin(dot(floor(q), vec2(39.35, 11.13))) * 43758.5);
		c *= (mod(floor(q.x) + floor(q.y), 2.0) < 0.5 ? 0.86 : 1.0) * (0.88 + id * 0.18);
		c *= mix(1.0, 0.6, smoothstep(0.47, 0.495, max(g.x, g.y)));
		c *= 0.5 + 0.7 * s2;
		vec3 m[5] = {vec3(3.2, -8.2, 1.5), vec3(-1.0, -8.0, 1.1), vec3(-9.0, 0.2, 0.9), vec3(9.4, 6.0, 0.8), vec3(-13.4, -7.4, 1.2)};
		for (int k = 0; k < 5; k++)
			c = mix(c, vec3(0.16, 0.03, 0.025), smoothstep(1.0, 0.75, distance(l.xz, m[k].xy) / m[k].z + (s1 - 0.5) * 1.5) * 0.85);
	} else if (tipo > 0.3 && tipo < 0.5) {  // aço
		c = mix(c, vec3(0.36, 0.19, 0.1), smoothstep(0.35, 0.12, s1 * 0.6 + s2 * 0.4) * 0.7);
		c *= 0.8 + 0.3 * s1;
	} else if (tipo < 0.2) {
		brilho = 1.6;
	} else {
		c *= 0.75 + 0.35 * s1;
	}
	if (!fora && tipo > 0.5) {  // fungo: cresce da toca dele no laboratório
		float d = distance(l, vec3(2.0, 0.5, -9.0));
		float f = smoothstep(0.52, 0.66, s1 * 0.55 + s2 * 0.35 + 0.34 - d * 0.045);
		c = mix(c, vec3(0.44, 0.42, 0.42) * (0.6 + s1 * 0.7), f * 0.85);
		EMISSION = vec3(0.5, 0.16, 1.0) * f * uv * 1.3 * smoothstep(11.0, 2.0, distance(l, olho));
	}
	ALBEDO = c;
	EMISSION += c * brilho;
	ROUGHNESS = 1.0;
	AO = fora ? 1.0 : 0.42;  // dentro quase não chega luz do céu
	AO_LIGHT_AFFECT = 0.0;
}"""
