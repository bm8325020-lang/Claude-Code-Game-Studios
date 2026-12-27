# Cabana de toras (27/12, dono: "a casa parece um quadrado"): refaz o lado de fora das casas da mata em cima da mesma
# planta. Lê "ext" e "longe" de assets/ruinas/casa_us_*.glb e grava assets/ruinas/cabana/<casa>_ext.res e _longe.res:
# paredes viram toras redondas (cortadas nas janelas e portas, cruzadas nas quinas), telhado novo, alto e de duas águas,
# de tabuinhas de madeira, frontão na entrada, janelas no telhado, chaminé de pedra e abrigo de lenha (cada casa com o
# seu arranjo, em CASAS). Interior, portas, janelas e colisão não mudam (não precisa assar navegação).
#   godot --headless --path . -s res://tools/assets/cabana.gd
extends SceneTree

## frontao: x do frontão da entrada (NAN = sem); lucarnas: x das janelas do telhado; chamine: lado (1 direita, -1 esquerda)
const CASAS: Dictionary = {"casa_us_3": {"frontao": -3.1, "lucarnas": [2.6], "chamine": 1.0},
	"casa_us_6": {"frontao": -3.1, "lucarnas": [1.2, 4.4], "chamine": -1.0},
	"casa_us_10": {"frontao": NAN, "lucarnas": [-3.4, 0.0, 3.4], "chamine": 1.0}}
const PASTA := "res://assets/ruinas/cabana/"
const RAIO: float = 0.155
const PASSO: float = 0.285
const TOPO: float = 3.0      # altura da parede
const AGUA: float = 0.82     # caimento do telhado (altura por metro)

var rng := RandomNumberGenerator.new()
var st: Dictionary = {}     # "madeira"/"pedra" -> SurfaceTool


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PASTA))
	_material("madeira", "madeira", Color(2.1, 1.9, 1.7))
	_material("pedra", "calcada", Color(0.72, 0.72, 0.72))
	for nome: String in CASAS:
		rng.seed = hash(nome)
		_casa(nome)
	_pilha()
	quit()


# pilha de toras cortadas na beira da trilha (no lugar da caçamba de lixo; mesma caixa de colisão, 1,8 x 1,4 x 1,2 m)
func _pilha() -> void:
	rng.seed = 5
	var s := SurfaceTool.new()
	for fila in 4:
		for k in 4 - fila:
			var c := CylinderMesh.new()
			c.radial_segments = 8
			c.rings = 1
			c.height = rng.randf_range(1.75, 2.05)
			c.top_radius = rng.randf_range(0.155, 0.185)
			c.bottom_radius = c.top_radius + 0.012
			var b := Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, rng.randf() * TAU)
			s.append_from(c, 0, Transform3D(b, Vector3(rng.randf_range(-0.08, 0.08), -0.53 + fila * 0.295, (k - (3 - fila) * 0.5) * 0.345)))
	s.set_material(load(PASTA + "madeira.tres"))
	ResourceSaver.save(s.commit(), PASTA + "pilha.res", ResourceSaver.FLAG_COMPRESS)


func _material(nome: String, tex: String, cor: Color) -> void:
	var m := StandardMaterial3D.new()
	m.resource_name = "pronto_cabana_" + nome  # "pronto_": o Bairro não repinta
	m.albedo_texture = load("res://assets/texturas/%s_cor.jpg" % tex)
	m.albedo_color = cor
	m.normal_enabled = true
	m.normal_texture = load("res://assets/texturas/%s_normal.jpg" % tex)
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.metallic_specular = 0.2
	ResourceSaver.save(m, PASTA + nome + ".tres")


# triângulos da superfície cujo material passa no filtro, no espaço da casa
func _tris(mi: MeshInstance3D, quer: Callable) -> Array:
	var out: Array = []
	for s in mi.mesh.get_surface_count():
		if not quer.call(mi.mesh.surface_get_material(s).resource_name):
			continue
		var a: Array = mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var id: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in id.size() / 3:
			out.append([mi.transform * v[id[t * 3]], mi.transform * v[id[t * 3 + 1]], mi.transform * v[id[t * 3 + 2]]])
	return out


func _normal(t: Array) -> Vector3:
	return (t[2] - t[0]).cross(t[1] - t[0]).normalized()  # Godot: horário = frente


func _area(t: Array) -> float:
	return (t[2] - t[0]).cross(t[1] - t[0]).length() * 0.5


# trechos [a, b] cobertos pelos triângulos 2D (x, y) na altura y
func _trechos(tris: Array, y: float) -> Array:
	var r: Array = []
	for t: Array in tris:
		var xs: Array[float] = []
		for k in 3:
			var p: Vector2 = t[k]
			var q: Vector2 = t[(k + 1) % 3]
			if (p.y <= y) != (q.y <= y):
				xs.append(lerpf(p.x, q.x, (y - p.y) / (q.y - p.y)))
		if xs.size() == 2:
			r.append([minf(xs[0], xs[1]), maxf(xs[0], xs[1])])
	r.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var junto: Array = []
	for i: Array in r:
		if not junto.is_empty() and i[0] <= junto[-1][1] + 0.03:
			junto[-1][1] = maxf(junto[-1][1], i[1])
		else:
			junto.append(i.duplicate())
	return junto


func _quad(s: SurfaceTool, p: Array, n: Array, c: Array, uv: Array) -> void:
	for k: int in [0, 1, 2, 0, 2, 3]:
		s.set_color(c[k])
		s.set_uv(uv[k])
		s.set_normal(n[k])
		s.add_vertex(p[k])


# copia triângulos com UV plana por eixo e uma cor
func _copia(s: SurfaceTool, tris: Array, cor: Color, escala: float) -> void:
	for t: Array in tris:
		var n: Vector3 = _normal(t)
		var an: Vector3 = n.abs()
		for p: Vector3 in t:
			var uv := Vector2(p.x, p.z) if an.y > an.x and an.y > an.z else (Vector2(p.z, -p.y) if an.x > an.z else Vector2(p.x, -p.y))
			s.set_color(cor)
			s.set_uv(uv * escala)
			s.set_normal(n)
			s.add_vertex(p)


func _caixa(s: SurfaceTool, c: Vector3, t: Vector3, cor: Color, escala: float) -> void:
	var h: Vector3 = t * 0.5
	for f: Array in [[Vector3.RIGHT, Vector3.BACK], [Vector3.LEFT, Vector3.FORWARD], [Vector3.BACK, Vector3.LEFT], [Vector3.FORWARD, Vector3.RIGHT], [Vector3.UP, Vector3.RIGHT], [Vector3.DOWN, Vector3.RIGHT]]:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = n.cross(u)
		var o: Vector3 = c + n * h
		var a: Vector3 = u * h
		var b: Vector3 = v * h
		var p: Array = [o - a - b, o + a - b, o + a + b, o - a + b]
		if (p[2] - p[0]).cross(p[1] - p[0]).dot(n) < 0.0:
			p.reverse()
		_quad(s, p, [n, n, n, n], [cor, cor, cor, cor], p.map(func(q: Vector3) -> Vector2: return Vector2(q.dot(u), -q.dot(v)) * escala))


# tora de `a` a `b` (pontos no plano da parede), para fora em `n`; volta inteira nas pontas que sobram para fora
func _tora(a: Vector3, b: Vector3, n: Vector3, solta_a: bool, solta_b: bool) -> void:
	var s: SurfaceTool = st.madeira
	var eixo: Vector3 = (b - a).normalized()
	var comp: float = a.distance_to(b)
	var partes: int = maxi(1, ceili(comp / 1.9))
	var tom: float = rng.randf_range(0.62, 1.0)
	var cor := Color(tom, tom * rng.randf_range(0.93, 1.0), tom * rng.randf_range(0.86, 1.0))
	var u0: float = rng.randf() * 4.0
	var v0: float = rng.randf()
	var aneis: Array = []
	for i in partes + 1:
		var r: float = RAIO * rng.randf_range(0.94, 1.05)
		var c: Vector3 = a.lerp(b, float(i) / partes) + Vector3.UP * rng.randf_range(-0.012, 0.012) - n * 0.035
		var anel: Array = []
		for k in 9:
			var g: float = TAU * k / 8.0
			var d: Vector3 = n * cos(g) + Vector3.UP * sin(g)
			anel.append([c + d * r, d])
		aneis.append(anel)
	for i in partes:
		for k in 8:
			var g: float = TAU * (k + 0.5) / 8.0
			if cos(g) < 0.0 and not ((i == 0 and solta_a) or (i == partes - 1 and solta_b)):
				continue  # lado de dentro da parede: ninguém vê
			var p0: Array = aneis[i][k]
			var p1: Array = aneis[i + 1][k]
			var p2: Array = aneis[i + 1][k + 1]
			var p3: Array = aneis[i][k + 1]
			var x0: float = u0 + comp * i / partes * 0.45
			var x1: float = u0 + comp * (i + 1) / partes * 0.45
			var luz := func(d: Vector3) -> Color: return cor * (0.28 + 0.72 * clampf(d.dot(n) * 1.1, 0.0, 1.0)) * (0.8 + 0.2 * d.y)
			var cs: Array = [luz.call(p0[1]), luz.call(p1[1]), luz.call(p2[1]), luz.call(p3[1])]
			var ps: Array = [p0[0], p1[0], p2[0], p3[0]]
			var ns: Array = [p0[1], p1[1], p2[1], p3[1]]
			var y0: float = v0 + k * 0.045
			var us: Array = [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y0 + 0.045), Vector2(x0, y0 + 0.045)]
			if (ps[2] - ps[0]).cross(ps[1] - ps[0]).dot(p0[1]) < 0.0:
				ps.reverse(); ns.reverse(); cs.reverse(); us.reverse()
			_quad(s, ps, ns, cs, us)
	for ponta: Array in [[solta_a, aneis[0], -eixo], [solta_b, aneis[-1], eixo]]:  # topo cortado, madeira clara
		if not ponta[0]:
			continue
		var m := Vector3.ZERO
		for k in 8:
			m += (ponta[1][k][0] as Vector3) / 8.0
		for k in 8:
			var p: Array = [m, ponta[1][k][0], ponta[1][k + 1][0]]
			if (p[2] - p[0]).cross(p[1] - p[0]).dot(ponta[2]) < 0.0:
				p = [p[0], p[2], p[1]]
			for q: Vector3 in p:
				s.set_color(Color(1, 0.9, 0.72) * (1.0 if q == m else 0.6))
				s.set_uv(Vector2(u0 + (q - m).dot(Vector3.UP) * 0.3, v0 + (q - m).dot(n) * 0.3))
				s.set_normal(ponta[2])
				s.add_vertex(q)


# polígono convexo como triângulos virados para `n`
func _poli(lista: Array, ps: Array, n: Vector3) -> void:
	for k in range(1, ps.size() - 1):
		var t: Array = [ps[0], ps[k], ps[k + 1]]
		if _normal(t).dot(n) < 0.0:
			t = [ps[0], ps[k + 1], ps[k]]
		lista.append(t)


# viga quadrada de `a` a `b`
func _viga(a: Vector3, b: Vector3, larg: float, cor: Color) -> void:
	var s: SurfaceTool = st.madeira
	var e: Vector3 = (b - a).normalized()
	var l: Vector3 = (e.cross(Vector3.UP) if absf(e.y) < 0.95 else Vector3.RIGHT).normalized()
	var c: Vector3 = l.cross(e).normalized()
	for f: Array in [[l, c], [-l, c], [c, l], [-c, l]]:
		var o: Vector3 = f[0] * larg * 0.5
		var w: Vector3 = f[1] * larg * 0.5
		var p: Array = [a + o - w, b + o - w, b + o + w, a + o + w]
		if (p[2] - p[0]).cross(p[1] - p[0]).dot(f[0]) < 0.0:
			p.reverse()
		_quad(s, p, [f[0], f[0], f[0], f[0]], [cor, cor, cor, cor], p.map(func(q: Vector3) -> Vector2: return Vector2(q.dot(e) * 0.5, q.dot(f[1]) * 0.6)))
	for k: Array in [[a, -e], [b, e]]:
		var p: Array = [k[0] - l * larg * 0.5 - c * larg * 0.5, k[0] + l * larg * 0.5 - c * larg * 0.5, k[0] + l * larg * 0.5 + c * larg * 0.5, k[0] - l * larg * 0.5 + c * larg * 0.5]
		if (p[2] - p[0]).cross(p[1] - p[0]).dot(k[1]) < 0.0:
			p.reverse()
		_quad(s, p, [k[1], k[1], k[1], k[1]], [cor, cor, cor, cor], [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.06, 0.06), Vector2(0, 0.06)])


# janela pequena de sótão: vidro escuro, moldura e cruzeta
func _janelinha(c: Vector3, n: Vector3, larg: float, alt: float) -> void:
	var u: Vector3 = Vector3(absf(n.z), 0, absf(n.x))
	var o: Vector3 = c + n * 0.17
	var m := Color(0.95, 0.85, 0.7)
	_caixa(st.madeira, o - n * 0.05, u * larg + Vector3.UP * alt + n.abs() * 0.06, Color(0.03, 0.045, 0.06), 0.3)
	for lado: float in [-1.0, 0.0, 1.0]:
		_viga(o + u * larg * 0.5 * lado - Vector3.UP * alt * 0.5, o + u * larg * 0.5 * lado + Vector3.UP * alt * 0.5, 0.05 if lado == 0.0 else 0.1, m)
		_viga(o + Vector3.UP * alt * 0.5 * lado - u * (larg * 0.5 + 0.05), o + Vector3.UP * alt * 0.5 * lado + u * (larg * 0.5 + 0.05), 0.05 if lado == 0.0 else 0.1, m)


func _casa(nome: String) -> void:
	var r: Node3D = (load("res://assets/ruinas/%s.glb" % nome) as PackedScene).instantiate()
	var ext: MeshInstance3D = r.get_node("ext")
	var longe: MeshInstance3D = r.get_node("longe")
	var baixa := func(t: Array) -> bool: return t.all(func(p: Vector3) -> bool: return p.y < TOPO + 0.01)
	var parede: Array = _tris(ext, func(n: String) -> bool: return n.begins_with("siding")).filter(baixa)
	var base: Array = _tris(ext, func(n: String) -> bool: return n == "fundacao")
	var branco: Array = _tris(ext, func(n: String) -> bool: return n == "batente")
	var resto: Array = _tris(longe, func(n: String) -> bool: return not n.begins_with("shingle"))
	var velha: Array = _tris(longe, func(n: String) -> bool: return n.begins_with("shingle"))
	var varanda: Array = velha.filter(func(t: Array) -> bool: return absf(_normal(t).y) > 0.965)
	var ez: float = 0.0  # beirada (z) e meia largura do telhado velho
	var ex: float = 0.0
	for t: Array in velha:
		for p: Vector3 in t:
			ex = maxf(ex, p.x)
			ez = maxf(ez, -p.z)
	var wx: float = 0.0  # parede
	var wz: float = 0.0
	for t: Array in parede:
		for p: Vector3 in t:
			wx = maxf(wx, p.x)
			wz = maxf(wz, p.z)
	ex += 0.15
	ez += 0.1
	var frente: float = 0.0
	for t: Array in varanda:
		for p: Vector3 in t:
			frente = maxf(frente, p.z)
	var cume: float = TOPO + ez * AGUA
	var telha: Array = varanda.filter(func(t: Array) -> bool: return _normal(t).y > 0.0)
	var arranjo: Dictionary = CASAS[nome]
	for s: float in [-1.0, 1.0]:
		var n := Vector3(0, 1, s * AGUA).normalized()
		_poli(telha, [Vector3(-ex, TOPO, ez * s), Vector3(ex, TOPO, ez * s), Vector3(ex, cume, 0), Vector3(-ex, cume, 0)], n)
		_poli(parede, [Vector3(wx * s, TOPO, -wz), Vector3(wx * s, TOPO, wz), Vector3(wx * s, TOPO + (wz) * AGUA, 0)], Vector3(s, 0, 0))
	st = {}
	for parte: String in ["ext", "longe"]:
		for m: String in ["madeira", "pedra"]:
			st[parte + m] = SurfaceTool.new()
			st[parte + m].begin(Mesh.PRIMITIVE_TRIANGLES)
	var usa := func(parte: String) -> void:
		st.madeira = st[parte + "madeira"]
		st.pedra = st[parte + "pedra"]
	usa.call("longe")
	var viga := Color(0.62, 0.52, 0.42)
	for s: float in [-1.0, 1.0]:  # empenas: janela do sótão, beirais e pontas de viga
		_janelinha(Vector3(wx * s, TOPO + (cume - TOPO) * 0.38, 0), Vector3(s, 0, 0), 1.1, 1.0)
		for f: float in [-1.0, 1.0]:
			_viga(Vector3(ex * s, TOPO - 0.08, ez * f), Vector3(ex * s, cume - 0.08, 0), 0.2, viga)
	_viga(Vector3(-ex - 0.12, cume - 0.12, 0), Vector3(ex + 0.12, cume - 0.12, 0), 0.24, viga)
	for x: float in arranjo.lucarnas:
		_empena(parede, telha, x, 0.95, ez - 1.5, TOPO + 1.0, TOPO + 2.15, ez)
		_janelinha(Vector3(x, TOPO + 1.72, ez - 1.5), Vector3.BACK, 0.95, 0.8)
	if not is_nan(arranjo.frontao):
		var x: float = arranjo.frontao
		_empena(parede, telha, x, 2.3, frente - 0.1, TOPO - 0.1, TOPO - 0.1, ez)
		_janelinha(Vector3(x, TOPO + 0.75, frente - 0.1), Vector3.BACK, 0.7, 0.6)
		_viga(Vector3(x - 2.55, TOPO - 0.16, frente - 0.1), Vector3(x + 2.55, TOPO - 0.16, frente - 0.1), 0.26, viga)
		for s: float in [-1.0, 1.0]:  # esteios de tora e mão-francesa
			_viga(Vector3(x + 2.15 * s, 0.0, frente - 0.3), Vector3(x + 2.15 * s, TOPO - 0.2, frente - 0.3), 0.24, viga)
			_viga(Vector3(x + 2.15 * s, TOPO - 1.0, frente - 0.3), Vector3(x + 1.4 * s, TOPO - 0.25, frente - 0.3), 0.13, viga)
	_copia(st.madeira, telha, Color(0.16, 0.15, 0.14), 0.5)
	_copia(st.madeira, telha.map(func(t: Array) -> Array: return [t[0] - _normal(t) * 0.07, t[2] - _normal(t) * 0.07, t[1] - _normal(t) * 0.07]), Color(0.34, 0.29, 0.24), 0.5)  # por baixo do beiral
	_copia(st.madeira, resto, Color(0.7, 0.62, 0.54), 0.5)
	_tabuinhas(telha)
	_chamine(parede, arranjo.chamine, wx, cume)
	_lenha(parede, -float(arranjo.chamine), wx)
	usa.call("ext")
	_copia(st.madeira, parede, Color(0.2, 0.17, 0.14), 0.4)  # vão entre as toras
	_copia(st.madeira, branco, Color(0.62, 0.55, 0.47), 0.6)
	_copia(st.pedra, base, Color(0.8, 0.8, 0.8), 0.55)
	_paredes(parede)
	for parte: String in ["ext", "longe"]:
		var malha: ArrayMesh = null
		for m: String in ["madeira", "pedra"]:
			var s: SurfaceTool = st[parte + m]
			s.index()
			s.generate_tangents()
			s.set_material(load(PASTA + m + ".tres"))
			malha = s.commit(malha)
		var tris: int = 0
		for i in malha.get_surface_count():
			tris += (malha.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		ResourceSaver.save(malha, PASTA + "%s_%s.res" % [nome, parte], ResourceSaver.FLAG_COMPRESS)
		print(nome, " ", parte, " tris ", tris, " caixa ", malha.get_aabb())
	r.free()


# volume com telhadinho de duas águas virado para a frente (frontão da entrada, janela de telhado): `x` centro, `meia`
# largura, `z` da frente, parede de `y0` a `y1`; vai para trás até entrar no telhado grande
func _empena(parede: Array, telha: Array, x: float, meia: float, z: float, y0: float, y1: float, ez: float) -> void:
	var sobra: float = 0.28
	var ag: float = 0.95
	var topo: float = y1 + meia * ag
	var tras: float = ez - (topo - TOPO) / AGUA - 0.3
	_poli(parede, [Vector3(x - meia, y0, z), Vector3(x + meia, y0, z), Vector3(x + meia, y1, z), Vector3(x, topo, z), Vector3(x - meia, y1, z)], Vector3.BACK)
	var m2: float = meia + sobra
	for s: float in [-1.0, 1.0]:
		if y1 > y0:
			_poli(parede, [Vector3(x + meia * s, y0, z), Vector3(x + meia * s, y1, z), Vector3(x + meia * s, y1, tras), Vector3(x + meia * s, y0, tras)], Vector3(s, 0, 0))
		var b: float = topo + 0.12 - m2 * ag
		_poli(telha, [Vector3(x + m2 * s, b, z + 0.4), Vector3(x, topo + 0.12, z + 0.4), Vector3(x, topo + 0.12, tras), Vector3(x + m2 * s, b, tras)], Vector3(s * ag, 1, 0).normalized())
		_viga(Vector3(x + m2 * s, b - 0.06, z + 0.4), Vector3(x, topo + 0.06, z + 0.4), 0.15, Color(0.62, 0.52, 0.42))


func _paredes(tris: Array) -> void:
	var planos: Dictionary = {}  # "eixo|sinal|posição" -> triângulos 2D (ao longo, altura)
	for t: Array in tris:
		var n: Vector3 = _normal(t)
		if absf(n.y) > 0.3:
			continue
		var em_x: bool = absf(n.x) > absf(n.z)  # parede virada para X: corre em Z
		var pos: float = snappedf(t[0].x if em_x else t[0].z, 0.04)
		var k: String = "%s|%d|%.2f" % ["x" if em_x else "z", signf(n.x if em_x else n.z), pos]
		if signf(n.x if em_x else n.z) * (t[0].x if em_x else t[0].z) < 0.0:
			if (t as Array).any(func(p: Vector3) -> bool: return p.y > TOPO + 0.02) == false:
				continue  # face de dentro da parede
		if not planos.has(k):
			planos[k] = {"em_x": em_x, "s": signf(n.x if em_x else n.z), "pos": t[0].x if em_x else t[0].z, "t": [], "area": 0.0}
		planos[k].area += _area(t)
		planos[k].t.append(t.map(func(p: Vector3) -> Vector2: return Vector2(p.z if em_x else p.x, p.y)))
	for k: String in planos:
		var pl: Dictionary = planos[k]
		if pl.area < 1.2:
			continue  # lateral de janela e recorte
		var y0: float = INF
		var y1: float = -INF
		var a0: float = INF
		var a1: float = -INF
		for t: Array in pl.t:
			for p: Vector2 in t:
				y0 = minf(y0, p.y); y1 = maxf(y1, p.y)
				a0 = minf(a0, p.x); a1 = maxf(a1, p.x)
		# quina para fora: existe parede na outra direção terminando ali e virada para o lado de lá
		var quina := func(onde: float, s: float) -> bool:
			for q: String in planos:
				var o: Dictionary = planos[q]
				if o.em_x != pl.em_x and o.area >= 1.2 and o.s == s and absf(float(o.pos) - onde) < 0.06:
					return true
			return false
		var n := Vector3(pl.s, 0, 0) if pl.em_x else Vector3(0, 0, pl.s)
		var y: float = y0 + RAIO * 0.8 + (PASSO * 0.5 if pl.em_x else 0.0)
		while y < y1 + 0.02:
			for i: Array in _trechos(pl.t, y):
				var fim: Array = []
				for lado in 2:
					var onde: float = i[lado]
					var s: float = -1.0 if lado == 0 else 1.0
					if absf(onde - (a0 if lado == 0 else a1)) < 0.05 and quina.call(onde, s):
						fim.append([onde + s * rng.randf_range(0.3, 0.42), true])
					elif y > y1 - 0.02 or onde > a0 + 0.05 and onde < a1 - 0.05 and not _janela(pl.t, onde + s * 0.1, y):
						fim.append([onde + s * 0.08, false])   # empena: some embaixo do telhado
					else:
						fim.append([onde - s * 0.1, false])    # deixa a moldura da janela e da porta de fora
				if fim[1][0] - fim[0][0] < 0.12:
					continue
				var p := func(a: float) -> Vector3: return Vector3(pl.pos, y, a) if pl.em_x else Vector3(a, y, pl.pos)
				_tora(p.call(fim[0][0]), p.call(fim[1][0]), n, fim[0][1], fim[1][1])
			y += PASSO


# o buraco ao lado do trecho é janela/porta (tem parede mais acima)?
func _janela(tris: Array, a: float, y: float) -> bool:
	for k in range(1, 14):
		for i: Array in _trechos(tris, y + k * 0.2):
			if a > i[0] and a < i[1]:
				return true
	return false


func _tabuinhas(telha: Array) -> void:
	var planos: Dictionary = {}
	for t: Array in telha:
		var n: Vector3 = _normal(t)
		if n.y < 0.2:
			continue
		var k: String = "%s|%.1f" % [n.snapped(Vector3.ONE * 0.05), snappedf(n.dot(t[0]), 0.1)]
		if not planos.has(k):
			var u: Vector3 = n.cross(Vector3.UP).normalized() if n.y < 0.999 else Vector3.RIGHT
			planos[k] = {"n": n, "u": u, "v": u.cross(n).normalized(), "d": n.dot(t[0]), "t": []}
			if planos[k].v.y < 0.0:
				planos[k].v = -planos[k].v
		var pl: Dictionary = planos[k]
		pl.t.append(t.map(func(p: Vector3) -> Vector2: return Vector2(p.dot(pl.u), p.dot(pl.v))))
	var s: SurfaceTool = st.madeira
	for k: String in planos:
		var pl: Dictionary = planos[k]
		var v0: float = INF
		var v1: float = -INF
		for t: Array in pl.t:
			for p: Vector2 in t:
				v0 = minf(v0, p.y); v1 = maxf(v1, p.y)
		var linha: float = 0.36
		var y: float = v0
		while y < v1 - 0.05:
			for i: Array in _trechos(pl.t, minf(y + 0.08, v1 - 0.03)):
				var x: float = i[0] - 0.05
				while x < i[1]:
					var l: float = minf(rng.randf_range(0.17, 0.36), i[1] + 0.05 - x)
					if l < 0.06:
						break
					var baixo: float = y - rng.randf_range(0.02, 0.09)
					var cima: float = minf(y + linha + 0.1, v1 + 0.02)
					var alto: float = rng.randf_range(0.045, 0.085)
					var tom: float = rng.randf_range(0.42, 0.8)
					var cor := Color(tom, tom * 0.95, tom * 0.9)
					if rng.randf() < 0.13:
						cor = Color(0.34, 0.5, 0.2) * rng.randf_range(0.7, 1.1)  # musgo
					var pt := func(a: float, b: float, h: float) -> Vector3: return pl.n * (pl.d + h) + pl.u * a + pl.v * b
					var p: Array = [pt.call(x, baixo, alto), pt.call(x + l - 0.012, baixo, alto), pt.call(x + l - 0.012, cima, 0.012), pt.call(x, cima, 0.012)]
					var u0 := Vector2(rng.randf(), rng.randf())
					var uv: Array = [u0, u0 + Vector2(0, l * 0.45), u0 + Vector2(0.25, l * 0.45), u0 + Vector2(0.25, 0)]
					var cs: Array = [cor, cor, cor * 0.55, cor * 0.55]
					if (p[2] - p[0]).cross(p[1] - p[0]).dot(pl.n) < 0.0:
						p.reverse(); uv.reverse(); cs.reverse()
					_quad(s, p, [pl.n, pl.n, pl.n, pl.n], cs, uv)
					var f: Array = [pt.call(x, baixo, -0.02), pt.call(x + l - 0.012, baixo, -0.02), pt.call(x + l - 0.012, baixo, alto), pt.call(x, baixo, alto)]
					var nf: Vector3 = -pl.v
					if (f[2] - f[0]).cross(f[1] - f[0]).dot(nf) < 0.0:
						f.reverse()
					_quad(s, f, [nf, nf, nf, nf], [cor * 0.45, cor * 0.45, cor * 0.45, cor * 0.45], uv)
					x += l
			y += linha


# altura livre (sem janela) da parede lateral `lado` em volta de `z`
func _cheia(parede: Array, lado: float, wx: float, z: float, meia: float, ate: float) -> bool:
	var tris: Array = []
	for t: Array in parede:
		if _normal(t).x * lado > 0.9 and absf(t[0].x - wx * lado) < 0.15:
			tris.append(t.map(func(p: Vector3) -> Vector2: return Vector2(p.z, p.y)))
	var y: float = 0.15
	while y < ate:
		if not _trechos(tris, y).any(func(i: Array) -> bool: return i[0] < z - meia and i[1] > z + meia):
			return false
		y += 0.3
	return true


# chaminé de pedra encostada na lateral, do chão até passar da cumeeira
func _chamine(parede: Array, lado: float, wx: float, cume: float) -> void:
	var z: float = 1.6
	for k in 40:
		var teste: float = 0.9 + k * 0.05 if k < 30 else -0.9 - (k - 30) * 0.15
		if _cheia(parede, lado, wx, teste, 0.8, 2.9):
			z = teste
			break
	print("  chamine z ", z)
	var y: float = -0.1
	while y < cume + 0.55:
		var h: float = rng.randf_range(0.17, 0.27)
		var larg: float = 1.5 if y < 2.6 else lerpf(1.5, 0.95, clampf((y - 2.6) / 0.7, 0.0, 1.0))
		var x0: float = -larg * 0.5
		while x0 < larg * 0.5 - 0.02:  # pedras de tamanho variado em cada fiada
			var l: float = minf(rng.randf_range(0.26, 0.55), larg * 0.5 - x0)
			if larg * 0.5 - x0 - l < 0.14:
				l = larg * 0.5 - x0
			var g: float = rng.randf_range(0.5, 1.0)
			var f: float = rng.randf_range(0.0, 0.07)
			_caixa(st.pedra, Vector3(lado * (wx + 0.2 + f * 0.5), y + h * 0.5, z + x0 + l * 0.5), Vector3(0.8 + f, h - 0.012, l - 0.012), Color(g, g * 0.98, g * 0.94), rng.randf_range(0.5, 0.9))
			x0 += l
		y += h
	_caixa(st.pedra, Vector3(lado * (wx + 0.2), y + 0.05, z), Vector3(1.05, 0.12, 1.15), Color(0.7, 0.7, 0.7), 0.9)
	_caixa(st.pedra, Vector3(lado * (wx + 0.2), y + 0.22, z), Vector3(0.4, 0.26, 0.5), Color(0.12, 0.11, 0.1), 0.9)


# abrigo de lenha: telhadinho baixo na lateral e a lenha empilhada contra a parede (abaixo das janelas)
func _lenha(parede: Array, lado: float, wx: float) -> void:
	var z0: float = -3.6
	var z1: float = -0.6
	if not _cheia(parede, lado, wx, (z0 + z1) * 0.5, (z1 - z0) * 0.5, 0.8):
		print("  lenha: porta no caminho")
		return
	var agua: Array = []
	_poli(agua, [Vector3(lado * wx, 2.75, z0 - 0.3), Vector3(lado * wx, 2.75, z1 + 0.3), Vector3(lado * (wx + 1.5), 2.2, z1 + 0.3), Vector3(lado * (wx + 1.5), 2.2, z0 - 0.3)], Vector3(lado * 0.35, 1, 0).normalized())
	_copia(st.madeira, agua, Color(0.16, 0.15, 0.14), 0.5)
	_copia(st.madeira, agua.map(func(t: Array) -> Array: return [t[0] - Vector3.UP * 0.05, t[2] - Vector3.UP * 0.05, t[1] - Vector3.UP * 0.05]), Color(0.34, 0.29, 0.24), 0.5)
	_tabuinhas(agua)
	for z: float in [z0, z1]:
		_viga(Vector3(lado * (wx + 1.35), 0, z), Vector3(lado * (wx + 1.35), 2.2, z), 0.15, Color(0.6, 0.5, 0.4))
	_viga(Vector3(lado * (wx + 1.35), 2.13, z0 - 0.25), Vector3(lado * (wx + 1.35), 2.13, z1 + 0.25), 0.14, Color(0.6, 0.5, 0.4))
	var s: SurfaceTool = st.madeira
	for fila in 6:
		var z: float = z0 + 0.15 + (0.08 if fila % 2 else 0.0)
		while z < z1 - 0.1:
			var raio: float = rng.randf_range(0.065, 0.085)
			var c := Vector3(lado * (wx + 0.16), 0.1 + fila * 0.142, z)
			var f := Vector3(lado * (wx + 0.55 + rng.randf_range(-0.05, 0.05)), c.y, z)
			var tom: float = rng.randf_range(0.5, 0.85)
			for k in 6:
				var g0: float = TAU * k / 6.0
				var g1: float = TAU * (k + 1) / 6.0
				var d0 := Vector3(0, sin(g0), cos(g0))
				var d1 := Vector3(0, sin(g1), cos(g1))
				var uv0: float = rng.randf()
				if (d0 + d1).y > 0.5 and fila == 5:
					var p: Array = [c + d0 * raio, f + d0 * raio, f + d1 * raio, c + d1 * raio]
					if (p[2] - p[0]).cross(p[1] - p[0]).dot(d0 + d1) < 0.0:
						p.reverse()
					_quad(s, p, [d0, d0, d1, d1], [Color(tom, tom, tom), Color(tom, tom, tom), Color(tom, tom, tom), Color(tom, tom, tom)], [Vector2(uv0, 0), Vector2(uv0 + 0.2, 0), Vector2(uv0 + 0.2, 0.04), Vector2(uv0, 0.04)])
				var tri: Array = [f, f + d0 * raio, f + d1 * raio]
				if _normal(tri).x * lado < 0.0:
					tri = [f, f + d1 * raio, f + d0 * raio]
				for q: Vector3 in tri:
					s.set_color(Color(1, 0.86, 0.62) * (tom + 0.2 if q == f else tom * 0.5))
					s.set_uv(Vector2(uv0 + (q.z - f.z) * 0.3, (q.y - f.y) * 0.3))
					s.set_normal(Vector3(lado, 0, 0))
					s.add_vertex(q)
			z += raio * 2.0 + 0.004
