# Todo clipe do jogador e do zumbi mexe o boneco de verdade: trilha de osso que existe e quadril numa altura de gente.
extends SceneTree


func _init() -> void:
	var falhas: int = 0
	var n: int = 0
	for par: Array in [["remy", Anims.biblioteca()], ["zumbi", Anims.biblioteca_zumbi()]]:
		var base: Node = (load(Anims.MODELO) as PackedScene).instantiate()
		var sk: Skeleton3D = base.find_children("*", "Skeleton3D", true, false)[0]
		for c: StringName in (par[1] as AnimationLibrary).get_animation_list():
			var a: Animation = par[1].get_animation(c)
			n += 1
			var soltas: int = 0
			for t in a.get_track_count():
				var cam: NodePath = a.track_get_path(t)
				if String(cam).contains("mixamorig") and (cam.get_subname_count() == 0 or sk.find_bone(cam.get_subname(0)) < 0):
					soltas += 1
				if a.track_get_type(t) == Animation.TYPE_POSITION_3D and String(cam).ends_with("Hips"):
					for f: float in [0.0, 0.5, 1.0]:
						var y: float = a.position_track_interpolate(t, a.length * f).y
						if y < -0.1 or y > 1.6:
							falhas += 1
							print("FALHA: %s/%s quadril a %.2f m" % [par[0], c, y])
			if soltas > 3:  # dedo/ponta que um boneco não tem, tudo bem
				falhas += 1
				print("FALHA: %s/%s com %d trilhas sem osso" % [par[0], c, soltas])
		base.free()
	print("%s: %d clipes, %d falhas" % ["PASS" if falhas == 0 else "FAIL", n, falhas])
	quit(0 if falhas == 0 else 1)
