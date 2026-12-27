# Gera a versão de longe (malha simplificada) das árvores da mata em assets/mundo/vegetation/longe/<espécie>_<malha>.res,
# usada pela Mata (scripts/mata.gd). Rodar de novo ao trocar o modelo de uma árvore:
#   xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/assets/arvores_longe.gd
extends SceneTree

const ALVO: float = 0.16  # fração dos triângulos (tronco)
## Níveis: [sufixo do arquivo, copa: fica 1 a cada N pedaços soltos (ramos), quanto cresce o que fica, mínimo de índices do
## tronco]. "longe" e "fundo" (já na neblina).
const NIVEIS: Array = [["", 5, 1.95, 90], ["f", 10, 2.7, 36]]


## Pedaços soltos da malha (ramos de folha): lista de listas de índices.
static func _pedacos(v: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var pai: Dictionary = {}
	var chave := func(i: int) -> Vector3i: return Vector3i((v[i] * 500.0).round())
	var acha := func(k: Vector3i) -> Vector3i:
		while pai[k] != k:
			pai[k] = pai[pai[k]]
			k = pai[k]
		return k
	for i: int in idx:
		var k: Vector3i = chave.call(i)
		if not pai.has(k):
			pai[k] = k
	for t in range(0, idx.size(), 3):
		var a: Vector3i = acha.call(chave.call(idx[t]))
		for o in [1, 2]:
			var b: Vector3i = acha.call(chave.call(idx[t + o]))
			pai[b] = a
	var g: Dictionary = {}
	for t in range(0, idx.size(), 3):
		var r: Vector3i = acha.call(chave.call(idx[t]))
		if not g.has(r):
			g[r] = PackedInt32Array()
		g[r] = (g[r] as PackedInt32Array) + PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]])
	return g.values()


## Índices de `idx` simplificados até ALVO (só para a parte inteiriça: tronco).
static func _simplifica(a: Array, idx: PackedInt32Array, alvo: float, minimo: int) -> PackedInt32Array:
	var im := ImporterMesh.new()
	var b: Array = a.duplicate()
	b[Mesh.ARRAY_INDEX] = idx
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, b)
	im.generate_lods(60.0, 0.0, [])
	var melhor: PackedInt32Array = idx
	for l in im.get_surface_lod_count(0):
		var li: PackedInt32Array = im.get_surface_lod_indices(0, l)
		if li.size() >= minimo and li.size() < melhor.size():
			melhor = li
			if li.size() <= idx.size() * alvo:
				break
	return melhor


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Mata.LONGE_DIR))
	for nivel: Array in NIVEIS:
		_gera(nivel)
	quit()


func _gera(nivel: Array) -> void:
	for esp: String in Mata.ARVORES:
		var k: int = 0
		for par: Array in Vegetacao.malhas(esp):
			var orig: Mesh = par[0]
			var saida := ArrayMesh.new()
			var txt: String = ""
			for s in orig.get_surface_count():
				var a: Array = orig.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var cheia: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
				var tronco: PackedInt32Array = []
				var ramos: Array = []  # [altura, índices, centro]
				for g: PackedInt32Array in _pedacos(v, a[Mesh.ARRAY_INDEX]):
					if g.size() > 300:
						tronco.append_array(g)
						continue
					var c := Vector3.ZERO
					for i: int in g:
						c += v[i]
					ramos.append([c.y / g.size(), g, c / g.size()])
				ramos.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
				var fica: Array = []  # [índice velho, posição nova]
				if not tronco.is_empty():
					for i: int in _simplifica(a, tronco, ALVO if nivel[0] == "" else ALVO * 0.35, nivel[3]):
						fica.append([i, v[i], -1])
				for r in range(0, ramos.size(), int(nivel[1]) if ramos.size() > 20 else 1):
					var esc: float = float(nivel[2]) if ramos.size() > 20 else 1.0
					for i: int in ramos[r][1]:
						fica.append([i, ramos[r][2] + (v[i] - ramos[r][2]) * esc, r])
				var novo: Dictionary = {}
				var ordem: Array = []
				var ni: PackedInt32Array = []
				for f: Array in fica:
					var ch := Vector2i(f[0], f[2])
					if not novo.has(ch):
						novo[ch] = ordem.size()
						ordem.append(f)
					ni.append(novo[ch])
				var b: Array = []
				b.resize(Mesh.ARRAY_MAX)
				for c: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
					if a[c] == null:
						continue
					var n: Variant = a[c].duplicate()
					n.resize(ordem.size())
					for i in ordem.size():
						n[i] = ordem[i][1] if c == Mesh.ARRAY_VERTEX else a[c][ordem[i][0]]
					b[c] = n
				b[Mesh.ARRAY_INDEX] = ni
				saida.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
				txt += " %d->%d" % [cheia / 3, ni.size() / 3]
			var e: int = ResourceSaver.save(saida, Mata.LONGE_DIR + "%s_%d%s.res" % [esp, k, nivel[0]], ResourceSaver.FLAG_COMPRESS)
			print("LONGE ", esp, txt, " erro ", e)
			k += 1
