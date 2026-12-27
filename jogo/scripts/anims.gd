# Animações do Mixamo (X Bot), baixadas pelo usuário, misturadas com algumas da KayKit (CC0) que ficaram
# melhores (pulo, agachar, facão): essas são convertidas para o esqueleto do X Bot ao carregar. Os .fbx ficam em assets/mixamo/ e NÃO vão para o git
# (a licença do Mixamo não deixa redistribuir os arquivos brutos); quem clona precisa baixar de novo.
# O jogo pede animações por nome lógico ("parado", "andar"...); CLIPES diz qual arquivo toca e que trecho
# ("kaykit:<clipe>" = clipe do pacote KayKit convertido; "proprio:<nome>" = feito à mão em golpes.gd).
# Variante "<nome>_p" = mesma ação segurando a pistola (o Jogador usa quando a pistola está na mão).
class_name Anims
extends RefCounted

const PASTA: String = "res://assets/mixamo/"
const MODELO: String = "res://assets/mixamo/xbot.fbx"
## Personagens com roupa e textura (Mixamo, mesmo esqueleto do X Bot): o jogador é fixo por enquanto (editor de
## personagem fica para depois); os zumbis variam entre os três; o chefe é o parasita.
const JOGADOR: String = "remy"
## (repetidos = mais comuns; o nome do zumbi sorteia um)
const ZUMBIS: Array[String] = ["zumbi_policial", "zumbi_mulher", "zumbi_soldado", "zumbi_policial", "zumbi_mulher", "zumbi_rastejante",
	"zumbi_policial"]
## modelos de cada tipo (dono: "os zumbis são sempre os mesmos"): o nome do zumbi sorteia um deles
const MODELOS_TIPO: Dictionary = {
	# 31/10 (dono: "zumbis com cara de criança"): saíram escoteira, esqueleto, mutante e sobrevivente; entraram os
	# realistas do Sketchfab (assets/zumbis, CC BY, créditos em assets/zumbis/CREDITOS.txt)
	# 06/11 (dono: "o zumbi tá feio, nem parece, nem dá medo"): entraram zr_lb_* (LokitoBlu, Sketchfab CC BY: pele
	# podre, roupa rasgada, sangue), postos no esqueleto do X Bot por tools/blender/zumbi_rig_xbot.py; saíram
	# zumbi_mulher, zr_homem (câmera na cabeça) e zr_homem3 (cópia do soldado)
	# 13/11 (dono: "zumbis realistas"): saíram zumbi_policial e zumbi_soldado (bonecos do Mixamo); entrou zr_detetive
	# (Sketchfab CC BY). zr_andarilho e zr_homem_p foram tentados e saíram (ficaram minúsculo/esticado no rig_xbot)
	"zumbi_policial": ["zr_detetive", "zr_lb_homem", "zr_detetive"],
	"zumbi_mulher": ["zr_lb_mulher", "zr_lb_mulher2", "zr_mulher", "zr_mulher2"],
	"zumbi_soldado": ["zr_lb_homem", "zr_detetive"],
	"corvo": [JOGADOR],  # Os Corvos: gente viva (o mesmo modelo do jogador, de roupa preta)
	"zumbi_rastejante": ["zr_lb_homem", "zr_lb_mulher2", "zr_mulher"],
}
const CHEFE: String = "chefe_parasita"
const ALTURA_XBOT: float = 1.81  # as animações foram feitas para essa altura (posição do quadril)


static var _rest_xbot: Dictionary = {}


## Giro que leva o espaço do osso `osso` do esqueleto `esq` para o mesmo osso do X Bot (na pose de descanso):
## o que foi medido na mão do X Bot fica certo em qualquer personagem do Mixamo.
static func ajuste_osso(esq: Skeleton3D, osso: String) -> Basis:
	if not _rest_xbot.has(osso):
		var x: Node = (load(MODELO) as PackedScene).instantiate()
		var ex: Skeleton3D = x.find_children("*", "Skeleton3D", true, false)[0]
		_rest_xbot[osso] = ex.get_bone_global_rest(ex.find_bone(osso)).basis.orthonormalized()
		x.free()
	var i: int = esq.find_bone(osso)
	if i < 0:
		return Basis.IDENTITY
	return esq.get_bone_global_rest(i).basis.orthonormalized().inverse() * (_rest_xbot[osso] as Basis)


## Instancia um personagem de assets/mixamo/personagens/ com a altura do X Bot (assim o quadril das
## animações cai no lugar certo). Sem o arquivo (clone sem os .fbx), cai no X Bot.
## Mochila nas costas (06/11, dono; Sketchfab CC BY, assets/mundo/props/mochila): presa ao osso do tronco para
## acompanhar o corpo; sem sombra e some de longe (celular). Frente do personagem = +Z do modelo.
static func poe_mochila(raiz: Node3D) -> void:
	if Rede.servidor_sem_tela or not ResourceLoader.exists("res://assets/mundo/props/mochila/mochila.gltf"):
		return
	# shortcut: presa no corpo (raiz), não no osso do tronco: não balança com a corrida; trocar se ficar estranho
	var m: Node3D = (load("res://assets/mundo/props/mochila/mochila.gltf") as PackedScene).instantiate()
	m.name = "Mochila"
	m.scale = Vector3.ONE * 0.8
	m.position = Vector3(0, 0.98, -0.2)
	m.rotation.y = MOCHILA_GIRO
	raiz.add_child(m)
	for g: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = 45.0


const MOCHILA_GIRO: float = 0.0


## Arquivo do Mixamo pelo nome sem extensão: .fbx (baixado) ou .glb (recuperado de um pacote: tools/recupera_pck.gd).
static func arquivo(nome: String) -> String:
	var fbx: String = PASTA + nome + ".fbx"
	return fbx if ResourceLoader.exists(fbx) else PASTA + nome + ".glb"


static func boneco(nome: String) -> Node3D:
	var caminho: String = arquivo("personagens/" + nome)
	if ResourceLoader.exists("res://assets/zumbis/%s.glb" % nome):
		caminho = "res://assets/zumbis/%s.glb" % nome
	if Rede.servidor_sem_tela or not ResourceLoader.exists(caminho):  # servidor não desenha: boneco leve, sem textura
		return (load(MODELO) as PackedScene).instantiate()
	var r: Node3D = (load(caminho) as PackedScene).instantiate()
	var h: float = 0.0
	for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		h = maxf(h, (mi.transform * mi.get_aabb()).end.y)
		mi.set_meta("sem_estilo", true)  # 27/12: gente com roupa e pele de verdade (o Estilo deixava de massinha)
	var esq: Skeleton3D = r.find_children("*", "Skeleton3D", true, false)[0]
	if esq.get_parent() != r:  # glb do Blender: nó do objeto em cima do esqueleto; as trilhas querem "Skeleton3D:..."
		var pai: Node = esq.get_parent()
		pai.remove_child(esq)
		esq.owner = null
		r.add_child(esq)
		esq.name = "Skeleton3D"
		pai.free()
	esq.scale *= ALTURA_XBOT / h if h > 0.1 else 1.0  # *= : alguns arquivos já vêm com escala (centímetros)
	return r

## nome lógico -> [arquivo, início (s), fim (s, -1 = até o fim)]. Os golpes e a pistola são cortados no
## trecho útil (os clipes do Mixamo têm preparação e volta longas).
const CLIPES: Dictionary = {
	"parado": ["aventura/idle", 0.0, -1.0], "andar": ["aventura/walking", 0.0, -1.0],
	"trote": ["aventura/running", 0.0, -1.0], "correr": ["aventura/running", 0.0, -1.0],
	# 27/12 (dono: "mude as animações dos zumbis e outros"): saíram os clipes de boneco da KayKit (pulo, lado, costas,
	# morte) e os golpes feitos à mão; agora é captura de movimento do Mixamo
	"agachado": ["machado/crouch_idle", 0.0, -1.0], "agachado_andar": ["kaykit:Sneaking", 0.0, -1.0],
	"pulo_inicio": ["machado/unarmed_jump", 0.72, 1.05], "no_ar": ["aventura/falling_idle", 0.0, -1.0],
	"pouso": ["soltas/falling_to_landing", 0.3, 0.95],
	# de lado: pernas do pacote de rifle com os braços soltos (MISTURA)
	"lado_esq": ["rifle/strafe_2", 0.0, -1.0], "lado_dir": ["rifle/strafe", 0.0, -1.0],
	"tras": ["machado/unarmed_run_back", 0.0, -1.0],
	"morte": ["zumbi/zombie_dying", 0.35, -1.0], "atingido": ["rifle/hit_reaction", 0.0, -1.0],
	"conversa": ["aventura/idle_3", 0.0, -1.0], "pegar": ["soltas/pegar_chao", 0.7, 2.8],
	"golpe1": ["machado/standing_melee_attack_horizontal", 0.35, 1.65], "golpe2": ["machado/standing_melee_attack_backhand", 0.55, 2.0],
	"golpe3": ["machado/standing_melee_attack_downward", 0.3, 1.6],
	"escalar": ["soltas/escalar", 0.0, -1.0],  # agarra a beirada e sobe (a subida fica no corpo, não no clipe)
	"pistola_mira": ["soltas/shooting", 0.0, 0.1], "pistola_tiro": ["soltas/shooting", 0.13, 0.6],
	"pistola_recarga": ["soltas/reloading", 0.0, 2.75],
	"agachado_p": ["pistola/pistol_kneeling_idle", 0.0, -1.0],
	"parado_p": ["pistola/pistol_idle", 0.0, -1.0], "andar_p": ["pistola/pistol_walk", 0.0, -1.0],
	"trote_p": ["pistola/pistol_run", 0.0, -1.0], "correr_p": ["pistola/pistol_run", 0.0, -1.0],
	"lado_esq_p": ["pistola/pistol_strafe", 0.0, -1.0], "lado_dir_p": ["pistola/pistol_strafe_2", 0.0, -1.0],
	"tras_p": ["pistola/pistol_run_backward", 0.0, -1.0],
	# armas longas (metralhadora, espingarda, fuzil, sniper): as duas mãos na arma, coronha no ombro
	"parado_r": ["rifle/rifle_aiming_idle", 0.0, -1.0], "andar_r": ["rifle/walking", 0.0, -1.0],
	"trote_r": ["rifle/rifle_run", 0.0, -1.0], "correr_r": ["rifle/rifle_run", 0.0, -1.0],
	"lado_esq_r": ["rifle/strafe_2", 0.0, -1.0], "lado_dir_r": ["rifle/strafe", 0.0, -1.0],
	"tras_r": ["rifle/run_backwards", 0.0, -1.0], "agachado_r": ["pistola/pistol_kneeling_idle", 0.0, -1.0],
	"longa_mira": ["rifle/rifle_aiming_idle", 0.0, 0.1], "longa_tiro": ["rifle/firing_rifle", 0.0, -1.0],
	"longa_recarga": ["rifle/reloading", 0.0, -1.0],
}
## Clipe montado: pernas do clipe e, por cima, os braços de outro ("bracos", quanto) e o tronco dobrado ("dobra", graus
## para a frente). É o que faz cada infectado andar de um jeito com poucas capturas.
const MISTURA: Dictionary = {
	"lado_esq": {"bracos": ["aventura/idle", 0.8]}, "lado_dir": {"bracos": ["aventura/idle", 0.8]},
	"pulo_inicio": {"bracos": ["aventura/idle", 0.35]}, "no_ar": {"bracos": ["aventura/idle", 0.6]},
	"pouso": {"bracos": ["aventura/idle", 0.45]}, "agachado_andar": {"bracos": ["machado/crouch_idle", 0.7]},
	"agachado_r": {"bracos": ["rifle/rifle_aiming_idle", 1.0]},
}
const MISTURA_ZUMBI: Dictionary = {
	"andar_2": {"bracos": ["zumbi2/zombie_idle_2", 0.8], "dobra": 10.0},   # bêbado, braço caído
	"andar_3": {"bracos": ["zumbi2/zombie_idle", 0.75], "dobra": 16.0},    # curvado
	"andar_4": {"bracos": ["zumbi2/zombie_scratch_idle", 0.7], "dobra": 6.0},  # um braço preso no peito
	"andar_5": {"bracos": ["zumbi2/zombie_idle_4", 0.85], "dobra": 3.0},   # quase gente, arrastado
	"andar_lento": {"bracos": ["zumbi2/zombie_idle", 0.9], "dobra": 12.0},
	"andar_rapido": {"bracos": ["zumbi2/zombie_idle_4", 0.6], "dobra": 14.0},
	"correr_2": {"bracos": ["zumbi2/zombie_running", 0.55], "dobra": 14.0},
	"correr_3": {"bracos": ["zumbi2/zombie_idle_2", 0.8], "dobra": 22.0},  # tronco jogado, braço pendurado
	"correr_rapido": {"dobra": 18.0},
	"correr_lento": {"bracos": ["zumbi2/walking", 0.7], "dobra": 10.0},
}
## o corpo do jogador já sobe no pulo: no clipe o quadril não passa da altura em pé
const SEM_SUBIDA: Array[String] = ["pulo_inicio", "no_ar", "pouso"]
const NAO_REPETE: Array[String] = ["escalar", "morte", "pegar", "pulo_inicio", "pouso", "golpe1", "golpe2", "golpe3", "pistola_tiro", "pistola_recarga", "longa_tiro", "longa_recarga", "atingido"]
const QUADRIL: String = "Skeleton3D:mixamorig_Hips"
## Clipes do KayKit cujos braços abrem demais (em T no começo do pulo, de avião agachado): os braços são
## puxados para os do "parado" nesse tanto (0 = original, 1 = braços do parado). Pernas e tronco não mudam.
const BRACOS_CALMOS: Dictionary = {}
const BRACOS: Array[String] = ["Shoulder", "Arm", "ForeArm", "Hand"]
## clipes tocados mais rápido que o original (x vezes), para caber no tempo do jogo
const ACELERA: Dictionary = {"pegar": 1.75, "morte": 1.35, "golpe1": 1.55, "golpe2": 1.6, "golpe3": 1.3}

## Velocidade (m/s) em que cada clipe de locomoção parece natural (deslocamento do quadril no clipe original);
## o clipe é escalado pela velocidade real para os pés não deslizarem.
const VELOCIDADE: Dictionary = {"andar": 1.8, "trote": 4.7, "correr": 5.5, "agachado_andar": 1.4,
	"lado_esq": 2.83, "lado_dir": 3.31, "tras": 2.12,
	"andar_r": 1.0, "trote_r": 3.02, "correr_r": 3.02, "lado_esq_r": 2.83, "lado_dir_r": 3.31, "tras_r": 2.59,
	"andar_p": 2.7, "trote_p": 5.0, "correr_p": 5.5, "lado_esq_p": 2.25, "lado_dir_p": 2.5, "tras_p": 3.5}

## Zumbi: mesmo esqueleto (X Bot), animações dos pacotes de zumbi.
const CLIPES_ZUMBI: Dictionary = {
	"parado": ["zumbi2/zombie_idle", 0.0, -1.0], "andar": ["zumbi2/walking", 0.0, -1.0],
	"correr": ["zumbi2/zombie_running", 0.0, -1.0], "ataque": ["zumbi2/zombie_punching", 0.0, -1.0],
	"dano": ["zumbi2/zombie_reaction_hit", 0.0, 0.7], "grito": ["zumbi/zombie_scream", 0.0, 1.8],
	"deitado": ["zumbi2/zombie_stand_up", 0.0, 0.5], "levantar": ["zumbi2/zombie_stand_up", 1.2, 2.7], "morte": ["zumbi/zombie_death", 0.0, -1.0],
	# jeito de andar de cada tipo (Zumbi.TIPOS): corredora rápida, soldado cambaleando pesado
	"andar_rapido": ["machado/unarmed_walk_forward", 0.0, -1.0], "correr_rapido": ["machado/unarmed_run_forward", 0.0, -1.0],
	# 27/12: o andar do soldado era o clipe do tropeço (caía e levantava sem parar) e as corridas eram a mesma captura
	"andar_lento": ["rifle/walking", 0.0, -1.0], "correr_lento": ["machado/standing_run_forward", 0.0, -1.0],
	"correr_2": ["machado/standing_run_forward", 0.0, -1.0], "correr_3": ["rifle/rifle_run", 0.0, -1.0],
	# 31/10 (dono: "todo mundo andando igual é horrível"): variações; cada zumbi escolhe as suas pelo nome (Zumbi.VARIANTES)
	"parado_2": ["zumbi2/zombie_idle_2", 0.0, -1.0], "parado_3": ["zumbi2/zombie_idle_3", 0.0, -1.0],
	"parado_4": ["zumbi2/zombie_idle_4", 0.0, -1.0], "parado_coca": ["zumbi2/zombie_scratch_idle", 0.0, -1.0],
	"parado_agonia": ["zumbi2/zombie_agonizing", 0.0, -1.0], "parado_5": ["zumbi/zombie_idle", 0.0, -1.0],
	"andar_2": ["machado/standing_walk_forward", 0.0, -1.0], "andar_3": ["rifle/walking", 0.0, -1.0],
	"andar_4": ["zumbi2/walking", 0.0, -1.0], "andar_5": ["aventura/walking", 0.0, -1.0],
	"morte_2": ["zumbi/zombie_dying", 0.3, -1.0], "morte_3": ["zumbi2/zombie_stumbling", 1.3, 4.4],
	"ataque_6": ["zumbi/zombie_neck_bite", 0.3, 2.3],
	"ataque_2": ["zumbi2/zombie_punching_2", 0.0, -1.0], "ataque_3": ["zumbi2/zombie_attack", 0.0, -1.0],
	"ataque_4": ["zumbi2/zombie_headbutt", 0.0, -1.0], "ataque_5": ["zumbi/zombie_attack", 0.0, -1.0],
	"dano_2": ["zumbi2/zombie_reaction_hit_2", 0.0, 0.9],
	# comendo um corpo (ajoelhado) e o rastejante (sem as pernas: arrasta no chão; perto, vem de quatro)
	"comendo": ["zumbi/zombie_biting_2", 0.0, -1.0],
	"rastejar": ["zumbi/zombie_crawl", 0.0, -1.0], "rastejar_rapido": ["zumbi/running_crawl", 0.0, -1.0],
}
const NAO_REPETE_ZUMBI: Array[String] = ["ataque", "dano", "morte", "grito", "levantar", "morte_2", "morte_3", "ataque_6"]
const VELOCIDADE_ZUMBI: Dictionary = {"andar": 0.56, "correr": 3.1, "andar_rapido": 1.02, "correr_rapido": 2.73,
	"andar_lento": 1.0, "correr_lento": 2.54, "andar_2": 1.05, "andar_3": 1.0, "andar_4": 0.56, "andar_5": 1.8,
	"correr_2": 2.54, "correr_3": 3.02, "rastejar": 0.43, "rastejar_rapido": 2.2}

static var _lib: AnimationLibrary
static var _lib_zumbi: AnimationLibrary
static var _cache: Dictionary = {}


## Biblioteca para um AnimationPlayer filho da raiz do modelo (trilhas "Skeleton3D:mixamorig_<osso>").
static func biblioteca() -> AnimationLibrary:
	if _lib == null:
		_lib = _monta(CLIPES, NAO_REPETE, MISTURA)
		_acalma_bracos(_lib)
	return _lib


## Biblioteca do zumbi (mesmo formato de trilhas).
static var _adaptadas: Dictionary = {}


## As animações (feitas no X Bot) adaptadas a um personagem: cada osso gira o mesmo tanto a partir da pose de
## descanso DELE (q = descanso_dele * descanso_xbot⁻¹ * q_xbot). Sem isso, ossos com descanso diferente (pescoço,
## ombros) ficam tortos — a cabeça olhava para o céu. Uma cópia por personagem, feita uma vez.
static func adaptada(base: AnimationLibrary, nome: String) -> AnimationLibrary:
	if Rede.servidor_sem_tela:
		return base  # o servidor usa o X Bot (boneco leve) e nem anima
	var chave: String = nome + ("#z" if base == _lib_zumbi else "")
	if _adaptadas.has(chave):
		return _adaptadas[chave]
	var x: Node = (load(MODELO) as PackedScene).instantiate()
	var ex: Skeleton3D = x.find_children("*", "Skeleton3D", true, false)[0]
	var b: Node = boneco(nome)
	var eb: Skeleton3D = b.find_children("*", "Skeleton3D", true, false)[0]
	var troca: Dictionary = {}  # caminho do osso -> giro de correção
	for i in ex.get_bone_count():
		var j: int = eb.find_bone(ex.get_bone_name(i))
		if j >= 0:
			var c: Quaternion = eb.get_bone_rest(j).basis.get_rotation_quaternion() * ex.get_bone_rest(i).basis.get_rotation_quaternion().inverse()
			if c.angle_to(Quaternion.IDENTITY) > 0.02:
				troca[NodePath("Skeleton3D:" + ex.get_bone_name(i))] = c
	# o quadril é posição (não giro): na escala do esqueleto dele
	var i_q: int = eb.find_bone("mixamorig_Hips")
	var razao: float = eb.get_bone_rest(i_q).origin.length() / maxf(ex.get_bone_rest(ex.find_bone("mixamorig_Hips")).origin.length(), 0.001)
	x.free()
	b.free()
	var lib := AnimationLibrary.new()
	for n: StringName in base.get_animation_list():
		var a: Animation = base.get_animation(n).duplicate(true)
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D and troca.has(a.track_get_path(t)):
				var c: Quaternion = troca[a.track_get_path(t)]
				for k in a.track_get_key_count(t):
					a.track_set_key_value(t, k, (c * (a.track_get_key_value(t, k) as Quaternion)).normalized())
			elif a.track_get_type(t) == Animation.TYPE_POSITION_3D and absf(razao - 1.0) > 0.01:
				for k in a.track_get_key_count(t):
					a.track_set_key_value(t, k, (a.track_get_key_value(t, k) as Vector3) * razao)
		lib.add_animation(n, a)
	_adaptadas[chave] = lib
	return lib


static func biblioteca_zumbi() -> AnimationLibrary:
	if _lib_zumbi == null:
		_lib_zumbi = _monta(CLIPES_ZUMBI, NAO_REPETE_ZUMBI, MISTURA_ZUMBI)
	return _lib_zumbi


## Clipe .glb recuperado do pacote (tools/recupera_pck.gd): sem malha, os ossos vêm como nós ("mixamorig_Hips/mixamorig_Spine").
## Aqui voltam a ser trilhas de osso ("Skeleton3D:mixamorig_Spine"), como nos .fbx.
static func _no_esqueleto(a: Animation) -> Animation:
	if a.get_track_count() == 0 or String(a.track_get_path(0)).begins_with("Skeleton3D"):
		return a
	a = a.duplicate(true)
	for t in a.get_track_count():
		a.track_set_path(t, NodePath("Skeleton3D:" + String(a.track_get_path(t)).get_file()))
	return a


static func _cru(nome: String) -> Animation:
	if not _cache.has(nome):
		if nome.begins_with("proprio:"):
			_cache[nome] = Golpes.cria(nome.get_slice(":", 1))
		elif nome.begins_with("kaykit:"):
			_cache[nome] = Retarget.converte(nome.get_slice(":", 1))
		else:
			var cena: Node = (load(arquivo(nome)) as PackedScene).instantiate()
			_cache[nome] = _no_esqueleto((cena.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).get_animation("mixamo_com"))
			cena.free()
	return _cache[nome]


# braços de outro clipe e tronco dobrado por cima das pernas deste (MISTURA)
static func _mistura(a: Animation, m: Dictionary) -> void:
	if m.has("bracos"):
		var b: Animation = _cru(m.bracos[0])
		for t in a.get_track_count():
			var osso: String = String(a.track_get_path(t)).get_slice(":", 1)
			if a.track_get_type(t) != Animation.TYPE_ROTATION_3D or not (osso.contains("Arm") or osso.contains("Hand") or osso.contains("Shoulder")):
				continue
			var tb: int = b.find_track(a.track_get_path(t), Animation.TYPE_ROTATION_3D)
			if tb < 0:
				continue
			for k in a.track_get_key_count(t):
				# vai e volta devagar no clipe dos braços: a emenda da volta não pula
				var f: float = 0.5 - 0.5 * cos(TAU * a.track_get_key_time(t, k) / a.length)
				var q: Quaternion = a.track_get_key_value(t, k)
				a.track_set_key_value(t, k, q.slerp(b.rotation_track_interpolate(tb, f * minf(b.length, a.length) * 0.5), float(m.bracos[1])))
	if m.has("dobra"):
		for osso: String in ["mixamorig_Spine", "mixamorig_Spine1"]:
			var t: int = a.find_track(NodePath("Skeleton3D:" + osso), Animation.TYPE_ROTATION_3D)
			if t < 0:
				continue
			var g := Quaternion(Vector3.RIGHT, deg_to_rad(float(m.dobra)) * 0.5)
			for k in a.track_get_key_count(t):
				a.track_set_key_value(t, k, (g * (a.track_get_key_value(t, k) as Quaternion)).normalized())


static func _monta(clipes: Dictionary, nao_repete: Array[String], mistura: Dictionary = {}) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	for logico: String in clipes:
		var c: Array = clipes[logico]
		var a: Animation = _corta(_cru(c[0]), c[1], c[2])
		_no_lugar(a, not logico in nao_repete)
		if mistura.has(logico):
			_mistura(a, mistura[logico])
		if logico in SEM_SUBIDA:
			var th: int = a.find_track(NodePath(QUADRIL), Animation.TYPE_POSITION_3D)
			for k in a.track_get_key_count(th):
				var ph: Vector3 = a.track_get_key_value(th, k)
				a.track_set_key_value(th, k, Vector3(ph.x, minf(ph.y, 0.98), ph.z))
		if logico == "escalar":
			_tira_subida(a)
		if ACELERA.has(logico):
			for t in a.get_track_count():
				for k in a.track_get_key_count(t):
					a.track_set_key_time(t, k, a.track_get_key_time(t, k) / ACELERA[logico])
			a.length /= ACELERA[logico]
		a.loop_mode = Animation.LOOP_NONE if logico in nao_repete else Animation.LOOP_LINEAR
		lib.add_animation(logico, a)
	return lib


static func _acalma_bracos(lib: AnimationLibrary) -> void:
	var ref: Animation = lib.get_animation("parado")
	for logico: String in BRACOS_CALMOS:
		var a: Animation = lib.get_animation(logico)
		for lado in ["Left", "Right"]:
			for osso in BRACOS:
				var trilha := NodePath("Skeleton3D:mixamorig_%s%s" % [lado, osso])
				var t: int = a.find_track(trilha, Animation.TYPE_ROTATION_3D)
				var tr: int = ref.find_track(trilha, Animation.TYPE_ROTATION_3D)
				if t < 0 or tr < 0:
					continue
				for k in a.track_get_key_count(t):
					var q: Quaternion = a.track_get_key_value(t, k)
					var calmo: Quaternion = ref.rotation_track_interpolate(tr, fmod(a.track_get_key_time(t, k), ref.length))
					a.track_set_key_value(t, k, q.slerp(calmo, BRACOS_CALMOS[logico]))


# cópia só com as chaves entre ini e fim (fim < 0 = até o fim), começando em 0
static func _corta(orig: Animation, ini: float, fim: float) -> Animation:
	if fim < 0.0:
		fim = orig.length
	var a := Animation.new()
	a.length = fim - ini
	for t in orig.get_track_count():
		var nt: int = a.add_track(orig.track_get_type(t))
		a.track_set_path(nt, orig.track_get_path(t))
		a.track_set_interpolation_type(nt, orig.track_get_interpolation_type(t))
		for k in orig.track_get_key_count(t):
			var tk: float = orig.track_get_key_time(t, k)
			if tk >= ini - 0.001 and tk <= fim + 0.001:
				a.track_insert_key(nt, tk - ini, orig.track_get_key_value(t, k))
		if a.track_get_key_count(nt) == 0:  # trilha sem chave no trecho: guarda o valor do início
			a.track_insert_key(nt, 0.0, orig.value_track_interpolate(t, ini) if orig.track_get_type(t) == Animation.TYPE_VALUE
				else _amostra(orig, t, ini))
	return a


static func _amostra(a: Animation, t: int, tempo: float) -> Variant:
	match a.track_get_type(t):
		Animation.TYPE_POSITION_3D:
			return a.position_track_interpolate(t, tempo)
		Animation.TYPE_ROTATION_3D:
			return a.rotation_track_interpolate(t, tempo)
		_:
			return a.scale_track_interpolate(t, tempo)


# tira o deslocamento do quadril no chão (o clipe anda no lugar; quem move é o CharacterBody3D)
# o quadril sobe ao longo do clipe (pendurado → em pé em cima): o corpo do jogador já sobe junto, então tira a
# subida em linha reta (fica só o balanço do quadril), começando na altura em pé
const QUADRIL_EM_PE: float = 0.88  # m, no X Bot
static func _tira_subida(a: Animation) -> void:
	var tp: int = a.find_track(NodePath(QUADRIL), Animation.TYPE_POSITION_3D)
	var n: int = a.track_get_key_count(tp) if tp >= 0 else 0
	if n < 2:
		return
	var y0: float = (a.track_get_key_value(tp, 0) as Vector3).y
	var y1: float = (a.track_get_key_value(tp, n - 1) as Vector3).y
	for k in n:
		var p: Vector3 = a.track_get_key_value(tp, k)
		var t: float = a.track_get_key_time(tp, k) / a.length
		a.track_set_key_value(tp, k, Vector3(p.x, p.y - y0 - (y1 - y0) * t + QUADRIL_EM_PE, p.z))


# (nos clipes que repetem fica o gingado do quadril: só sai o avanço em linha reta)
static func _no_lugar(a: Animation, ginga: bool = false) -> void:
	var tp: int = a.find_track(NodePath(QUADRIL), Animation.TYPE_POSITION_3D)
	if tp >= 0 and a.track_get_key_count(tp) > 0:
		var p0: Vector3 = a.track_get_key_value(tp, 0)
		var p1: Vector3 = a.track_get_key_value(tp, a.track_get_key_count(tp) - 1)
		for k in a.track_get_key_count(tp):
			var p: Vector3 = a.track_get_key_value(tp, k)
			var reto: Vector3 = p0.lerp(p1, a.track_get_key_time(tp, k) / maxf(a.length, 0.001))
			a.track_set_key_value(tp, k, Vector3(p.x - reto.x, p.y, p.z - reto.z) if ginga else Vector3(p0.x, p.y, p0.z))


static var _longa: Basis = Basis.IDENTITY
## Giro da arma longa no espaço da mão direita (X Bot): na pose de mira do rifle, o cano aponta para a frente do corpo.
static func arma_longa_na_mao() -> Basis:
	if _longa != Basis.IDENTITY:
		return _longa
	var x: Node = (load(MODELO) as PackedScene).instantiate()
	var e: Skeleton3D = x.find_children("*", "Skeleton3D", true, false)[0]
	var a: Animation = _cru("rifle/rifle_aiming_idle")
	for t in a.get_track_count():
		var i: int = e.find_bone(String(a.track_get_path(t)).get_slice(":", 1))
		if i >= 0 and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			e.set_bone_pose_rotation(i, a.rotation_track_interpolate(t, 0.0))
	var d: Transform3D = e.get_bone_global_pose(e.find_bone("mixamorig_RightHand"))
	var z := Vector3.BACK  # o clipe mira reto para a frente do corpo
	var lado: Vector3 = Vector3.UP.cross(z).normalized()
	_longa = d.basis.orthonormalized().inverse() * Basis(lado, z.cross(lado), z)
	x.free()
	return _longa


## Tamanho acumulado do osso até o corpo: cada personagem veio numa escala, e o que fica na mão desfaz isso (27/12: as
## armas apareciam com metade do tamanho, escondidas na mão).
static func escala_ate(no: Node3D, corpo: Node) -> float:
	var e: float = 1.0
	var n: Node = no
	while n and n != corpo:
		if n is Node3D:
			e *= (n as Node3D).scale.x
		n = n.get_parent()
	return maxf(absf(e), 0.001)
