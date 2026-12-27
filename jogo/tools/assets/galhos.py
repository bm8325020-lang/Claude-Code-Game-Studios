#!/usr/bin/env python3
"""Pinta a folha de galhos das coníferas (27/12, dono: "essas árvores estão paias"): cola os raminhos fotografados do
Poly Haven (fir_tree_01, CC0) ao longo de um galho inteiro, os de baixo escuros e os de cima claros. Dois galhos lado a
lado, pé embaixo e ponta em cima.
  python3 tools/assets/galhos.py PASTA_POLYHAVEN   # com fir_tree_01_twig_*, *_bark_*, fern_02_* e shrub_04_*
Saída: assets/mundo/vegetation/coniferas/galhos.png + casca_{pinho,sequoia}[_n].jpg"""
import math, random, sys
import numpy as np
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps

de = Path(sys.argv[1])
para = Path(__file__).resolve().parents[2] / "assets/mundo/vegetation/coniferas"
para.mkdir(parents=True, exist_ok=True)
dif = Image.open(de / "fir_tree_01_twig_diff.jpg").convert("RGB")
alfa = Image.open(de / "fir_tree_01_twig_alpha.png").convert("L").resize(dif.size)
ImageDraw.Draw(alfa).rectangle((440 * dif.width // 500, 345 * dif.width // 500, dif.width, dif.width), fill=0)  # graveto solto do atlas
folha = dif.copy(); folha.putalpha(alfa)
k = dif.width / 500
# raminhos no atlas (recorte e pé do galho), medidos em 500 px
RAMOS = [((95, 18, 212, 158), (153, 156)), ((325, 18, 470, 187), (404, 185)), ((152, 198, 320, 390), (241, 388)), ((318, 222, 478, 417), (394, 415))]
ramos = []
for c, pe in RAMOS:
    r = folha.crop(tuple(int(v * k) for v in c))
    ramos.append((r, ((pe[0] - c[0]) * k, (pe[1] - c[1]) * k)))

L, A = 512, 1024
S = 2  # pinta no dobro e reduz


def cola(tela, i, x, y, ang, esc, luz, rng):
    r, pe = ramos[i]
    r = r.resize((max(2, int(r.width * esc)), max(2, int(r.height * esc))), Image.LANCZOS)
    px, py = pe[0] * esc, pe[1] * esc
    m = int(math.hypot(r.width, r.height)) + 4
    q = Image.new("RGBA", (m * 2, m * 2))
    q.paste(r, (int(m - px), int(m - py)))
    q = q.rotate(ang, Image.BICUBIC, center=(m, m))
    rgb = ImageEnhance.Brightness(q.convert("RGB")).enhance(luz)
    rgb = ImageEnhance.Color(rgb).enhance(rng.uniform(0.75, 1.0))
    a = q.getchannel("A")
    q = rgb.convert("RGBA"); q.putalpha(a)
    tela.paste(Image.alpha_composite(tela.crop((int(x - m), int(y - m), int(x + m), int(y + m))), q), (int(x - m), int(y - m)))


def galho(seed):
    rng = random.Random(seed)
    t = Image.new("RGBA", (L * S + 1200, A * S + 1200))
    ox, oy = 600, 600
    eixo = lambda f: (ox + L * S * (0.5 + 0.05 * math.sin(f * 3 + seed)), oy + A * S * (0.985 - 0.88 * f))
    d = ImageDraw.Draw(t)
    pts = [eixo(i / 30) for i in range(31)]
    # ramos laterais bem separados (o vão entre eles é o que faz o galho parecer galho e não folha), cada um uma fila de
    # raminhos; a camada de trás é escura
    for camada, luz in ((0, 0.5), (1, 1.0)):
        for i in range(30):
            d.line([pts[i], pts[i + 1]], fill=(62, 48, 36, 255), width=int(20 * (1 - i / 34)))
        passos = 9
        for i in range(passos):
            for s in (-1, 1):
                f = 0.07 + 0.84 * (i + 0.25 * (s + 1) + (0.4 if camada == 0 else 0) + rng.uniform(-0.12, 0.12)) / passos
                x, y = eixo(f)
                meia = (0.3 + 0.7 * math.sin(math.pi * min(1, f * 1.0 + 0.12))) * L * S * 0.5 * rng.uniform(0.62, 1.04)
                ang = s * rng.uniform(50, 64) * (1 - 0.4 * f)
                a = math.radians(ang)
                fim = (x + math.sin(a) * meia, y - math.cos(a) * meia)
                d.line([(x, y), fim], fill=(58, 46, 32, 255), width=7)
                n = max(2, int(meia / 62))
                for j in range(n):
                    g = (j + 0.2) / n
                    cola(t, rng.choice([0, 1, 1]), x + (fim[0] - x) * g, y + (fim[1] - y) * g, -ang + rng.uniform(-16, 16), rng.uniform(0.5, 0.66) * (1.1 - 0.35 * g), luz * rng.uniform(0.82, 1.15), rng)
        for f in (0.84, 0.93):
            x, y = eixo(f); cola(t, 1, x, y, rng.uniform(-8, 8), 0.62, luz, rng)
    return t.crop((ox, oy, ox + L * S, oy + A * S)).resize((L, A), Image.LANCZOS)


o = Image.new("RGBA", (L * 2, A))
for n in range(2):
    o.paste(galho(11 + n * 7), (n * L, 0))


def salva(o, arq):  # cor por baixo do transparente: espalha a da folha (premultiplicado) para a borda não ficar preta de longe
    v = np.asarray(o).astype(np.float32)
    a = v[..., 3:] / 255
    def borra(m, raio):
        k = np.exp(-0.5 * (np.arange(-2 * raio, 2 * raio + 1) / raio) ** 2); k /= k.sum()
        for eixo in (0, 1):
            m = np.apply_along_axis(lambda l: np.convolve(l, k, "same"), eixo, m)
        return m
    cor = np.full(v[..., :3].shape, (60, 72, 40), np.float32)
    for raio in (64, 24, 8, 3):
        pa = borra(a, raio)
        m = np.clip(pa * 12, 0, 1)
        cor = cor * (1 - m) + borra(v[..., :3] * a, raio) / np.maximum(pa, 1e-4) * m
    cor = cor * (1 - a) + v[..., :3] * a
    Image.fromarray(np.concatenate([cor, v[..., 3:]], -1).clip(0, 255).astype(np.uint8), "RGBA").save(para / arq)


salva(o, "galhos.png")

# plantas.png: 2 folhas de samambaia (fern_02) e 1 ramo de moita com folhas soltas (shrub_04), pé embaixo
fd = Image.open(de / "fern_02_Diffuse.jpg").convert("RGB")
fa = Image.open(de / "fern_02_Alpha.png").convert("L").resize(fd.size)
f = fd.copy(); f.putalpha(fa)
e = fd.width / 500
o = Image.new("RGBA", (1024, 512))
for n, c in enumerate([(155, 10, 232, 384), (355, 52, 420, 448)]):
    q = f.crop(tuple(int(x * e) for x in c)).resize((196, 506), Image.LANCZOS)
    o.paste(q, (n * 256 + 30, 4))
fd = Image.open(de / "shrub_04_Diffuse.jpg").convert("RGB")
fa = Image.open(de / "shrub_04_Alpha.png").convert("L").resize(fd.size)
f = fd.copy(); f.putalpha(fa)
folhas = [(65, 48, 114, 162), (118, 322, 165, 460), (187, 348, 241, 464), (274, 340, 320, 442), (302, 190, 348, 294), (26, 358, 74, 472)]
ramos = []
for c in folhas:
    q = f.crop(tuple(int(x * e) for x in c)); ramos.append((q, (q.width / 2, q.height)))
rng = random.Random(4)
t = Image.new("RGBA", (2224, 2224))
d = ImageDraw.Draw(t)
for luz in (0.45, 0.8, 1.1):
    for k in range(5):
        a0 = math.radians(rng.uniform(-42, 42)); comp = rng.uniform(560, 900)
        px, py = 1112, 1600
        for j in range(9):
            a0 += rng.uniform(-0.12, 0.12)
            x, y = px + math.sin(a0) * comp / 9, py - math.cos(a0) * comp / 9
            d.line([(px, py), (x, y)], fill=(70, 52, 38, 255), width=max(4, 13 - j))
            if j > 1:
                for s_ in (-1, 1):
                    cola(t, rng.choice([0, 1, 1, 2, 2, 3, 4, 5]), x, y, -math.degrees(a0) - s_ * rng.uniform(25, 75), rng.uniform(0.62, 0.95), luz * rng.uniform(0.75, 1.1), rng)
            px, py = x, y
o.paste(t.crop((600, 600, 1624, 1624)).resize((512, 512), Image.LANCZOS), (512, 0))
salva(o, "plantas.png")

# casca: a foto esticada na vertical vira o sulco comprido da sequoia; contraste maior para aparecer na sombra
for nome, orig, estica in (("pinho", "fir_tree_01", 2), ("sequoia", "pine_tree_01", 5)):
    for suf, arq in (("", "bark_diff"), ("_n", "bark_nor_gl")):
        im = Image.open(de / f"{orig}_{arq}.jpg").convert("RGB")
        im = im.crop((0, 0, im.width, im.height // estica)).resize((512, 512), Image.LANCZOS)
        if not suf:
            g = ImageOps.autocontrast(im.convert("L"), cutoff=2)
            v = np.asarray(im).astype(np.float32).mean((0, 1)) / 255
            f = np.asarray(g).astype(np.float32)[..., None] / 255
            im = Image.fromarray(((0.35 + 1.3 * f) * v * 255).clip(0, 255).astype(np.uint8))
        im.save(para / f"casca_{nome}{suf}.jpg", quality=88)
