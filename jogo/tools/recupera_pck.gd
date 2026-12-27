# Recupera modelos que não ficam no git (Mixamo, CGTrader) de um pacote já exportado (.pck do servidor ou assets do APK),
# gravando .glb de novo em assets/. Rodar num projeto vazio, com tela (xvfb), para as malhas e texturas poderem ser lidas:
#   xvfb-run -a godot --path <projeto vazio> --rendering-driver opengl3 -s <jogo>/tools/recupera_pck.gd -- <pck> <pasta jogo> <res://a.fbx> ...
extends SceneTree


func _init() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	if not ProjectSettings.load_resource_pack(a[0]):
		push_error("não abriu " + a[0])
		quit(1)
		return
	for k in range(2, a.size()):
		var cena: Node = (load(a[k]) as PackedScene).instantiate()
		var feitas: Dictionary = {}
		for mi: MeshInstance3D in cena.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
				if m == null:
					continue
				for p in [BaseMaterial3D.TEXTURE_ALBEDO, BaseMaterial3D.TEXTURE_NORMAL, BaseMaterial3D.TEXTURE_METALLIC, BaseMaterial3D.TEXTURE_ROUGHNESS]:
					var t: Texture2D = m.get_texture(p)
					if t == null or t is ImageTexture:
						continue
					if not feitas.has(t):  # o .glb pede imagem sem compressão de vídeo
						var im: Image = t.get_image()
						if im.is_compressed():
							im.decompress()
						im.clear_mipmaps()
						feitas[t] = ImageTexture.create_from_image(im)
						(feitas[t] as ImageTexture).resource_name = "%s_%d" % [a[k].get_file().get_basename(), feitas.size()]
					m.set_texture(p, feitas[t])
		var doc := GLTFDocument.new()
		var est := GLTFState.new()
		var e: int = doc.append_from_scene(cena, est)
		var destino: String = a[1].path_join(a[k].trim_prefix("res://").get_basename() + ".glb")
		DirAccess.make_dir_recursive_absolute(destino.get_base_dir())
		e = doc.write_to_filesystem(est, destino) if e == OK else e
		print("RECUPERA ", a[k], " -> ", destino, " erro ", e, " texturas ", feitas.size())
		cena.free()
	quit()
