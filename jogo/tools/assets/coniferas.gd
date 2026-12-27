# Coníferas da mata (27/12, dono: "essas árvores estão paias"): tronco com casca fotografada e galhos inteiros pintados
# por tools/assets/galhos.py, em V caído dos dois lados do galho (a árvore velha era folha chapada de desenho). Grava os
# três níveis que a Mata usa, já com a mesma forma: coniferas/<espécie>.res (perto) e longe/<espécie>_0{,f}.res.
#   godot --headless --path . -s res://tools/assets/coniferas.gd
extends SceneTree

const PASTA := "res://assets/mundo/vegetation/coniferas/"
## altura, raio do tronco (o mesmo da colisão em Vegetacao.ESPECIES, um pouco menor), onde começa a copa (fração),
## comprimento do galho de baixo, galhos (perto, longe, fundo), casca
const ARVORES: Dictionary = {
	"sequoia_g1": [34.0, 0.98, 0.34, 5.6, [120, 60, 26], "sequoia"],
	"sequoia_g2": [38.0, 1.0, 0.4, 5.8, [124, 60, 26], "sequoia"],
	"sequoia_g3": [31.0, 0.95, 0.28, 5.4, [116, 58, 26], "sequoia"],
	"sequoia_m1": [24.0, 0.62, 0.26, 4.2, [104, 52, 24], "sequoia"],
	"sequoia_m2": [22.0, 0.58, 0.2, 4.0, [104, 52, 24], "pinho"],
	"sequoia_m3": [26.0, 0.64, 0.32, 4.4, [104, 52, 24], "sequoia"],
	"pinho_e": [14.0, 0.25, 0.1, 2.9, [92, 44, 20], "pinho"],
}


func _init() -> void:
	for tipo: String in ["pinho", "sequoia"]:
		var c := StandardMaterial3D.new()
		c.albedo_texture = load(PASTA + "casca_%s.jpg" % tipo)
		c.normal_enabled = true
		c.normal_texture = load(PASTA + "casca_%s_n.jpg" % tipo)
		c.albedo_color = Color(1.6, 1.5, 1.4) if tipo == "pinho" else Color(1.9, 1.5, 1.25)
		ResourceSaver.save(c, PASTA + "casca_%s.tres" % tipo)
	var g := StandardMaterial3D.new()
	g.albedo_texture = load(PASTA + "galhos.png")
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	g.alpha_scissor_threshold = 0.45
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(g, PASTA + "galhos.tres")
	for esp: String in ARVORES:
		for nivel in 3:
			var m: ArrayMesh = _arvore(esp, ARVORES[esp], nivel)
			var arq: String = PASTA + esp + ".res" if nivel == 0 else Mata.LONGE_DIR + esp + ("_0.res" if nivel == 1 else "_0f.res")
			ResourceSaver.save(m, arq, ResourceSaver.FLAG_COMPRESS)
			print(esp, " nível ", nivel, " tris ", (m.surface_get_array_index_len(0) + m.surface_get_array_index_len(1)) / 3)
	quit()


func _arvore(nome: String, d: Array, nivel: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(nome)
	var alt: float = d[0]
	var raio: float = d[1]
	var curva := Vector2.from_angle(rng.randf() * TAU) * alt * 0.012
	var eixo := func(f: float) -> Vector3: return Vector3(curva.x * sin(f * 3.6), f * alt, curva.y * sin(f * 3.6))
	var grossura := func(f: float) -> float: return raio * (pow(1.0 - f, 0.85) * 0.97 + 0.03)
	# tronco
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lados: int = [12, 7, 5][nivel]
	var alturas: Array = [[0.0, 0.012, 0.035, 0.09, 0.22, 0.42, 0.65, 1.0], [0.0, 0.03, 0.3, 1.0], [0.0, 0.03, 1.0]][nivel]
	var voltas: float = maxf(1.0, roundf(TAU * raio / 1.1))
	for i in alturas.size():
		var f: float = alturas[i]
		var pe: float = 1.0 + 0.62 * exp(-f * alt / 0.55)  # raiz abrindo no chão
		for k in lados + 1:
			var a: float = TAU * k / lados
			var sulco: float = 1.0 + (0.1 * sin(a * 5.0 + 1.0) * (pe - 0.75) + 0.035 * sin(a * 3.0 + f * 9.0))
			var n := Vector3(cos(a), 0.0, sin(a))
			st.set_normal(n)
			st.set_uv(Vector2(voltas * k / lados, -f * alt / 3.0))
			st.set_color(Color.WHITE * (0.6 if i == 0 else 1.0) * lerpf(1.0, 0.55, clampf((f - d[2]) * 5.0, 0.0, 1.0)))
			st.add_vertex(eixo.call(f) + n * grossura.call(f) * pe * sulco + Vector3(0, -0.15 if i == 0 else 0.0, 0))
	for i in alturas.size() - 1:
		for k in lados:
			var p: int = i * (lados + 1) + k
			for q: int in [p, p + lados + 1, p + 1, p + 1, p + lados + 1, p + lados + 2]:
				st.add_index(q)
	st.generate_tangents()
	st.set_material(load(PASTA + "casca_%s.tres" % d[5]))
	var malha: ArrayMesh = st.commit()
	# copa: espiral de galhos do primeiro até a ponta; em cima curtos e para o alto, embaixo compridos e caídos
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = d[4][nivel]
	var cheio: float = [1.0, 1.22, 1.6][nivel]  # menos galhos, mais largos: o volume é o mesmo de longe
	for i in n:
		var t: float = (i + 0.5) / n                       # 0 embaixo, 1 na ponta
		var f: float = d[2] + (1.0 - d[2]) * (1.0 - pow(1.0 - t, 1.25)) * 0.985
		var ang: float = i * 2.39996 + rng.randf_range(-0.35, 0.35)
		var fora := Vector3(cos(ang), 0, sin(ang))
		var perfil: float = pow(1.0 - (f - d[2]) / (1.0 - d[2]), 0.72) * minf(1.0, 0.62 + t * 3.0)
		var comp: float = maxf(d[3] * perfil * rng.randf_range(0.72, 1.12), d[3] * 0.16)
		var larg: float = comp * rng.randf_range(0.55, 0.7) * cheio
		var sobe: float = lerpf(-0.2, 0.75, pow(t, 1.6)) + rng.randf_range(-0.1, 0.1)
		var cai: float = lerpf(0.42, 0.1, t)
		var o: Vector3 = eixo.call(f)
		var lado: Vector3 = fora.cross(Vector3.UP)
		var u0: float = 0.5 * (i % 2)
		var partes: int = 2 if nivel == 0 else 1
		var luz: float = rng.randf_range(0.82, 1.12)
		var secc: Array = []
		for s in partes + 1:
			var g: float = float(s) / partes
			var c: Vector3 = o + fora * comp * g + Vector3.UP * comp * (sobe * g - cai * g * g)
			secc.append([c, g])
		for asa: float in [-1.0, 1.0]:
			for s in partes:
				var p: Array = []
				for q: Array in [[secc[s], 0.0], [secc[s + 1], 0.0], [secc[s + 1], 1.0], [secc[s], 1.0]]:
					var g: float = q[0][1]
					var v: Vector3 = q[0][0] + lado * asa * larg * 0.5 * q[1] - Vector3.UP * larg * 0.24 * q[1]
					var nn: Vector3 = ((v - o) * Vector3(1, 0.35, 1) + Vector3.UP * comp * 0.75).normalized()
					p.append([v, nn, Vector2(u0 + 0.25 + 0.25 * asa * q[1], 1.0 - g), Color.WHITE * luz * lerpf(0.34, 1.08, g) * lerpf(0.72, 1.0, t)])
				for q: int in ([0, 1, 2, 0, 2, 3] if asa > 0 else [0, 2, 1, 0, 3, 2]):
					st.set_normal(p[q][1])
					st.set_uv(p[q][2])
					st.set_color(p[q][3])
					st.add_vertex(p[q][0])
	for k in (2 if nivel < 2 else 1):  # ponteira
		var a: float = k * PI * 0.5 + 0.4
		var l := Vector3(cos(a), 0, sin(a)) * alt * 0.018 * cheio
		var b: Vector3 = eixo.call(0.93)
		var c: Vector3 = eixo.call(1.0) + Vector3.UP * alt * 0.02
		for q: Array in [[b - l, 0.0, 1.0], [c - l, 0.0, 0.0], [c + l, 0.5, 0.0], [b - l, 0.0, 1.0], [c + l, 0.5, 0.0], [b + l, 0.5, 1.0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(q[1], q[2]))
			st.set_color(Color.WHITE)
			st.add_vertex(q[0])
	st.index()
	st.set_material(load(PASTA + "galhos.tres"))
	return st.commit(malha)
