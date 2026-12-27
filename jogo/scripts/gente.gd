# Roupa das pessoas (27/12): jogador, sobreviventes, saqueadores e vendedor usam o mesmo corpo (Anims.JOGADOR), que
# vem de camiseta e bermuda. Aqui a pele dos braços e pernas vira manga, calça e luva (regiões da textura do corpo),
# e cada pessoa tem cores de roupa, cabelo e pele; saqueador anda de escuro e com lenço no rosto.
class_name Gente
extends RefCounted

## papel -> variantes [blusa, calça, cabelo, pele]
const ROUPAS: Dictionary = {
	"jogador": [[Color(0.2, 0.21, 0.14), Color(0.2, 0.18, 0.15), Color(0.42, 0.33, 0.26), Color(0.92, 0.84, 0.78)]],
	"amigo": [[Color(0.33, 0.14, 0.1), Color(0.15, 0.18, 0.24), Color(0.35, 0.28, 0.22), Color(0.95, 0.86, 0.8)],
		[Color(0.17, 0.21, 0.26), Color(0.24, 0.2, 0.15), Color(0.14, 0.12, 0.11), Color(0.62, 0.47, 0.38)],
		[Color(0.38, 0.3, 0.16), Color(0.16, 0.16, 0.15), Color(0.7, 0.68, 0.66), Color(0.9, 0.78, 0.7)],
		[Color(0.2, 0.25, 0.17), Color(0.27, 0.24, 0.2), Color(0.12, 0.1, 0.09), Color(0.4, 0.3, 0.24)]],
	"corvo": [[Color(0.09, 0.09, 0.1), Color(0.1, 0.1, 0.09), Color(0.2, 0.16, 0.14), Color(0.88, 0.78, 0.72)],
		[Color(0.14, 0.11, 0.09), Color(0.09, 0.09, 0.1), Color(0.12, 0.11, 0.1), Color(0.6, 0.46, 0.38)],
		[Color(0.1, 0.12, 0.1), Color(0.13, 0.11, 0.1), Color(0.3, 0.25, 0.2), Color(0.8, 0.7, 0.62)]],
}
const LENCO := Color(0.3, 0.05, 0.045)

const TECIDO := """shader_type spatial;
//LADOS
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sujo : filter_linear_mipmap, repeat_enable;
uniform vec3 blusa;
uniform vec3 calca;
uniform vec3 pele;
uniform float lenco = 0.0;
uniform vec3 cor_lenco;
uniform float semente = 0.0;
void fragment() {
	vec4 t = texture(tex, UV);
	float s = texture(sujo, UV * 1.7 + semente).r;
	vec3 c;
	//PARTE
	ALBEDO = c * (0.62 + 0.42 * s);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}"""
## o que muda em cada peça do corpo
const PARTES: Dictionary = {
	"Top": "c = blusa * clamp(dot(t.rgb, vec3(0.333)) * 2.9, 0.3, 1.2);",
	"Bottom": "c = calca * clamp(dot(t.rgb, vec3(0.333)) * 3.2, 0.35, 1.5);",
	"Shoes": "c = vec3(dot(t.rgb, vec3(0.333))) * vec3(0.2, 0.15, 0.11);",
	"Hair": "if (t.a < 0.45) discard;\n\tc = pele * (0.35 + 1.1 * dot(t.rgb, vec3(0.333)));",
	# corpo: UV do Remy — à direita em cima braços (mão depois de 0,85), à direita embaixo pernas, rosto em cima à esquerda
	"Body": """c = t.rgb * pele;
	float trama = 0.75 + 0.5 * texture(sujo, UV * vec2(9.0, 5.0)).r;
	float dobra = 0.85 + 0.2 * sin(UV.x * 90.0 + s * 9.0);
	if (UV.x > 0.605 && UV.y > 0.1) {
		if (UV.y > 0.59) c = calca * trama * dobra;
		else c = (UV.x > 0.84 ? vec3(0.1, 0.085, 0.07) : blusa * dobra) * trama;
	}
	if (lenco > 0.5 && UV.x < 0.49 && UV.y > 0.178 && UV.y < 0.39) c = cor_lenco * trama * dobra;""",
}

static var _sh: Dictionary = {}
static var _mats: Dictionary = {}


## Veste o boneco (Anims.boneco(Anims.JOGADOR)). `quem` sorteia a variante, igual em todo aparelho.
static func veste(modelo: Node3D, papel: String, quem: String = "") -> void:
	if Rede.servidor_sem_tela:
		return
	var lista: Array = ROUPAS[papel]
	var n: int = hash(quem) % lista.size()
	for mi: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if orig == null or orig.albedo_texture == null or mi.name == "Eyes":
				continue
			for parte: String in PARTES:
				if orig.resource_name.begins_with(parte):
					mi.set_surface_override_material(i, _mat(orig, parte, papel, n, lista[n]))


static func _mat(orig: BaseMaterial3D, parte: String, papel: String, n: int, cores: Array) -> ShaderMaterial:
	var chave: String = "%s_%s_%d" % [parte, papel, n]
	if _mats.has(chave):
		return _mats[chave]
	if not _sh.has(parte):
		var sh := Shader.new()
		sh.code = TECIDO.replace("//PARTE", PARTES[parte]).replace("//LADOS", "render_mode cull_disabled;" if parte == "Hair" else "")
		_sh[parte] = sh
	var m := ShaderMaterial.new()
	m.shader = _sh[parte]
	m.set_shader_parameter("tex", orig.albedo_texture)
	m.set_shader_parameter("sujo", load("res://assets/texturas/sujeira.jpg"))
	m.set_shader_parameter("blusa", cores[0])
	m.set_shader_parameter("calca", cores[1])
	m.set_shader_parameter("pele", cores[2] if parte == "Hair" else cores[3])
	m.set_shader_parameter("lenco", 1.0 if papel == "corvo" else 0.0)
	m.set_shader_parameter("cor_lenco", LENCO)
	m.set_shader_parameter("semente", n * 0.31)
	_mats[chave] = m
	return m
