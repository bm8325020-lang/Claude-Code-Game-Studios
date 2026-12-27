# Cidade do mapa: o centro de Monroeville (Alabama, EUA — cidadezinha do sul com a praça do fórum), com ruas e prédios reais do
# OpenStreetMap (© OpenStreetMap contributors, ODbL; convertido por tools/mapa/osm_para_json.py para
# assets/mapa/monroeville.json). Cada lote recebe uma ruína do fim do mundo modelada no Blender (tools/blender/ruinas.py:
# casas com telhado caído, queimadas, de dois andares, lojas e prédio desabado), virada para a rua; a colisão vem do
# próprio modelo (sem parede invisível). As 3 maiores casas são as MANSÕES (só elas dominadas por facção: baú, cama,
# bancada e loja da facção). Rua: asfalto e calçada pelo traçado real, carros largados (alguns queimados), árvores
# mortas, hidrantes, barris com fogo. Tudo determinístico (mesmos nomes em todos os aparelhos).
class_name Bairro
extends Node3D

const ORIGEM := Vector3(0, 0, -550)   # centro de RAVEN CREEK (a pista de teste fica fora, em z > -30)
const TAMANHO: float = 1000.0         # lado da cidade: 1 x 1 km (05/11, prompt MAP MASTER)
const PAREDE: float = 3.0             # pé-direito de um andar
const MAPA: String = "res://assets/mapa/cidade.json"  # tools/mapa/cidade_nossa.py
const TEX: String = "res://assets/texturas/%s_%s.jpg"
## Ruínas modeladas no Blender (tools/blender/ruinas.py), do maior para o menor
const RUINAS := "res://assets/ruinas/%s.glb"
const CABANA := "res://assets/ruinas/cabana/%s_%s.res"  # tools/assets/cabana.gd
const RUINAS_CASA: Array[String] = ["casa_r11", "casa_r5", "casa_r10", "casa_r2", "casa_r8", "casa_r4", "casa_r7", "casa_r1",
	"casa_r3", "casa_r9", "casa_r12", "casa_r6", "casa_r13", "casa_r14"]
const RUINAS_MANSAO: Array[String] = ["casa_r11", "casa_r5", "casa_r10", "casa_r2", "casa_r3"]
const RUINAS_LOJA: Array[String] = ["predio_r1", "loja_r2", "loja_r1"]
const RUINAS_GALPAO: Array[String] = ["galpao_r1", "galpao_r2"]
# 07/11 (E2): queimado e van prontos (Sketchfab CC BY, normaliza.py) no lugar dos feitos no Blender
const VEICULOS: Array[String] = ["carro_r1", "carro_r1", "mundo:van", "mundo:queimado"]
const FRESTA_ALT: float = 4.2  # muros da fresta (mais altos que o pulo)
const LARG_RUA: Dictionary = {"primary": 10.0, "secondary": 9.0, "tertiary": 8.0, "residential": 6.5, "unclassified": 6.0, "service": 4.0, "trilha": 4.0}

var pontos_zumbi: Array[Vector3] = []
## raids (lugares cheios de loot e zumbi): [{"pos", "armado"}] dos zumbis e {"nome", "pos"} de cada lugar
var pontos_raid: Array[Dictionary] = []
var raids: Array[Dictionary] = []
var pontos_nascer: Array[Vector3] = []
## nascer (prompt 11): "bom" = baú fácil a até BOM_BAU m e nenhum ponto de zumbi a menos de BOM_ZUMBI m
var pontos_bons: Array[Vector3] = []
var pontos_ruins: Array[Vector3] = []
const BOM_BAU: float = 18.0
const BOM_ZUMBI: float = 14.0
const CHANCE_BOM: float = 0.75
var _rng := RandomNumberGenerator.new()
var _mats: Dictionary = {}
var _ruas: Array = []      # [[a, b, largura]] em coordenadas locais (x, z)
var _n_frestas: int = 0
## terreno (31/10): altura do chão por metro (rio raso e morro); 0 no resto
var _alturas: PackedFloat32Array
var _lado_mapa: int = 0
var raids_mata: Array = []  # 13/11: [nome, [x, z]] dos lugares de raid da floresta (o rádio indica)
var _rio: Array = []  # [[a, b]] pedaços do rio
const AGUA_Y: float = -0.9  # nível da água do rio (abaixo disso: dentro d'água)
var _infos: Dictionary = {}  # ruína -> tamanho no chão
var poroes: int = 0  # quantos porões a cidade tem (Porao)
var lampadas: Array[Vector3] = []  # alto de cada poste da Planta (PostesPiscam acende os de perto)
var postes_da_planta: bool = false  # planta nova: postes de concreto e fiação da Planta (Enfeites não põe os de madeira)
var _fechados: Dictionary = {}  # ruína -> só de fora (prédio de apartamento: marca "fechado" no modelo)
var _poligonos: Array = [] # polígonos (PackedVector2Array) de todas as construções, para não pôr nada dentro


func _ready() -> void:
	_do_mapa = self
	_rng.seed = 1993
	_janela.size = Vector2(1.1, 1.2)
	position = ORIGEM
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAPA))
	_terreno(dados.get("terreno", {}))
	for r: Dictionary in dados.ruas:
		_rua(r)
	_pontes()  # depois das ruas: ponte onde cada uma cruza o rio
	var predios: Array = dados.predios.filter(func(p: Dictionary) -> bool: return _dentro(_centro(_poly(p.p))))
	# as 3 maiores casas são as mansões
	var casas: Array = predios.filter(_eh_casa)
	casas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(_area(_poly(a.p))) > absf(_area(_poly(b.p))))
	var mansoes: Array = casas.slice(0, 3)
	# raid: a delegacia no lote do centro mais perto do meio da cidade onde ela cabe (planta nova: vem marcada)
	var centro: Array = predios.filter(func(p: Dictionary) -> bool: return p.get("uso", "") == "centro" and not p.has("modelo"))
	centro.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _centro(_poly(a.p)).length() < _centro(_poly(b.p)).length())
	if predios.any(func(p: Dictionary) -> bool: return p.get("modelo", "") == "delegacia"):
		centro.clear()
	for p: Dictionary in centro:
		if _ruina(_poly(p.p), "Delegacia", ["delegacia"], false, true):
			predios.erase(p)
			_poligonos.append(_poly(p.p))
			_monta_raid(get_node("Delegacia"), "DELEGACIA")
			break
	var n_casa: int = 0
	var n_mansao: int = 0
	var n_predio: int = 0
	for p: Dictionary in predios:
		var poly := _poly(p.p)
		_poligonos.append(poly)
		if p.has("modelo"):  # planta nova (tools/mapa/cidade_v2.py): modelo, centro e frente escolhidos lá
			var arq: String = p.modelo
			if RAIDS.has(arq):
				_poe_modelo(p, RAIDS[arq][0], false)
				_monta_raid(get_node(RAIDS[arq][0]), RAIDS[arq][1], RAIDS[arq][2])
			elif p in mansoes:
				_poe_modelo(p, "Mansao_%d" % n_mansao, true)
				n_mansao += 1
			elif _fechado(arq):
				_poe_modelo(p, "Predio_%d" % n_predio, false)
				n_predio += 1
			else:
				_poe_modelo(p, "Casa_%d" % n_casa, false)
				n_casa += 1
			continue
		if p in mansoes:
			_construcao(poly, "Mansao_%d" % n_mansao, p, true)
			n_mansao += 1
		elif _construcao(poly, "Casa_%d" % n_casa, p, false):
			n_casa += 1
	_carros()
	_barricadas()
	for b: Dictionary in dados.get("bloqueios", []):
		_bloqueio(Vector2(b.p[0], b.p[1]), float(b.ang), float(b.larg))
	var lg: Dictionary = dados.get("lugares", {})  # 07/11 (E5): baús dos lugares novos (posto, ferro-velho, escola) e subidas
	for k in lg.get("baus", []).size():
		var q: Array = lg.baus[k]
		var bl := Bau.new()
		bl.name = "BauLugar_%d" % k
		bl.raid = true
		bl.position = Vector3(q[0], altura(Vector2(q[0], q[1])), q[1])
		add_child(bl)
	for k in lg.get("subidas", []).size():
		var q: Array = lg.subidas[k]  # [x, z do pé, x, z do meio, altura de cima, lado x, lado z]
		var sb := Subida.new()
		sb.name = "Subida_%d" % k
		sb.baixo = ORIGEM + Vector3(q[0], altura(Vector2(q[0], q[1])), q[1])
		sb.cima = ORIGEM + Vector3(q[2], float(q[4]), q[3])
		sb.lado = Vector3(q[5], 0, q[6])
		add_child(sb)
	var qt: Dictionary = dados.get("quarentena", {})  # 07/11 (E4): acampamento militar da quarentena (tenda com baú, soldados)
	for k in qt.get("baus", []).size():
		var q: Array = qt.baus[k]
		var bq := Bau.new()
		bq.name = "BauQuarentena_%d" % k
		bq.raid = true
		bq.position = Vector3(q[0], altura(Vector2(q[0], q[1])), q[1])
		add_child(bq)
	for q: Array in qt.get("soldados", []):  # dono 07/11: dentro tem gente tipo Os Corvos (saqueadores armados)
		pontos_raid.append({"pos": ORIGEM + Vector3(q[0], altura(Vector2(q[0], q[1])) + 0.1, q[1]), "armado": true, "tipo": "corvo"})
	for q: Array in dados.get("amigos", []):  # 13/11: sobreviventes amigáveis (vila e acampamentos da mata)
		pontos_raid.append({"pos": ORIGEM + Vector3(q[0], altura(Vector2(q[0], q[1])) + 0.1, q[1]), "armado": true, "tipo": "corvo", "amigo": true})
	raids_mata = dados.get("raids_mata", [])
	if qt.has("portao"):
		marcos_pos["quarentena"] = ORIGEM + Vector3(qt.portao[0], 0.0, qt.portao[1])
		# portão do checkpoint (dono 07/11: "faça um portãozinho pra entrar"): 4 folhas de grade de metal no vão do muro;
		# abre e fecha com USAR, os zumbis socam até arrombar (Porta)
		var vao: float = float(qt.get("vao", 14.0))
		for k in 4:
			var pt := Porta.new()
			pt.name = "Portao_%d" % k
			pt.largura = vao / 4.0
			pt.cor = Color(0.22, 0.24, 0.25)
			pt.blindada = true  # dono 07/11: "pra raidar esse lugar vai ter que explodir o portão com a bomba"
			var x0: float = float(qt.portao[0]) - vao * 0.5 + k * vao / 4.0
			pt.position = Vector3(x0, altura(Vector2(x0, qt.portao[1])), float(qt.portao[1]))
			add_child(pt)
	for m: Dictionary in dados.get("marcos", []):
		if not ResourceLoader.exists(RUINAS % m.tipo):
			continue  # marco ainda sem modelo
		var mk: Node3D = (load(RUINAS % m.tipo) as PackedScene).instantiate()
		mk.position = Vector3(m.p[0], altura(Vector2(m.p[0], m.p[1])), m.p[1])  # a antena fica no morro
		mk.rotation.y = float(m.get("ang", 0.0))
		add_child(mk)
		_pinta(mk, Color.WHITE)
		marcos_pos[String(m.tipo)] = ORIGEM + mk.position
		if m.tipo in ["helicoptero", "quarentena", "posto"]:  # longe e perigoso: baú de loot raro e zumbis em volta
			var bm := Bau.new()
			bm.name = "BauMarco_%s" % m.tipo
			bm.raid = true
			bm.position = mk.position + Vector3(3.0, 0.0, -2.0)
			add_child(bm)
			for k in 4:
				var a: float = TAU * k / 4.0
				pontos_zumbi.append(ORIGEM + mk.position + Vector3(cos(a), 0, sin(a)) * 9.0 + Vector3(0, 0.1, 0))
	for f: Dictionary in dados.get("frestas", []):
		_fresta(Vector2(f.a[0], f.a[1]), Vector2(f.b[0], f.b[1]), float(f.larg))
	if not Rede.servidor_sem_tela:
		mata = Mata.new()  # 27/12: desenha a mata em volta da câmera
		mata.name = "Mata"
		mata.bairro = self
		add_child(mata)
	Planta.monta(self, dados)  # muros, árvores e peças de rua, praça, faixas, postes com fiação, carros, capital ao longe
	_monta_coleta(dados)
	_borda()
	_tabuas_telhado()
	for casa: Node in get_children():  # casa queimada ainda arde por dentro: coluna de fumaça que se vê de longe
		if Bairro.queimada(String(casa.get_meta("modelo", ""))) and hash(String(casa.name)) % 2 == 0:
			var f := Fogo.new()
			f.tamanho = 1.2
			f.coluna = true
			var c2: Vector2 = _centro(casa.get_meta("poly"))
			f.position = Vector3(c2.x + 1.0, 0.06, c2.y)
			add_child(f)
	var sobr := Sobreviventes.new()
	sobr.name = "Sobreviventes"
	add_child(sobr)
	sobr.monta(self)
	if not dados.has("props"):  # planta nova: as árvores (vivas e secas) vêm da Planta
		_arvores_mortas()
	_hidrantes_e_fogo()
	_classifica()
	_mais_carros_e_achados()
	_entrada(dados)
	_inicio(dados)
	_estacao(dados)
	_gavetas_e_cofres()
	var enfeites := Enfeites.new()
	enfeites.name = "Enfeites"
	add_child(enfeites)
	enfeites.monta(self, _ruas, _poligonos)
	_alcance_coisas()
	_fecha_juntas()


# --- chão e ruas ---

## Chão com relevo: HeightMap de 1 m (colisão), malha de 3 m (visual), água no rio e pontes nas ruas que cruzam.
func _terreno(t: Dictionary) -> void:
	_lado_mapa = int(TAMANHO + 40.0) + 1
	_alturas = PackedFloat32Array()
	_alturas.resize(_lado_mapa * _lado_mapa)
	var meio: float = (_lado_mapa - 1) * 0.5
	for m: Dictionary in t.get("morros", []):  # morro: sobe suave até o topo (dá para andar)
		var c := Vector2(m.p[0], m.p[1])
		var r: float = float(m.raio)
		for zi in range(maxi(0, int(c.y + meio - r)), mini(_lado_mapa, int(c.y + meio + r) + 1)):
			for xi in range(maxi(0, int(c.x + meio - r)), mini(_lado_mapa, int(c.x + meio + r) + 1)):
				var d: float = Vector2(xi - meio, zi - meio).distance_to(c) / r
				if d < 1.0:
					_alturas[zi * _lado_mapa + xi] += float(m.alt) * (1.0 - smoothstep(0.0, 1.0, d))
	var rios: Array = [t.get("rio", {})] + t.get("rios", [])  # 13/11 floresta: o rio e os riachos
	for rio: Dictionary in rios:
		var pts: Array = rio.get("p", [])
		var meia: float = float(rio.get("larg", 0.0)) * 0.5
		var fundo: float = float(rio.get("fundo", 0.0))
		for i in range(pts.size() - 1):  # rio: leito fundo no meio, barranco até a margem
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			_rio.append([a, b, meia])
			var lim: float = meia + 3.0
			for zi in range(maxi(0, int(minf(a.y, b.y) - lim + meio)), mini(_lado_mapa, int(maxf(a.y, b.y) + lim + meio) + 1)):
				for xi in range(maxi(0, int(minf(a.x, b.x) - lim + meio)), mini(_lado_mapa, int(maxf(a.x, b.x) + lim + meio) + 1)):
					var p := Vector2(xi - meio, zi - meio)
					var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
					var h: float = -fundo * (1.0 - smoothstep(meia * 0.45, meia + 2.5, d))
					var k: int = zi * _lado_mapa + xi
					_alturas[k] = minf(_alturas[k], h)
	for lg: Dictionary in t.get("lagos", []):  # lago: bacia redonda
		var c := Vector2(lg.p[0], lg.p[1])
		var r: float = float(lg.raio)
		_lagos.append([c, r])
		for zi in range(maxi(0, int(c.y + meio - r - 4)), mini(_lado_mapa, int(c.y + meio + r + 4) + 1)):
			for xi in range(maxi(0, int(c.x + meio - r - 4)), mini(_lado_mapa, int(c.x + meio + r + 4) + 1)):
				var d: float = Vector2(xi - meio, zi - meio).distance_to(c)
				var k: int = zi * _lado_mapa + xi
				_alturas[k] = minf(_alturas[k], -float(lg.fundo) * (1.0 - smoothstep(r * 0.55, r + 3.0, d)))
	var corpo := StaticBody3D.new()
	corpo.name = "Chao"
	add_child(corpo)
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = _lado_mapa
	hm.map_depth = _lado_mapa
	hm.map_data = _alturas
	cs.shape = hm
	corpo.add_child(cs)
	_malha_chao()
	for rio: Dictionary in rios:
		if not (rio.get("p", []) as Array).is_empty():
			_agua(rio.p, float(rio.larg) * 0.5, AGUA_Y)
	for lg: Array in _lagos:
		_lago(lg[0], lg[1] + 1.5, AGUA_Y)


static var _do_mapa: Bairro


## Depois do move_and_slide: quem foi empurrado para baixo do chão (o chão é uma casca sem volume; barraca, caixote ou
## porta em cima da pessoa a empurra através dele e ela caía para sempre) volta para cima dele. O subsolo fica a mais de 20 m.
static func segura(c: CharacterBody3D) -> void:
	if c.is_on_floor() or _do_mapa == null or not is_instance_valid(_do_mapa) or _do_mapa._lado_mapa == 0:
		return
	var l: Vector3 = c.global_position - ORIGEM
	var meio: float = _do_mapa._lado_mapa * 0.5
	if absf(l.x) > meio or absf(l.z) > meio or l.y < -20.0:
		return
	var h: float = _do_mapa.altura(Vector2(l.x, l.z))
	if l.y < h - 2.0 and not (Estacao.atual and is_instance_valid(Estacao.atual) and Estacao.atual.dentro(c.global_position)):
		c.global_position.y = ORIGEM.y + h + 0.3
		c.velocity = Vector3.ZERO


## Altura do chão no ponto (coordenadas do Bairro).
func altura(p: Vector2) -> float:
	if _lado_mapa == 0:
		return 0.0
	var meio: float = (_lado_mapa - 1) * 0.5
	var xi: int = clampi(roundi(p.x + meio), 0, _lado_mapa - 1)
	var zi: int = clampi(roundi(p.y + meio), 0, _lado_mapa - 1)
	return _alturas[zi * _lado_mapa + xi]


func _malha_chao() -> void:
	var passo: int = 6  # anti-lag 06/11: era 3 (268 mil triângulos, 4x mais com as sombras); a colisão segue de 1 m
	var n: int = (_lado_mapa - 1) / passo + 1
	var meio: float = (_lado_mapa - 1) * 0.5
	var ponto := func(xi: int, zi: int) -> Vector3:
		var x: int = clampi(xi * passo, 0, _lado_mapa - 1)
		var z: int = clampi(zi * passo, 0, _lado_mapa - 1)
		return Vector3(x - meio, _alturas[z * _lado_mapa + x] + 0.01, z - meio)
	var mat := Enfeites.chao()
	var fatia: int = ceili((n - 1) / 5.0)  # 27/12: 25 pedaços; a câmera só desenha os que vê (era o mapa todo sempre)
	for bz in 5:
		for bx in 5:
			var x0: int = bx * fatia
			var z0: int = bz * fatia
			var lx: int = mini(fatia, n - 1 - x0)
			var lz: int = mini(fatia, n - 1 - z0)
			if lx <= 0 or lz <= 0:
				continue
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for zi in lz + 1:
				for xi in lx + 1:
					var gx: int = x0 + xi
					var gz: int = z0 + zi
					var a: Vector3 = ponto.call(gx + 1, gz) - ponto.call(gx - 1, gz)  # normal pelos vizinhos: sem emenda entre pedaços
					var b: Vector3 = ponto.call(gx, gz + 1) - ponto.call(gx, gz - 1)
					st.set_normal(b.cross(a).normalized())
					st.add_vertex(ponto.call(gx, gz))
			for zi in lz:
				for xi in lx:
					var i: int = zi * (lx + 1) + xi
					for k: int in [i, i + 1, i + lx + 1, i + 1, i + lx + 2, i + lx + 1]:
						st.add_index(k)
			var mi := MeshInstance3D.new()
			mi.name = "MalhaChao_%d_%d" % [bx, bz]
			mi.mesh = st.commit()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # o chão só recebe sombra
			mi.material_override = mat
			mi.add_to_group("so_fora")
			add_child(mi)


func _agua(pts: Array, meia: float, y: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(pts.size() - 1):
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		var l: Vector2 = (b - a).normalized().orthogonal() * (meia + 1.0)
		var q: Array[Vector3] = [Vector3(a.x + l.x, y, a.y + l.y), Vector3(a.x - l.x, y, a.y - l.y), Vector3(b.x - l.x, y, b.y - l.y), Vector3(b.x + l.x, y, b.y + l.y)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.add_vertex(q[k])
	var m := _mat_agua()
	var mi := MeshInstance3D.new()
	mi.name = "Agua"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


var _lagos: Array = []  # [centro, raio]


## 13/11: lago redondo (disco de água no nível do rio).
func _lago(c: Vector2, r: float, y: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 32:
		var a0: float = TAU * k / 32.0
		var a1: float = TAU * (k + 1) / 32.0
		for q: Vector2 in [c, c + Vector2.from_angle(a0) * r, c + Vector2.from_angle(a1) * r]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(q.x, y, q.y))
	var mi := MeshInstance3D.new()
	mi.name = "Lago"
	mi.mesh = st.commit()
	mi.material_override = _mat_agua()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _mat_agua() -> Material:
	if _mats.has("agua"):
		return _mats["agua"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.42, 0.55, 0.85) if Estilo.LIGADO else Color(0.12, 0.13, 0.09, 0.88)  # azul de desenho / suja
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.metallic = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["agua"] = m
	return m


## Ponte onde uma rua cruza o rio: tabuleiro de concreto no nível da rua, guarda-corpo e pilares.
func _pontes() -> void:
	var feitas: Array[Vector2] = []
	var conc := _mat("concreto", 0.4, Color(0.66, 0.64, 0.6))
	var mad := _mat("madeira", 0.5, Color(0.62, 0.46, 0.3))
	for r: Array in _ruas:
		for s: Array in _rio:
			var x: Variant = Geometry2D.segment_intersects_segment(r[0], r[1], s[0], s[1])
			if x == null or feitas.any(func(f: Vector2) -> bool: return f.distance_to(x) < 12.0):
				continue
			feitas.append(x)
			var d: Vector2 = ((r[1] as Vector2) - (r[0] as Vector2)).normalized()
			var trilha: bool = r.size() > 3 and r[3] == "trilha"  # 13/11: na mata a ponte é de madeira
			var larg: float = float(r[2]) + (1.0 if trilha else 3.0)
			var comp: float = float(s[2]) * 2.0 + 10.0 if s.size() > 2 else 24.0
			var m_p: Material = mad if trilha else conc
			var ponte := StaticBody3D.new()
			ponte.name = "Ponte_%d" % feitas.size()
			ponte.position = Vector3(x.x, 0, x.y)
			ponte.rotation.y = atan2(d.x, d.y)
			add_child(ponte)
			var tab := StaticBody3D.new()
			tab.position.y = -0.2
			ponte.add_child(tab)
			_caixa(tab, Vector3(larg, 0.3 if trilha else 0.5, comp), m_p)
			for s2 in [-1.0, 1.0]:
				var g := StaticBody3D.new()
				g.position = Vector3(s2 * (larg * 0.5 - 0.1), 0.55, 0)
				ponte.add_child(g)
				if trilha:  # corrimão de tábua em postes
					_caixa(g, Vector3(0.12, 0.12, comp), mad)
					for kz in range(-int(comp / 2.0), int(comp / 2.0) + 1, 3):
						_peca(ponte, Vector3(s2 * (larg * 0.5 - 0.1), 0.15, kz), Vector3(0.14, 0.9, 0.14), mad)
					_peca(ponte, Vector3(s2 * larg * 0.3, -1.6, 0), Vector3(0.35, 2.6, 0.35), mad)  # estaca
				else:
					_caixa(g, Vector3(0.3, 1.0, comp), conc)
					_peca(ponte, Vector3(s2 * larg * 0.3, -1.6, 0), Vector3(1.0, 2.4, 1.0), conc)  # pilar


# rua: faixa de asfalto pelo traçado; com calçada dos lados nas ruas de carro; trilha de pedestre só calçada
func _rua(r: Dictionary) -> void:
	var larg: float = float(LARG_RUA.get(r.tipo, 0.0))
	var pe: bool = r.tipo in ["footway", "path", "cycleway", "pedestrian"]
	if larg == 0.0 and not pe:
		return
	var pts: Array = r.p
	var corre: float = 0.0
	var faixa_amarela: bool = r.tipo in ["primary", "secondary", "tertiary"]
	for i in range(pts.size() - 1):
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		if not _dentro(a) and not _dentro(b):
			continue
		if pe:
			_faixa(a, b, 2.0, 0.03, _mat("calcada", 0.3))
			continue
		_ruas.append([a, b, larg, String(r.tipo)])
		if r.tipo == "trilha":  # 13/11: trilha da mata: terra batida, sem calçada, sem faixa, sem asfalto
			_faixa(a, b, larg * 1.35, 0.03, Enfeites.terra_batida())
			continue
		if r.tipo == "viela":  # beco do morro: cimentado, sem calçada
			_faixa(a, b, larg, 0.05, _mat("concreto", 0.35, Color(0.7, 0.66, 0.6)))
			continue
		if r.tipo != "service":
			_faixa(a, b, larg + 3.4, 0.025, _mat("calcada", 0.3))
			var lado: Vector2 = (b - a).normalized().orthogonal() * (larg * 0.5 + 0.1)
			for s in [-1.0, 1.0]:  # meio-fio
				_faixa(a + lado * s, b + lado * s, 0.22, 0.065, _mat("concreto", 0.5, Color(0.86, 0.85, 0.82)), false)
		_faixa(a, b, larg, 0.04, _mat("asfalto", 0.15, Color(0.75, 0.75, 0.75)))
		if faixa_amarela:  # faixa amarela tracejada no meio: 3 m pintado, 4 m não
			var comp: float = a.distance_to(b)
			var u: Vector2 = (b - a) / maxf(comp, 0.01)
			var t: float = 0.0
			while t < comp:
				var fase: float = fmod(corre + t, 7.0)
				var fim: float = minf(comp, t + (3.0 - fase if fase < 3.0 else 7.0 - fase))
				if fase < 3.0 and fim - t > 0.05:
					_faixa(a + u * t, a + u * fim, 0.14, 0.055, _cor(Color(0.62, 0.5, 0.16), 0.9), false)
				t = fim + 0.001
			corre += comp


## Faixa plana de a até b seguindo o chão (morro), juntada na malha do material (`emenda`: passa um pouco das pontas
## para fechar as curvas).
func _faixa(a: Vector2, b: Vector2, larg: float, y: float, m: Material, emenda: bool = true) -> void:
	var comp: float = a.distance_to(b)
	if comp < 0.05:
		return
	var u: Vector2 = (b - a) / comp
	var l: Vector2 = u.orthogonal() * larg * 0.5
	var ext: float = larg * 0.25 if emenda else 0.0
	var a2: Vector2 = a - u * ext
	var total: float = comp + ext * 2.0
	var n: int = maxi(1, ceili(total / 4.0))
	for k in n:
		var p0: Vector2 = a2 + u * (total * k / n)
		var p1: Vector2 = a2 + u * (total * (k + 1) / n)
		_junta_quad([_no_chao(p0 - l, y), _no_chao(p1 - l, y), _no_chao(p1 + l, y), _no_chao(p0 + l, y)], m, Vector3.UP, true)


## Ponto do chão (rua e praça por cima do morro; sobre o rio fica no nível da ponte).
func _no_chao(p: Vector2, y: float) -> Vector3:
	var h: float = altura(p)
	return Vector3(p.x, (h + y + 0.06) if h > 0.05 else y, p.y)


## Malhas juntas (celular: uma chamada de desenho por material e pedaço de 125 m, não uma por pedaço de rua/muro).
const PEDACO_MALHA: float = 125.0
var _juntas: Dictionary = {}  # "material|pedaço" -> [SurfaceTool, Material]


## Quadrilátero (4 Vector3 em volta) na malha junta do material; `n`: para onde a face olha.
func _junta_quad(q: Array, m: Material, n: Vector3, faixa: bool = false) -> void:
	if Rede.servidor_sem_tela:
		return
	var c: Vector3 = (q[0] + q[2]) * 0.5
	var chave: String = "%d|%d|%d" % [m.get_instance_id(), floori(c.x / PEDACO_MALHA), floori(c.z / PEDACO_MALHA)]
	if not _juntas.has(chave):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_juntas[chave] = [st, m]
	var st: SurfaceTool = _juntas[chave][0]
	var ordem: Array = [0, 1, 2, 0, 2, 3] if ((q[1] - q[0]).cross(q[2] - q[0])).dot(n) < 0.0 else [0, 2, 1, 0, 3, 2]
	for k: int in ordem:
		st.set_normal(n)
		st.set_uv(Vector2(0.0 if k < 2 else 1.0, 0.0) if faixa else Vector2(0.5, 0.0))  # x: de um lado ao outro da rua
		st.add_vertex(q[k])


func _fecha_juntas() -> void:
	# até aqui (do meio do pedaço) a casca de fora; depois a caixa. 07/11: Batata/Média trocam mais cedo (a casca era
	# ~300 mil triângulos na tela; a névoa esconde a troca)
	var meio: float = float(Config.qualidade().longe) * 0.5 if int(Config.v.qualidade) <= 1 else maxf(float(Config.qualidade().longe) * 0.55, 90.0)
	for chave: String in _juntas_longe:
		var ml := MeshInstance3D.new()
		ml.name = "Longe_%d" % get_child_count()
		ml.mesh = (_juntas_longe[chave][0] as SurfaceTool).commit()
		ml.material_override = _juntas_longe[chave][1]
		ml.position = _juntas_longe[chave][2]
		ml.visibility_range_end = meio + PEDACO_MALHA * 0.5
		ml.visibility_range_end_margin = 8.0
		add_child(ml)
	_juntas_longe.clear()
	var m_massa := StandardMaterial3D.new()
	m_massa.vertex_color_use_as_albedo = true
	m_massa.roughness = 1.0
	for pedaco: String in _massas:
		var mm := MeshInstance3D.new()
		mm.name = "Massa_%s" % pedaco.replace("|", "_").replace("-", "m")
		mm.mesh = (_massas[pedaco][0] as SurfaceTool).commit()
		mm.material_override = m_massa
		mm.position = _massas[pedaco][1]
		mm.visibility_range_begin = meio + PEDACO_MALHA * 0.5
		mm.visibility_range_begin_margin = 8.0
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mm)
	_massas.clear()
	for chave: String in _juntas:
		var mi := MeshInstance3D.new()
		mi.name = "Junta_%d" % get_child_count()
		mi.mesh = (_juntas[chave][0] as SurfaceTool).commit()
		mi.material_override = _juntas[chave][1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_juntas.clear()


# --- construções ---

## Casa de morar: marcada assim no OSM, ou "yes" sem uso e pequena (o resto é loja/prédio).
func _eh_casa(p: Dictionary) -> bool:
	return p.tipo in ["house", "residential", "detached"] or (p.tipo == "yes" and absf(_area(_poly(p.p))) < 260.0)

# paredes pelo contorno real (porta no lado de frente para a rua), janelas, piso, telhado; dentro, móveis e loot
## Ruína do Blender no lote; mansão que não cabe sobe em código (as 3 têm que existir). false = lote vazio.
func _construcao(poly: PackedVector2Array, nome: String, dados: Dictionary, mansao: bool) -> bool:
	var loja: bool = not mansao and not _eh_casa(dados)
	var opcoes: Array = RUINAS_MANSAO if mansao else (RUINAS_GALPAO if dados.tipo == "industrial" else (RUINAS_LOJA if loja else RUINAS_CASA))
	if _ruina(poly, nome, opcoes, mansao, loja):
		return true
	if not mansao:
		return false
	var andares: int = int(dados.andares) if dados.andares > 0 else (2 if loja and absf(_area(poly)) > 150.0 else 1)
	if dados.tipo == "church":
		andares = 3
	var alt: float = PAREDE * andares
	var no := Node3D.new()
	no.name = nome
	add_child(no)
	no.set_meta("poly", poly)
	no.add_to_group("casas")
	if mansao:
		no.set_meta("dominavel", true)
	var parede: Material
	if loja:
		parede = _mat("tijolo", 0.4)
	else:
		parede = [_mat("madeira", 0.35, Color(0.85, 0.82, 0.76)), _mat("reboco", 0.3, Color(0.9, 0.86, 0.78)), _mat("tijolo", 0.4)][_rng.randi() % 3]
	if mansao:
		parede = _mat("reboco", 0.3, Color(0.95, 0.93, 0.88))
	var c: Vector2 = _centro(poly)
	var porta_i: int = _lado_da_rua(poly)
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		if i == porta_i:
			_parede_com_porta(no, a, b, PAREDE, parede, nome)
			if alt > PAREDE:
				_parede(no, a, b, PAREDE, alt, parede)
		else:
			_parede(no, a, b, 0.0, alt, parede)
		_janelas(no, a, b, c, alt, i == porta_i)
	_piso(no, poly, 0.06, _mat("madeira" if not loja else "concreto", 0.4, Color(0.7, 0.62, 0.52)))
	if alt > PAREDE:
		_piso(no, poly, PAREDE, _mat("concreto", 0.3), true)  # forro do térreo (o de cima não entra)
	if loja:
		_piso(no, poly, alt, _mat("concreto", 0.3, Color(0.55, 0.55, 0.55)), true)
	else:
		_telhado(no, poly, alt, _mat("telhado", 0.5, Color(0.8, 0.78, 0.75)))
	if absf(_area(poly)) > 90.0:
		_divisoria(no, poly, c, porta_i, alt if loja else PAREDE, parede)
	_recheio(no, poly, porta_i, mansao, loja)
	return true


# frente (onde nasce quem chega), móveis, baú e item; nas mansões, as coisas da facção
func _recheio(no: Node3D, poly: PackedVector2Array, porta_i: int, mansao: bool, loja: bool) -> void:
	var nome: String = no.name
	var c: Vector2 = _centro(poly)
	var a: Vector2 = poly[porta_i]
	var b: Vector2 = poly[(porta_i + 1) % poly.size()]
	var meio: Vector2 = (a + b) * 0.5
	var fora: Vector2 = _normal_fora(poly, porta_i)
	var fp: Vector2 = meio + fora * 2.5
	no.set_meta("frente", ORIGEM + Vector3(fp.x, altura(fp) + 0.1, fp.y))
	pontos_nascer.append(no.get_meta("frente"))
	# dentro: pontos perto dos cantos (puxados para o centro), longe da porta
	var cantos: Array = []
	for i in poly.size():
		if i != porta_i and (i + 1) % poly.size() != porta_i:
			cantos.append(c.lerp(poly[i], 0.62))
	if cantos.is_empty():
		cantos.append(c)
	if mansao:
		_coisas_da_faccao(no, cantos, c)
	else:
		if not no.has_meta("modelo"):  # a ruína do Blender já vem mobiliada
			_moveis(no, cantos, c, loja)
		var k: int = int(nome.trim_prefix("Casa_"))
		if k % 2 == 0:
			var bau := Bau.new()
			bau.name = "Bau_b%d" % k
			bau.facil = k % 4 == 0
			bau.position = _v3(cantos[0])
			no.add_child(bau)
		var it := Item.new()
		it.name = "Item_b%d" % k
		it.tipo = ["comida", "agua", "municao"][k % 3]
		it.quantidade = 12 if it.tipo == "municao" else 1
		it.position = _v3(cantos[cantos.size() - 1].lerp(c, 0.3))
		no.add_child(it)


## Casa de verdade (modelo do Sketchfab com cômodos), virada com a porta para a rua no lugar do contorno do OSM.
## Colisão = malhas do modelo (menos vidro e portas); portas internas tiradas; a da frente vira Porta (2 de 3) ou
## fica arrombada. Não cabe (encosta na rua) -> false e a casa é feita em código.
## Ruína modelada no Blender (tools/blender/ruinas.py) no lote `poly`, frente (+Z do modelo) virada para a rua.
## Escolhe pelo nome, entre os `opcoes` que cabem (área até 1,3x a do lote e sem encostar na rua). false = não coube.
func _ruina(poly: PackedVector2Array, nome: String, opcoes: Array, mansao: bool, loja: bool) -> bool:
	var area: float = absf(_area(poly))
	var cabem: Array = opcoes.filter(func(a: String) -> bool: var t: Vector2 = _tam_ruina(a); return t.x * t.y <= area * 1.05)
	if cabem.is_empty():
		cabem = [opcoes[-1]]  # o menor
	var porta_i: int = _lado_da_rua(poly)
	var fora: Vector2 = _normal_fora(poly, porta_i)
	var c: Vector2 = _centro(poly)
	var ang: float = Vector2(0, 1).angle_to(fora)
	var h: int = absi(hash(nome))
	for k in cabem.size():
		var arq: String = cabem[(h + k) % cabem.size()]
		var tam: Vector2 = _tam_ruina(arq)
		var ret: PackedVector2Array = []
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			ret.append(c + (q * tam * 0.5).rotated(ang))
		if Array(ret).all(func(p: Vector2) -> bool: return not _perto_de_rua(p, 0.5)):
			_poe_ruina(ret, nome, arq, ang, c, mansao, loja)
			return true
	return false


## Celular: o que o jogo põe dentro das construções (baú, item, gaveta, porta, bilhete) e as peças pequenas da rua
## (hidrante, saco de areia, carro) somem de longe; sem isso eram desenhados de qualquer distância, até atrás da parede.
func _alcance_coisas() -> void:
	var q: Dictionary = Config.qualidade()
	var dentro: float = clampf(float(q.detalhe) * 0.9, 18.0, 45.0)
	var fora: float = clampf(float(q.detalhe) * 1.7, 35.0, 120.0)
	for n: Node in get_children():
		var predio: bool = n.has_meta("poly")
		var gs: Array = n.find_children("*", "GeometryInstance3D", true, false)
		if n is GeometryInstance3D:
			gs.append(n)
		for g: GeometryInstance3D in gs:
			if g.visibility_range_end > 0.0 or g is MultiMeshInstance3D or g is GPUParticles3D or g is CPUParticles3D:
				continue
			if not predio and g.get_aabb().size.length() > 7.0:
				continue  # ponte, muro da borda, ônibus
			g.visibility_range_end = fora if (not predio or g.find_parent("Porta_*") != null) else dentro
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Construção da planta nova: modelo, centro e frente vêm do JSON (tools/mapa/cidade_v2.py).
func _poe_modelo(p: Dictionary, nome: String, mansao: bool) -> void:
	var arq: String = p.modelo
	var c := Vector2(p.c[0], p.c[1])
	var ang: float = Vector2(0, 1).angle_to(Vector2(p.frente[0], p.frente[1]))
	var tam: Vector2 = _tam_ruina(arq)
	var ret: PackedVector2Array = []
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		ret.append(c + (q * tam * 0.5).rotated(ang))
	_poe_ruina(ret, nome, arq, ang, c, mansao, not _eh_casa(p))


func _fechado(arq: String) -> bool:
	_tam_ruina(arq)
	return _fechados.get(arq, false)


## O que se desenha de longe (celular): parede de fora, telhado e o que é grande sempre; móvel e acabamento de dentro
## só perto; detalhe pequeno de fora (moldura, placa, caixa d'água, grade) até uma distância média. Só o grande faz
## sombra.
const DENTRO: Array[String] = ["acabamento", "int_", "rev_", "piso", "chao", "forro", "laje", "sofa", "cama", "criado", "mesa",
	"estante", "balcao", "gondola", "checkout", "freezer", "carteira", "colchao", "banco_", "altar", "cruz_fundo", "quadro", "tv",
	"geladeira", "fogao", "pia", "vaso", "banheira", "berco", "escrivaninha", "despensa", "abajur", "tapete", "guarda_roupa",
	"armario", "poltrona", "bag", "maca", "carrinho", "caixao", "gondola", "divisoria", "cela", "grade_", "arsenal"]
func _alcance(m: Node3D) -> void:
	var q: Dictionary = Config.qualidade()
	for g: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var n: String = String(g.name)
		if n == "dentro" or DENTRO.any(func(p: String) -> bool: return n.begins_with(p)):
			g.visibility_range_end = clampf(float(q.detalhe) * 0.9, 18.0, 45.0)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n == "detalhe" or (n not in ["ext", "longe"] and g.get_aabb().size.length() < 5.0):
			g.visibility_range_end = clampf(float(q.detalhe) * 1.7, 35.0, 120.0)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Celular: as paredes de fora e o grande de fora ("ext" e "longe", tools/blender/ruinas.py agrupa) de todos os prédios
## viram uma malha por material e pedaço de 125 m (poucas chamadas de desenho para a cidade inteira); no prédio ficam só
## o detalhe, o de dentro e os móveis, que somem de longe. A colisão é de outros nós ("-colonly") e não muda.
var _juntas_longe: Dictionary = {}  # "material|pedaço" -> [SurfaceTool, Material]


func _junta_longe(no: Node3D, m: Node3D) -> void:
	if Rede.servidor_sem_tela:
		return
	var c: Vector3 = no.position + m.position
	var pedaco: String = "%d|%d" % [floori(c.x / PEDACO_MALHA), floori(c.z / PEDACO_MALHA)]
	var centro := Vector3((floori(c.x / PEDACO_MALHA) + 0.5) * PEDACO_MALHA, 0, (floori(c.z / PEDACO_MALHA) + 0.5) * PEDACO_MALHA)
	var caixa := AABB()
	var cor := Color(0.36, 0.34, 0.32)
	for nome: String in ["ext", "longe"]:
		var mi := m.get_node_or_null(nome) as MeshInstance3D
		if mi == null or mi.mesh == null or mi.get_child_count() > 0:
			continue
		var t: Transform3D = Transform3D(Basis(), -centro) * no.transform * m.transform * mi.transform  # relativo ao pedaço
		var a: AABB = t * mi.get_aabb()
		caixa = a if caixa.size == Vector3.ZERO else caixa.merge(a)
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(s)
			if nome == "ext" and s == 0 and mat is BaseMaterial3D:
				cor = (mat as BaseMaterial3D).albedo_color * 0.3  # 07/11: mais escura (0,42 brilhava na névoa: "prédio fantasma")
			var chave: String = "%d|%s" % [mat.get_instance_id(), pedaco]
			if not _juntas_longe.has(chave):
				_juntas_longe[chave] = [SurfaceTool.new(), mat, centro]
			(_juntas_longe[chave][0] as SurfaceTool).append_from(mi.mesh, s, t)
		mi.free()
	if caixa.size != Vector3.ZERO:
		_massinha(pedaco, centro, caixa, cor)


## LOD de longe (06/11, campanha anti-lag; dono: "longe você vê uma casa com bloco de massinha"): cada prédio vira uma
## caixa da cor dele, todas do pedaço numa malha só. Perto = casa inteira; meio = casca de fora (Longe_*); longe = isto.
var _massas: Dictionary = {}  # pedaço -> [SurfaceTool, centro]


func _massinha(pedaco: String, centro: Vector3, a: AABB, cor: Color) -> void:
	if not _massas.has(pedaco):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_massas[pedaco] = [st, centro]
	var st: SurfaceTool = _massas[pedaco][0]
	var bm := BoxMesh.new()
	bm.size = a.size * Vector3(0.92, 0.96, 0.92)  # a caixa pegava marquise e escada de incêndio: ficava maior que o prédio
	var arr: Array = bm.get_mesh_arrays()
	var cores := PackedColorArray()
	cores.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	cores.fill(cor)
	arr[Mesh.ARRAY_COLOR] = cores
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.append_from(am, 0, Transform3D(Basis(), a.get_center()))


## Raid: lê os pontos marcados no modelo (zumbi_k, zumbi_arm_k, bau_k), põe baús de loot raro e viaturas na frente.
## Raids da planta nova: modelo -> [nome do nó, título do aviso, tipo dos zumbis ("" = qualquer)]
const RAIDS: Dictionary = {"delegacia": ["Delegacia", "DELEGACIA", "zumbi_policial"], "hospital": ["Hospital", "HOSPITAL MUNICIPAL", ""],
	"mercado": ["Mercado", "OS CORVOS", "corvo"], "igreja": ["Igreja", "IGREJA MATRIZ", ""]}


## Zumbis por raid nova (celular: a cidade nasce com muitos; a delegacia fica com todos os dela)
const RAID_ZUMBIS: Dictionary = {"HOSPITAL MUNICIPAL": 12, "OS CORVOS": 5, "IGREJA MATRIZ": 4}


func _monta_raid(no: Node3D, titulo: String, tipo: String = "zumbi_policial") -> void:
	var m: Node3D = no.get_child(0)
	var cabe: int = RAID_ZUMBIS.get(titulo, 99)
	# 07/11: era no.global_position (o nó fica na origem; quem anda é o modelo m): os 4 raids marcavam o mesmo lugar
	raids.append({"nome": titulo, "pos": m.global_position if m.is_inside_tree() else ORIGEM + no.position + m.position})
	for e: Node in m.get_children():
		var n: String = e.name
		if not e is Node3D or e is MeshInstance3D:
			continue
		var p: Vector3 = ORIGEM + m.transform * (e as Node3D).position
		if n.begins_with("zumbi_") and cabe > 0:
			cabe -= 1
			pontos_raid.append({"pos": p + Vector3(0, 0.1 + no.position.y, 0), "armado": n.begins_with("zumbi_arm_") or tipo == "corvo", "tipo": tipo})
		elif n.begins_with("bau_"):
			var bau := Bau.new()
			bau.name = "Bau_raid_%s" % n.trim_prefix("bau_")
			bau.raid = true
			bau.position = m.transform * (e as Node3D).position
			no.add_child(bau)
	if titulo == "OS CORVOS" and no.has_meta("frente"):
		pontos_nascer.erase(no.get_meta("frente"))  # ninguém nasce na porta dos saqueadores
	if not Rede.servidor_sem_tela:
		_medo(no, m, titulo)
	if titulo != "DELEGACIA":
		return
	var frente: Vector3 = no.get_meta("frente") - ORIGEM
	for k in 2:  # viaturas largadas na frente
		var v: Node3D = _veiculo("carro_r1", Color(0.08, 0.08, 0.1))
		v.position = frente + Vector3(-4.0 + k * 7.0, -0.1, k * 1.5)
		v.rotation.y = m.rotation.y + PI * 0.5 + _rng.randf_range(-0.4, 0.4)


## 06/11 terror: igreja com velas acesas no chão (alguém rezou aqui até o fim) e hospital no escuro com uma
## lâmpada fria que falha. As luzes entram no grupo "treme" (PostesPiscam faz piscar).
func _medo(no: Node3D, m: Node3D, titulo: String) -> void:
	if titulo == "OS CORVOS":  # acampamento dos saqueadores: fogueira na frente e o aviso pichado
		var fr: Vector3 = no.get_meta("frente") - ORIGEM if no.has_meta("frente") else no.position
		var f := Fogo.new()
		f.tamanho = 0.6
		f.position = fr + Vector3(3.5, 0.06, 0)
		add_child(f)
		var pich := Label3D.new()
		pich.text = "OS CORVOS\nSAQUEADOR ATIRA"
		pich.modulate = Color(0.75, 0.08, 0.06)
		pich.font_size = 90
		pich.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		pich.position = fr + Vector3(0, 1.6, 0)
		pich.visibility_range_end = 90.0
		add_child(pich)
		return
	if titulo != "IGREJA MATRIZ" and titulo != "HOSPITAL MUNICIPAL":
		return
	# ponto de referência do modelo: base do altar (igreja) ou o chão (hospital), corpos "-col" do Blender
	var ref: Node3D = m.get_node_or_null("altar_base_c" if titulo == "IGREJA MATRIZ" else "chao_c")
	if ref == null:
		return
	var meio: Vector3 = ref.position
	var luz := OmniLight3D.new()
	luz.shadow_enabled = false
	luz.add_to_group("treme")
	if titulo == "HOSPITAL MUNICIPAL":
		luz.light_color = Color(0.75, 0.9, 1.0)
		luz.omni_range = 9.0
		luz.light_energy = 1.6
		luz.set_meta("jeito", "fria")
		luz.position = meio + Vector3(0, 2.6, 0)
		m.add_child(luz)
		return
	luz.light_color = Color(1.0, 0.62, 0.3)
	luz.omni_range = 11.0
	luz.light_energy = 2.6
	luz.set_meta("jeito", "vela")
	var r := RandomNumberGenerator.new()
	r.seed = 6611
	var vela := CylinderMesh.new()
	vela.top_radius = 0.025
	vela.bottom_radius = 0.03
	vela.height = 0.22
	vela.radial_segments = 6
	vela.rings = 0
	var cera := StandardMaterial3D.new()
	cera.albedo_color = Color(0.86, 0.82, 0.7)
	vela.material = cera
	var chama := SphereMesh.new()
	chama.radius = 0.018
	chama.height = 0.05
	chama.radial_segments = 4
	chama.rings = 2
	var fogo := StandardMaterial3D.new()
	fogo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fogo.albedo_color = Color(1.0, 0.75, 0.35)
	chama.material = fogo
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = vela
	mm.instance_count = 24
	var mf := MultiMesh.new()
	mf.transform_format = MultiMesh.TRANSFORM_3D
	mf.mesh = chama
	mf.instance_count = 24
	# base do altar: 6 x 3 m, 0,5 m de altura; a frente dela olha para a porta (basis do corpo)
	var bz: Vector3 = ref.basis.z.normalized()
	var bx: Vector3 = ref.basis.x.normalized()
	for k in 24:
		var q: Vector3
		if k < 14:  # em cima da base, na frente da mesa do altar
			q = meio + bx * r.randf_range(-2.7, 2.7) + bz * r.randf_range(0.7, 1.4) + Vector3(0, 0.36, 0)
		else:  # no chão na frente do altar, como num velório
			q = meio + bx * r.randf_range(-2.5, 2.5) + bz * r.randf_range(1.8, 3.5) + Vector3(0, -0.14, 0)
		var esc: float = r.randf_range(0.6, 1.4)
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(1, esc, 1)), q))
		mf.set_instance_transform(k, Transform3D(Basis(), q + Vector3(0, 0.11 * esc + 0.03, 0)))
	for x: MultiMesh in [mm, mf]:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = x
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 60.0
		m.add_child(mi)
	luz.position = meio + bz * 2.0 + Vector3(0, 1.2, 0)
	m.add_child(luz)


func _tam_ruina(arq: String) -> Vector2:
	if not _infos.has(arq):
		var m: Node3D = (load(RUINAS % arq) as PackedScene).instantiate()
		_fechados[arq] = m.has_node("fechado")
		var cx := AABB()
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			if mi.name.begins_with("ext"):
				var a: AABB = mi.transform * mi.get_aabb()
				cx = a if cx.size == Vector3.ZERO else cx.merge(a)
		m.free()
		_infos[arq] = Vector2(cx.size.x, cx.size.z)
	return _infos[arq]


func _poe_ruina(ret: PackedVector2Array, nome: String, arq: String, ang: float, c: Vector2, mansao: bool, loja: bool) -> void:
	var no := Node3D.new()
	no.name = nome
	add_child(no)
	no.set_meta("poly", ret)
	no.set_meta("modelo", arq)
	no.add_to_group("casas")
	if mansao:
		no.set_meta("dominavel", true)
	var m: Node3D = (load(RUINAS % arq) as PackedScene).instantiate()
	m.rotation.y = -ang  # no plano o ângulo é anti-horário em (x, z); em 3D o giro em Y é ao contrário
	m.position = _v3(c)
	no.add_child(m)
	var h: float = 0.0
	for q: Vector2 in ret:  # no morro: piso no canto mais alto (o barraco tem alicerce para baixo)
		h = maxf(h, altura(q))
	if h > 0.05:
		no.position.y = h
	if ResourceLoader.exists(CABANA % [arq, "ext"]) and not Rede.servidor_sem_tela:  # 27/12: por fora é cabana de toras
		for parte: String in ["ext", "longe"]:
			var mi := m.get_node(parte) as MeshInstance3D
			mi.mesh = load(CABANA % [arq, parte])
			mi.transform = Transform3D.IDENTITY
	_pinta(m, [Color(0.82, 0.8, 0.76), Color(0.7, 0.74, 0.72), Color(0.8, 0.7, 0.62), Color(0.72, 0.72, 0.76)][absi(hash(nome)) % 4])
	if arq.begins_with("galpao"):  # parede e telhado de chapa ondulada enferrujada (era cor lisa)
		for parte: String in ["ext", "longe"]:
			var mi := m.get_node(parte) as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, _mat("chapa", 0.3, Color(1.0, 0.97, 0.92) if parte == "ext" else Color(0.72, 0.62, 0.54)))
	_alcance(m)
	if arq.begins_with("sobrado_"):  # laje plana (sem telha de fibrocimento): dá para andar no teto (tábuas e escada)
		var ext := m.get_node_or_null("ext") as MeshInstance3D
		var longe := m.get_node_or_null("longe") as MeshInstance3D
		var plano: bool = ext != null and longe != null
		if longe:
			for k in longe.mesh.get_surface_count():
				var mm: Material = longe.mesh.surface_get_material(k)
				plano = plano and not (mm and mm.resource_name == "telhado")
		if plano:
			no.set_meta("teto", (ext.transform * ext.get_aabb()).end.y + 0.6)  # em cima da mureta de 0,6 m
	_junta_longe(no, m)
	var marca: Node3D = m.get_node_or_null("porta")
	if marca and absi(hash(nome)) % 3 != 0:  # 1 em 3 com a porta arrombada
		var porta := Porta.new()
		porta.name = "Porta_" + nome
		porta.largura = 1.2
		porta.position = m.transform * marca.position
		porta.rotation.y = m.rotation.y
		no.add_child(porta)
	var fechado: bool = m.has_node("fechado")
	if fechado:
		no.remove_from_group("casas")
	if not RAIDS.has(arq) and not fechado:  # a raid tem o recheio dela (marcado no modelo)
		_recheio(no, ret, _lado_da_rua(ret), mansao, loja)
	else:
		var a: Vector2 = ret[_lado_da_rua(ret)]
		var b2: Vector2 = ret[(_lado_da_rua(ret) + 1) % ret.size()]
		var fora: Vector2 = _normal_fora(ret, _lado_da_rua(ret))
		var fp: Vector2 = (a + b2) * 0.5 + fora * 6.0
		no.set_meta("frente", ORIGEM + Vector3(fp.x, altura(fp) + 0.1, fp.y))


## Troca os materiais do modelo do Blender pelas texturas do jogo (tinta: parede e madeira; lataria: cor do carro).
func _pinta(m: Node3D, tinta: Color, lataria: Color = Color(0.4, 0.15, 0.12)) -> void:
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mm: Material = mi.mesh.surface_get_material(s)
			var n: String = mm.resource_name if mm else ""
			if n.begins_with("pronto_"):
				continue  # modelo pronto (tools/blender/casa_pronta.py): fica a textura dele
			mi.set_surface_override_material(s, _cor(lataria, 0.45) if n == "lataria" else _mat_ruina(n, tinta))


## Textura do jogo para o material do Blender (só o nome vem do modelo).
const TECIDOS: Dictionary = {"tecido_verde": Color(0.36, 0.45, 0.32), "tecido_vinho": Color(0.55, 0.2, 0.22),
	"tecido_mostarda": Color(0.8, 0.62, 0.25), "tecido_azul": Color(0.28, 0.36, 0.55), "tecido_cinza": Color(0.55, 0.55, 0.57),
	"crianca_rosa": Color(0.9, 0.58, 0.68), "crianca_azul": Color(0.5, 0.68, 0.9)}
const CORES_CIDADE: Dictionary = {"reboco_rosa": Color(0.86, 0.6, 0.6), "reboco_verde": Color(0.62, 0.76, 0.6),
	"reboco_laranja": Color(0.9, 0.66, 0.42), "reboco_azul": Color(0.58, 0.68, 0.82), "reboco_amarelo": Color(0.92, 0.84, 0.52),
	"reboco_creme": Color(0.92, 0.88, 0.76), "reboco_lilas": Color(0.72, 0.65, 0.8),
	"placa_vermelha": Color(0.62, 0.1, 0.08), "placa_azul": Color(0.1, 0.24, 0.55), "placa_amarela": Color(0.85, 0.68, 0.1),
	"placa_verde": Color(0.1, 0.45, 0.22), "placa_branca": Color(0.8, 0.8, 0.77), "placa_laranja": Color(0.85, 0.42, 0.1),
	"placa_preta": Color(0.07, 0.07, 0.07), "placa_rosa": Color(0.8, 0.38, 0.55), "letra_branca": Color(0.92, 0.92, 0.9),
	"letra_preta": Color(0.05, 0.05, 0.05), "letra_vermelha": Color(0.72, 0.05, 0.05), "letra_amarela": Color(0.95, 0.78, 0.1),
	"tinta_preta": Color(0.03, 0.03, 0.03), "tinta_vermelha": Color(0.45, 0.03, 0.03),
	# por dentro (31/10, dono: "dentro tem que ter piso, cerâmica e cores, não só tijolo")
	"pintura_creme": Color(0.98, 0.93, 0.8), "pintura_verde": Color(0.78, 0.92, 0.8), "pintura_azul": Color(0.76, 0.86, 0.97),
	"pintura_rosa": Color(0.98, 0.83, 0.83), "pintura_amarela": Color(1.0, 0.92, 0.62), "pintura_branca": Color(0.97, 0.97, 0.95),
	"barra_verde": Color(0.42, 0.6, 0.48), "barra_azul": Color(0.38, 0.5, 0.68), "barra_vinho": Color(0.58, 0.28, 0.28),
	"ceramica_bege": Color(0.95, 0.86, 0.7), "ceramica_cinza": Color(0.8, 0.8, 0.8), "ceramica_vermelha": Color(0.78, 0.35, 0.28)}
## Casa que pegou fogo (ainda arde: coluna de fumaça; refúgio não usa).
static func queimada(modelo: String) -> bool:
	return modelo in ["casa_r4", "casa_r6"] or modelo.begins_with("casa_us_q")


## Cores da casa americana (tinta por cima das texturas claras).
const CORES_US: Dictionary = {
	# 13/11 (bairro de Los Angeles): as paredes "siding_*" viram reboco (estuque) pintado em tons de LA, gastos de sol
	"siding_branco": Color(0.93, 0.91, 0.86), "siding_azul": Color(0.66, 0.78, 0.82), "siding_amarelo": Color(0.96, 0.86, 0.62),
	"siding_cinza": Color(0.78, 0.76, 0.72), "siding_verde": Color(0.7, 0.82, 0.7), "siding_bege": Color(0.92, 0.8, 0.66),
	"siding_vermelho": Color(0.9, 0.66, 0.6),
	"shingle_cinza": Color(0.62, 0.62, 0.63), "shingle_marrom": Color(0.6, 0.45, 0.36), "shingle_preto": Color(0.36, 0.36, 0.38),
	"shingle_verde": Color(0.42, 0.52, 0.44),
	"carpete_bege": Color(0.92, 0.85, 0.74), "carpete_cinza": Color(0.72, 0.72, 0.72), "carpete_azul": Color(0.5, 0.6, 0.75),
	"carpete_vinho": Color(0.62, 0.3, 0.3),
	"shutter_preto": Color(0.1, 0.1, 0.1), "shutter_verde": Color(0.15, 0.3, 0.2), "shutter_azul": Color(0.15, 0.22, 0.4),
	"shutter_vinho": Color(0.4, 0.12, 0.12),
}


## Revestimento de dentro de casa: mais claro que o de fora (27/12: só pega luz ambiente e de dia ficava quase preto).
const DE_DENTRO: Array[String] = ["papel_", "pintura_", "lambri", "azulejo", "forro", "linoleo", "carpete_", "piso_", "ceramica_", "parede"]


func _mat_ruina(n: String, tinta: Color) -> Material:
	if DE_DENTRO.any(func(p: String) -> bool: return n.begins_with(p)):
		var chave: String = "dentro_%s_%s" % [n, tinta]
		if not _mats.has(chave):
			var m: Material = _mat_nome(n, tinta).duplicate()
			if m is StandardMaterial3D:
				var c: Color = m.albedo_color
				m.albedo_color = Color(c.r * 2.1, c.g * 2.0, c.b * 1.85, c.a)
			_mats[chave] = m
		return _mats[chave]
	return _mat_nome(n, tinta)


func _mat_nome(n: String, tinta: Color) -> Material:
	match n:
		"parede": return _mat("reboco", 0.3, tinta, true)
		"tijolo": return _mat("tijolo", 0.4, Color(0.8, 0.74, 0.7), true)
		"madeira": return _mat("madeira", 0.35, tinta * 0.9, true)
		"tabua": return _mat("madeira", 0.5, Color(0.6, 0.5, 0.4), true)
		"telhado": return _mat("telhado", 0.5, Color(0.7, 0.68, 0.66), true)
		"queimado": return _mat("concreto", 0.4, Color(0.14, 0.12, 0.11), true)
		"metal": return _cor(Color(0.3, 0.29, 0.27), 0.6)
		"pano": return _mat("reboco", 0.8, Color(0.4, 0.36, 0.33), true)  # estofado sujo
		"branco": return _cor(Color(0.7, 0.69, 0.64), 0.5)
		"papelao": return _cor(Color(0.5, 0.4, 0.28))
		"vidro": return _cor(Color(0.05, 0.06, 0.07), 0.15)
		"pneu": return _cor(Color(0.04, 0.04, 0.04))
		"ferrugem": return _mat("concreto", 0.6, Color(0.5, 0.28, 0.14), true)
		"azulejo": return _mat("azulejo", 1.2, Color(0.95, 0.95, 0.93), true)
		# casa de verdade (31/10): revestimentos por dentro, pisos, forro, fachadas, batente, vidro e telha
		"papel_1", "papel_2", "papel_3": return _mat(n, 0.6, Color(1, 1, 1).lerp(tinta, 0.35), true)
		"lambri": return _mat("lambri", 0.7, Color(0.9, 0.85, 0.8), true)
		"piso_tabua": return _mat("piso_tabua", 0.45, Color(0.9, 0.86, 0.8), true)
		"piso_ladrilho": return _mat("piso_ladrilho", 0.7, Color(0.95, 0.93, 0.9), true)
		"forro": return _mat("forro", 0.5, Color(0.95, 0.94, 0.9), true)
		"fachada_amarela", "fachada_azul", "fachada_tijolo", "fachada_madeira", "fachada_vermelha": return _mat(n, 0.35, Color(0.92, 0.9, 0.88), true)
		"batente": return _mat("madeira", 0.6, Color(0.92, 0.9, 0.85), true)
		"telha": return _mat("telhado", 0.5, Color(0.9, 0.55, 0.42), true)
		# casa americana (RAVEN CREEK, 05/11): texturas de tools/texturas/gera_americanas.py, cor pela tinta
		"siding_branco", "siding_azul", "siding_amarelo", "siding_cinza", "siding_verde", "siding_bege", "siding_vermelho":
			return _mat("reboco", 0.45, CORES_US[n], true)
		"shingle_cinza", "shingle_marrom", "shingle_preto", "shingle_verde": return _mat("shingle", 0.7, CORES_US[n], true)
		"carpete_bege", "carpete_cinza", "carpete_azul", "carpete_vinho": return _mat("carpete", 0.6, CORES_US[n], true)
		"linoleo": return _mat("linoleo", 0.85, Color(0.95, 0.93, 0.9), true)
		"garagem": return _mat("garagem", 0.45, Color(0.92, 0.92, 0.9), true)
		"fundacao": return _mat("concreto", 0.5, Color(0.62, 0.62, 0.6), true)
		"deck": return _mat("madeira", 0.5, Color(0.62, 0.5, 0.38), true)
		"shutter_preto", "shutter_verde", "shutter_azul", "shutter_vinho": return _cor(CORES_US[n], 0.6)
		"vidro_janela": return _vidro_janela()
		"militar": return _mat("concreto", 0.5, Color(0.42, 0.46, 0.3), true)
		"lona": return _mat("reboco", 0.7, Color(0.62, 0.6, 0.45), true)
		"areia": return _mat("reboco", 0.6, Color(0.8, 0.72, 0.52), true)
		"vermelho": return _cor(Color(0.62, 0.1, 0.08), 0.5)
		"lata": return _cor(Color(0.55, 0.55, 0.57), 0.4)
		"tapete": return _mat("reboco", 0.8, Color(0.5, 0.2, 0.16), true)
		"quadro": return _cor(Color(0.3, 0.33, 0.36), 0.5)
		# cidade nova (tools/blender/cidade.py): reboco pintado, tijolo cru, caixa d'água, porta de aço, placas e letras
		"tijolo_cru": return _mat("tijolo", 0.4, Color(1.0, 0.8, 0.66), true)
		"fibra_azul": return _cor(Color(0.13, 0.3, 0.55), 0.5)
		"aco": return _cor(Color(0.48, 0.49, 0.48), 0.45)
		"grade": return _cor(Color(0.09, 0.09, 0.09), 0.6)
		"piso_igreja": return _mat("piso_ladrilho", 0.5, Color(0.85, 0.72, 0.62), true)
		"terra": return _mat("terra", 0.25, Color(1, 1, 1), true)
		"faixa": return _cor(Color(0.88, 0.88, 0.85))
		"casca": return _mat("madeira", 0.6, Color(0.42, 0.36, 0.3), true)
		"folha": return _mat("grama", 0.5, Color(0.5, 0.8, 0.4), true)
		"folha_palmeira": return _mat("grama", 0.8, Color(0.55, 0.85, 0.4), true)
		"pintura_creme", "pintura_verde", "pintura_azul", "pintura_rosa", "pintura_amarela", "pintura_branca", "barra_verde", "barra_azul", "barra_vinho":
			return _mat("reboco", 0.6, CORES_CIDADE[n], true)
		"ceramica_bege", "ceramica_cinza", "ceramica_vermelha": return _mat("ceramica", 0.8, CORES_CIDADE[n], true)
	if CORES_CIDADE.has(n):
		return _mat("reboco", 0.3, CORES_CIDADE[n], true) if n.begins_with("reboco") else _cor(CORES_CIDADE[n], 0.55)
	if TECIDOS.has(n):  # sofá, poltrona, quarto de criança: tecido sujo com a cor sorteada no Blender
		return _mat("reboco", 0.8, TECIDOS[n], true)
	return _mat("concreto", 0.4, Color(0.7, 0.68, 0.64), true)

func _coisas_da_faccao(no: Node3D, cantos: Array, c: Vector2) -> void:
	var pega := func(k: int) -> Vector3: return _v3(cantos[k % cantos.size()].lerp(c, 0.15 * (k / cantos.size())))
	var bf := Bau.new()
	bf.name = "BauFac"
	bf.de_faccao = true
	bf.position = pega.call(0)
	no.add_child(bf)
	var cama := StaticBody3D.new()
	cama.name = "Cama"
	cama.position = pega.call(1)
	cama.add_to_group("camas")
	no.add_child(cama)
	_peca(cama, Vector3(0, 0.25, 0), Vector3(1.6, 0.5, 2.1), _mat("madeira", 0.6, Color(0.5, 0.36, 0.26)))
	_peca(cama, Vector3(0, 0.56, 0.05), Vector3(1.5, 0.14, 1.9), _cor(Color(0.78, 0.76, 0.7)))
	_peca(cama, Vector3(0, 0.64, 0.5), Vector3(1.5, 0.08, 0.9), _cor(Color(0.42, 0.2, 0.18)))
	_peca(cama, Vector3(0, 0.7, -0.8), Vector3(1.2, 0.12, 0.3), _cor(Color(0.9, 0.88, 0.84)))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 0.6, 2.1)
	cs.shape = bs
	cs.position.y = 0.3
	cama.add_child(cs)
	var banc := Bancada.new()
	banc.name = "BancadaFac"
	banc.position = pega.call(2)
	no.add_child(banc)
	var loja := Lojista.new()
	loja.name = "LojaFac"
	loja.so_balcao = true
	loja.position = pega.call(3)
	no.add_child(loja)


# móveis de um de quatro jeitos (sala, quarto, cozinha, depósito); loja: prateleiras e balcão
# parede interna paralela à fachada da porta, passando pelo centro, com um vão fora do meio (o centro tem móvel);
# anda de 0,5 em 0,5 m e junta os trechos dentro do contorno em paredes inteiras
func _divisoria(no: Node3D, poly: PackedVector2Array, c: Vector2, porta_i: int, alt: float, m: Material) -> void:
	var d: Vector2 = (poly[(porta_i + 1) % poly.size()] - poly[porta_i]).normalized()
	var ini: int = 999
	for k in range(-60, 61):
		var p: Vector2 = c + d * (k * 0.5)
		var ok: bool = k < 60 and (k < 4 or k > 7) and Geometry2D.is_point_in_polygon(p, poly) and not _perto_da_borda(p, poly, 0.15)
		if ok and ini == 999:
			ini = k
		elif not ok and ini != 999:
			if k - 1 > ini:
				_parede(no, c + d * (ini * 0.5 - 0.3), c + d * ((k - 1) * 0.5 + 0.3), 0.0, alt, m)
			ini = 999


func _perto_da_borda(p: Vector2, poly: PackedVector2Array, dist: float) -> bool:
	for i in poly.size():
		if Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()]).distance_to(p) < dist:
			return true
	return false


func _vidro_janela() -> Material:
	if not _mats.has("vidro"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.37, 0.42)  # 07/11: era quase preto e metálico; no GL Compatibility (sem reflexo) virava buraco preto
		m.metallic = 0.1
		m.roughness = 0.2
		m.emission_enabled = true  # reflexo do céu fingido: um brilho fraco e frio
		m.emission = Color(0.07, 0.09, 0.11)
		_mats["vidro"] = m
	return _mats["vidro"]


func _moveis(no: Node3D, cantos: Array, c: Vector2, loja: bool) -> void:
	var mad := _mat("madeira", 0.6, Color(0.55, 0.42, 0.3))
	if loja:
		for k in mini(3, cantos.size()):
			var p: Vector2 = cantos[k].lerp(c, 0.25)
			_bloco(no, _v3(p) + Vector3(0, 0.9, 0), Vector3(0.6, 1.8, 2.4), _cor(Color(0.45, 0.45, 0.47)))
		_bloco(no, _v3(c) + Vector3(0, 0.5, 0), Vector3(2.2, 1.0, 0.7), mad)
		return
	var jeito: int = _rng.randi() % 4
	var p0: Vector3 = _v3(cantos[0].lerp(c, 0.2))
	var p1: Vector3 = _v3(cantos[min(1, cantos.size() - 1)].lerp(c, 0.25))
	match jeito:
		0:  # sala: sofá, mesinha, estante tombada
			_bloco(no, p1 + Vector3(0, 0.4, 0), Vector3(2.0, 0.8, 0.9), _cor(Color(0.3, 0.32, 0.36)))
			_bloco(no, _v3(c) + Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 0.6), mad)
			var e := _peca(no, _v3(c.lerp(cantos[0], 0.4)) + Vector3(0, 0.2, 0), Vector3(1.8, 0.4, 0.4), mad)
			e.rotation_degrees.y = _rng.randf_range(0, 180)
		1:  # quarto: cama de solteiro e guarda-roupa
			_bloco(no, p1 + Vector3(0, 0.3, 0), Vector3(1.0, 0.6, 2.0), _cor(Color(0.62, 0.6, 0.55)))
			_bloco(no, p0 + Vector3(0, 0.95, 0), Vector3(1.2, 1.9, 0.6), mad)
		2:  # cozinha: balcão, geladeira, mesa
			_bloco(no, p1 + Vector3(0, 0.45, 0), Vector3(2.2, 0.9, 0.6), _cor(Color(0.75, 0.73, 0.68)))
			_bloco(no, p0 + Vector3(0, 0.9, 0), Vector3(0.8, 1.8, 0.7), _cor(Color(0.85, 0.85, 0.82)))
			_bloco(no, _v3(c) + Vector3(0, 0.38, 0), Vector3(1.2, 0.08, 0.8), mad)
		_:  # depósito: caixas empilhadas
			for k in 4:
				_bloco(no, p1 + Vector3(_rng.randf_range(-0.8, 0.8), 0.3 + (k / 2) * 0.6, _rng.randf_range(-0.6, 0.6)), Vector3(0.6, 0.6, 0.6), mad)
	_mancha(no, _v3(c.lerp(cantos[0], 0.5)))


func _parede(no: Node3D, a: Vector2, b: Vector2, y0: float, y1: float, m: Material) -> void:
	var d: Vector2 = b - a
	var corpo := StaticBody3D.new()
	corpo.position = Vector3((a.x + b.x) * 0.5, (y0 + y1) * 0.5, (a.y + b.y) * 0.5)
	corpo.rotation.y = -atan2(d.y, d.x)
	no.add_child(corpo)
	_caixa(corpo, Vector3(d.length() + 0.2, y1 - y0, 0.2), m)


# parede com o vão da porta no meio (porta de verdade em 2 de cada 3) e a verga em cima
func _parede_com_porta(no: Node3D, a: Vector2, b: Vector2, alt: float, m: Material, nome: String) -> void:
	var d: Vector2 = (b - a).normalized()
	var L: float = a.distance_to(b)
	var v0: float = L * 0.5 - Porta.LARGURA * 0.5
	var v1: float = L * 0.5 + Porta.LARGURA * 0.5
	if L < Porta.LARGURA + 0.6:
		_parede(no, a, b, 0.0, alt, m)
		return
	_parede(no, a, a + d * v0, 0.0, alt, m)
	_parede(no, a + d * v1, b, 0.0, alt, m)
	_parede(no, a + d * v0, a + d * v1, Porta.ALTURA, alt, m)
	if hash(nome) % 3 != 0:
		var porta := Porta.new()
		porta.name = "Porta_" + nome
		porta.position = Vector3((a + d * v0).x, 0, (a + d * v0).y)
		porta.rotation.y = -atan2(d.y, d.x)
		no.add_child(porta)


# janelas pela fachada a cada ~3 m, no meio de cada andar; 1 em 3 tapada com tábuas
func _janelas(no: Node3D, a: Vector2, b: Vector2, c: Vector2, alt: float, com_porta: bool) -> void:
	if Rede.servidor_sem_tela:
		return  # só enfeite: o servidor não vê
	var d: Vector2 = b - a
	var L: float = d.length()
	var n: int = int(L / 3.0)
	if n < 1:
		return
	var fora := Vector2(d.y, -d.x).normalized()
	if fora.dot((a + b) * 0.5 - c) < 0.0:
		fora = -fora
	for andar in int(alt / PAREDE):
		for k in n:
			var t: float = (k + 0.5) / n
			if com_porta and andar == 0 and absf(t - 0.5) < 0.2:
				continue
			var p: Vector2 = a + d * t + fora * 0.12
			var y: float = andar * PAREDE + 1.6
			var rot: float = atan2(fora.x, fora.y)
			var j := MeshInstance3D.new()
			j.mesh = _janela
			# vidro reflete o céu; 1 em 4 quebrada (só o buraco escuro)
			j.material_override = _cor(Color(0.06, 0.07, 0.08)) if _rng.randf() < 0.25 else _vidro()
			j.position = Vector3(p.x, y, p.y)
			j.rotation.y = rot
			no.add_child(j)
			# moldura, travessa e peitoril
			var f := Vector3(fora.x, 0, fora.y) * 0.03
			var pv := Vector3(p.x, y, p.y) + f
			var lado := Vector3(-fora.y, 0, fora.x)
			var mold := _cor(Color(0.86, 0.85, 0.8), 0.7)
			for peca: Array in [[Vector3(0, 0.63, 0), Vector3(1.3, 0.09, 0.08)], [Vector3(0, -0.66, 0) + f * 2.0, Vector3(1.4, 0.08, 0.2)], [lado * 0.6, Vector3(0.09, 1.3, 0.08)], [-lado * 0.6, Vector3(0.09, 1.3, 0.08)], [Vector3.ZERO, Vector3(1.1, 0.05, 0.05)], [Vector3.ZERO, Vector3(0.05, 1.2, 0.05)]]:
				var pc := _peca(no, pv + peca[0], peca[1], mold)
				pc.rotation.y = rot
				pc.visibility_range_end = Config.qualidade().detalhe
			if _rng.randf() < 0.33:
				for t2 in 3:
					var tb := _peca(no, Vector3(p.x, andar * PAREDE + 1.25 + t2 * 0.35, p.y) + Vector3(fora.x, 0, fora.y) * 0.03, Vector3(1.3, 0.18, 0.04), _mat("madeira", 1.0, Color(0.6, 0.5, 0.4)))
					tb.rotation = Vector3(0, atan2(fora.x, fora.y), _rng.randf_range(-0.2, 0.2))
					tb.visibility_range_end = Config.qualidade().detalhe


func _piso(no: Node3D, poly: PackedVector2Array, y: float, m: Material, solido: bool = false) -> void:
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
	if tri.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tri.size(), 3):
		var ordem: Array = [0, 2, 1] if _area(poly) > 0 else [0, 1, 2]
		for k in ordem:
			st.add_vertex(Vector3(poly[tri[i + k]].x, y, poly[tri[i + k]].y))
		if solido:  # forro/laje: aparece também de baixo
			for k in [ordem[0], ordem[2], ordem[1]]:
				st.add_vertex(Vector3(poly[tri[i + k]].x, y - 0.02, poly[tri[i + k]].y))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	no.add_child(mi)
	if solido:
		var corpo := StaticBody3D.new()
		var cp := CollisionPolygon3D.new()
		cp.polygon = poly
		cp.depth = 0.2
		cp.rotation_degrees.x = 90.0
		cp.position.y = y
		corpo.add_child(cp)
		no.add_child(corpo)


# telhado de 4 águas: do contorno (com beiral) até um ponto alto no meio
func _telhado(no: Node3D, poly: PackedVector2Array, alt: float, m: Material) -> void:
	var c: Vector2 = _centro(poly)
	var topo := Vector3(c.x, alt + clampf(sqrt(absf(_area(poly))) * 0.28, 1.2, 3.0), c.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in poly.size():
		var a: Vector2 = c + (poly[i] - c) * 1.08
		var b: Vector2 = c + (poly[(i + 1) % poly.size()] - c) * 1.08
		var va := Vector3(a.x, alt, a.y)
		var vb := Vector3(b.x, alt, b.y)
		if _area(poly) > 0:
			st.add_vertex(va)
			st.add_vertex(topo)
			st.add_vertex(vb)
		else:
			st.add_vertex(va)
			st.add_vertex(vb)
			st.add_vertex(topo)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	no.add_child(mi)


# --- rua ---

# carros largados nas ruas (alinhados com a rua, encostados de um lado); 1 em 4 queimado
func _carros() -> void:
	var cores: Array[Color] = [Color(0.45, 0.12, 0.1), Color(0.18, 0.25, 0.38), Color(0.62, 0.6, 0.55), Color(0.22, 0.26, 0.2), Color(0.35, 0.33, 0.3)]
	var n: int = 0
	for r: Array in _espalhados(22, 6.0):
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		n += 1
		var d: Vector2 = (b - a).normalized()
		var p: Vector2 = a.lerp(b, _rng.randf_range(0.3, 0.7)) + Vector2(d.y, -d.x) * float(r[2]) * 0.25 * (1 if _rng.randf() < 0.5 else -1)
		var carro: Node3D = _veiculo(VEICULOS[n % VEICULOS.size()], cores[_rng.randi() % cores.size()])
		carro.name = "Carro_%d" % n
		carro.position = Vector3(p.x, altura(p), p.y)
		carro.rotation.y = atan2(d.x, d.y) + _rng.randf_range(-0.35, 0.35)
		if VEICULOS[n % VEICULOS.size()] == "carro_r1":  # o inteiro dá para dirigir (Carro); o queimado e a van não
			var c := Carro.new()
			c.transform = carro.transform
			carro.name = "Modelo"
			carro.transform = Transform3D()
			add_child(c)
			c.name = "Carro_%d" % n
			c.monta(carro)
		if _rng.randf() < 0.5:
			pontos_zumbi.append(ORIGEM + Vector3(p.x, 0.1, p.y) + Vector3(d.y, 0, -d.x) * 3.0)


const TINTA_VEICULO: Dictionary = {"ferrugem": Color(0.62, 0.55, 0.5), "carcaca": Color(0.62, 0.55, 0.5), "queimado": Color(0.42, 0.36, 0.34)}
var _tintas: Dictionary = {}  # material do arquivo -> cópia tingida


func _veiculo(arq: String, cor: Color) -> Node3D:
	if arq.begins_with("mundo:"):  # carro pronto baixado (normaliza.py): comprimento virado para Z, colisão do tamanho dele
		var nome: String = arq.substr(6)
		var raiz := Node3D.new()
		add_child(raiz)
		var m: Node3D = (load("res://assets/mundo/veiculos/%s/%s.gltf" % [nome, nome]) as PackedScene).instantiate()
		var cx := AABB()
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = mi.transform * mi.get_aabb()
			cx = a if cx.size == Vector3.ZERO else cx.merge(a)
		if cx.size.x > cx.size.z:
			m.rotation.y = PI * 0.5
		if TINTA_VEICULO.has(nome):  # 07/11: a ferrugem do queimado vinha laranja-lava; escurece (material dividido entre as cópias)
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				mi.set_meta("sem_estilo", true)  # 27/12: sucata com a ferrugem de verdade (em cor lisa ficava rosa)
				for k in mi.mesh.get_surface_count():
					var orig: Material = mi.mesh.surface_get_material(k)
					if orig is BaseMaterial3D:
						if not _tintas.has(orig):
							var t: BaseMaterial3D = orig.duplicate()
							t.albedo_color *= TINTA_VEICULO[nome]
							t.metallic = 0.0  # sem reflexo no celular o metal ficava preto
							t.metallic_texture = null
							_tintas[orig] = t
						mi.set_surface_override_material(k, _tintas[orig])
		raiz.add_child(m)
		var corpo := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		var tam := Vector3(minf(cx.size.x, cx.size.z), cx.size.y, maxf(cx.size.x, cx.size.z)) if cx.size != Vector3.ZERO else Vector3(1.8, 1.4, 4.2)
		bx.size = tam * Vector3(0.95, 1.0, 0.95)
		cs.shape = bx
		cs.position.y = tam.y * 0.5
		corpo.add_child(cs)
		raiz.add_child(corpo)
		return raiz
	var v: Node3D = (load(RUINAS % arq) as PackedScene).instantiate()
	add_child(v)
	_pinta(v, Color.WHITE, cor)
	return v


## Rua fechada: ônibus tombado ou carros batidos atravessados, sem passagem (tem que dar a volta).
func _bloqueio(p: Vector2, ang: float, larg: float) -> void:
	var lado := Vector2(cos(ang), sin(ang))
	if _rng.randf() < 0.4:
		var o: Node3D = _veiculo("mundo:onibus", Color.WHITE)  # 07/11 E2b: ônibus pronto (Sketchfab CC BY)
		o.position = _v3(p)
		o.rotation.y = -ang + PI * 0.5
		return
	var n: int = ceili(larg / 2.0)
	for k in n:
		var q: Vector2 = p + lado * ((k - (n - 1) * 0.5) * 2.0)
		var c: Node3D = _veiculo(VEICULOS[(k + 1) % VEICULOS.size()], Color(0.3, 0.3, 0.32).lerp(Color(0.5, 0.2, 0.15), _rng.randf()))
		c.position = _v3(q)
		c.rotation.y = -ang + _rng.randf_range(-0.3, 0.3)


## Fresta entre dois prédios: muros dos dois lados, larga só para passar de lado (Jogador entra esgueirando).
## Zumbi (raio 0,35) não cabe: é rota de fuga.
func _fresta(a: Vector2, b: Vector2, larg: float) -> void:
	var d: Vector2 = b - a
	var lado := Vector2(d.y, -d.x).normalized()
	var meio: Vector2 = (a + b) * 0.5
	var tij := _mat("tijolo", 0.4, Color(0.75, 0.68, 0.64))
	for s in [-1.0, 1.0]:
		var c: Vector2 = meio + lado * s * (larg * 0.5 + 0.15)
		var corpo := StaticBody3D.new()
		corpo.position = Vector3(c.x, FRESTA_ALT * 0.5, c.y)
		corpo.rotation.y = atan2(d.x, d.y)
		add_child(corpo)
		_caixa(corpo, Vector3(0.3, FRESTA_ALT, d.length() + 0.6), tij)
	var f := Area3D.new()
	f.name = "Fresta_%d" % _n_frestas
	_n_frestas += 1
	f.add_to_group("frestas")
	f.collision_layer = 0
	f.collision_mask = 2  # jogadores
	f.position = Vector3(meio.x, 1.0, meio.y)
	f.rotation.y = atan2(d.x, d.y)
	f.set_meta("eixo", Vector3(d.x, 0, d.y).normalized())
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(larg + 0.2, 2.0, d.length() + 1.6)  # pega um pouco antes da boca
	cs.shape = bx
	f.add_child(cs)
	add_child(f)


## Altura do teto (em cima da mureta) das ruínas de teto plano que têm escada de incêndio.
const TETO_MURETA: Dictionary = {"loja_r1": 3.8, "loja_r2": 6.8, "predio_r1": 9.0}


## Telhados ligados (31/10): tábua grossa de um teto ao vizinho da mesma altura (até 8 m de vão), apoiada nas muretas.
## Estreita demais para o zumbi (a malha de navegação não passa nela): rota de fuga por cima.
func _tabuas_telhado() -> void:
	var tetos: Array = get_children().filter(func(n: Node) -> bool: return _teto_de(n) > 0.0)
	var madeira := _mat("madeira", 0.5, Color(0.55, 0.45, 0.35))
	var n: int = 0
	var liga: Dictionary = {}  # teto -> tetos ligados (tábua ou colados na mesma altura)
	for t0: Node in tetos:
		liga[t0] = [t0]
	for i in tetos.size():
		for k in range(i + 1, tetos.size()):
			var a: Node3D = tetos[i]
			var b: Node3D = tetos[k]
			var h: float = _teto_de(a)
			if not is_equal_approx(h, _teto_de(b)):
				continue
			var pa: PackedVector2Array = a.get_meta("poly")
			var pb: PackedVector2Array = b.get_meta("poly")
			var ca: Vector2 = _centro(pa)
			var cb: Vector2 = _centro(pb)
			if ca.distance_to(cb) > 30.0:
				continue
			var sai: Variant = _corta_borda(ca, cb, pa)
			var entra: Variant = _corta_borda(cb, ca, pb)
			if sai == null or entra == null:
				continue
			var vao: float = (sai as Vector2).distance_to(entra)
			if vao < 0.3:  # colados: passa por cima da mureta
				liga[a].append(b)
				liga[b].append(a)
			if vao < 0.3 or vao > 8.0:
				continue
			liga[a].append(b)
			liga[b].append(a)
			var d: Vector2 = (cb - ca).normalized()
			var de: Vector2 = (sai as Vector2) - d * 0.5
			var ate: Vector2 = (entra as Vector2) + d * 0.5
			var t := StaticBody3D.new()
			n += 1
			t.name = "TabuaTeto_%d" % n
			t.position = Vector3((de.x + ate.x) * 0.5, h + a.position.y + 0.04, (de.y + ate.y) * 0.5)
			t.rotation.y = atan2(d.x, d.y) + _rng.randf_range(-0.04, 0.04)
			add_child(t)
			_caixa(t, Vector3(0.45, 0.07, de.distance_to(ate)), madeira)
	# subida (05/11, engenharia reversa Dying Light 2: telhado é o 2º nível da cidade): cada grupo de tetos ligados que
	# não tem escada de incêndio ganha uma escada de metal nos fundos de um dos sobrados
	var visto: Dictionary = {}
	for t0: Node3D in tetos:
		if visto.has(t0):
			continue
		var grupo: Array = []
		var fila: Array = [t0]
		while not fila.is_empty():
			var x: Node3D = fila.pop_back()
			if visto.has(x):
				continue
			visto[x] = true
			grupo.append(x)
			fila.append_array(liga[x])
		if grupo.any(func(g: Node) -> bool: return TETO_MURETA.has(g.get_meta("modelo", ""))):
			continue  # loja/prédio em ruínas: já sobe pela escada de incêndio do modelo
		for g: Node3D in grupo:
			if _escada_fundos(g):
				break


## Altura do teto andável (em cima da mureta) da construção, ou -1.
func _teto_de(n: Node) -> float:
	if n.has_meta("teto"):
		return float(n.get_meta("teto"))
	return float(TETO_MURETA.get(n.get_meta("modelo", ""), -1.0))


## Escada de metal em zigue-zague nos fundos do sobrado até o teto (rampa de colisão em cada lance, patamar em cada
## andar). false se não cabe (outro lote ou rua atrás).
func _escada_fundos(no: Node3D) -> bool:
	var m: Node3D = no.get_child(0)
	var tam: Vector2 = _tam_ruina(String(no.get_meta("modelo")))
	var hw: float = tam.x * 0.5
	var hd: float = tam.y * 0.5
	var topo: float = float(no.get_meta("teto")) - 0.7  # patamar 0,7 m abaixo do alto da mureta: agarra e sobe
	if hw < 3.0:
		return false
	var t2: Transform3D = Transform3D(Basis(Vector3.UP, m.rotation.y), Vector3(m.position.x, 0, m.position.z))
	for q: Vector3 in [Vector3(-hw + 0.2, 0, -hd - 0.1), Vector3(-hw + 6.0, 0, -hd - 0.1), Vector3(-hw + 0.2, 0, -hd - 2.6), Vector3(-hw + 6.0, 0, -hd - 2.6)]:
		var g: Vector3 = t2 * q
		var p := Vector2(g.x, g.z)
		if _perto_de_rua(p, 0.3) or _poligonos.any(func(pl: PackedVector2Array) -> bool: return pl != no.get_meta("poly") and Geometry2D.is_point_in_polygon(p, pl)):
			return false
	var n: int = maxi(1, roundi(topo / PAREDE))
	var xa: float = -hw + 0.6
	var xb: float = -hw + 5.2
	var filas: Array[float] = [-hd - 0.75, -hd - 1.85]
	var corpo := StaticBody3D.new()
	corpo.name = "EscadaFundos"
	m.add_child(corpo)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in n:
		var z: float = filas[k % 2]
		var x0: float = xa if k % 2 == 0 else xb
		var x1: float = xb if k % 2 == 0 else xa
		var y0: float = topo * k / n
		var y1: float = topo * (k + 1) / n
		var ang: float = atan2(y1 - y0, absf(x1 - x0)) * signf(x1 - x0)
		var comp: float = Vector2(x1 - x0, y1 - y0).length()
		var meio := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z)
		_forma(corpo, Transform3D(Basis(Vector3.BACK, ang), meio - Vector3(0, 0.05, 0)), Vector3(comp, 0.1, 1.0))
		for d in 15:  # degraus de chapa
			var f: float = (d + 0.5) / 15.0
			_caixa_st(st, Transform3D(Basis(), Vector3(lerpf(x0, x1, f), lerpf(y0, y1, f), z)), Vector3(0.28, 0.04, 1.0))
		for lado in [-0.52, 0.52]:  # corrimão
			_caixa_st(st, Transform3D(Basis(Vector3.BACK, ang), meio + Vector3(0, 0.9, lado)), Vector3(comp, 0.04, 0.04))
			_caixa_st(st, Transform3D(Basis(Vector3.BACK, ang), meio + Vector3(0, 0, lado)), Vector3(comp, 0.16, 0.05))
		var pat := Vector3(x1 + (0.55 if k % 2 == 0 else -0.55), y1 - 0.05, -hd - 1.3)
		_forma(corpo, Transform3D(Basis(), pat), Vector3(1.3, 0.1, 2.4))
		_caixa_st(st, Transform3D(Basis(), pat), Vector3(1.3, 0.08, 2.4))
	if not Rede.servidor_sem_tela:
		var mi := MeshInstance3D.new()
		st.generate_normals()
		mi.mesh = st.commit()
		mi.material_override = _mat("concreto", 0.6, Color(0.5, 0.28, 0.14), false)  # ferro enferrujado
		mi.visibility_range_end = clampf(float(Config.qualidade().detalhe) * 1.7, 35.0, 120.0)
		m.add_child(mi)
	return true


func _forma(corpo: StaticBody3D, t: Transform3D, tam: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = tam
	cs.shape = bx
	cs.transform = t
	corpo.add_child(cs)


## Caixa (6 faces) na SurfaceTool, girada/posta por `t`.
static func _caixa_st(st: SurfaceTool, t: Transform3D, tam: Vector3) -> void:
	var h: Vector3 = tam * 0.5
	var c: Array[Vector3] = []
	for i in 8:
		c.append(t * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	for f: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(c[f[k]])


## Onde o segmento de `de` até `ate` sai do polígono.
func _corta_borda(de: Vector2, ate: Vector2, poly: PackedVector2Array) -> Variant:
	for i in poly.size():
		var x: Variant = Geometry2D.segment_intersects_segment(de, ate, poly[i], poly[(i + 1) % poly.size()])
		if x != null:
			return x
	return null


## Borda do mapa: muro do exército (barreira de concreto com tela em cima) e mata seca do lado de fora.
func _borda() -> void:
	var conc := _mat("concreto", 0.4, Color(0.62, 0.6, 0.56))
	var meio: float = TAMANHO * 0.5 - 4.0
	for lado in 4:
		var corpo := StaticBody3D.new()
		var v: bool = lado % 2 == 0
		corpo.position = Vector3(0 if v else (meio if lado == 1 else -meio), 1.8, (meio if lado == 0 else -meio) if v else 0)
		add_child(corpo)
		_caixa(corpo, Vector3(TAMANHO if v else 0.6, 3.6, 0.6 if v else TAMANHO), conc)


# bloqueio do exército largado: barreiras de concreto atravessando a rua, sacos de areia e entulho
func _barricadas() -> void:
	var conc := _mat("concreto", 0.5, Color(0.72, 0.7, 0.66))
	var barreira: PackedScene = null if Rede.servidor_sem_tela else load("res://assets/mundo/props/barreira/barreira.gltf")
	var saco := _cor(Color(0.42, 0.38, 0.28))
	var n: int = 0
	for r: Array in _espalhados(5, 7.0):
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		n += 1
		var d: Vector2 = (b - a).normalized()
		var lado := Vector2(d.y, -d.x)
		var p: Vector2 = a.lerp(b, 0.5)
		var rot: float = atan2(d.x, d.y)
		var corpo := StaticBody3D.new()
		corpo.name = "Barricada_%d" % n
		add_child(corpo)
		# uma faixa fica aberta (alguém passou com um carro)
		var meia: int = int(float(r[2]) * 0.5 / 1.6)
		var aberta: int = _rng.randi_range(-meia, meia)
		for k in range(-meia, meia + 1):
			if k == aberta:
				continue
			var q: Vector2 = p + lado * (k * 1.6)
			var bl := StaticBody3D.new()
			bl.position = Vector3(q.x, 0.45, q.y)
			bl.rotation.y = rot + PI * 0.5 + _rng.randf_range(-0.15, 0.15)
			corpo.add_child(bl)
			_caixa(bl, Vector3(1.5, 0.9, 0.5), conc)
			if barreira:  # 07/11 E2b: barreira de concreto pronta (Sketchfab CC BY) no lugar do bloco liso; colisão segue a caixa
				bl.get_child(0).visible = false
				var mb: Node3D = barreira.instantiate()
				mb.position.y = -0.45
				mb.scale = Vector3(0.84, 1.05, 0.8)
				bl.add_child(mb)
		for k in 6:
			var q: Vector2 = p + d * 1.5 + lado * _rng.randf_range(-2.5, 2.5)
			var sc := _peca(corpo, Vector3(q.x, 0.15 + (k % 2) * 0.28, q.y), Vector3(0.7, 0.28, 0.4), saco)
			sc.rotation.y = rot + _rng.randf_range(-0.4, 0.4)
		pontos_zumbi.append(ORIGEM + Vector3(p.x, 0.1, p.y) - Vector3(d.x, 0, d.y) * 4.0)


# árvores secas na grama, fora das construções e das ruas
func _arvores_mortas() -> void:
	var feitas: int = 0
	for k in 400:
		if feitas >= 60:
			break
		var p := Vector2(_rng.randf_range(-TAMANHO * 0.45, TAMANHO * 0.45), _rng.randf_range(-TAMANHO * 0.45, TAMANHO * 0.45))
		if _perto_de_rua(p, 5.0) or _poligonos.any(func(pl: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, pl) or _centro(pl).distance_to(p) < 8.0):
			continue
		feitas += 1
		var a := StaticBody3D.new()
		a.position = Vector3(p.x, 0, p.y)
		add_child(a)
		var h: float = _rng.randf_range(4.0, 7.0)
		var casca := _cor(Color(0.22, 0.18, 0.15))
		_cilindro(a, Vector3(0, h * 0.5, 0), 0.2, h, casca)
		for g in 4:  # galhos tortos sem folha
			var galho := _cilindro(a, Vector3(0, h * _rng.randf_range(0.5, 0.9), 0), 0.06, _rng.randf_range(1.2, 2.2), casca)
			galho.rotation = Vector3(_rng.randf_range(0.6, 1.1), _rng.randf() * TAU, 0)
			galho.visibility_range_end = Config.qualidade().detalhe * 2.0
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.25
		cy.height = h
		cs.shape = cy
		cs.position.y = h * 0.5
		a.add_child(cs)


# marcos de trilha (estaca de madeira com faixa pintada; eram hidrantes de cidade) e barris com fogo aceso
func _hidrantes_e_fogo() -> void:
	var feitos: int = 0
	for r: Array in _ruas:
		if feitos >= 12 or _rng.randf() < 0.6:
			continue
		feitos += 1
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var d: Vector2 = (b - a).normalized()
		var p: Vector2 = a + Vector2(d.y, -d.x) * (float(r[2]) * 0.5 + 0.9)
		var h := Node3D.new()
		h.position = Vector3(p.x, 0, p.y)
		add_child(h)
		_cilindro(h, Vector3(0, 0.5, 0), 0.07, 1.1, _mat("madeira", 0.6, Color(0.62, 0.52, 0.42)))
		_cilindro(h, Vector3(0, 0.9, 0), 0.075, 0.12, _cor(Color(0.55, 0.12, 0.07), 0.8))
		if feitos % 3 == 0:  # barril com fogo
			var q: Vector2 = p + d * 3.0
			_cilindro(self, Vector3(q.x, 0.45, q.y), 0.3, 0.9, _cor(Color(0.25, 0.18, 0.12), 0.5))
			var fogo := Fogo.new()  # chama, luz tremendo, fumaça, faíscas e crepitar
			fogo.tamanho = 0.3
			fogo.position = Vector3(q.x, 0.9, q.y)
			add_child(fogo)


func _mancha(no: Node3D, p: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = _rng.randf_range(0.5, 1.0)
	cm.bottom_radius = cm.top_radius
	cm.height = 0.01
	cm.radial_segments = 10
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.04, 0.03, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.position = p + Vector3(0, 0.08, 0)
	no.add_child(mi)


# --- API usada pelo jogo ---

## Ponto na frente da porta da casa/mansão (renascer na casa da facção).
func frente_da(casa: String) -> Vector3:
	var c := get_node_or_null(casa)
	return c.get_meta("frente") if c else ORIGEM


## Ponto dentro da casa, uns 1,5 m depois da porta.
func dentro_da(casa: String) -> Vector3:
	var fr: Vector3 = frente_da(casa)
	var c: Vector2 = _centro(get_node(casa).get_meta("poly"))
	var meio: Vector3 = ORIGEM + Vector3(c.x, 0.1, c.y)
	return fr + (meio - fr).normalized() * 4.0


## Baú da facção da mansão (null nas casas comuns).
func bau_da(casa: String) -> Bau:
	var c := get_node_or_null(casa)
	return c.get_node_or_null("BauFac") as Bau if c else null


## Só as mansões podem ser dominadas por facção.
func dominavel(casa: String) -> bool:
	var c := get_node_or_null(casa)
	return c != null and c.has_meta("dominavel")


## Nome da construção (Casa_k / Mansao_k) em que o ponto está dentro, ou "".
## 13/11 floresta: o que dá para colher na mata (planta da cidade.json): frutinha -> fruta, tronco/toco -> lenha,
## pedra grande -> pedra. Grade de COLETA_CEL m para achar rápido.
const COLETA: Dictionary = {"veg:frutinha_q": "fruta", "veg:tronco_q": "madeira", "veg:toco_q": "madeira", "veg:pedra_q1": "pedra", "veg:pedra_q2": "pedra"}
const COLETA_CEL: float = 8.0
var _coleta: Dictionary = {}  # Vector2i -> [[pos, tipo, id]]


func _monta_coleta(dados: Dictionary) -> void:
	var id: int = 0
	for p: Dictionary in dados.get("props", []):
		var tipo: String = String(COLETA.get(p.m, ""))
		id += 1
		if tipo == "":
			continue
		var l := Vector2(p.p[0], p.p[1])
		var pos: Vector3 = ORIGEM + Vector3(l.x, altura(l), l.y)
		var k := Vector2i(floori(l.x / COLETA_CEL), floori(l.y / COLETA_CEL))
		if not _coleta.has(k):
			_coleta[k] = []
		_coleta[k].append([pos, tipo, id])


## Coisas de colher a até `raio` m de `p` (a mais perto primeiro).
func coleta_em(p: Vector3, raio: float) -> Array:
	var l := Vector2(p.x - ORIGEM.x, p.z - ORIGEM.z)
	var k := Vector2i(floori(l.x / COLETA_CEL), floori(l.y / COLETA_CEL))
	var r: Array = []
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			for c: Array in _coleta.get(k + Vector2i(dx, dz), []):
				var d: float = Vector2(c[0].x - p.x, c[0].z - p.z).length()
				if d < raio:
					r.append(c)
	r.sort_custom(func(a: Array, b: Array) -> bool: return Vector2(a[0].x - p.x, a[0].z - p.z).length() < Vector2(b[0].x - p.x, b[0].z - p.z).length())
	return r


## 13/11: metros até a água mais perto (som do rio); INF sem água.
func dist_agua(p: Vector3) -> float:
	var l := Vector2(p.x - ORIGEM.x, p.z - ORIGEM.z)
	var d: float = INF
	for s: Array in _rio:
		d = minf(d, l.distance_to(Geometry2D.get_closest_point_to_segment(l, s[0], s[1])) - float(s[2] if s.size() > 2 else 6.0))
	for lg: Array in _lagos:
		d = minf(d, l.distance_to(lg[0]) - float(lg[1]))
	return maxf(d, 0.0)


## Na beira de rio, riacho ou lago (dá para beber)?
func beira_dagua(p: Vector3) -> bool:
	var l := Vector2(p.x - ORIGEM.x, p.z - ORIGEM.z)
	for s: Array in _rio:
		if l.distance_to(Geometry2D.get_closest_point_to_segment(l, s[0], s[1])) < float(s[2] if s.size() > 2 else 6.0) + 2.5:
			return true
	for lg: Array in _lagos:
		if l.distance_to(lg[0]) < float(lg[1]) + 2.5:
			return true
	return false


func casa_em(p: Vector3) -> String:
	var l := Vector2(p.x - ORIGEM.x, p.z - ORIGEM.z)
	for casa: Node3D in get_tree().get_nodes_in_group("casas"):
		if p.y - ORIGEM.y - casa.position.y < PAREDE + 0.6 and Geometry2D.is_point_in_polygon(l, casa.get_meta("poly")):
			return String(casa.name)
	return ""


## `n` pedaços de rua (de largura >= `larg_min`) espalhados por igual pelo comprimento de todas as ruas: as ruas
## curvas são feitas de pedacinhos de ~6 m, então escolher por pedaço comprido não serve.
func _espalhados(n: int, larg_min: float, rng: RandomNumberGenerator = _rng) -> Array:
	var ok: Array = _ruas.filter(func(r: Array) -> bool: return float(r[2]) >= larg_min)
	var total: float = 0.0
	for r: Array in ok:
		total += (r[0] as Vector2).distance_to(r[1])
	var passo: float = total / maxf(n, 1)
	var proximo: float = rng.randf() * passo
	var corre: float = 0.0
	var out: Array = []
	for r: Array in ok:
		corre += (r[0] as Vector2).distance_to(r[1])
		if corre >= proximo and out.size() < n:
			out.append(r)
			proximo += passo * rng.randf_range(0.7, 1.3)
	return out


## Pedido do dono (31/10): mais carros para dirigir; e coisas pelas ruas para não andar muito sem achar nada.
## Gerador próprio: não muda o sorteio do resto da cidade.
const CARROS_EXTRA: int = 26
const ACHADOS: int = 160  # 07/11 (dono: "espalha mais loot, parece que ando em linha reta"; era 45)
## Entrada da cidade (06/11, HISTORIA.md): ponto da estrada do leste onde quem chega nasce (main._ponto_inicial), com
## o carro dele parado no acostamento. Vazio (Vector3.INF) se o mapa não tem.
var entrada_pos: Vector3 = Vector3.INF
var entrada_dir: Vector3 = Vector3.FORWARD


## 14/11 (dono: item 5, começo sem missão): acampamento destruído na beira de uma trilha no meio da mata, onde quem
## chega acorda. Ninguém diz o que fazer: barraca caída, fogueira apagada, um bilhete e uma pilha; a trilha leva à vila.
var mata: Mata
var inicio_pos: Vector3 = Vector3.INF
var inicio_dir: Vector3 = Vector3.FORWARD


func _inicio(dados: Dictionary) -> void:
	var e: Variant = dados.get("inicio")
	if not e is Dictionary:
		return
	var p := Vector2(e.p[0], e.p[1])
	var d := Vector2(e.dir[0], e.dir[1]).normalized()
	var lado := Vector2(-d.y, d.x)
	inicio_pos = ORIGEM + Vector3(p.x, altura(p) + 0.1, p.y)
	inicio_dir = Vector3(lado.x, 0, lado.y)  # acorda olhando para o acampamento
	var c: Vector2 = p + lado * 3.0
	var no := Node3D.new()
	no.name = "Inicio"
	no.position = Vector3(c.x, altura(c), c.y)
	no.rotation.y = atan2(lado.x, lado.y)
	add_child(no)
	var bilhete := Item.new()  # o bilhete do último que ficou aqui (Mochila.TEXTOS / Controles: "bilhete")
	bilhete.name = "Bilhete"
	bilhete.tipo = "bilhete"
	bilhete.quantidade = 1
	bilhete.position = Vector3(-0.6, 0.03, -0.9)
	no.add_child(bilhete)
	var pilha := Item.new()
	pilha.name = "Pilha"
	pilha.tipo = "pilha"
	pilha.quantidade = 1
	pilha.position = Vector3(1.4, 0.03, 0.6)
	no.add_child(pilha)
	if Rede.servidor_sem_tela:
		return
	var cor := func(c2: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c2
		m.roughness = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m
	var poe := func(me: Mesh, pos: Vector3, rot: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = me
		mi.material_override = m
		mi.position = pos
		mi.rotation = rot
		no.add_child(mi)
	var lona := PrismMesh.new()  # barraca caída, meio rasgada para o lado
	lona.size = Vector3(2.2, 0.9, 2.4)
	poe.call(lona, Vector3(1.6, 0.35, -0.4), Vector3(0, 0.4, 0.55), cor.call(Color(0.3, 0.34, 0.24)))
	var pedra := BoxMesh.new()
	pedra.size = Vector3(0.22, 0.14, 0.2)
	for k in 8:  # roda de pedras da fogueira apagada
		var a: float = TAU * k / 8.0
		poe.call(pedra, Vector3(-1.2 + cos(a) * 0.45, 0.07, 0.3 + sin(a) * 0.45), Vector3(0, a, 0), cor.call(Color(0.42, 0.42, 0.4)))
	var lenha := BoxMesh.new()
	lenha.size = Vector3(0.7, 0.1, 0.1)
	for k in 3:  # lenha queimada no meio
		poe.call(lenha, Vector3(-1.2, 0.06 + k * 0.03, 0.3), Vector3(0, k * 1.05, 0), cor.call(Color(0.1, 0.09, 0.08)))
	var caixa := BoxMesh.new()
	caixa.size = Vector3(0.6, 0.4, 0.45)
	poe.call(caixa, Vector3(0.2, 0.2, 1.4), Vector3(0.3, 0.6, 0.15), cor.call(Color(0.4, 0.3, 0.2)))
	var saco := BoxMesh.new()
	saco.size = Vector3(0.7, 0.12, 1.8)
	poe.call(saco, Vector3(0.0, 0.06, -1.5), Vector3(0, -0.3, 0), cor.call(Color(0.35, 0.18, 0.15)))  # saco de dormir sujo


## 14/11 (ESTACAO.md): a Estação de Pesquisa Halverson, no lugar da vila.
func _estacao(dados: Dictionary) -> void:
	var e: Variant = dados.get("estacao")
	if not e is Dictionary:
		return
	var p := Vector2(e.p[0], e.p[1])
	var est := Estacao.new()
	est.name = "Estacao"
	est.position = Vector3(p.x, altura(p) + 0.08, p.y)  # piso acima da terra batida da clareira (aparecia por cima dele)
	est.rotation.y = float(e.get("r", 0.0))
	var canto := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		canto.append(p + (c * Vector2(Estacao.LARG, Estacao.FUNDO) * 0.5 + c * 0.5).rotated(-est.rotation.y))
	est.set_meta("sem_grama", canto)
	add_child(est)


func _entrada(dados: Dictionary) -> void:
	if not dados.has("entrada"):
		return
	var e: Dictionary = dados.entrada
	var p := Vector2(e.p[0], e.p[1])
	entrada_dir = Vector3(e.dir[0], 0, e.dir[1]).normalized()
	entrada_pos = ORIGEM + Vector3(p.x, altura(p) + 0.1, p.y)
	var lado := Vector3(-entrada_dir.z, 0, entrada_dir.x)
	var cp: Vector3 = Vector3(p.x, altura(p), p.y) + entrada_dir * 6.0 + lado * 2.4
	var v: Node3D = _veiculo("carro_r1", Color(0.2, 0.24, 0.3))
	v.name = "Modelo"
	var c := Carro.new()
	c.position = cp
	c.rotation.y = atan2(entrada_dir.x, entrada_dir.z)  # de frente para a cidade
	add_child(c)
	c.name = "CarroEntrada"
	c.monta(v)


func _mais_carros_e_achados() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2031
	var cores: Array[Color] = [Color(0.45, 0.12, 0.1), Color(0.18, 0.25, 0.38), Color(0.62, 0.6, 0.55), Color(0.22, 0.26, 0.2), Color(0.55, 0.45, 0.2)]
	var n: int = 0
	for r: Array in _espalhados(CARROS_EXTRA, 5.0, rng):
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var d: Vector2 = (b - a).normalized()
		var p: Vector2 = a.lerp(b, rng.randf_range(0.2, 0.8)) + Vector2(d.y, -d.x) * float(r[2]) * 0.3 * (1 if rng.randf() < 0.5 else -1)
		var v: Node3D = _veiculo("carro_r1", cores[rng.randi() % cores.size()])
		v.name = "Modelo"
		var c := Carro.new()
		c.position = Vector3(p.x, altura(p), p.y)
		c.rotation.y = atan2(d.x, d.y) + rng.randf_range(-0.2, 0.2) + (PI if rng.randf() < 0.5 else 0.0)
		add_child(c)
		c.name = "CarroExtra_%d" % n
		c.monta(v)
		n += 1
	var tipos: Array[String] = ["municao", "comida", "agua", "comida", "agua"]
	n = 0
	for r: Array in _espalhados(ACHADOS, 0.0, rng):
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var d: Vector2 = (b - a).normalized()
		var p: Vector2 = a.lerp(b, rng.randf_range(0.2, 0.8)) + Vector2(d.y, -d.x) * (float(r[2]) * 0.5 + 0.6) * (1 if rng.randf() < 0.5 else -1)
		var it := Item.new()
		it.name = "Achado_%d" % n
		it.tipo = tipos[n % tipos.size()]
		it.quantidade = 12 if it.tipo == "municao" else 1
		it.position = Vector3(p.x, altura(p) + 0.02, p.y)
		it.rotation.y = rng.randf() * TAU
		add_child(it)
		n += 1


## Gavetas nos móveis das casas (Gaveta) e cofres trancados (Bau `cofre`) com a chave numa gaveta de outra casa e um
## bilhete no cofre dizendo para que lado e a quantos metros (31/10, ideias do teste com novato). Gerador próprio.
## onde ficam os marcos (tipo -> posição no mundo): Tarefas manda o jogador até eles
var marcos_pos: Dictionary = {}
const COFRES: int = 10
## Tipo de loja de cada sobrado (ordem de LOJAS em tools/blender/cidade.py) para o loot (Loot.LUGAR)
const LOJA_DO_SOBRADO: Dictionary = {"sobrado_1": "farmacia", "sobrado_2": "comida", "sobrado_3": "comida", "sobrado_4": "comida",
	"sobrado_6": "comida", "sobrado_8": "comida", "sobrado_9": "oficina", "sobrado_10": "caca", "sobrado_13": "oficina",
	"sobrado_16": "oficina"}


## Lugar do móvel para o loot: cômodo pelo nome ("balcao_cozinha0"), loja pelo modelo, hospital pelo modelo.
static func lugar_de(movel: String, modelo: String) -> String:
	if modelo == "hospital":
		return "hospital"
	if LOJA_DO_SOBRADO.has(modelo):
		return LOJA_DO_SOBRADO[modelo]
	for c: String in ["cozinha", "despensa", "banheiro", "quarto", "crianca", "sala", "escritorio"]:
		if movel.contains(c):
			return {"despensa": "cozinha", "crianca": "quarto", "escritorio": "sala"}.get(c, c)
	return ""


const LUGAR_CHAVE: Dictionary = {"criado": "criado-mudo", "balcao": "balcão da cozinha", "estante": "estante",
	"guarda_roupa": "guarda-roupa", "tv": "rack da TV"}
## Carros (05/11, mods de zumbi do GTA V): porta-malas revistável (Gaveta "porta_malas", Loot "carro") em cada carro
## que anda e, em metade, cacos de vidro no chão do lado (janela estourada). rng próprio: igual em todo aparelho.
func _porta_malas(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5151
	var cacos: Mesh = null if Rede.servidor_sem_tela else _malha_cacos()
	for c: Node in get_tree().get_nodes_in_group("carros"):
		var car := c as Node3D
		var g := Gaveta.new()
		g.movel = "porta_malas"
		g.lugar = "carro"
		g.name = "Gaveta_%d" % n
		n += 1
		car.add_child(g)
		g.position = Vector3(0, 0, -2.25)
		g.rotation.y = PI
		if cacos and rng.randf() < 0.5:
			var mi := MeshInstance3D.new()
			mi.mesh = cacos
			mi.visibility_range_end = 30.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			mi.global_position = car.to_global(Vector3(1.05 * (1.0 if rng.randf() < 0.5 else -1.0), 0.03, rng.randf_range(-0.8, 0.6)))


# cacos de vidro espalhados no chão (uma malha só para todos os carros)
static func _malha_cacos() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	st.set_normal(Vector3.UP)
	for k in 16:
		var c := Vector3(r.randf_range(-0.45, 0.45), 0, r.randf_range(-0.6, 0.6))
		var t: float = r.randf_range(0.03, 0.09)
		var a: float = r.randf() * TAU
		for q in 3:
			var ang: float = a + q * TAU / 3.0 + r.randf_range(-0.4, 0.4)
			st.add_vertex(c + Vector3(cos(ang), 0, sin(ang)) * t)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.85, 0.9, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()


func _gavetas_e_cofres() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var n: int = 0
	var por_casa: Dictionary = {}  # casa -> [Gaveta]
	for casa: Node3D in get_tree().get_nodes_in_group("casas"):
		for mi: MeshInstance3D in casa.find_children("*", "MeshInstance3D", true, false):
			var movel: String = ""
			for k: String in Gaveta.MOVEIS:  # pelo começo do nome ("criado_frente1", "estante_sala1"...)
				if String(mi.name).begins_with(k):
					movel = k
			if movel == "":
				continue
			var g := Gaveta.new()
			g.movel = movel
			g.lugar = lugar_de(String(mi.name), String(casa.get_meta("modelo", "")))
			g.set_meta("caixa_movel", mi)
			g.name = "Gaveta_%d" % n
			add_child(g)
			g.global_transform = Transform3D(Basis(Vector3.UP, mi.global_rotation.y), mi.global_position)
			n += 1
			if not por_casa.has(casa):
				por_casa[casa] = []
			por_casa[casa].append(g)
	# 07/11 (D2): porão em 1 de cada Porao.CADA casas com cozinha (alçapão entre o balcão e o meio da casa)
	var cozinhas: Dictionary = {}
	for casa: Node3D in por_casa:
		for g: Gaveta in por_casa[casa]:
			if g.lugar == "cozinha":
				cozinhas[casa] = g.global_position
				break
	var kp: int = 0
	for par: Array in Porao.escolhe(cozinhas):
		var c2: Vector2 = _centro((par[0] as Node3D).get_meta("poly"))
		Porao.monta(self, par[0], par[1], ORIGEM + Vector3(c2.x, 0, c2.y), kp)
		kp += 1
	poroes = kp
	for casa: Node3D in get_tree().get_nodes_in_group("casas"):  # caixas de móvel -> modelos realistas (Moveis)
		Moveis.troca(casa)
	_porta_malas(n)
	for g: Gaveta in get_tree().get_nodes_in_group("gavetas"):
		var cx: MeshInstance3D = g.get_meta("caixa_movel") if g.has_meta("caixa_movel") else null
		if cx and not cx.visible:
			g.sem_caixa = true  # o móvel de verdade já tem gaveta: a caixinha não aparece
	var casas: Array = por_casa.keys().filter(func(c: Node3D) -> bool: return not c.has_meta("refugio"))
	var sobr: Sobreviventes = get_node_or_null("Sobreviventes")
	var feitos: int = 0
	for k in casas.size():
		if feitos >= COFRES:
			break
		var casa: Node3D = casas[rng.randi() % casas.size()]
		if casa.has_meta("cofre"):
			continue
		var aqui: Vector3 = dentro_da(String(casa.name))
		var longe: Array = casas.filter(func(c: Node3D) -> bool:
			var d: float = (por_casa[c][0] as Gaveta).global_position.distance_to(aqui)
			return c != casa and d > 25.0 and d < 520.0)  # floresta: casas longe umas das outras
		if longe.is_empty():
			continue
		var outra: Node3D = longe[rng.randi() % longe.size()]
		var g: Gaveta = por_casa[outra][rng.randi() % por_casa[outra].size()]
		g.chave = true
		var cf := Bau.new()
		cf.name = "Cofre_%d" % feitos
		cf.cofre = true
		cf.raid = true
		cf.trava = true
		cf.gaveta_chave = g
		add_child(cf)
		var meio: Vector2 = _centro(casa.get_meta("poly"))
		cf.global_position = aqui + (ORIGEM + Vector3(meio.x, 0.0, meio.y) - aqui).normalized() * 1.2 + Vector3(0, -0.1, 0)
		casa.set_meta("cofre", true)
		var d: Vector3 = g.global_position - aqui
		if sobr:
			sobr._bilhete(casa, "Tranquei o armário de metal aqui de dentro com o que sobrou do arsenal. A chave ficou no %s de uma casa uns %d metros para o %s daqui." % [
				LUGAR_CHAVE[g.movel], maxi(10, roundi(Vector2(d.x, d.z).length() / 10.0) * 10), _rumo(d)])
		feitos += 1


static func _rumo(d: Vector3) -> String:
	var a: float = fposmod(rad_to_deg(atan2(d.x, -d.z)), 360.0)  # 0 = norte (-Z), 90 = leste (+X)
	return ["norte", "nordeste", "leste", "sudeste", "sul", "sudoeste", "oeste", "noroeste"][int(roundf(a / 45.0)) % 8]


func _classifica() -> void:
	# nascer em cima do arame farpado dos refúgios machucava logo de cara (novato, 31/10): esses pontos saem
	var arames: Array = find_children("*", "Area3D", true, false).filter(func(x: Node) -> bool: return x is Sobreviventes.Arame)
	var livres: Array[Vector3] = []
	for p: Vector3 in pontos_nascer:
		if arames.all(func(x: Node3D) -> bool: return x.global_position.distance_to(p) > 5.0):
			livres.append(p)
	pontos_nascer = livres
	for r: Array in _espalhados(30, 0.0):  # zumbis pelas ruas (fora os dos carros)
		pontos_zumbi.append(ORIGEM + _v3((r[0] as Vector2).lerp(r[1], 0.5)) + Vector3(0, 0.1, 0))
	var faceis: Array = find_children("Bau_*", "Bau", true, false).filter(func(b: Bau) -> bool: return b.facil)
	for p: Vector3 in pontos_nascer:
		var perto_bau: bool = faceis.any(func(b: Bau) -> bool: return b.global_position.distance_to(p) <= BOM_BAU)
		var longe_zumbi: bool = pontos_zumbi.all(func(z: Vector3) -> bool: return z.distance_to(p) >= BOM_ZUMBI)
		(pontos_bons if perto_bau and longe_zumbi else pontos_ruins).append(p)


## Sorteia onde nascer: CHANCE_BOM de cair num ponto bom (se houver), senão num ruim.
static func sorteia(rng: RandomNumberGenerator, bons: Array[Vector3], ruins: Array[Vector3], chance: float = CHANCE_BOM) -> Vector3:
	var lista: Array[Vector3] = bons if (rng.randf() < chance and not bons.is_empty()) or ruins.is_empty() else ruins
	return lista[rng.randi() % lista.size()]


# --- geometria ---

func _poly(pts: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q: Array in pts:
		p.append(Vector2(q[0], q[1]))
	return p


func _area(p: PackedVector2Array) -> float:
	var s: float = 0.0
	for i in p.size():
		s += p[i].cross(p[(i + 1) % p.size()])
	return s * 0.5


func _centro(p: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for q in p:
		c += q
	return c / maxf(p.size(), 1)


func _dentro(p: Vector2) -> bool:
	return absf(p.x) < TAMANHO * 0.5 and absf(p.y) < TAMANHO * 0.5


func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, 0, p.y)


func _normal_fora(poly: PackedVector2Array, i: int) -> Vector2:
	var a: Vector2 = poly[i]
	var b: Vector2 = poly[(i + 1) % poly.size()]
	var n := Vector2(b.y - a.y, a.x - b.x).normalized()
	return n if n.dot((a + b) * 0.5 - _centro(poly)) > 0.0 else -n


# lado do contorno mais perto de uma rua (é onde fica a porta)
func _lado_da_rua(poly: PackedVector2Array) -> int:
	var melhor: int = 0
	var dist: float = INF
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		if a.distance_to(b) < Porta.LARGURA + 0.6:
			continue
		var m: Vector2 = (a + b) * 0.5
		for r: Array in _ruas:
			var d: float = m.distance_to(Geometry2D.get_closest_point_to_segment(m, r[0], r[1]))
			if d < dist:
				dist = d
				melhor = i
	return melhor


func _perto_de_rua(p: Vector2, folga: float) -> bool:
	return _ruas.any(func(r: Array) -> bool: return p.distance_to(Geometry2D.get_closest_point_to_segment(p, r[0], r[1])) < float(r[2]) * 0.5 + folga)


# --- construção ---

## Caixa de 1 m dividida por todas as peças (cada uma esticada com `scale`): uma malha por peça pesava centenas de MB.
var _cubo := BoxMesh.new()
var _janela := QuadMesh.new()  # 1,1 x 1,2 m (no _ready)


func _caixa(corpo: Node3D, tam: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _cubo
	mi.scale = tam
	mi.material_override = m
	corpo.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tam
	cs.shape = bs
	corpo.add_child(cs)


func _bloco(pai: Node3D, c: Vector3, tam: Vector3, m: Material) -> void:
	var corpo := StaticBody3D.new()
	corpo.position = c
	pai.add_child(corpo)
	_caixa(corpo, tam, m)


## Peça só de enfeite (sem colisão). Quem gira a peça depois mexe em `rotation`; o tamanho fica no `scale`.
func _peca(pai: Node3D, p: Vector3, tam: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _cubo
	mi.scale = tam
	mi.material_override = m
	mi.position = p
	pai.add_child(mi)
	return mi


func _cilindro(pai: Node3D, p: Vector3, raio: float, alt: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = raio
	cm.bottom_radius = raio
	cm.height = alt
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = m
	mi.position = p
	pai.add_child(mi)
	return mi


func _plano(pai: Node3D, p: Vector3, tam: Vector2, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = tam
	mi.mesh = pm
	mi.material_override = m
	mi.position = p
	pai.add_child(mi)


# material com textura realista (cor + relevo) projetada pelo mundo: emenda sozinha entre peças
## sombra = usa a sombra de canto assada nas cores dos vértices (ruínas do Blender)
## blocos mais escuros (06/11, dono: "diminuir a claridade dos blocos")
const ESCURO: float = 0.72


func _mat(nome: String, escala: float, tinta: Color = Color(0.82, 0.8, 0.76), sombra: bool = false) -> Material:
	var chave: String = "%s_%s_%s_%s" % [nome, escala, tinta, sombra]
	if not _mats.has(chave):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(TEX % [nome, "cor"])
		m.normal_enabled = true
		m.normal_texture = load(TEX % [nome, "normal"])
		m.albedo_color = Color(tinta.r * ESCURO, tinta.g * ESCURO, tinta.b * ESCURO, tinta.a)  # 06/11: blocos mais escuros (dono)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * escala
		m.roughness = 0.95
		m.vertex_color_use_as_albedo = sombra
		# manchas grandes de sujeira por cima (foto de chão ambientCG CC0, só escurece): parede deixa de ser lisa
		m.detail_enabled = true
		m.detail_albedo = load("res://assets/texturas/sujeira.jpg")
		m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
		_mats[chave] = m
	return _mats[chave]


func _vidro() -> Material:
	if not _mats.has("vidro_janela"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.45, 0.55, 0.6, 0.28)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["vidro_janela"] = m
	return _mats["vidro_janela"]


func _cor(cor: Color, rug: float = 0.9) -> Material:
	var chave: String = "c_%s_%s" % [cor, rug]
	if not _mats.has(chave):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(cor.r * ESCURO, cor.g * ESCURO, cor.b * ESCURO, cor.a)
		m.roughness = rug
		_mats[chave] = m
	return _mats[chave]
