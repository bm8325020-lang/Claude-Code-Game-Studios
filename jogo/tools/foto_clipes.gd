# Folha de clipes do Mixamo (1 linha por clipe, 8 momentos) e medidas: duração, m/s do quadril, altura do quadril.
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 -s res://tools/foto_clipes.gd -- saida.png pacote/clipe,pacote/clipe,... [lado]
extends SceneTree

const N := 8


func _boneco(b: Node3D, lib: AnimationLibrary, clipe: String, t: float, p: Vector3, args: PackedStringArray) -> void:
	root.add_child(b)
	b.position = p
	b.rotation.y = deg_to_rad(float(args[2]) if args.size() > 2 else 40.0)
	var ap := AnimationPlayer.new()
	b.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", lib)
	ap.play(clipe)
	ap.seek(t, true)
	ap.pause()


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var clipes: PackedStringArray = args[1].split(",")
	root.size = Vector2i(1280, 160 * clipes.size())
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.2 * clipes.size()
	cam.position = Vector3(0, 0, 20)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-40, 30, 0)
	root.add_child(sol)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.45, 0.47, 0.5)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color.WHITE
	root.add_child(we)
	var passo: float = cam.size * (1280.0 / (160.0 * clipes.size())) / N
	for l in clipes.size():
		if clipes[l][1] == ":":  # clipe do jogo já montado, no corpo dele: z:andar_2@zr_xxx, j:morte
			var nome: String = clipes[l].substr(2)
			var zumbi: bool = clipes[l][0] == "z"
			var corpo: String = nome.get_slice("@", 1) if "@" in nome else Anims.JOGADOR
			nome = nome.get_slice("@", 0)
			var lb := Anims.adaptada(Anims.biblioteca_zumbi() if zumbi else Anims.biblioteca(), corpo)
			print("CLIPE %-22s %5.2f s" % [clipes[l], lb.get_animation(nome).length])
			for k in N:
				_boneco(Anims.boneco(corpo), lb, nome, lb.get_animation(nome).length * k / float(N), Vector3((k - N * 0.5 + 0.5) * passo, ((clipes.size() - 1) * 0.5 - l) * 2.2 - 1.0, 0), args)
			continue
		var lib := Anims._monta({"c": [clipes[l], 0.0, -1.0]}, ["c"] as Array[String])
		var a: Animation = lib.get_animation("c")
		var o: Animation = Anims._cache[clipes[l]]
		var t: int = o.find_track(NodePath(Anims.QUADRIL), Animation.TYPE_POSITION_3D)
		var p0: Vector3 = o.position_track_interpolate(t, 0.0)
		var p1: Vector3 = o.position_track_interpolate(t, o.length)
		print("CLIPE %-44s %5.2f s  anda (%.2f, %.2f)  %.2f m/s  quadril %.2f -> %.2f" % [clipes[l], o.length, p1.x - p0.x, p1.z - p0.z, Vector2(p1.x - p0.x, p1.z - p0.z).length() / o.length, p0.y, p1.y])
		for k in N:
			_boneco((load(Anims.MODELO) as PackedScene).instantiate(), lib, "c", a.length * k / float(N), Vector3((k - N * 0.5 + 0.5) * passo, ((clipes.size() - 1) * 0.5 - l) * 2.2 - 1.0, 0), args)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png(args[0])
	quit()
