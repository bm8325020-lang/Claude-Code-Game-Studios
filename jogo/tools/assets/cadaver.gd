# Cadáveres que os zumbis comem (27/12: eram cápsulas cinza): pega o boneco do zumbi no fim do clipe de morte, assa a pose
# numa malha parada e tira ~2/3 dos triângulos. Salva assets/zumbis/cadaver_<n>.res sem material (Zumbi põe na hora).
#   xvfb-run -a -s "-screen 0 320x180x24" godot --path . --rendering-driver opengl3 -s res://tools/assets/cadaver.gd
extends SceneTree

const QUEM: Array[String] = ["zr_lb_homem", "zr_lb_mulher"]


func _init() -> void:
	await process_frame
	for n in QUEM.size():
		var b: Node3D = Anims.boneco(QUEM[n])
		root.add_child(b)
		var ap := AnimationPlayer.new()
		b.add_child(ap)
		ap.add_animation_library("", Anims.adaptada(Anims.biblioteca_zumbi(), QUEM[n]))
		ap.play("morte")
		ap.seek(ap.current_animation_length - 0.02, true)
		await process_frame
		var pronta := ArrayMesh.new()
		for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
			var assada: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose()
			for s in assada.get_surface_count():
				var st := SurfaceTool.new()
				st.create_from(assada, s)
				st.index()
				var a: Array = st.commit_to_arrays()
				var cheio: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
				var alvo: int = maxi(int(cheio * 0.3), 90)
				a[Mesh.ARRAY_INDEX] = st.generate_lod(0.02, alvo)
				# joga fora os vértices que sobraram
				var novo: Dictionary = {}
				var ordem := PackedInt32Array()
				var idx := PackedInt32Array()
				for i: int in a[Mesh.ARRAY_INDEX]:
					if not novo.has(i):
						novo[i] = ordem.size()
						ordem.append(i)
					idx.append(novo[i])
				var t: Transform3D = b.global_transform.affine_inverse() * mi.global_transform
				var vs := PackedVector3Array()
				var ns := PackedVector3Array()
				var us := PackedVector2Array()
				for i: int in ordem:
					vs.append(t * a[Mesh.ARRAY_VERTEX][i])
					ns.append((t.basis * a[Mesh.ARRAY_NORMAL][i]).normalized())
					us.append(a[Mesh.ARRAY_TEX_UV][i])
				var f: Array = []
				f.resize(Mesh.ARRAY_MAX)
				f[Mesh.ARRAY_VERTEX] = vs
				f[Mesh.ARRAY_NORMAL] = ns
				f[Mesh.ARRAY_TEX_UV] = us
				f[Mesh.ARRAY_INDEX] = idx
				pronta.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f)
				print("CADAVER ", QUEM[n], " ", mi.name, " ", s, " ", cheio / 3, "->", idx.size() / 3)
		print("CADAVER ", QUEM[n], " caixa ", pronta.get_aabb())
		ResourceSaver.save(pronta, "res://assets/zumbis/cadaver_%d.res" % n, ResourceSaver.FLAG_COMPRESS)
		b.queue_free()
	quit()
