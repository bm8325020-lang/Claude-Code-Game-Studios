# Zumbi simples (mecânica 5): fica parado até ver ou ouvir alguém, vai até a pessoa desviando dos obstáculos
# (malha de navegação), ataca de perto, cambaleia quando leva golpe ou tiro, morre e levanta de novo no
# mesmo lugar depois de um tempo (por enquanto, para dar para treinar).
# Mecânica 6: ouve tiro (Zumbi.barulho) e vai até o lugar do barulho; chegando, procura em volta e, se não
# achar ninguém, volta para casa.
# Mecânica 7: chama a horda. Ao achar alguém, para e grita; os zumbis a até GRITO_RAIO sem alvo vêm atrás da
# mesma pessoa, mesmo sem ver. Grita no máximo uma vez a cada GRITO_PAUSA (os chamados não gritam de novo).
# Mecânica 8: cercar. Vários atrás da mesma pessoa se espalham em volta dela (cada um vai para um lado, na
# ordem em que já estão, para não se cruzarem) e só fecham quando chegam perto.
# Mecânica 10: tocaia. Zumbi de tocaia fica deitado no chão como morto; levanta e ataca (sem gritar) quando
# alguém passa a menos de EMBOSCA, quando há barulho perto ou quando leva golpe. Depois de morto, deita de novo.
# Mecânica 12: porta fechada no caminho segura o zumbi; ele soca a porta até arrombar.
# Mecânica 17: chefe. Maior (ESCALA_CHEFE), 400 de vida, soco de 35 que empurra longe, mais lento, não foge
# e só cambaleia com golpe forte.
# Mecânica 16: patrulha. Zumbi com `rota` anda de ponto em ponto (parando um pouco em cada) em vez de ficar
# parado em casa; depois de perseguir ou procurar, volta para a rota.
# Mecânica 13: esperto contra tiro. Com alguém mirando a pistola nele de longe, vem em ziguezague; com pouca
# vida, foge um tempo correndo para longe e depois volta.
# Quem decide tudo é o servidor (ou o aparelho jogando sozinho); os outros só recebem posição, giro,
# animação e vida. Golpe e tiro de um cliente viram um pedido para o servidor.
class_name Zumbi
extends CharacterBody3D

const VIDA_MAX: int = 150  # dono: zumbis estavam fracos (era 100)
const VISAO: float = 18.0          # m: vê o jogador a essa distância (se nada tapa); 07/11 dono: "detecta muito longe" (era 30)
const VISAO_CONE: float = 0.35     # só vê na frente (cos ~70°); mais perto que VISAO_PERTO sente de qualquer lado
const VISAO_PERTO: float = 4.0
## 07/11 (dono: "coloca eles pra rondar, meio mortos"): zumbi sem nada a fazer anda devagar em volta de casa
const RONDA_RAIO: float = 22.0
const RONDA_VEL: float = 0.55      # m/s, arrastando o pé
const RONDA_A_CADA: Vector2 = Vector2(8.0, 20.0)
var _ronda_t: float = 0.0
static var ronda_ligada: bool = true  # testes que medem posição desligam
var _rondando: bool = false
const OUVE: float = 6.5            # m: percebe mesmo sem ver (passos, barulho); 9 ouvia longe demais
const DESISTE: float = 50.0        # m: perde o alvo
const ANDAR: float = 1.2           # m/s: alvo longe (1,4 antes; dono 31/10: "nerfe a velocidade")
const CORRER: float = 3.0          # m/s: alvo a menos de PERTO (4,6 e depois 3,7 eram rápidos demais: dono 31/10)
const PERTO: float = 22.0
const ALCANCE: float = 1.35        # m: começa o ataque
const ALCANCE_ACERTO: float = 1.8  # m: o soco ainda pega se o alvo estiver até aqui na hora
const ALTURA_ATAQUE: float = 1.3   # m de diferença de altura: mais que isso não alcança (telhado, escada)
const DANO: int = 20  # 28 era forte demais (dono 31/10, vídeo); 22 antes de 30/10
const ACERTO: float = 0.45         # fração do clipe de ataque em que o soco pega
const CAMBALEIO: float = 0.25      # s parado depois de levar golpe
const MORTO_POR: float = 300.0     # s até outro zumbi aparecer no lugar (era 8: matava e levantava na hora)
const RENASCE_LONGE: float = 70.0  # m: só volta se ninguém está perto do corpo nem de casa
const GIRO: float = 7.0
const GRAVIDADE: float = 24.0
const RAIO: float = 0.35
const ALTURA: float = 1.75
const VAI_OUVIR: float = 2.0       # m/s indo até um barulho
const PROCURA: float = 4.0         # s olhando em volta onde ouviu
const VOLTA: float = 0.9           # m/s voltando para casa
const GRITO_RAIO: float = 14.0
const GRITO_CHANCE: float = 0.3  # senão só rosna baixo (avisa quem está perto sem chamar a horda)
const GRITO_PAUSA: float = 20.0
const NOITE_VEL: float = 1.15       # à noite: mais rápido,
const NOITE_DANO: float = 1.25       # bate mais forte
const NOITE_OUVE: float = 1.4        # e ouve mais longe (as notas: "à noite ficam muito mais fortes")
# barulho de quem se mexe (mods de zumbi do GTA V, 05/11: correr e carro chamam de longe, agachado quase não)
const OUVE_CORRENDO: float = 2.0     # x OUVE: 13 m de dia
const OUVE_AGACHADO: float = 0.5     # x OUVE: 3,3 m de dia
const OUVE_CARRO: float = 15.0       # m: motor ligado (jogador dentro do carro)
# mods do GTA V (05/11): de noite parte dos zumbis corre de longe
const CORREDOR_NOITE: float = 0.4    # chance do zumbi ser "noturno": de noite corre atrás do alvo a qualquer distância
const EMBOSCA: float = 4.0          # m: alguém passando assim perto acorda o zumbi deitado
const ACORDA_BARULHO: float = 10.0  # m: tiro até essa distância acorda o deitado
const VEL_LEVANTAR: float = 1.3
const ZIGUE: float = 0.0  # m/s de desvio quando alguém mira nele; dono 30/10: desviar era "criança" (era 2.2)
const ZIGUE_LONGE: float = 4.0     # m: mais perto que isso não desvia, ataca
const FOGE_VIDA: int = 0  # dono 30/10: zumbi fugindo/escondendo era "criança"; 0 = nunca foge
const FOGE_POR: float = 4.0
const ESCONDE_POR: float = 8.0     # com cobertura: fica escondido esse tempo (espiando) antes de voltar
const ABRIGO_RAIOS: Array[float] = [3.0, 5.0, 7.0, 9.0]
const CERCO: float = 3.0           # m: distância do ponto de cerco até o alvo
const FECHA: float = 1.8           # m: com o alvo colado assim, ataca mesmo sem ter chegado no seu lado

## altura (acima dos pés) a partir da qual o tiro conta como na cabeça (o zumbi anda curvado)
var altura_cabeca: float = 1.4
## zumbi chefe (vem nos dados do spawner)
var chefe: bool = false
const ESCALA_CHEFE: float = 1.35
const VIDA_CHEFE: int = 1500  # dono: chefe muito fraco (era 400)
const DANO_CHEFE: int = 55  # era 35
## Tipos de zumbi (vem do modelo): vida, dano, velocidade (× ANDAR/CORRER), animações de andar/correr e habilidade.
## Corredora: rápida e frágil, dá um BOTE de longe. Policial: médio, o soco AGARRA (deixa o jogador lento).
## Soldado: lento e duro, BLINDADO (leva menos dano e não cambaleia com golpe fraco).
const TIPOS: Dictionary = {
	"zumbi_mulher": {"nome": "Corredora", "vida": 110, "dano": 20, "vel": 1.1, "andar": "andar_rapido", "correr": "correr_rapido", "skill": "bote"},
	"zumbi_policial": {"nome": "Policial", "vida": VIDA_MAX, "dano": DANO, "vel": 1.0, "andar": "andar", "correr": "correr", "skill": "agarrao"},
	"zumbi_soldado": {"nome": "Soldado", "vida": 300, "dano": 38, "vel": 0.75, "andar": "andar_lento", "correr": "correr_lento", "skill": "blindado"},
	# 31/10: sem as pernas, se arrasta; perto vem de quatro, rápido. Baixinho: some atrás de carro e mato
	# 06/11 terror: Os Corvos, saqueadores vivos que tomaram o mercado (Zumbi reaproveitado: armado, avisa, atira,
	# se esconde e foge ferido; não morde, não grita, não come). Roupa preta e nome em cima da cabeça.
	"corvo": {"nome": "Corvo", "vida": 140, "dano": 12, "vel": 1.1, "andar": "andar", "correr": "correr", "skill": "humano"},
	"zumbi_rastejante": {"nome": "Rastejante", "vida": 70, "dano": 14, "vel": 0.6, "andar": "rastejar", "correr": "rastejar_rapido", "skill": "baixo"},
}
## Jeitos diferentes de cada clipe (Anims.CLIPES_ZUMBI): parado/andar/correr ficam fixos por zumbi (pelo nome, igual em
## todo aparelho); ataque e dano sorteiam a cada vez. O rastejante troca tudo pelo rastejar.
const VARIANTES: Dictionary = {
	"parado": ["parado", "parado_2", "parado_3", "parado_4", "parado_coca", "parado_agonia", "parado_5"],
	"andar": ["andar", "andar_2", "andar_3", "andar_4", "andar_5"], "andar_rapido": ["andar_rapido", "andar_2"], "andar_lento": ["andar_lento", "andar_3"],
	"correr": ["correr", "correr_2", "correr_3", "correr_rapido"], "correr_rapido": ["correr_rapido", "correr_3"],
	"morte": ["morte", "morte_2", "morte_3"],
	"ataque": ["ataque", "ataque_2", "ataque_3", "ataque_4", "ataque_5", "ataque_6"], "dano": ["dano", "dano_2"],
}
## Corvo: clipe lógico do zumbi -> clipe do jogador (Anims.CLIPES), sempre de pistola na mão
const HUMANO: Dictionary = {"parado": "parado_p", "andar": "andar_p", "correr": "correr_p", "ataque": "golpe1",
	"dano": "atingido", "grito": "parado_p", "deitado": "morte", "levantar": "parado_p", "morte": "morte"}
const SORTEIA_SEMPRE: Array[String] = ["ataque", "dano"]
const RASTEJANTE: Dictionary = {"parado": "rastejar", "ataque": "comendo", "dano": "rastejar", "grito": "rastejar",
	"deitado": "rastejar", "levantar": "rastejar"}
## Comendo um corpo (TLOU/RE): ajoelhado no corpo, quase surdo e cego até alguém chegar perto ou fazer barulho.
const COMENDO_PERCEBE: float = 0.4
const COMENDO_VE: float = 0.12  # de cabeça baixa no corpo: só vê quem chega bem perto
## Golpe forte derruba (quem não é soldado nem chefe): fica NO_CHAO_T no chão, levando QUEDA_MAIS de dano, e levanta.
const QUEDA_DANO: int = 35
const QUEDA_CHANCE: float = 0.45
const NO_CHAO_T: float = 2.2
const QUEDA_MAIS: float = 1.5
var _no_chao_t: float = 0.0
var come: bool = false
var chance_grito: float = GRITO_CHANCE
var _passo: float = 1.0           # ritmo próprio de cada um
const BOTE_DE: float = 3.0          # m: distância mínima e máxima para o bote
const BOTE_ATE: float = 6.5
const BOTE_VEL: float = 8.0         # m/s durante o bote
const BOTE_DUR: float = 0.35
const BOTE_INTERVALO: float = 6.0
const AGARRA_T: float = 2.0         # s que o jogador fica lento depois do soco do policial
## Mordida no pescoço (policial): agarra e tenta morder; o jogador se solta acertando o tempo (Jogador.mordida_t).
## Não se soltou em MORDIDA_T: morde (MORDIDA_DANO e infecção certa). Cada zumbi tenta de novo só depois de MORDIDA_ESPERA.
const MORDIDA_CHANCE: float = 0.35
const MORDIDA_T: float = 4.0
const MORDIDA_DANO: int = 35
const MORDIDA_ESPERA: float = 15.0
static var chance_mordida: float = MORDIDA_CHANCE  # testes que medem outra coisa zeram
const BLINDAGEM: float = 0.6        # o soldado leva 60% do dano
const BLINDADO_CAMBALEIA: int = 30  # e só cambaleia com golpe a partir disso
var tipo: String = "zumbi_policial"
## peer do caído cuja raid soltou este zumbi (0 = zumbi do mapa)
var raid: int = 0
## testes: força um tipo para todos os zumbis criados (vazio = escolhe pelo nome)
static var tipo_fixo: String = ""
var _dano: int = DANO
var _vel: float = 1.0
var noturno: bool = false  # sorteado no _ready (CORREDOR_NOITE); só vale de noite
## horda andarilha (Horda, mods do GTA V): id da horda (0 = não é), líder, ponto para onde marcha (INF = nenhum)
var horda: int = 0
var lider: bool = false
var marcha: Vector3 = Vector3.INF
var imune: bool = false  # líder com outro membro vivo: não toma dano (servidor decide)
const ESCALA_LIDER: float = 1.2
const VIDA_LIDER: int = 400
const CORPO_HORDA: float = 30.0  # s até o corpo de um zumbi de horda sumir
const DO_MORTO: int = -1  # horda: zumbi que levantou de um jogador morto (deitado; morto de novo, some)
const AMBIENTE: int = -2  # horda: zumbi da população em volta dos jogadores (Populacao; morto, some)
var _skill_t: float = 2.0
var _mordendo: float = -1.0  # servidor: s até morder (agarrado no jogador)
var _mordida_cd: float = 0.0
var _bote: float = 0.0
## mais longe que isso de todos os jogadores (e sem alvo) o zumbi dorme no servidor: economiza para caber mais gente
const DORME_DIST: float = 60.0
var _dormindo: bool = false
var _dorme_t: float = 0.0


# nada para fazer: sem alvo, sem patrulha, sem barulho para ir ver, sem procurar nem voltar, sem raid
const CAMINHO_REFAZ: float = 1.0  # m que o destino anda até pedir caminho novo
const PORTA_A_CADA: float = 0.2
const REFAZ_PERTO: float = 0.25    # s entre caminhos novos com o destino perto
const REFAZ_LONGE: float = 1.5     # e longe (o tempo cresce com a distância)
var _refaz_t: float = 0.0
## no máximo isso de caminhos novos por quadro de física, somando todos os zumbis (cada um custa ~5 ms no PC: a busca
## do polígono mais perto varre a malha da cidade); quem não coube segue o caminho velho e pede no próximo quadro
const PEDIDOS_POR_QUADRO: int = 1
static var _pedidos: int = 0
static var _pedidos_q: int = -1
const RETO_ATE: float = 25.0      # m: até aqui, com o caminho livre, vai reto sem a malha
var _reto: bool = false  # perto e sem nada no meio: vai reto sem a malha
var _porta_t: float = 0.0


## 12/11 anti-lag: zumbi dormindo (longe de todos e quieto) desliga o _process e o _physics_process dele; quem acorda é
## o `tique_sono` (main chama todo quadro; olha 1/30 dos dorminhocos por vez = cada um a cada ~0,5 s). Antes os 170 do
## mundo rodavam os dois todo quadro só para descobrir que estavam dormindo (~1/3 da CPU do jogo).
static var _sono: Array = []
static var _sono_i: int = 0
var _no_sono: bool = false


func _adormece() -> void:
	if _no_sono:
		return
	_no_sono = true
	_sono.append(self)
	set_physics_process(false)
	set_process(false)
	if modelo and not Rede.servidor_sem_tela:
		modelo.visible = _dist_jog < VE_ATE


func _desperta() -> void:
	if not _no_sono:
		return
	_no_sono = false
	_sono.erase(self)
	_dormindo = false
	_dorme_t = 0.5
	set_physics_process(true)
	set_process(true)


static func tique_sono() -> void:
	for k in maxi(1, ceili(_sono.size() / 30.0)):
		if _sono.is_empty():
			return
		_sono_i = (_sono_i + 1) % _sono.size()
		var v: Variant = _sono[_sono_i]
		if not is_instance_valid(v):
			_sono.remove_at(_sono_i)
			continue
		var z: Zumbi = v
		z._dist_jog = z._mais_perto()
		if not z._pensa_aqui() or not z._quieto() or z._dist_jog <= DORME_DIST or z.vida <= 0:
			z._desperta()
		elif z.modelo and not Rede.servidor_sem_tela:
			z.modelo.visible = z._dist_jog < VE_ATE


func _quieto() -> bool:
	return (dono == null or ordem == Ordem.PARADO) and alvo == null and raid == 0 and horda <= 0 and rota.is_empty() and not _indo_ouvir and _olhando_t <= 0.0 and not _voltando \
		and _foge_t <= 0.0 and _ataque_t < 0.0


## distância do jogador mais perto (INF = nenhum)
func _mais_perto() -> float:
	var d2: float = INF
	for j: Node3D in get_tree().get_nodes_in_group("jogadores"):
		d2 = minf(d2, j.global_position.distance_squared_to(global_position))
	return sqrt(d2)


func _alguem_perto(dist: float) -> bool:
	for j: Node3D in get_tree().get_nodes_in_group("jogadores"):
		if j.global_position.distance_squared_to(global_position) < dist * dist:
			return true
	return false
## Habilidade do chefe: pancada no chão (em vez do soco, de tempos em tempos): acerta todos em volta, até de costas
const PANCADA_RAIO: float = 4.0
const PANCADA_DANO: int = 40  # era 25
const PANCADA_INTERVALO: float = 7.0
var _pancada: bool = false
var _pancada_t: float = 3.0  # servidor: tempo até poder dar a próxima
var _vida_max: int = VIDA_MAX
var vida: int = VIDA_MAX:
	set(v):
		var antes: int = vida
		vida = v
		if is_inside_tree() and v <= 0 and antes > 0:
			_morre()
		elif is_inside_tree() and v > 0 and antes <= 0:
			_levanta()
var clipe_rede: String = "parado"
var pos_rede: Vector3
var rot_rede: float
var casa: Vector3                  # onde nasce e onde levanta
## nasce deitado de tocaia (vem nos dados do spawner)
var tocaia: bool = false
## raid (delegacia): tipo pedido pelo spawner, com arma de fogo (atira de longe) e morto fica morto por MORTO_RAID
var tipo_pedido: String = ""
## peer que pensa este zumbi (1 = servidor); dividir o peso entre os celulares da sala (31/10)
var pensa: int = 1
var armado: bool = false
var de_raid: bool = false
const MORTO_RAID: float = 900.0     # 15 min até a raid encher de novo
const TIRO_DE: float = 3.5          # m: mais perto que isso bate em vez de atirar
const TIRO_ATE: float = 18.0
const TIRO_MIRA: float = 0.6        # s parado mirando antes do tiro (dá para se esconder)
const TIRO_INTERVALO: float = 2.2
const TIRO_DANO: int = 14
const TIRO_CHANCE_PERTO: float = 0.75  # chance de acertar a TIRO_DE; cai até TIRO_CHANCE_LONGE em TIRO_ATE
const TIRO_CHANCE_LONGE: float = 0.25
var _tiro_cd: float = 1.0
var _mirando: float = -1.0
## pontos da patrulha (vazio = fica parado em casa)
var rota: Array = []
var _rota_i: int = 0
var _pausa_t: float = 0.0
var _deitado: bool = false
var _levantando: float = -1.0
var _forma: CollisionShape3D
var alvo: Jogador
## Zumbi da luta obrigatória da história (Tarefas): não desiste de você (nem no refúgio, nem de longe).
var luta: bool = false

var modelo: Node3D
var anim: AnimationPlayer
var _agente: NavigationAgent3D
var _clipe: String = ""
var _ataque_t: float = -1.0
var _acertou: bool = false
var _cambaleio: float = 0.0
var _morto_t: float = 0.0
var _procura_t: float = 0.0
var _ouvido: Vector3               # onde ouviu o último barulho
var _indo_ouvir: bool = false
var _olhando_t: float = 0.0        # > 0: chegou no barulho e está procurando em volta
var _voltando: bool = false
var _cerco_ang: float = NAN        # ângulo (em volta do alvo) do lado que este zumbi pegou; NAN = vai direto
var _fechando: bool = false        # já chegou no seu lado do cerco: agora vai direto no alvo
var _porta_alvo: Porta            # o soco em andamento é na porta
var _foge_t: float = 0.0           # > 0: fugindo
var _fugiu: bool = false           # já fugiu nesta vida (foge uma vez só)
var _rng_drop := RandomNumberGenerator.new()
var _abrigo: Vector3 = Vector3.INF # onde se esconder (INF = não achou: só corre para longe)
var _exposto_t: float = 0.0
var _zigue_t: float = 0.0
var _grito_t: float = -1.0         # >= 0: gritando (parado)
var _sem_gritar: float = 0.0       # > 0: não grita de novo ainda
var _som: AudioStreamPlayer3D
## gemidos gravados (Darsycho, CC0); um sorteado por grito
const SONS_GRITO: Array[String] = ["res://assets/sons/zumbi_grito_1.ogg", "res://assets/sons/zumbi_grito_2.ogg",
	"res://assets/sons/zumbi_grito_3.ogg"]
var _mat_pele: StandardMaterial3D


func _ready() -> void:
	noturno = randf() < CORREDOR_NOITE
	add_to_group("golpeavel")
	add_to_group("zumbis")
	collision_layer = 8
	collision_mask = 1 | Porta.CAMADA  # anti-lag (dono 06/11): zumbi não empurra zumbi, bando grande pesava na física
	floor_snap_length = 0.4
	var k: float = ESCALA_CHEFE if chefe else (ESCALA_LIDER if lider else 1.0)
	if chefe:
		_vida_max = VIDA_CHEFE
		vida = VIDA_CHEFE
		altura_cabeca *= k
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RAIO * k
	cap.height = ALTURA * k
	cs.shape = cap
	cs.position.y = ALTURA * k * 0.5
	add_child(cs)
	_forma = cs
	# o nome é o mesmo em todos os aparelhos: todos veem o mesmo zumbi
	if not chefe:
		aplica_tipo(tipo_fixo if tipo_fixo != "" else (tipo_pedido if tipo_pedido != "" else Anims.ZUMBIS[hash(String(name)) % Anims.ZUMBIS.size()]))
	if lider:
		_vida_max = VIDA_LIDER
		vida = VIDA_LIDER
		altura_cabeca *= k
	if not chefe and TIPOS[tipo].skill == "baixo":
		cap.height = 0.75  # deitado se arrastando: colisor baixo (o tiro passa por cima de quem não mira)
		cap.radius = RAIO
		cs.position.y = 0.375
		altura_cabeca = 0.45
	# 07/11 (ideia aprovada): zumbi gordo, mesmo em todo aparelho pelo nome; morre explodindo em gás que cega
	gordo = false  # 13/11 (dono): "tira o zumbi gordo" (o código do gás ficou, desligado)
	if gordo:
		_vida_max = roundi(_vida_max * 1.6)
		vida = _vida_max
		_vel *= 0.8
	var rr := RandomNumberGenerator.new()
	rr.seed = hash(String(name) + "jeito")
	_passo = rr.randf_range(0.92, 1.1)
	if humano():
		armado = true
		chance_grito = 0.0
	come = not chefe and not tocaia and not armado and TIPOS[tipo].skill != "baixo" and rr.randf() < 0.3
	var lista: Array = Anims.MODELOS_TIPO.get(tipo, [tipo])
	var cara: String = Anims.CHEFE if chefe else String(lista[hash(String(name) + "m") % lista.size()])
	modelo = Anims.boneco(cara)
	# cada um com corpo próprio (nada de clones): altura e largura sorteadas pelo nome, igual em todo aparelho
	var r := RandomNumberGenerator.new()
	r.seed = hash(String(name) + "corpo")
	var largo: float = 1.0 if chefe else r.randf_range(0.94, 1.12) * (1.45 if gordo else 1.0)
	modelo.scale = Vector3(largo, 1.0 if chefe else r.randf_range(0.92, 1.08), largo) * k
	add_child(modelo)
	_mat_pele = StandardMaterial3D.new()  # por cima da roupa: pisca vermelho ao levar golpe
	_mat_pele.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_pele.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_pele.albedo_color = Color(0.85, 0.15, 0.1, 0.0)
	for m: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		if not SOMBRA:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if armado and not Rede.servidor_sem_tela:
		_poe_arma()
	anim = AnimationPlayer.new()
	modelo.add_child(anim)
	# Corvo anda, corre e mira como gente (clipes do jogador com pistola); zumbi usa os dele
	anim.add_animation_library("", Anims.adaptada(Anims.biblioteca() if humano() else Anims.biblioteca_zumbi(), cara))
	_agente = NavigationAgent3D.new()
	if "path_search_max_polygons" in _agente:
		# 12/11 anti-lag: caminho para longe varria a malha da cidade inteira (3-5 ms no PC, pico no celular a cada zumbi
		# da horda). Com o teto, a busca para cedo e devolve o trecho que chega mais perto; ele refaz ao chegar no fim.
		_agente.set("path_search_max_polygons", BUSCA_MAX)
	_agente.radius = RAIO + 0.05
	_agente.height = ALTURA
	_agente.path_desired_distance = 0.3  # 0,6 dava a quina por alcançada cedo e ele raspava na parede
	_agente.target_desired_distance = 0.5
	add_child(_agente)
	if casa == Vector3.ZERO:
		casa = global_position
	pos_rede = global_position
	rot_rede = modelo.rotation.y
	_som = AudioStreamPlayer3D.new()
	_som.max_db = 6.0
	_som.unit_size = 6.0
	add_child(_som)
	_monta_sincronia()
	if not Rede.servidor_sem_tela:
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL  # avançada em _process
		if humano():
			Gente.veste(modelo, "amigo" if amigavel else "corvo", String(name))
			Anims.poe_mochila(modelo)
			var nome := Label3D.new()
			nome.text = _rotulo()
			nome.modulate = _cor_rotulo()
			nome.font_size = 40
			nome.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			nome.position.y = 2.15
			nome.visibility_range_end = 30.0
			add_child(nome)
			_fala_lbl = nome
		else:
			_monta_torto(rr)
			_suja(hash(String(name) + "pele") % TINTAS.size())
		if come:
			_poe_corpo()
	_toca("parado", 0.0)
	anim.seek(randf() * 3.0, true)  # cada um num ponto da animação
	if Rede.servidor_sem_tela:
		anim.active = false  # ninguém vê: não mexe nos ossos (os tempos vêm do tamanho dos clipes)
	if tocaia and _manda():
		_deita()


## Pele de morto (06/11, dono: "melhore a aparência do zumbi"): tons pálidos/acinzentados sorteados por zumbi e
## manchas de sujeira e sangue seco por cima da textura (foto de chão ambientCG CC0 multiplicando). Materiais em cache
## por (material, tom): 70 zumbis não viram 70 materiais.
const TINTAS: Array[Color] = [Color(0.78, 0.8, 0.74), Color(0.72, 0.7, 0.66), Color(0.82, 0.76, 0.72), Color(0.66, 0.7, 0.68)]
static var _peles: Dictionary = {}


## 07/11 (dono: "igual player que gosta de matar os outros pra roubar loot"): saqueadores (Corvos)
const CORVO_VISAO: float = 48.0
const CORVO_TIRO_ATE: float = 26.0
const CORVO_MIRA: float = 0.35
const CORVO_TIRO_INTERVALO: float = 1.3
const CORVO_DISTANCIA: float = 9.0   # m: recua se o alvo chega mais perto que isso
const CORVO_COBRE: float = 2.5       # s atrás da cobertura antes de voltar a atirar
const CORVO_CACA_A_CADA: float = 18.0
const CORVO_RONDA: float = 70.0      # m em volta de casa que ele ronda caçando
const CORVO_SAQUE: float = 55.0      # m: vê saco de morto e vai roubar
var _cobre_cd: float = 0.0
var _caca_t: float = 3.0
var _saque: Bau
var _roubado: Array = []              # [{tipo, qtd}] tirado dos sacos dos mortos (cai de volta quando ele morre)


## Servidor, sem alvo: rouba saco de morto perto; senão ronda em volta de casa caçando gente.
func _caca() -> void:
	if _saque and is_instance_valid(_saque):
		if _plano(_saque.global_position - global_position) < 2.0:
			_roubado.append_array(_saque.conteudo)
			_saque.conteudo = []
			_saque = null
		return
	_caca_t -= 0.3
	if _caca_t > 0.0 or _indo_ouvir:
		return
	_caca_t = CORVO_CACA_A_CADA * randf_range(0.7, 1.3)
	for b: Node in get_tree().get_nodes_in_group("baus"):
		var bb := b as Bau
		if bb and bb.saco and not bb.conteudo.is_empty() and bb.global_position.distance_to(global_position) < CORVO_SAQUE:
			_saque = bb
			ouve(bb.global_position, INF)
			return
	var a: float = randf() * TAU
	ouve(casa + Vector3(cos(a), 0, sin(a)) * randf_range(15.0, CORVO_RONDA), INF)


## 12/11 (dono: "um jeito de conseguir aliados... no máximo 3... inteligentes... só uma ajuda pra quem joga sozinho"):
## Corvo ALIADO. Com trégua (pedágio pago) o jogador contrata um Corvo (Jogador.contrata). Ele segue o dono, atira nos
## zumbis que vê e nos Corvos que caçam alguém, recua de zumbi colado, se cura fora de briga e se esconde de quem atira.
## Ordens (Jogador.ordena): SEGUIR, PARADO, ATACAR. Mais fraco que o jogador de propósito (ALIADO_DANO/ACERTA/INTERVALO).
enum Ordem { SEGUIR, PARADO, ATACAR }
const ALIADOS_MAX: int = 3
const ALIADO_VIDA: int = 220
const ALIADO_DANO: int = 30
const ALIADO_ACERTA: float = 0.5
const ALIADO_INTERVALO: float = 1.7
const ALIADO_VE: Array[float] = [16.0, 22.0, 30.0]  # m até onde procura briga, por ordem
const ALIADO_RECUA: float = 4.5    # m: zumbi mais perto que isso -> corre para longe dele
const ALIADO_LONGE: float = 28.0   # m do dono (seguindo): larga a briga e volta
const ALIADO_SOME: float = 45.0    # m do dono: aparece do lado dele (ficou preso em algum lugar)
const ALIADO_CURA: float = 3.0     # vida por segundo fora de briga
var dono: Jogador                  # só no servidor
var dono_peer: int = 0             # em todos (0 = não é aliado)
var ordem: int = Ordem.SEGUIR
var _posto: Vector3
var _foi_aliado: bool = false
var _cura_acc: float = 0.0
var _aliado_i: int = 0
var _vez_quadro: int = -100
var _vez_sim: bool = false


## Servidor: o Corvo passa a seguir `j`.
func vira_aliado(j: Jogador) -> void:
	dono = j
	ordem = Ordem.SEGUIR
	alvo = null
	_alvo_z = null
	de_raid = false
	raid = 0
	rota = []
	_indo_ouvir = false
	_voltando = false
	_foge_t = 0.0
	_mirando = -1.0
	_foi_aliado = true
	_vida_max = ALIADO_VIDA
	vida = ALIADO_VIDA
	_desperta()
	_marca_aliado.rpc(j.get_multiplayer_authority())


func recebe_ordem(o: int) -> void:
	ordem = clampi(o, 0, 2)
	_posto = global_position
	_alvo_z = null
	_desperta()


## Servidor: dispensado, vai embora (some).
func dispensa() -> void:
	dono = null
	_marca_aliado.rpc(0)
	queue_free()


@rpc("authority", "call_local", "reliable")
func _marca_aliado(peer: int) -> void:
	dono_peer = peer
	if peer != 0:
		add_to_group("aliados")
	else:
		remove_from_group("aliados")
	if _fala_lbl:
		_fala_lbl.text = _rotulo()
		_fala_lbl.modulate = _cor_rotulo()


## 13/11 (dono: "não vai ser corvos mais, agora vão ser sobreviventes"): gente viva na floresta. SOBREVIVENTE (amigável:
## não te ataca, atira nos zumbis perto do acampamento, dá para chamar para o grupo) ou SAQUEADOR (hostil, o antigo Corvo).
var amigavel: bool = false


func _rotulo() -> String:
	return "ALIADO" if dono_peer != 0 else ("SOBREVIVENTE" if amigavel else "SAQUEADOR")


func _cor_rotulo() -> Color:
	return Color(0.35, 0.9, 0.45) if dono_peer != 0 else (Color(0.95, 0.85, 0.4) if amigavel else Color(0.8, 0.15, 0.1))


func _ve_zumbi(z: Zumbi) -> bool:
	var q0: int = Engine.get_physics_frames()
	if q0 - _vez_quadro < VE_QUADROS * 2:
		return _vez_sim
	_vez_quadro = q0
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), z.global_position + Vector3(0, 1.2, 0), 1 | Porta.CAMADA)
	_vez_sim = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return _vez_sim


## Aliado (a cada 0,3 s): escolhe em quem atirar. Zumbi atrás do dono vem primeiro; Corvo só se estiver caçando alguém.
## ATACAR procura em volta do dono e aceita alvo que não vê (anda até ver).
func _procura_ameaca() -> void:
	_aliado_i = 0
	for n: Node in get_tree().get_nodes_in_group("aliados"):
		if n == self:
			break
		if (n as Zumbi).dono == dono:
			_aliado_i += 1
	var centro: Vector3 = dono.global_position if ordem == Ordem.ATACAR else global_position
	var melhor: float = ALIADO_VE[ordem]
	var achou: Zumbi = null
	var cego: Zumbi = null
	var espaco := get_world_3d().direct_space_state
	for n: Node in get_tree().get_nodes_in_group("zumbis"):
		var z := n as Zumbi
		if z == null or z == self or z.vida <= 0 or z.dono != null or (z.humano() and z.alvo == null):
			continue
		var d: float = z.global_position.distance_to(centro) * (0.6 if z.alvo == dono else 1.0)
		if d < melhor:
			var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), z.global_position + Vector3(0, 1.2, 0), 1 | Porta.CAMADA)
			if espaco.intersect_ray(q).is_empty():
				melhor = d
				achou = z
			elif ordem == Ordem.ATACAR and cego == null:
				cego = z
	_alvo_z = achou if achou else cego


func _tiro_aliado(dt: float, z: Zumbi) -> void:
	_tiro_z_t -= dt
	_toca("pistola_mira" if _tiro_z_t > 0.15 else "pistola_tiro", 0.12)
	if _tiro_z_t > 0.0:
		return
	_tiro_z_t = ALIADO_INTERVALO * randf_range(0.8, 1.3)
	var mira: Vector3 = z.global_position + Vector3(0, 1.3, 0)
	if randf() < ALIADO_ACERTA:
		z.levar_golpe(ALIADO_DANO, (z.global_position - global_position).normalized() * 0.3, self)
	else:
		mira += Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.8), randf_range(-1.0, 1.0))
	Zumbi.barulho(get_tree(), global_position, Pistola.BARULHO * 0.6)  # o tiro dele também chama os mortos
	_tiro_fx.rpc(mira)


## Aliado, todo quadro: devolve para onde andar (zero = fica).
func _pensa_aliado(dt: float) -> Vector3:
	var pd: Vector3 = dono.global_position
	var dd: float = _plano(pd - global_position)
	var z: Zumbi = _alvo_z if _alvo_z and is_instance_valid(_alvo_z) and _alvo_z.vida > 0 else null
	if ordem != Ordem.PARADO and dd > ALIADO_SOME and dono.vida > 0:
		var mapa: RID = _agente.get_navigation_map()
		var p: Vector3 = pd + Vector3(1.6, 0.0, 1.6)
		global_position = (NavigationServer3D.map_get_closest_point(mapa, p) if mapa.is_valid() else p) + Vector3(0, 0.15, 0)
		velocity = Vector3.ZERO
		_alvo_z = null
		return Vector3.ZERO
	if ordem == Ordem.SEGUIR and dd > ALIADO_LONGE:
		z = null  # o dono foi embora: larga a briga e corre atrás
	if z == null:
		_foge_t = 0.0
		if vida < _vida_max:
			_cura_acc += ALIADO_CURA * dt
			if _cura_acc >= 1.0:
				vida = mini(_vida_max, vida + int(_cura_acc))
				_cura_acc -= int(_cura_acc)
	else:
		var dz3: Vector3 = z.global_position - global_position
		dz3.y = 0.0
		var dz: float = dz3.length()
		if z.humano():  # tiroteio com Corvo inimigo: fica atrás de algo, sai, atira e volta
			if _foge_t > 0.0:
				_foge_t -= dt
				if _abrigo != Vector3.INF and _plano(_abrigo - global_position) > 0.6:
					return _caminho(_abrigo, CORRER * 1.15 * _vel, dt)
				_vira_para(dz3, dt * 4.0)
				return Vector3.ZERO
			if _cobre_cd <= 0.0:
				_abrigo = _acha_abrigo(z)
				_foge_t = CORVO_COBRE
				_cobre_cd = 6.0
		else:
			if dz < 1.7:  # zumbi colado morde
				_mordido_acc += CORVO_MORDIDO_DPS * dt
				if _mordido_acc >= 1.0:
					_aplica(int(_mordido_acc), -dz3.normalized() * 0.2)
					_mordido_acc -= int(_mordido_acc)
			if dz < ALIADO_RECUA or (vida < _vida_max * 0.35 and dz < 10.0):
				# não troca soco com morto: corre para longe dele, puxando para o lado do dono
				var foge: Vector3 = -dz3.normalized()
				if ordem != Ordem.PARADO and dd > 2.0:
					foge += (pd - global_position).normalized() * 0.7
				foge.y = 0.0
				return _caminho(global_position + foge.normalized() * 5.0, CORRER * 1.15 * _vel, dt)
		if _ve_zumbi(z):
			_vira_para(dz3, dt * 4.0)
			_tiro_aliado(dt, z)
			return Vector3.ZERO
		if ordem != Ordem.PARADO:
			return _caminho(z.global_position, CORRER * _vel, dt)  # sem linha de tiro: anda até ver
		return Vector3.ZERO
	if ordem == Ordem.PARADO:
		return _caminho(_posto, ANDAR * 1.5, dt) if _plano(_posto - global_position) > 1.0 else Vector3.ZERO
	if dd < 1.5:  # em cima do dono: sai da frente
		var sai: Vector3 = global_position - pd
		sai.y = 0.0
		return (sai.normalized() if sai.length() > 0.05 else Vector3.RIGHT) * ANDAR * 1.5
	if dd > 2.6 + 1.3 * float(_aliado_i):  # cada um na sua distância, atrás de quem anda
		return _caminho(pd, clampf(dd * 0.9, ANDAR * 1.3, 6.5), dt)
	return Vector3.ZERO


func humano() -> bool:
	return not chefe and TIPOS.has(tipo) and TIPOS[tipo].skill == "humano"


var _fala_lbl: Label3D  # nome "CORVO" em cima da cabeça
var _avisou: bool = false  # já viu o alvo (atira logo, sem aviso)


static var _sh_infectado: Array[Shader] = []


## Pele e roupa de infectado (27/12): a textura do modelo de verdade (ferida, sangue, rasgo), com a pele cinza-esverdeada
## e manchas de fungo. Antes o Estilo trocava tudo por uma cor lisa e o zumbi parecia uma pessoa de massinha.
static func _infectado(orig: BaseMaterial3D, tom: int) -> ShaderMaterial:
	if _sh_infectado.is_empty():
		for corta: bool in [false, true]:
			var sh := Shader.new()
			sh.code = INFECTADO.replace("//CORTE", "if (t.a < 0.45) discard;" if corta else "").replace("//LADOS", "render_mode cull_disabled;" if corta else "")
			_sh_infectado.append(sh)
	var m := ShaderMaterial.new()
	var cabelo: bool = orig.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or "Hair" in orig.resource_name
	m.shader = _sh_infectado[1 if cabelo else 0]
	m.set_shader_parameter("tex", orig.albedo_texture)
	m.set_shader_parameter("sujo", load("res://assets/texturas/sujeira.jpg"))
	m.set_shader_parameter("tinta", TINTAS[tom])
	m.set_shader_parameter("semente", float(tom) * 0.37)
	return m


const INFECTADO := """shader_type spatial;
//LADOS
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sujo : filter_linear_mipmap, repeat_enable;
uniform vec3 tinta = vec3(0.8);
uniform float semente = 0.0;
void fragment() {
	vec4 t = texture(tex, UV);
	//CORTE
	float l = dot(t.rgb, vec3(0.3, 0.55, 0.15));
	float carne = smoothstep(0.05, 0.22, t.r - t.g) * smoothstep(0.45, 0.2, l) * smoothstep(0.52, 0.42, t.r);  // sangue e ferida (não o cabelo ruivo)
	float claro = smoothstep(0.3, 0.6, l);                                      // pele
	vec3 c = mix(t.rgb, vec3(l), 0.5);
	c = mix(c, vec3(l) * vec3(0.72, 0.8, 0.7), claro * 0.8) * tinta;
	c = mix(c, t.rgb * vec3(0.85, 0.28, 0.24), carne);
	float s1 = texture(sujo, UV * 2.3 + semente).r;
	float s2 = texture(sujo, UV * 0.8 + semente * 2.0).r;
	c *= 0.45 + 0.6 * s1;
	c = mix(c, vec3(0.13, 0.018, 0.014), smoothstep(0.8, 0.62, s1) * smoothstep(0.95, 0.8, s2) * 0.85);  // sangue seco respingado
	float f = smoothstep(0.78, 0.62, s2 * 0.7 + s1 * 0.3);
	c = mix(c, vec3(0.13, 0.12, 0.14) + vec3(0.12, 0.1, 0.12) * s1, f * 0.75);   // mofo do fungo
	ALBEDO = c * 0.78;
	ROUGHNESS = mix(0.95, 0.4, carne);
	SPECULAR = 0.3;
	RIM = 0.2;
}"""


func _suja(tom: int) -> void:
	if Rede.servidor_sem_tela:
		return
	var suj: Texture2D = load("res://assets/texturas/sujeira.jpg")
	for mi: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var orig: Material = mi.get_surface_override_material(i) if mi.get_surface_override_material(i) else mi.mesh.surface_get_material(i)
			if not orig is BaseMaterial3D:
				continue
			var chave: String = "%d_%d" % [orig.get_instance_id(), tom]
			if (orig as BaseMaterial3D).albedo_texture:
				if not _peles.has(chave):
					_peles[chave] = _infectado(orig, tom)
				mi.set_surface_override_material(i, _peles[chave])
				continue
			if not _peles.has(chave):
				var m: BaseMaterial3D = (orig as BaseMaterial3D).duplicate()
				m.albedo_color = m.albedo_color * TINTAS[tom]
				m.roughness = maxf(m.roughness, 0.85)
				m.detail_enabled = true
				m.detail_albedo = suj
				m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
				m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
				_peles[chave] = m
			mi.set_surface_override_material(i, _peles[chave])


# Dois sincronizadores: "Sincronia" (posição, giro, animação) vem de quem PENSA o zumbi (pode ser o celular do
# jogador mais perto: divide o peso); "SincVida" (vida) vem sempre do servidor, que decide dano, morte e loot.
func _monta_sincronia() -> void:
	var cfg := SceneReplicationConfig.new()
	for p: String in [".:pos_rede", ".:rot_rede"]:
		cfg.add_property(NodePath(p))
		cfg.property_set_replication_mode(NodePath(p), SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	cfg.add_property(NodePath(".:clipe_rede"))
	cfg.property_set_replication_mode(NodePath(".:clipe_rede"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sincronia"
	sync.root_path = NodePath("..")
	sync.replication_interval = 1.0 / 20.0
	sync.replication_config = cfg
	add_child(sync)
	var cv := SceneReplicationConfig.new()
	cv.add_property(NodePath(".:vida"))
	cv.property_set_replication_mode(NodePath(".:vida"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sv := MultiplayerSynchronizer.new()
	sv.name = "SincVida"
	sv.root_path = NodePath("..")
	sv.replication_config = cv
	add_child(sv)


func _manda() -> bool:
	return not multiplayer.has_multiplayer_peer() or multiplayer.is_server()


## Este aparelho pensa (IA e movimento) este zumbi?
func _pensa_aqui() -> bool:
	return not multiplayer.has_multiplayer_peer() or multiplayer.get_unique_id() == pensa


## Todos: quem passa a pensar o zumbi (o servidor escolhe; ver Main._divide_peso).
@rpc("authority", "call_local", "reliable")
func muda_pensa(id: int) -> void:
	pensa = id
	(get_node("Sincronia") as MultiplayerSynchronizer).set_multiplayer_authority(id)
	if _pensa_aqui():
		global_position = pos_rede if pos_rede != Vector3.ZERO else global_position
		velocity = Vector3.ZERO


## Quem pensa o zumbi sente o golpe que o servidor aplicou (cambaleia e é empurrado).
@rpc("authority", "call_remote", "reliable")
func _sente_golpe(dir: Vector3) -> void:
	_cambaleio = CAMBALEIO
	_ataque_t = -1.0
	_toca("dano", 0.08, true)
	velocity += Vector3(dir.x, 0, dir.z).normalized() * 2.0 * clampf(dir.length(), 0.5, 3.0)


func _physics_process(dt: float) -> void:
	_pancada_t -= dt
	_cobre_cd -= dt
	_mordida_cd -= dt
	_skill_t -= dt
	_bote -= dt
	if _pensa_aqui():
		# zumbi sem alvo e longe de todos os jogadores dorme (não pensa nem anda) até alguém chegar
		_dorme_t -= dt
		if _dorme_t <= 0.0:
			_dorme_t = 0.5
			_dist_jog = _mais_perto()
			_dormindo = _quieto() and _dist_jog > DORME_DIST
		if _dormindo and _quieto() and vida > 0:  # morto conta o tempo de voltar mesmo longe (só volta longe de todos)
			_adormece()
			return
	if not _pensa_aqui():
		global_position = global_position.lerp(pos_rede, 1.0 - exp(-14.0 * dt))
		if global_position.distance_to(pos_rede) > 4.0:
			global_position = pos_rede
		modelo.rotation.y = lerp_angle(modelo.rotation.y, rot_rede, 1.0 - exp(-14.0 * dt))
		_toca(clipe_rede, 0.2)
		_forma_deitada(clipe_rede == "deitado")  # o tiro daqui precisa achar o corpo no chão
		return
	if not is_on_floor():
		velocity.y -= GRAVIDADE * dt
	if vida <= 0:
		_morto_t -= dt
		if _morto_t <= 0.0 and _manda():  # só o servidor ressuscita (a vida é dele)
			if horda != 0 or _foi_aliado:
				queue_free()
				return
			# dono 07/11: "matou e já spawna de novo, não faz sentido": só levanta de novo longe dos jogadores
			if _alguem_perto(RENASCE_LONGE):
				_morto_t = 30.0
			else:
				global_position = casa
				vida = _vida_max
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			move_and_slide()  # corpo já deitado no chão não mexe na física
		_publica()
		return
	if _deitado:
		if _no_chao_t > 0.0:  # derrubado: levanta sozinho
			_no_chao_t -= dt
			if _no_chao_t <= 0.0:
				_acorda()
		else:
			_procura_t -= dt
		if _no_chao_t <= 0.0 and _procura_t <= 0.0:
			_procura_t = 0.2
			_escolhe_alvo()
		if not is_on_floor():
			velocity.y -= GRAVIDADE * dt
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_publica()
		return
	_procura_t -= dt
	_sem_gritar -= dt
	if _procura_t <= 0.0:
		_procura_t = 0.3
		if dono != null and not is_instance_valid(dono):
			queue_free()  # o dono saiu do jogo
			return
		if dono != null:
			_procura_ameaca()
		else:
			_escolhe_alvo()
		if humano() and alvo == null and dono == null:
			_procura_zumbi()
		if not humano() and alvo != null:  # 12/11: medido (10 us com 20 zumbis): pode ser toda volta; só quem tem alvo cerca
			_calcula_cerco()
	var desejada := Vector3.ZERO
	if _levantando >= 0.0:
		_levantando -= dt
		if alvo and is_instance_valid(alvo):
			_vira_para(alvo.global_position - global_position, dt)
	elif _cambaleio > 0.0:
		_cambaleio -= dt
	elif _mordendo > 0.0:
		_segura_mordida(dt)
	elif _grito_t >= 0.0:
		_grito_t -= dt
		if alvo and is_instance_valid(alvo):
			_vira_para(alvo.global_position - global_position, dt)
	elif _ataque_t >= 0.0:
		_atualiza_ataque(dt)
	elif dono != null:
		desejada = _pensa_aliado(dt)
	elif _mirando >= 0.0:
		_mira_e_atira(dt)
	elif humano() and alvo == null and _alvo_z and is_instance_valid(_alvo_z) and _alvo_z.vida > 0:
		_atira_no_zumbi(dt)
	elif _foge_t > 0.0 and alvo:
		_foge_t -= dt
		var corre: float = CORRER * 1.2 * (1.0 if chefe else _vel) * Ciclo.forca_noite(get_tree(), NOITE_VEL)
		if _abrigo == Vector3.INF:
			var longe: Vector3 = global_position - alvo.global_position
			longe.y = 0.0
			desejada = _caminho(global_position + longe.normalized() * 6.0, corre, dt)
		elif _plano(_abrigo - global_position) > 0.6:
			desejada = _caminho(_abrigo, corre, dt)
		else:
			# escondido: espia o alvo; se ele der a volta e aparecer, procura outro lugar
			_vira_para(alvo.global_position - global_position, dt)
			_exposto_t = _exposto_t + dt if _ve(alvo) else 0.0
			if _exposto_t > 0.4:
				_exposto_t = 0.0
				_abrigo = _acha_abrigo()
				_foge_t = maxf(_foge_t, 6.0)  # tempo para chegar no novo lugar
	elif alvo:
		var d: Vector3 = alvo.global_position - global_position
		d.y = 0.0
		if not chefe and TIPOS[tipo].skill == "bote" and _skill_t <= 0.0 and _ataque_t < 0.0 and d.length() > BOTE_DE \
				and d.length() < BOTE_ATE and _ve(alvo):
			_bote = BOTE_DUR  # corredora: pula em cima de longe
			_skill_t = BOTE_INTERVALO
		if not _avisou and humano():
			_avisou = true  # 07/11 (dono): saqueador não avisa; atira logo que vê
			_tiro_cd = 0.4
		_tiro_cd -= dt
		var tiro_ate: float = CORVO_TIRO_ATE if humano() else TIRO_ATE
		if armado and _tiro_cd <= 0.0 and d.length() > TIRO_DE and d.length() < tiro_ate and _ve(alvo):
			_mirando = CORVO_MIRA if humano() else TIRO_MIRA  # para, aponta e atira
			_tiro_cd = (CORVO_TIRO_INTERVALO if humano() else TIRO_INTERVALO) * randf_range(0.8, 1.3)
			_toca("parado", 0.15)
		if _mirando >= 0.0:
			pass
		elif _bote > 0.0:
			_vira_para(d, dt * 6.0)
			desejada = d.normalized() * BOTE_VEL
			velocity.x = desejada.x
			velocity.z = desejada.z
		elif d.length() < ALCANCE and absf(alvo.global_position.y - global_position.y) < ALTURA_ATAQUE and _porta_na_frente(d) == null:
			_vira_para(d, dt * 2.0)
			_ataca()
		else:
			var destino: Vector3 = alvo.global_position
			if d.length() > CERCO * 2.5:
				_fechando = false  # o alvo fugiu: monta o cerco de novo
			if not is_nan(_cerco_ang) and not _fechando and d.length() > FECHA:
				var lado: Vector3 = destino + Vector3(sin(_cerco_ang), 0, cos(_cerco_ang)) * CERCO
				if _plano(lado - global_position) < 1.0:
					_fechando = true
				else:
					destino = lado
			var vel: float = CORRER if d.length() < PERTO or (noturno and Ciclo.noite_de(get_tree()) > 0.5) else ANDAR
			if armado and d.length() < TIRO_ATE and d.length() > TIRO_DE:
				vel = ANDAR * 0.6  # armado não corre para cima: chega devagar atirando
			if global_position.y < Bairro.AGUA_Y + 0.3:
				vel = minf(vel, ANDAR)  # no rio também é lento
			desejada = _caminho(destino, vel * (0.8 if chefe else _vel) * Ciclo.forca_noite(get_tree(), NOITE_VEL), dt)
			if humano() and d.length() < CORVO_TIRO_ATE and _ve(alvo):
				# luta como jogador: anda de lado entre os tiros (troca de lado sem ritmo fixo) e não cola em quem atira
				_zigue_t += dt * randf_range(0.7, 1.3)
				var lado_c := Vector3(d.z, 0, -d.x).normalized() * signf(sin(_zigue_t * 1.6 + float(absi(hash(name)) % 7)))
				var recua: Vector3 = -d.normalized() if d.length() < CORVO_DISTANCIA else Vector3.ZERO
				desejada = (lado_c + recua).normalized() * ANDAR * 1.3 * _vel
				_vira_para(d, dt * 3.0)
			# mirando nele de longe: desvia para os lados (troca de lado a cada ~0,7 s, sem ritmo fixo)
			if ZIGUE > 0.0 and d.length() > ZIGUE_LONGE and alvo.mirando_em(global_position, 12.0):
				_zigue_t += dt * randf_range(0.8, 1.2)
				var lado := Vector3(d.z, 0, -d.x).normalized()
				desejada += lado * ZIGUE * signf(sin(_zigue_t * 4.5))
	elif _olhando_t > 0.0:
		_olhando_t -= dt
		modelo.rotation.y += dt * 1.2 * signf(sin(_olhando_t * 1.5))  # vira de um lado para o outro
		if _olhando_t <= 0.0:
			_voltando = true
	elif _indo_ouvir:
		if _plano(_ouvido - global_position) < 1.5:
			_indo_ouvir = false
			_olhando_t = PROCURA
		else:
			desejada = _caminho(_ouvido, (RONDA_VEL if _rondando else VAI_OUVIR) * Ciclo.forca_noite(get_tree(), NOITE_VEL), dt)
	elif marcha.is_finite():  # horda: anda em bloco até o ponto que a Horda manda
		_voltando = false
		if _plano(marcha - global_position) > 1.5:
			desejada = _caminho(marcha, ANDAR * _vel * Ciclo.forca_noite(get_tree(), NOITE_VEL), dt)
	elif not rota.is_empty():
		_voltando = false
		desejada = _patrulha(dt)
	elif _voltando:
		if _plano(casa - global_position) < 0.8:
			_voltando = false
		else:
			desejada = _caminho(casa, VOLTA, dt)
	# porta fechada no caminho: para e soca a porta
	var porta: Porta = null
	if _ataque_t < 0.0 and _cambaleio <= 0.0 and _grito_t < 0.0 and _levantando < 0.0 and dono == null:  # aliado não soca porta
		var rumo: Vector3 = desejada
		if alvo and rumo.length() < 0.01:
			rumo = alvo.global_position - global_position
			rumo.y = 0.0
		_porta_t -= dt
		if rumo.length() > 0.01 and (_porta_t <= 0.0 or _porta_alvo != null):
			_porta_t = PORTA_A_CADA  # raio de porta 5x por segundo basta (era todo quadro em cada zumbi)
			porta = _porta_na_frente(rumo)
	if porta:
		desejada = Vector3.ZERO
		_vira_para(porta.centro() - global_position, dt * 2.0)
		_porta_alvo = porta
		_ataca()
	var plano := Vector3(velocity.x, 0, velocity.z).move_toward(desejada, 18.0 * dt)
	velocity.x = plano.x
	velocity.z = plano.z
	if not (plano.length_squared() < 0.0001 and is_on_floor() and velocity.y <= 0.0):
		_move_lod()  # parado no chão não precisa mexer na física no chão não precisa mexer na física
	if _ataque_t < 0.0 and _cambaleio <= 0.0 and _grito_t < 0.0 and _levantando < 0.0:
		var v: float = plano.length()
		var nomes: Dictionary = {"andar": "andar", "correr": "correr"} if chefe else TIPOS[tipo]
		_toca((("comendo" if _comendo() else "parado")) if v < 0.2 else (nomes.correr if v > 1.6 * (1.0 if chefe else _vel) else nomes.andar), 0.25)
		var base: float = float(Anims.VELOCIDADE_ZUMBI.get(_real(_clipe), 0.0))
		anim.speed_scale = (clampf(v / base, 0.6, 2.2) if base > 0.0 and v > 0.2 else (0.25 if _real(_clipe) == "rastejar" else 1.0)) * _passo
	_publica()


## 08/11 horda: longe (> FISICA_LONGE m) de todos os jogadores, a física do zumbi roda em metade dos quadros com o
## dobro do passo (ninguém vê de perto; move_and_slide é o que mais pesa com dezenas de zumbis). Cada um num quadro.
const FISICA_LONGE: float = 25.0
var _dist_jog: float = 0.0
var _fis_quadro: int = 0


func _move_lod() -> void:
	_fis_quadro += 1
	if _dist_jog < FISICA_LONGE or not is_on_floor():
		move_and_slide()
		Bairro.segura(self)
		return
	if (_fis_quadro + get_instance_id()) % 2 == 0:
		return  # este quadro fica para o próximo
	var v: Vector3 = velocity
	velocity = Vector3(v.x * 2.0, v.y, v.z * 2.0)
	move_and_slide()
	velocity = Vector3(velocity.x * 0.5, velocity.y, velocity.z * 0.5)


# velocidade desejada para ir até `destino` pela malha de navegação
const BUSCA_MAX: int = 900


func _caminho(destino: Vector3, vel: float, dt: float) -> Vector3:
	# 07/11 anti-travamento: trocar o alvo do agente pede um caminho novo; alvo andando = pedido todo quadro. Só troca
	# quando o destino andou CAMINHO_REFAZ m (ou perto do fim, onde a precisão importa)
	# 08/11 (horda travando): set_target_position refaz o caminho SEMPRE (mesmo destino igual); perto (< 4 m) isso era
	# todo quadro em cada zumbi colado no jogador (13 ms com 40). Agora cada um refaz no máximo a cada `_refaz_t`
	# (mais longe = mais raro) e só se o destino andou (perto basta 0,3 m)
	_refaz_t -= dt
	if _refaz_t <= 0.0:
		var d2: float = global_position.distance_squared_to(destino)
		var perto: bool = d2 < 16.0
		var estava_reto: bool = _reto
		_reto = false
		if d2 < RETO_ATE * RETO_ATE:
			# nada no meio (raio na altura do joelho): vai reto, sem pedir caminho (cada pedido custa 1 a 4 ms na cidade)
			var de: Vector3 = global_position + Vector3(0, 0.5, 0)
			var q := PhysicsRayQueryParameters3D.create(de, destino + Vector3(0, 0.5, 0), 1 | Porta.CAMADA)
			_reto = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		var anda: float = 0.3 if perto else CAMINHO_REFAZ
		var quer: bool = not _reto and (estava_reto or _agente.target_position.distance_squared_to(destino) > anda * anda)
		if not _reto and not quer and d2 > 9.0 and _agente.is_navigation_finished():
			quer = true  # chegou ao fim de um caminho parcial (busca com teto): pede o resto
		if quer and _pedidos_quadro() >= PEDIDOS_POR_QUADRO:
			_refaz_t = randf_range(0.03, 0.1)  # fila: tenta de novo daqui a pouco (e segue o caminho velho)
			_reto = estava_reto
		elif quer:
			_pedidos += 1
			_agente.target_position = destino
		# na mata o ponto do caminho pode cair dentro de um tronco (a malha não os conhece): vale passar perto dele
		_agente.path_desired_distance = 1.6 if Planta.na_mata(global_position) else 0.3
		if _refaz_t <= 0.0:
			_refaz_t = (REFAZ_PERTO if perto else clampf(sqrt(d2) / 20.0, REFAZ_PERTO, REFAZ_LONGE)) * randf_range(0.8, 1.2)
	if _reto:
		var r: Vector3 = destino - global_position
		r.y = 0.0
		_vira_para(r, dt)
		return _contorna(r.normalized() * vel, dt)
	var prox: Vector3 = _agente.get_next_path_position() - global_position
	prox.y = 0.0
	if prox.length() < 0.05:
		prox = destino - global_position  # sem malha (ou já no fim do caminho): vai reto
		prox.y = 0.0
	_vira_para(prox, dt)
	return _contorna(prox.normalized() * vel, dt)


## 27/12: tronco de árvore não está na malha de navegação e quina de móvel engancha: quem quer andar e não sai do lugar
## por CONTORNA_VE s anda de lado um pouco (troca de lado se continuar preso). Só conta deslocamento: nenhum raio.
const CONTORNA_VE: float = 0.35
var _cont_pos: Vector3 = Vector3.INF
var _cont_t: float = 0.0
var _cont_dura: float = 0.0
var _cont_giro: float = 1.1
var _cont_quadro: int = -10


func _contorna(quer: Vector3, dt: float) -> Vector3:
	var q: int = Engine.get_physics_frames()
	if q - _cont_quadro > 6:  # não estava andando (atacou, socou porta, dormiu): recomeça a medir
		_cont_t = 0.0
		_cont_dura = 0.0
		_cont_pos = global_position
	_cont_quadro = q
	_cont_t += dt
	_cont_dura -= dt
	if _cont_t >= CONTORNA_VE:
		if _plano(global_position - _cont_pos) < quer.length() * _cont_t * 0.25:
			if _cont_dura > -0.5:
				_cont_giro = -_cont_giro
			_cont_dura = 0.7
		_cont_t = 0.0
		_cont_pos = global_position
	if _cont_dura > 0.0:
		return quer.rotated(Vector3.UP, _cont_giro)
	var v: float = quer.length()
	if v < 0.05:
		return quer
	return Planta.contorna(global_position, quer / v, RAIO, 1.0 if get_instance_id() % 2 else -1.0) * v


static func _pedidos_quadro() -> int:
	if _pedidos_q != Engine.get_physics_frames():
		_pedidos_q = Engine.get_physics_frames()
		_pedidos = 0
	return _pedidos


# vai para o ponto atual da rota, devagar; chegando, para de 1,5 a 3,5 s e segue para o próximo
func _patrulha(dt: float) -> Vector3:
	if _pausa_t > 0.0:
		_pausa_t -= dt
		return Vector3.ZERO
	var alvo_p: Vector3 = rota[_rota_i]
	if _plano(alvo_p - global_position) < 0.8:
		_rota_i = (_rota_i + 1) % rota.size()
		_pausa_t = randf_range(1.5, 3.5)
		return Vector3.ZERO
	return _caminho(alvo_p, ANDAR * 0.8 * (1.0 if chefe else _vel), dt)


static func _plano(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


## Raio em que um zumbi percebe `j` sem ver, a partir do `base` (já com noite e "comendo"): correr dobra,
## agachar corta pela metade, dentro do carro vale o motor.
static func ouve_de(j: Jogador, base: float) -> float:
	if j.no_carro:
		return maxf(base, OUVE_CARRO)
	if j.agachado:
		return base * (0.15 if j.espreitando() else OUVE_AGACHADO)  # grudado na parede: só ouve bem perto
	if j.correndo:
		return base * OUVE_CORRENDO
	return base


## Um barulho em `ponto`: os zumbis vivos a até `raio` metros, sem alvo, vão ver o que foi. Só no servidor.
static func barulho(arvore: SceneTree, ponto: Vector3, raio: float) -> void:
	for n: Node in arvore.get_nodes_in_group("zumbis"):
		(n as Zumbi).ouve(ponto, raio)
	for n: Node in arvore.get_nodes_in_group("paciente_zero"):  # 14/11: ele ouve tudo que os zumbis ouvem
		(n as Zumbi).ouve(ponto, raio)


func ouve(ponto: Vector3, raio: float) -> void:
	if vida <= 0 or alvo != null or global_position.distance_to(ponto) > raio:
		return
	_desperta()  # barulho alcança quem dorme longe (sirene, buzina)
	if _deitado:
		if global_position.distance_to(ponto) > ACORDA_BARULHO:
			return
		_acorda()
	_ouvido = ponto
	_rondando = false  # barulho de verdade: vai rápido (a ronda liga de novo logo depois de chamar isto)
	_indo_ouvir = true
	_olhando_t = 0.0
	_voltando = false


func _publica() -> void:
	pos_rede = global_position
	rot_rede = modelo.rotation.y
	clipe_rede = _clipe


func _vira_para(d: Vector3, dt: float) -> void:
	if d.length() > 0.01:
		modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(d.x, d.z), 1.0 - exp(-GIRO * dt))


# o jogador vivo mais perto que dá para ver (ou que está bem perto)
func _escolhe_alvo() -> void:
	if dono != null or amigavel:
		alvo = null  # aliado nunca caça jogador
		return
	if humano() and alvo and is_instance_valid(alvo) and alvo.tem_tregua():
		alvo = null  # 07/11: pagou o pedágio: o Corvo deixa passar
	if alvo and is_instance_valid(alvo) and alvo.segura and not luta:
		alvo = null  # entrou na sala segura (refúgio): desiste e volta (zumbi da luta da história não: veio te pegar no refúgio)
		_voltando = true
	if alvo and (not is_instance_valid(alvo) or alvo.vida <= 0 or (alvo.global_position.distance_to(global_position) > DESISTE and not luta)):
		if is_instance_valid(alvo) and alvo.vida > 0:
			ouve(alvo.global_position, INF)  # perdeu de vista: vai procurar onde viu por último
		alvo = null
	if alvo:
		return
	if _deitado:  # deitado não olha em volta: só sente quem passa bem perto
		for n: Node in get_tree().get_nodes_in_group("jogadores"):
			var jd := n as Jogador
			if jd and jd.vida > 0 and not jd.segura and jd.global_position.distance_to(global_position) < EMBOSCA:
				alvo = jd
				_acorda()
				return
		return
	var melhor: float = INF
	var ouve: float = OUVE * Ciclo.forca_noite(get_tree(), NOITE_OUVE) * (COMENDO_PERCEBE if _comendo() else 1.0)
	var visao: float = (CORVO_VISAO if humano() else VISAO) * (COMENDO_VE if _comendo() else 1.0)
	for n: Node in get_tree().get_nodes_in_group("jogadores"):
		var j := n as Jogador
		if j == null or j.vida <= 0 or j.segura or (humano() and j.tem_tregua()):
			continue
		var dist: float = j.global_position.distance_to(global_position)
		var na_frente: bool = dist < VISAO_PERTO or modelo.global_basis.z.dot((j.global_position - global_position).normalized()) > VISAO_CONE
		var vis: float = visao * (0.18 if j.espreitando() else 1.0)  # espreitando na parede: só vê a uns poucos metros
		if dist < melhor and (dist < Zumbi.ouve_de(j, ouve) or (dist < vis and (na_frente or humano()) and _ve(j))):
			melhor = dist
			alvo = j
	if alvo == null and humano():
		_caca()
	elif ronda_ligada and alvo == null and not _deitado and not chefe and rota.is_empty() and horda <= 0 and not _indo_ouvir and not _comendo():
		_ronda_t -= 0.3
		if _ronda_t <= 0.0:  # ronda: um passo arrastado até um ponto perto de casa
			_ronda_t = randf_range(RONDA_A_CADA.x, RONDA_A_CADA.y)
			var a: float = randf() * TAU
			ouve(casa + Vector3(cos(a), 0, sin(a)) * randf_range(4.0, RONDA_RAIO), INF)
			_rondando = true
	if _indo_ouvir == false:
		_rondando = false
	if alvo:
		_indo_ouvir = false
		_olhando_t = 0.0
		_voltando = false
		_fechando = false
		if _sem_gritar <= 0.0 and randf() < chance_grito:
			_grita()
		elif _sem_gritar <= 0.0 and not humano():
			_sem_gritar = GRITO_PAUSA
			_rosna.rpc()


# divide a volta do alvo entre os zumbis que estão atrás dele: ordena pelo ângulo em que cada um já está e
# espalha por igual, girando o conjunto o mínimo possível
var _cerco_n: int = 0


func _calcula_cerco() -> void:
	_cerco_ang = NAN
	if alvo == null:
		return
	var angs: Array[float] = []
	var meu: float = 0.0
	for n: Node in get_tree().get_nodes_in_group("zumbis"):
		var z := n as Zumbi
		if z.vida <= 0 or z.alvo != alvo:
			continue
		var d: Vector3 = z.global_position - alvo.global_position
		var a: float = atan2(d.x, d.z)
		angs.append(a)
		if z == self:
			meu = a
	if angs.size() < 2:
		return
	angs.sort()
	var passo: float = TAU / angs.size()
	var giro := Vector2.ZERO  # média circular de (ângulo atual - posição na volta)
	for k in angs.size():
		giro += Vector2.from_angle(angs[k] - k * passo)
	_cerco_ang = giro.angle() + angs.find(meu) * passo


# para, grita e chama os zumbis em volta para o mesmo alvo
## Rosnado baixo quando percebe alguém: avisa que tem zumbi vindo, sem chamar a horda.
@rpc("any_peer", "call_local", "unreliable")
func _rosna() -> void:
	if Rede.servidor_sem_tela or _som == null:
		return
	_som.stream = load("res://assets/sons/amb/rosnado_%d.ogg" % randi_range(1, 16))
	_som.pitch_scale = randf_range(0.85, 1.05)
	_som.volume_db = -4.0
	_som.play()


func _grita() -> void:
	_sem_gritar = GRITO_PAUSA
	_grito_t = anim.get_animation("grito").length
	anim.speed_scale = 1.0
	_toca("grito", 0.15, true)
	for n: Node in get_tree().get_nodes_in_group("zumbis"):
		var z := n as Zumbi
		if z == self or z.vida <= 0 or z.alvo != null or z.global_position.distance_to(global_position) > GRITO_RAIO:
			continue
		z.alvo = alvo
		z._fechando = false
		z._sem_gritar = GRITO_PAUSA
		z._indo_ouvir = false
		z._olhando_t = 0.0
		z._voltando = false


# ponto perto (na malha) onde o alvo não enxerga o peito do zumbi, sem chegar mais perto dele; INF = nenhum
func _acha_abrigo(de: CollisionObject3D = null) -> Vector3:
	if de == null:
		de = alvo
	var mapa: RID = _agente.get_navigation_map()
	var olho: Vector3 = de.global_position + Vector3(0, 1.5, 0)
	var espaco := get_world_3d().direct_space_state
	var melhor := Vector3.INF
	var custo: float = INF
	for raio: float in ABRIGO_RAIOS:
		for k in 16:
			var a: float = TAU * k / 16.0
			var p: Vector3 = global_position + Vector3(sin(a), 0, cos(a)) * raio
			if _plano(p - de.global_position) < maxf(4.0, _plano(global_position - de.global_position) - 1.0):
				continue  # não se esconde indo na direção de quem atira
			var q := PhysicsRayQueryParameters3D.create(olho, p + Vector3(0, 1.0, 0), 1 | Porta.CAMADA, [de.get_rid()])
			if espaco.intersect_ray(q).is_empty():
				continue  # dali o alvo vê
			var c: float = _custo_caminho(mapa, p, de)
			if c < custo:
				custo = c
				melhor = p
		if melhor != Vector3.INF:
			break  # o mais perto que serve
	if melhor != Vector3.INF and mapa.is_valid():
		melhor = NavigationServer3D.map_get_closest_point(mapa, melhor)  # um só no fim (~3 ms cada na cidade)
	return melhor


# comprimento do caminho até `p`; INF se o caminho passa a menos de 3 m do alvo (não corre do lado de quem atira)
# 08/11 horda: linha reta em vez do caminho na malha (64 pedidos de ~5 ms davam um tranco de 300 ms no Corvo ferido)
func _custo_caminho(_mapa: RID, p: Vector3, de: Node3D = null) -> float:
	if de == null:
		de = alvo
	var cam := PackedVector3Array([global_position, p])
	var total: float = 0.0
	for i in range(1, cam.size()):
		var meio: Vector3 = Geometry3D.get_closest_point_to_segment(de.global_position, cam[i - 1], cam[i])
		if _plano(meio - de.global_position) < 3.0:
			return INF
		total += cam[i - 1].distance_to(cam[i])
	return total


## Anti-lag (06/11): o raio de visão vale por VE_QUADROS quadros (Corvos perguntavam várias vezes por quadro).
const VE_QUADROS: int = 6
var _ve_j: Jogador
var _ve_quadro: int = -100
var _ve_sim: bool = false


func _ve(j: Jogador) -> bool:
	var q0: int = Engine.get_physics_frames()
	if j == _ve_j and q0 - _ve_quadro < VE_QUADROS:
		return _ve_sim
	var olho: Vector3 = global_position + Vector3(0, 1.5, 0)
	# 27/12: agachado o corpo fica baixo: balcão, mesa e tronco caído escondem de verdade
	var q := PhysicsRayQueryParameters3D.create(olho, j.global_position + Vector3(0, 0.75 if j.agachado else 1.4, 0), 1 | Porta.CAMADA)
	_ve_j = j
	_ve_quadro = q0
	_ve_sim = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return _ve_sim


func _ataca() -> void:
	_ataque_t = 0.0
	_acertou = false
	anim.speed_scale = 1.0
	_pancada = chefe and _pancada_t <= 0.0
	if _pancada:
		_pancada_t = PANCADA_INTERVALO
		anim.speed_scale = 0.75  # mais devagar: dá para ver vindo e fugir
	_toca("ataque", 0.12, true)


# --- zumbi armado (raid da delegacia): para, mira TIRO_MIRA e atira; acerta menos de longe e no jogador agachado ---
func _mira_e_atira(dt: float) -> void:
	if alvo == null or not is_instance_valid(alvo):
		_mirando = -1.0
		return
	_vira_para(alvo.global_position - global_position, dt * 3.0)
	_mirando -= dt
	if humano():  # 06/11 (dono): Corvo mira e atira com a mesma animação do jogador (só 2 clipes, sem camada extra)
		_toca("pistola_mira" if _mirando > 0.0 else "pistola_tiro", 0.12, _mirando <= 0.0)
	if _mirando > 0.0:
		return
	_mirando = -1.0
	var d: float = global_position.distance_to(alvo.global_position)
	var chance: float = lerpf(TIRO_CHANCE_PERTO, TIRO_CHANCE_LONGE, clampf((d - TIRO_DE) / (TIRO_ATE - TIRO_DE), 0.0, 1.0))
	if alvo.agachado:
		chance *= 0.6
	var mira: Vector3 = alvo.global_position + Vector3(0, 1.3, 0)
	var acertou: bool = randf() < chance and not alvo.no_carro
	if not acertou:
		mira += Vector3(randf_range(-1.2, 1.2), randf_range(-0.6, 0.9), randf_range(-1.2, 1.2))
	# 06/11 (dono): a bala atravessava parede. Raio novo (sem cache) da arma até onde vai: parede no meio = bala para nela
	var olho: Vector3 = global_position + Vector3(0, 1.4, 0)
	var q := PhysicsRayQueryParameters3D.create(olho, olho + (mira - olho) * 1.5, 1 | Porta.CAMADA)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and olho.distance_to(hit.position) < olho.distance_to(mira) - 0.3:
		acertou = false
		mira = hit.position
	if acertou:
		alvo.levar_dano(roundi(TIRO_DANO * Ciclo.forca_noite(get_tree(), NOITE_DANO)), (alvo.global_position - global_position).normalized() * 0.3)
	Zumbi.barulho(get_tree(), global_position, Pistola.BARULHO * 0.6)
	_tiro_fx.rpc(mira)


## Todos: clarão, estampido e rastro do tiro do zumbi armado.
@rpc("authority", "call_local", "unreliable")
func _tiro_fx(ate: Vector3) -> void:
	if Rede.servidor_sem_tela:
		return
	var de: Vector3 = _arma.global_position if _arma else global_position + Vector3(0, 1.4, 0)
	var fora: Node = get_parent().get_parent()  # fora da lista de zumbis (laços tipados de Zumbi quebravam com luz/som lá)
	var vista: Camera3D = get_viewport().get_camera_3d()
	if vista and vista.global_position.distance_to(de) < 30.0:  # anti-lag: clarão (luz dinâmica) só perto de quem vê
		var luz := OmniLight3D.new()
		luz.light_color = Color(1, 0.8, 0.5)
		luz.light_energy = 3.0
		luz.omni_range = 5.0
		fora.add_child(luz)
		luz.global_position = de
		luz.create_tween().tween_property(luz, "light_energy", 0.0, 0.08).finished.connect(luz.queue_free)
	var som := AudioStreamPlayer3D.new()
	if _estampido == null:
		_estampido = Pistola._gera_estampido()
	som.stream = _estampido
	som.pitch_scale = randf_range(0.85, 0.95)
	som.unit_size = 12.0
	fora.add_child(som)
	som.global_position = de
	som.finished.connect(som.queue_free)
	som.play()
	var r := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 0.008
	cil.bottom_radius = 0.008
	cil.height = maxf(de.distance_to(ate), 0.01)
	cil.radial_segments = 4
	cil.rings = 1
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 0.9, 0.6, 0.7)
	cil.material = m
	r.mesh = cil
	fora.add_child(r)
	r.global_position = (de + ate) * 0.5
	var eixo: Vector3 = (ate - de).normalized()
	if absf(eixo.dot(Vector3.UP)) < 0.999:
		r.global_basis = Basis(Quaternion(Vector3.UP, eixo))
	r.create_tween().tween_property(m, "albedo_color:a", 0.0, 0.1).finished.connect(r.queue_free)


var _arma: Node3D
static var _estampido: AudioStreamWAV


## Pistola na mão direita do zumbi armado.
func _poe_arma() -> void:
	var esq: Skeleton3D = modelo.find_children("*", "Skeleton3D", true, false)[0] if not modelo.find_children("*", "Skeleton3D", true, false).is_empty() else null
	if esq == null or esq.find_bone(Jogador.MAO) < 0:
		return
	var preso := BoneAttachment3D.new()
	preso.bone_name = Jogador.MAO
	esq.add_child(preso)
	_arma = (load("res://assets/cgtrader/pistola.glb") as PackedScene).instantiate() if ResourceLoader.exists("res://assets/cgtrader/pistola.glb") else Node3D.new()
	_arma.rotation_degrees = Vector3(0, 0, 90)
	preso.add_child(_arma)
	# 06/11 (dono): arma desproporcional. Mede o modelo e deixa com ~22 cm de verdade no mundo (escala do esqueleto conta)
	var caixa: AABB = Moveis._aabb(_arma)
	var maior: float = maxf(caixa.size.x, maxf(caixa.size.y, caixa.size.z))
	var esc_osso: float = preso.global_transform.basis.get_scale().x if preso.is_inside_tree() else modelo.scale.x
	if maior > 0.001:
		_arma.scale = Vector3.ONE * 0.22 / (maior * maxf(esc_osso, 0.0001))


# porta fechada a menos de 1 m na direção `dir`, ou null
func _porta_na_frente(dir: Vector3) -> Porta:
	var de: Vector3 = global_position + Vector3(0, 1.0, 0)
	var q := PhysicsRayQueryParameters3D.create(de, de + dir.normalized() * 1.0, Porta.CAMADA)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	var p := (hit.collider as Node).get_parent() as Porta
	return p if p and not p.aberta else null


func _atualiza_ataque(dt: float) -> void:
	_ataque_t += dt * anim.speed_scale
	var dur: float = anim.get_animation("ataque").length if anim.has_animation("ataque") else 1.0
	if not _acertou and _ataque_t >= dur * ACERTO:
		_acertou = true
		if _pancada:
			_pancada_no_chao()
		elif _porta_alvo:
			_porta_alvo.leva_soco(_dano)
			_porta_alvo = null
		elif alvo and is_instance_valid(alvo) and not alvo.no_carro:  # dono 07/11: dentro do carro não machucam
			var d: Vector3 = alvo.global_position - global_position
			var dy: float = absf(d.y)
			d.y = 0.0
			var frente: Vector3 = modelo.global_basis.z
			if d.length() < ALCANCE_ACERTO and dy < ALTURA_ATAQUE and rad_to_deg(Vector3(frente.x, 0, frente.z).angle_to(d)) < 70.0:
				# o chefe empurra longe (o empurrão do jogador é proporcional ao tamanho de `dir`)
				alvo.levar_dano(roundi((DANO_CHEFE if chefe else _dano) * Ciclo.forca_noite(get_tree(), NOITE_DANO)), d.normalized() * (2.5 if chefe else 1.0))
				if not chefe and TIPOS[tipo].skill == "agarrao":
					alvo.agarrar(AGARRA_T)
					if _manda() and _mordida_cd <= 0.0 and randf() < chance_mordida and alvo.vida > 0 and alvo.mordida_t <= 0.0:
						_mordendo = MORDIDA_T
						_mordida_cd = MORDIDA_ESPERA
						_ataque_t = -1.0
						alvo.comeca_mordida(self)
						return
	if _ataque_t >= dur:
		_ataque_t = -1.0


## Vida, dano e velocidade do tipo (o nome do nó escolhe; os testes podem forçar).
func aplica_tipo(t: String) -> void:
	tipo = t
	var d: Dictionary = TIPOS[t]
	_vida_max = d.vida
	vida = d.vida
	_dano = d.dano
	_vel = d.vel


# servidor: a pancada do chefe acerta todos os jogadores no raio (dano cai com a distância) e empurra para fora
func _pancada_no_chao() -> void:
	for j: Jogador in get_tree().get_nodes_in_group("jogadores"):
		var d: Vector3 = j.global_position - global_position
		d.y = 0.0
		if j.vida > 0 and d.length() < PANCADA_RAIO:
			var f: float = 1.0 - d.length() / PANCADA_RAIO * 0.5
			j.levar_dano(roundi(PANCADA_DANO * f * Ciclo.forca_noite(get_tree(), NOITE_DANO)), (d.normalized() if d.length() > 0.1 else -modelo.global_basis.z) * 3.0)
	_poeira.rpc()


# todos: anel de poeira se abrindo no chão em volta do chefe
@rpc("authority", "call_local", "unreliable")
func _poeira() -> void:
	if Rede.servidor_sem_tela:
		return
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.85
	t.outer_radius = 1.0
	mi.mesh = t
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.55, 0.5, 0.42, 0.7)
	mi.material_override = m
	get_parent().get_parent().add_child(mi)  # poeira fora da lista de zumbis
	mi.global_position = global_position + Vector3(0, 0.1, 0)
	mi.scale = Vector3(0.5, 0.3, 0.5)
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3(PANCADA_RAIO, 0.3, PANCADA_RAIO), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.5)
	tw.chain().tween_callback(mi.queue_free)


## Golpe ou tiro (o facão e a pistola chamam isto). No cliente vira pedido ao servidor.
## Dinheiro do jogo por zumbi morto (provisório); à noite vale mais.
const DINHEIRO: int = 10
const DINHEIRO_CHEFE: int = 300
const DINHEIRO_NOITE: float = 1.5
var _ultimo: Jogador  # servidor: quem bateu por último (ganha o dinheiro)


# agarrado no jogador, puxando o pescoço: parado, de frente para ele; o tempo acabou = mordeu
func _segura_mordida(dt: float) -> void:
	_mordendo -= dt
	if alvo == null or not is_instance_valid(alvo) or alvo.vida <= 0:
		_mordendo = -1.0
		return
	var d: Vector3 = alvo.global_position - global_position
	_vira_para(d, dt)
	if _plano(d) > 1.0:  # encosta no jogador
		velocity.x = d.x * 3.0
		velocity.z = d.z * 3.0
	_toca("ataque", 0.15)
	if _mordendo <= 0.0:
		_resolve_mordida(false)


## Fim da mordida (servidor): se soltou = o zumbi cambaleia para trás; não = morde.
func _resolve_mordida(escapou: bool) -> void:
	_mordendo = -1.0
	if alvo == null or not is_instance_valid(alvo):
		return
	if not alvo.local:
		alvo.mordida_t = 0.0  # a marca do servidor (o dono cuida da dele)
	if escapou:
		_cambaleio = CAMBALEIO * 3.0
		var d: Vector3 = global_position - alvo.global_position
		d.y = 0.0
		velocity += d.normalized() * 6.0
		_toca("dano", 0.08, true)
	else:
		alvo.mordido(roundi(MORDIDA_DANO * Ciclo.forca_noite(get_tree(), NOITE_DANO)))


## O jogador (no aparelho dele) avisa como foi a briga para se soltar.
@rpc("any_peer", "call_local", "reliable")
func resultado_mordida(escapou: bool) -> void:
	if _manda() and _mordendo > 0.0:
		_resolve_mordida(escapou)


func levar_golpe(dano: int, dir: Vector3, quem: Node) -> void:
	if vida <= 0 or (dono_peer != 0 and quem is Jogador):  # bala do jogador não fere aliado
		return
	if amigavel and quem is Jogador:  # atirou num sobrevivente: ele vira inimigo
		amigavel = false
		if _fala_lbl:
			_fala_lbl.text = _rotulo()
			_fala_lbl.modulate = _cor_rotulo()
	if humano() and quem is Jogador and (quem as Jogador).tem_tregua():
		(quem as Jogador).tregua_dia = -1  # bateu num Corvo: acabou a trégua
		(quem as Jogador).item_pego.emit("tregua_quebrada", 0)
	_pisca()
	if _manda():
		if quem is Jogador:
			_ultimo = quem
		_aplica(dano, dir)
	else:
		_pede_golpe.rpc_id(1, dano, dir)


@rpc("any_peer", "call_remote", "reliable")
func _pede_golpe(dano: int, dir: Vector3) -> void:
	# shortcut: o servidor confia no dano que o cliente manda; conferir alcance/arma quando houver servidor de verdade
	if multiplayer.is_server() and vida > 0:
		var principal := get_tree().get_first_node_in_group("principal")
		var quem: Node = principal.jogadores.get_node_or_null(str(multiplayer.get_remote_sender_id())) if principal else null
		if quem is Jogador:
			_ultimo = quem
		_aplica(clampi(dano, 0, 320), dir)  # 14/11: arma lendária + cabeça passa de 100


func _aplica(dano: int, dir: Vector3) -> void:
	_desperta()  # levou golpe dormindo (tiro de longe): acorda para reagir/morrer
	if imune:
		return  # líder da horda: só morre depois dos outros
	dano = maxi(1, roundi(dano * Config.DANO_NO_ZUMBI[clampi(int(Config.v.get("dificuldade", 1)), 0, 2)] * pow(0.88, Tarefas.ng)))  # 07/11: dificuldade e Novo Jogo+
	if alvo == null and not chefe and not _deitado and _ultimo is Jogador:
		dano *= ATAQUE_FURTIVO  # 06/11: pegou de surpresa (não te viu): golpe triplo
		(_ultimo as Jogador).ganhar("xp", 10)  # e XP extra por chegar sem ser visto
	if _deitado and _no_chao_t > 0.0:
		dano = roundi(dano * QUEDA_MAIS)  # caído: acabe com ele
	elif _deitado:
		_acorda()
	var blindado: bool = not chefe and TIPOS[tipo].skill == "blindado"
	if blindado:
		dano = maxi(1, roundi(dano * BLINDAGEM))
	vida = maxi(0, vida - dano)
	if vida > 0 and not chefe and not blindado and not _deitado and TIPOS[tipo].skill != "baixo" and dano >= QUEDA_DANO and randf() < QUEDA_CHANCE:
		if pensa == multiplayer.get_unique_id() or not multiplayer.has_multiplayer_peer():
			_derruba()
		else:
			_derruba.rpc_id(pensa)
		return
	if vida > 0 and humano() and alvo and _foge_t <= 0.0 and _cobre_cd <= 0.0 and randf() < 0.55:
		_abrigo = _acha_abrigo()  # saqueador ferido corre para trás de algo, espia e volta (não foge de vez)
		_foge_t = CORVO_COBRE
		_cobre_cd = 6.0
	if vida > 0 and vida <= FOGE_VIDA and not _fugiu and alvo and not chefe:
		_fugiu = true
		_abrigo = _acha_abrigo()
		_foge_t = FOGE_POR if _abrigo == Vector3.INF else ESCONDE_POR
	if vida > 0 and pensa != 1 and multiplayer.has_multiplayer_peer() and (not blindado or dano >= roundi(BLINDADO_CAMBALEIA * BLINDAGEM)):
		_sente_golpe.rpc_id(pensa, dir)
	if vida > 0 and (not chefe or dano >= 40) and (not blindado or dano >= roundi(BLINDADO_CAMBALEIA * BLINDAGEM)):
		_cambaleio = CAMBALEIO
		_ataque_t = -1.0
		_grito_t = -1.0
		_toca("dano", 0.08, true)
		velocity += Vector3(dir.x, 0, dir.z).normalized() * 2.0 * clampf(dir.length(), 0.5, 3.0)  # empurrão (taco empurra mais)
		if alvo == null:  # quem bate chama a atenção
			_procura_t = 0.0


func _pisca() -> void:
	# 07/11: a camada vermelha só existe durante o piscar (ligada sempre, cada malha era desenhada duas vezes)
	_camada(_mat_pele)
	var t := create_tween()
	t.tween_property(_mat_pele, "albedo_color:a", 0.45, 0.04)
	t.tween_property(_mat_pele, "albedo_color:a", 0.0, 0.18)
	t.tween_callback(_camada.bind(null))


func _camada(m: Material) -> void:
	for mi: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = m


const ATAQUE_FURTIVO: int = 3
const GAS_RAIO: float = 5.0
const GAS_DANO: int = 12
var gordo: bool = false


## Todos: nuvem verde onde o gordo estourou; quem é daqui e está perto fica com a tela verde.
@rpc("authority", "call_local", "reliable")
func _gas_fx(p: Vector3) -> void:
	if Rede.servidor_sem_tela:
		return
	var nuvem := MeshInstance3D.new()
	var esf := SphereMesh.new()
	esf.radius = 1.0
	esf.height = 2.0
	esf.radial_segments = 12
	esf.rings = 6
	nuvem.mesh = esf
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.7, 0.2, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	nuvem.material_override = m
	get_parent().get_parent().add_child(nuvem)
	nuvem.global_position = p + Vector3(0, 1.0, 0)
	var tw := nuvem.create_tween()
	tw.tween_property(nuvem, "scale", Vector3.ONE * GAS_RAIO, 0.6)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 3.5)
	tw.tween_callback(nuvem.queue_free)
	var principal := get_tree().get_first_node_in_group("principal")
	var j: Jogador = principal.jogador if principal and is_instance_valid(principal.jogador) else null
	if j and j.global_position.distance_to(p) < GAS_RAIO and principal.controles:
		principal.controles.cega(4.0)
## 06/11 (dono): Corvo também atira nos zumbis (sem jogador por perto): para, mira e atira no mais perto que vê.
const CORVO_ZUMBI_ATE: float = 22.0
const CORVO_ZUMBI_DANO: int = 45
var _alvo_z: Zumbi
const CORVO_MORDIDO_DPS: float = 9.0
var _mordido_acc: float = 0.0
var _tiro_z_t: float = 0.0


func _procura_zumbi() -> void:
	if _alvo_z and is_instance_valid(_alvo_z) and _alvo_z.vida > 0 and _alvo_z.global_position.distance_to(global_position) < CORVO_ZUMBI_ATE:
		return
	_alvo_z = null
	var melhor: float = CORVO_ZUMBI_ATE
	for n: Node in get_tree().get_nodes_in_group("zumbis"):
		var z := n as Zumbi
		if z == null or z == self or z.humano() or z.vida <= 0:
			continue
		var d: float = z.global_position.distance_to(global_position)
		if d < melhor:
			var olho: Vector3 = global_position + Vector3(0, 1.5, 0)
			var q := PhysicsRayQueryParameters3D.create(olho, z.global_position + Vector3(0, 1.2, 0), 1 | Porta.CAMADA)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				melhor = d
				_alvo_z = z


func _atira_no_zumbi(dt: float) -> void:
	_vira_para(_alvo_z.global_position - global_position, dt * 3.0)
	if _alvo_z.global_position.distance_to(global_position) < 1.7:  # 07/11: zumbi colado morde o Corvo (briga dos dois lados)
		_mordido_acc += CORVO_MORDIDO_DPS * dt
		if _mordido_acc >= 1.0:
			_aplica(int(_mordido_acc), (global_position - _alvo_z.global_position).normalized() * 0.2)
			_mordido_acc -= int(_mordido_acc)
	_tiro_z_t -= dt
	_toca("pistola_mira" if _tiro_z_t > 0.15 else "pistola_tiro", 0.12)
	if _tiro_z_t > 0.0:
		return
	_tiro_z_t = CORVO_TIRO_INTERVALO * randf_range(0.9, 1.4)
	var mira: Vector3 = _alvo_z.global_position + Vector3(0, 1.3, 0)
	if randf() < 0.6:
		_alvo_z.levar_golpe(CORVO_ZUMBI_DANO, (_alvo_z.global_position - global_position).normalized() * 0.3, self)
	else:
		mira += Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.8), randf_range(-1.0, 1.0))
	Zumbi.barulho(get_tree(), global_position, Pistola.BARULHO * 0.6)  # o tiro chama os outros mortos
	_tiro_fx.rpc(mira)


func _morre() -> void:
	if gordo and _manda():  # estoura: gás em volta machuca quem estiver perto
		for jn: Node in get_tree().get_nodes_in_group("jogadores"):
			var jj := jn as Jogador
			if jj and jj.vida > 0 and jj.global_position.distance_to(global_position) < GAS_RAIO:
				jj.levar_dano(GAS_DANO, (jj.global_position - global_position).normalized() * 0.5)
		_gas_fx.rpc(global_position)
	if dono_peer != 0 and _manda():
		if dono and is_instance_valid(dono):
			dono.item_pego.emit("aliado_morreu", 0)
		dono = null
		_marca_aliado.rpc(0)
	if humano() and _manda():  # 06/11: Corvo morto larga munição da pistola dele
		var principal := get_tree().get_first_node_in_group("principal")
		if principal:
			principal.solta_item("municao", 8, global_position + Vector3(0.6, 0.3, 0), 120.0)
			if randf() < 0.12:  # 07/11: loot que deixa mais forte (a SMG dos Corvos)
				principal.solta_item("smg", 1, global_position + Vector3(-0.6, 0.3, 0), 180.0)
			if randf() < 0.25:
				principal.solta_item("bandagem", 1, global_position + Vector3(0, 0.3, 0.6), 120.0)
	remove_from_group("golpeavel")
	collision_layer = 0
	_ataque_t = -1.0
	_cambaleio = 0.0
	alvo = null
	_foge_t = 0.0
	_fugiu = false
	_abrigo = Vector3.INF
	_deitado = false
	_levantando = -1.0
	_grito_t = -1.0
	_indo_ouvir = false
	_olhando_t = 0.0
	_voltando = false
	_morto_t = MORTO_RAID if de_raid else (CORPO_HORDA if horda != 0 else MORTO_POR)  # horda não levanta: o corpo some
	if _manda() and pensa != 1 and multiplayer.has_multiplayer_peer():
		muda_pensa.rpc(1)  # morto volta para o servidor (ele ressuscita e solta o loot)
	_mirando = -1.0
	anim.speed_scale = 1.0
	_toca("morte", 0.1, true)
	if _manda():
		_larga_drop()
		if not _roubado.is_empty():  # saqueador morto devolve o que roubou de quem matou antes
			get_tree().get_first_node_in_group("principal").solta_saco(_roubado.duplicate(true), global_position)
			_roubado.clear()
		if _ultimo and is_instance_valid(_ultimo):
			var noite: bool = Ciclo.forca_noite(get_tree(), 2.0) > 1.5
			_ultimo.ganhar("dinheiro", roundi((DINHEIRO_CHEFE if chefe else DINHEIRO) * (DINHEIRO_NOITE if noite else 1.0)))
			_ultimo.ganhar("abate", 1)
			_ultimo.ganhar("xp", Progresso.XP_CHEFE if chefe else (Progresso.XP_RAID if de_raid else Progresso.XP_ZUMBI))
		_ultimo = null


const DROP_SOME: float = 180.0  # s até o que o zumbi largou sumir


# servidor: sorteia o que o zumbi larga (Loot.drop) e põe no chão em volta do corpo
func _larga_drop() -> void:
	var principal := get_tree().get_first_node_in_group("principal")
	if principal == null:
		return
	var coisas: Array = Loot.drop(_rng_drop, chefe)
	for k in coisas.size():
		var a: float = TAU * k / maxf(coisas.size(), 1.0) + _rng_drop.randf()
		var p: Vector3 = global_position + Vector3(cos(a), 0, sin(a)) * 0.5
		principal.solta_item(String(coisas[k].tipo), int(coisas[k].qtd), Vector3(p.x, global_position.y, p.z), DROP_SOME)


func _levanta() -> void:
	add_to_group("golpeavel")
	collision_layer = 8
	_toca("parado", 0.3)
	if tocaia and _manda():
		_deita()


# deitado no chão, parecendo morto (o colisor deita junto para o tiro acertar o corpo)
func _deita() -> void:
	_deitado = true
	alvo = null
	_forma_deitada(true)
	_toca("deitado", 0.0)


## 14/11 (item 4, dono: "perna derruba, cabeça explode"): tiro abaixo do joelho derruba quase sempre.
const PERNA_CHANCE: float = 0.8


func tiro_na_perna() -> void:
	if not _manda():
		_pede_perna.rpc_id(1)
		return
	if vida <= 0 or chefe or _deitado or TIPOS[tipo].skill in ["baixo", "blindado"] or randf() > PERNA_CHANCE:
		return
	if pensa == multiplayer.get_unique_id() or not multiplayer.has_multiplayer_peer():
		_derruba()
	else:
		_derruba.rpc_id(pensa)


@rpc("any_peer", "call_remote", "reliable")
func _pede_perna() -> void:
	if multiplayer.is_server():
		tiro_na_perna()


## Tiro na cabeça que matou: a cabeça estoura (some) e espirra sangue; em todos os aparelhos.
var _sem_cabeca: bool = false


@rpc("any_peer", "call_local", "unreliable")
func estoura_cabeca() -> void:
	if _sem_cabeca or Rede.servidor_sem_tela:
		return
	_sem_cabeca = true
	var p: Vector3 = global_position + Vector3(0, altura_cabeca + 0.1, 0)
	if _sk and _cabeca >= 0:
		p = _sk.global_transform * _sk.get_bone_global_pose(_cabeca).origin
		_sk.set_bone_pose_scale(_cabeca, Vector3.ONE * 0.01)
	for k in 4:
		Pistola.sangue(get_tree(), p, Vector3(randf_range(-1, 1), randf_range(0.2, 1.0), randf_range(-1, 1)).normalized())


## Golpe forte: cai de costas e fica um instante no chão (roda em quem pensa o zumbi).
@rpc("authority", "call_local", "reliable")
func _derruba() -> void:
	if vida <= 0 or _deitado:
		return
	_deitado = true
	_no_chao_t = NO_CHAO_T
	_ataque_t = -1.0
	_cambaleio = 0.0
	_forma_deitada(true)
	_toca("deitado", 0.12, true)


# --- cara de zumbi (só quem desenha): cabeça torta de cada um e espasmos de repente ---
# A animação avança aqui (modo manual) e a cabeça é entortada por cima, todo quadro (como Jogador._aponta_tronco).
var _sk: Skeleton3D
var _cabeca: int = -1
var _torto_q: Quaternion = Quaternion.IDENTITY
var _espasmo: float = 0.0
var _espera: float = 4.0
var _eixo: Vector3 = Vector3.FORWARD


func _monta_torto(rr: RandomNumberGenerator) -> void:
	var sks: Array = modelo.find_children("*", "Skeleton3D", true, false)
	_sk = sks[0] if not sks.is_empty() else null
	if _sk == null or _sk.find_bone("mixamorig_Head") < 0:
		return
	_cabeca = _sk.find_bone("mixamorig_Head")
	_torto_q = Quaternion(Vector3(rr.randf_range(-0.3, 0.3), rr.randf_range(-0.2, 0.2), 1.0).normalized(), rr.randf_range(-0.45, 0.45))
	_espera = rr.randf_range(2.0, 7.0)


## Desempenho (vídeo do dono, 31/10: travava com muitos zumbis): longe ou atrás da câmera anima menos vezes por
## segundo; longe demais não anima nem aparece.
const ANIMA_PERTO: float = 18.0
const ANIMA_LONGE: float = 55.0
static var VE_ATE: float = 70.0  # m: além disso o zumbi não é desenhado (Config.aplica, pela qualidade)
static var SOMBRA: bool = true  # zumbi faz sombra (Batata/Média não: sombra de malha animada custa o dobro)
var _anima_acum: float = 0.0
## 08/11 horda: com muitos zumbis na tela, só os ANIMA_CHEIOS mais perto da câmera animam todo quadro (os outros de 2
## em 2). `_limiar` = distância do ANIMA_CHEIOS-ésimo mais perto no quadro anterior.
const ANIMA_CHEIOS: int = 6
static var _dists: PackedFloat32Array = PackedFloat32Array()
static var _dists_q: int = -1
static var _limiar: float = INF


static func _conta_perto(dist: float) -> void:
	var q: int = Engine.get_process_frames()
	if _dists_q != q:
		_dists_q = q
		_limiar = INF
		if _dists.size() > ANIMA_CHEIOS:
			_dists.sort()
			_limiar = _dists[ANIMA_CHEIOS - 1]
		_dists.clear()
	_dists.append(dist)
var _anima_quadro: int = 0


func _process(dt: float) -> void:
	if anim.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL or not anim.active:
		return
	_anima_acum += dt
	_anima_quadro += 1
	var cam := get_viewport().get_camera_3d()
	var pulo: int = 1
	if cam:
		var d: Vector3 = global_position - cam.global_position
		var dist: float = d.length()
		modelo.visible = dist < VE_ATE  # celular: de longe a neblina já esconde
		if not modelo.visible:
			return  # invisível não anima (o tempo acumula e anda tudo de uma vez quando aparecer)
		_conta_perto(dist)
		if dist > ANIMA_LONGE:
			pulo = 8
		elif dist > ANIMA_PERTO or (dist > 6.0 and d.dot(-cam.global_basis.z) < 0.0):
			pulo = 3
		elif dist > _limiar:
			pulo = 2  # horda: só os ANIMA_CHEIOS mais perto animam todo quadro
	if _anima_quadro % pulo != 0:
		return
	anim.advance(minf(_anima_acum, 2.0))
	_anima_acum = 0.0
	if _cabeca < 0:
		return
	_espera -= dt
	_espasmo = maxf(0.0, _espasmo - dt)
	if _espera <= 0.0 and vida > 0:  # tranco de cabeça (e de novo daqui a pouco)
		_espera = randf_range(2.5, 8.0)
		_espasmo = randf_range(0.25, 0.5)
		_eixo = Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)).normalized()
	var q: Quaternion = _torto_q
	if _espasmo > 0.0:
		q = q * Quaternion(_eixo, sin(_espasmo * 45.0) * _espasmo * 1.2)
	_sk.set_bone_pose_rotation(_cabeca, (_sk.get_bone_pose_rotation(_cabeca) * q).normalized())
	if _sem_cabeca:
		_sk.set_bone_pose_scale(_cabeca, Vector3.ONE * 0.01)


func _comendo() -> bool:
	return come and rota.is_empty() and alvo == null and global_position.distance_to(casa) < 1.5  # quem patrulha não para para comer


# o corpo que ele está comendo: fica no chão onde ele nasceu (não anda junto)
func _poe_corpo() -> void:
	var corpo := Node3D.new()
	corpo.top_level = true
	add_child(corpo)
	corpo.global_position = casa + modelo.global_basis.z * 0.75 + Vector3(0, 0.02, 0)
	corpo.rotation.y = modelo.rotation.y + 1.3
	var n: int = absi(hash(String(name) + "morto")) % CADAVERES.size()
	var mi := MeshInstance3D.new()
	mi.mesh = _cadaver(n)
	mi.position.y = 0.1
	corpo.add_child(mi)
	var poca := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(2.6, 2.6)
	poca.mesh = pl
	poca.material_override = _mat_poca()
	poca.position = Vector3(0.0, 0.04, -0.2)
	poca.rotation.y = float(n) * 2.0
	corpo.add_child(poca)
	for g: GeometryInstance3D in [mi, poca]:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = 32.0
		g.set_meta("sem_estilo", true)


## Quem está morto no chão: malha parada (tools/assets/cadaver.gd) com a pele do infectado, dividida entre todos.
const CADAVERES: Array[String] = ["zr_lb_homem", "zr_lb_mulher"]
static var _malha_cadaver: Dictionary = {}
static var _poca: ShaderMaterial


static func _cadaver(n: int) -> Mesh:
	if not _malha_cadaver.has(n):
		var m: ArrayMesh = (load("res://assets/zumbis/cadaver_%d.res" % n) as ArrayMesh).duplicate()
		var b: Node3D = Anims.boneco(CADAVERES[n])
		var s: int = 0
		for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
			for k in mi.mesh.get_surface_count():
				m.surface_set_material(s, _infectado(mi.mesh.surface_get_material(k), 1))
				s += 1
		b.free()
		_malha_cadaver[n] = m
	return _malha_cadaver[n]


static func _mat_poca() -> ShaderMaterial:
	if _poca == null:
		_poca = ShaderMaterial.new()
		_poca.shader = Shader.new()
		_poca.shader.code = """shader_type spatial;
render_mode blend_mix, depth_draw_never;
uniform sampler2D sujo : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 c = UV - 0.5;
	float n = texture(sujo, UV * 0.6 + 0.2).r;
	float d = length(c) + (0.93 - n) * 0.9 + 0.05 * sin(atan(c.y, c.x) * 5.0);
	ALBEDO = mix(vec3(0.07, 0.008, 0.006), vec3(0.14, 0.02, 0.012), smoothstep(0.15, 0.4, d));
	ALPHA = smoothstep(0.42, 0.33, d) * 0.92;
	ROUGHNESS = 0.45;
	SPECULAR = 0.2;
}"""
		_poca.set_shader_parameter("sujo", load("res://assets/texturas/sujeira.jpg"))
	return _poca


func _forma_deitada(sim: bool) -> void:
	_forma.rotation.x = PI * 0.5 if sim else 0.0
	_forma.position = Vector3(0, RAIO if sim else ALTURA * 0.5, 0)


func _acorda() -> void:
	if not _deitado:
		return
	_deitado = false
	_forma_deitada(false)
	_sem_gritar = GRITO_PAUSA  # emboscada é calada
	_levantando = anim.get_animation("levantar").length / VEL_LEVANTAR
	_toca("levantar", 0.1, true)
	anim.speed_scale = VEL_LEVANTAR


func _toca(clipe: String, mistura: float, de_novo: bool = false) -> void:
	if clipe == _clipe and not de_novo:
		return
	_clipe = clipe
	var real: String = _real(clipe)
	if clipe == "grito":  # toca aqui para tocar também nos clientes (que recebem só o nome do clipe)
		_som.stream = load(SONS_GRITO.pick_random())
		_som.volume_db = 0.0
		_som.pitch_scale = randf_range(0.9, 1.05)
		_som.play()
	if anim.has_animation(real):
		anim.play(real, mistura)
		if de_novo:
			anim.seek(0.0, true)


## Nome lógico (vai pela rede) -> animação deste zumbi.
func _real(clipe: String) -> String:
	if humano():
		return HUMANO.get(clipe, clipe)
	if tipo == "zumbi_rastejante" and not chefe:
		return RASTEJANTE.get(clipe, clipe)
	var l: Array = VARIANTES.get(clipe, [])
	if l.is_empty():
		return clipe
	if clipe in SORTEIA_SEMPRE:
		return l[randi() % l.size()]
	return l[absi(hash(String(name) + clipe)) % l.size()]


## Clipe tocando agora (testes).
func clipe_atual() -> String:
	return _clipe

