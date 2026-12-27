# Mão fechada + antebraço para as armas brancas e o soco em primeira pessoa: tira o braço direito dos braços do
# fuzil (assets/sketchfab/fps/fuzil_fp.glb, na pose parada, segurando o punho da arma) e grava só a malha.
# Fica com a pegada na origem, a ponta da arma para +Z e o antebraço saindo para -Y. O material é o do fuzil.
#   godot --headless --path . -s res://tools/assets/mao_fechada.gd
extends SceneTree

const ESCALA := 0.42  # o pacote é grande: deixa a palma com ~10 cm
const SAIDA := "res://assets/sketchfab/fps/mao_fechada%s.res"


func _init() -> void:
	var r: Node3D = (load("res://assets/sketchfab/fps/fuzil_fp.glb") as PackedScene).instantiate()
	root.add_child(r)
	var ap: AnimationPlayer = r.find_children("*", "AnimationPlayer", true, false)[0]
	for a: StringName in ap.get_animation_list():
		if String(a).ends_with("AK_Idle"):
			ap.play(a)
	ap.advance(0.1)
	await process_frame
	var mi: MeshInstance3D
	for m: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		if m.skin and (m.mesh.surface_get_material(0).resource_name == "arms"):
			mi = m
	var sk := mi.get_node(mi.skeleton) as Skeleton3D
	var ossos: Array[Transform3D] = []
	var direito: Array[bool] = []
	var nomes: Array[String] = []
	for b in mi.skin.get_bind_count():
		var i: int = mi.skin.get_bind_bone(b)
		if i < 0:
			i = sk.find_bone(mi.skin.get_bind_name(b))
		ossos.append(sk.global_transform * sk.get_bone_global_pose(i) * mi.skin.get_bind_pose(b))
		var n: String = sk.get_bone_name(i)
		nomes.append(n)
		direito.append(("_R" in n or ".R" in n) and not n.begins_with("Arm_R"))
	var onde := func(parte: String) -> Vector3:
		for i in sk.get_bone_count():
			if sk.get_bone_name(i).begins_with(parte):
				return (sk.global_transform * sk.get_bone_global_pose(i)).origin
		push_error(parte)
		return Vector3.ZERO
	var ar: Array = mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV]
	var bo: PackedInt32Array = ar[Mesh.ARRAY_BONES]
	var pe: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
	var id: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
	var por: int = bo.size() / v.size()
	# eixo da pegada: dos nós do mindinho para os do indicador; centro: meio dos dedos dobrados
	var cot: Vector3 = onde.call("Forearm_R")
	var pulso: Vector3 = onde.call("Hand_R")
	var dedos: Array = [["Bone_R.005", "Bone_R.006", "Bone_R.007_0"], ["Bone_R.009", "Bone_R.010", "Bone_R.011_0"],
		["Bone_R.013", "Bone_R.014", "Bone_R.015_0"], ["Bone_R.017", "Bone_R.018", "Bone_R.019_0"]]
	var centro := Vector3.ZERO
	for d: Array in dedos:
		for n: String in d:
			centro += (onde.call(n) as Vector3) / 12.0
	var z: Vector3 = ((onde.call(dedos[0][0]) as Vector3) - (onde.call(dedos[3][0]) as Vector3)).normalized()
	# punho reto: o antebraço gira em volta do pulso até ficar atrás da mão (no fuzil ele vem dobrado)
	var palma := Vector3.ZERO
	for d: Array in dedos:
		palma += (onde.call(d[0]) as Vector3) - pulso
	palma = palma.normalized()
	var reto := Quaternion((cot - pulso).normalized(), (-palma - z * 0.8).normalized())
	# e o cotovelo estica: o braço continua a linha do antebraço e sai da tela (no soco não aparece a ponta cortada)
	var estica := Quaternion(((onde.call("UpArm_R") as Vector3) - cot).normalized(), (cot - pulso).normalized())
	for b in ossos.size():
		if nomes[b].begins_with("UpArm"):
			ossos[b] = Transform3D(Basis(estica), cot) * Transform3D(Basis(), -cot) * ossos[b]
	for b in ossos.size():
		if nomes[b].begins_with("Forearm") or nomes[b].begins_with("BoneTwist") or nomes[b].begins_with("UpArm"):
			ossos[b] = Transform3D(Basis(reto), pulso) * Transform3D(Basis(), -pulso) * ossos[b]
	# o indicador (esticado no gatilho) dobra igual ao dedo do meio
	var p0: Vector3 = onde.call(dedos[0][0])
	var pontas: Array = [[dedos[0][0], dedos[0][1], dedos[0][2], "Bone_R.007_end"], [dedos[1][0], dedos[1][1], dedos[1][2], "Bone_R.011_end"]]
	for k in 3:
		var a0: Vector3 = onde.call(pontas[0][k])
		var velho: Vector3 = (onde.call(pontas[0][k + 1]) as Vector3) - a0
		var novo_d: Vector3 = ((onde.call(pontas[1][k + 1]) as Vector3) - (onde.call(pontas[1][k]) as Vector3)).normalized()
		var g := Basis(Quaternion(velho.normalized(), novo_d))
		for b in ossos.size():
			if nomes[b].begins_with(pontas[0][k]):
				ossos[b] = Transform3D(g, p0) * Transform3D(Basis(), -a0) * ossos[b]
		p0 += novo_d * velho.length()
	var y: Vector3 = palma
	y = (y - z * y.dot(z)).normalized()
	var base := Basis(y.cross(z), y, z)
	var para := Transform3D(base.scaled(Vector3.ONE / ESCALA), centro).affine_inverse()
	for lado: float in [1.0, -1.0]:  # direita e a mesma espelhada
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var novo: Dictionary = {}
		var tris: int = 0
		for t in id.size() / 3:
			var fica: bool = true
			for k in 3:
				var a: int = id[t * 3 + k]
				var d: float = 0.0
				for q in por:
					if direito[bo[a * por + q]]:
						d += pe[a * por + q]
				fica = fica and d > 0.5
			if not fica:
				continue
			tris += 1
			for k: int in ([0, 1, 2] if lado > 0.0 else [0, 2, 1]):
				var a: int = id[t * 3 + k]
				if not novo.has(a):
					novo[a] = novo.size()
					var p := Vector3.ZERO
					var no := Vector3.ZERO
					for q in por:
						var w: float = pe[a * por + q]
						if w > 0.0:
							p += (ossos[bo[a * por + q]] * v[a]) * w
							no += (ossos[bo[a * por + q]].basis * nn[a]) * w
					st.set_normal((para.basis * no).normalized() * Vector3(lado, 1, 1))
					st.set_uv(uv[a])
					st.add_vertex(para * p * Vector3(lado, 1, 1))
				st.add_index(novo[a])
		st.generate_tangents()
		var m := st.commit()
		print("tris ", tris, " caixa ", m.get_aabb())
		ResourceSaver.save(m, SAIDA % ("" if lado > 0.0 else "_esq"), ResourceSaver.FLAG_COMPRESS)
	quit()
