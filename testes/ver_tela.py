"""Desenha as telas do mod num PNG, sem abrir o jogo: roda o livro de verdade (ver_tela.lua, sobre os
widgets do jogo) e pinta cada peça com as imagens do tema, os ícones e as letras do jogo.

    uv run --no-project --with lupa --with numpy --with pillow python testes/ver_tela.py PASTA [tema...] [--idioma en]
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(RAIZ / "ferramentas"), str(RAIZ / "testes")]
import numpy as np  # noqa: E402
import xml.etree.ElementTree as ET  # noqa: E402
from PIL import Image  # noqa: E402
import ktex  # noqa: E402
import motor  # noqa: E402
from dst_lua import runtime  # noqa: E402

_atlas, _letras = {}, {}


def _tex(dados):
    a = ktex.ler(dados)[::-1].astype(np.float32) / 255       # alfa pré-multiplicado; gravado de ponta-cabeça
    return a


def atlas(nome):
    if nome not in _atlas:
        f = RAIZ / "mod" / nome
        xml = f.read_bytes() if f.exists() else motor.ler_do_jogo(nome)
        tex = f.with_suffix(".tex").read_bytes() if f.exists() else motor.ler_do_jogo(nome[:-4] + ".tex")
        img = _tex(tex)
        h, w = img.shape[:2]
        lugares = {}
        for e in ET.fromstring(xml).iter("Element"):
            u1, u2, v1, v2 = (float(e.get(k)) for k in ("u1", "u2", "v1", "v2"))
            lugares[e.get("name")] = (round(u1 * w - .5), round((1 - v2) * h - .5), round(u2 * w + .5), round((1 - v1) * h + .5))
        _atlas[nome] = img, lugares
    return _atlas[nome]


def letra(apelido):
    if not _letras:
        _letras.update(motor.fontes())
    if not isinstance(_letras[apelido], tuple):
        z = _letras[apelido]
        img = _tex(z.read("font.tex"))
        _letras[apelido] = (*motor.medidas(z), img)
    return _letras[apelido]


def _pintar(tela, img, x, y, w, h, cor):
    """img pré-multiplicada, com centro em x, y"""
    x0, y0, w, h = round(x - w / 2), round(y - h / 2), max(1, round(w)), max(1, round(h))
    if img.shape[1] != w or img.shape[0] != h:
        # "CMYK" só para o Pillow tratar os 4 canais por igual (em RGBA ele desfaria o alfa pré-multiplicado)
        im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "CMYK").resize((w, h), Image.LANCZOS)
        img = np.asarray(im).astype(np.float32) / 255
    a, b = max(0, -x0), max(0, -y0)
    img = img[b:tela.shape[0] - y0, a:tela.shape[1] - x0]
    if img.size == 0:
        return
    r, g, bb, al = cor
    img = img * np.array([r * al, g * al, bb * al, al], np.float32)
    fundo = tela[y0 + b:y0 + b + img.shape[0], x0 + a:x0 + a + img.shape[1]]
    fundo[:] = img[..., :3] + fundo * (1 - img[..., 3:])


def _linha(tela, fonte, s, tam, x, y, cor):
    """x = começo da linha; y = meio dela"""
    base_tam, alto, _, letras, img = letra(fonte)
    k = tam / base_tam
    for c in s:
        g = letras.get(c) or letras["n"]
        if g["width"] > 3:
            peca = img[g["y"]:g["y"] + g["height"], g["x"]:g["x"] + g["width"]]
            _pintar(tela, peca, x + (g["xoffset"] + g["width"] / 2) * k, y + (g["yoffset"] + g["height"] / 2 - alto / 2) * k,
                    g["width"] * k, g["height"] * k, cor)
        x += g["xadvance"] * k


def largura(fonte, s, tam):
    b, _, _, letras, _ = letra(fonte)
    return sum((letras.get(c) or letras["n"])["xadvance"] for c in s) * tam / b


def desenhar(cena):
    tela = np.zeros((1080, 1920, 3), np.float32)
    tela[:] = (.30, .36, .24)
    for d in cena.values():
        x, y, cor = d["x"], 1080 - d["y"], [d["cor"][i] for i in (1, 2, 3, 4)]
        if d["tipo"] == "imagem":
            if d["atlas"] in ("images/ui.xml", "images/frontend.xml"):
                continue
            img, lugares = atlas(d["atlas"])
            a = lugares[d["tex"]]
            _pintar(tela, img[a[1]:a[3], a[0]:a[2]], x, y, d["w"], d["h"], cor)
            continue
        linhas, tam = [d["texto"]], d["tam"]
        if d["quebra"]:
            linhas = [""]
            for p in d["texto"].split(" "):
                nova = (linhas[-1] + " " + p).strip()
                if largura(d["fonte"], nova, tam) > d["w"]:
                    linhas.append(p)
                else:
                    linhas[-1] = nova
        topo = y - d["h"] / 2 + tam / 2 if d["quebra"] else y
        for i, s in enumerate(linhas):
            lw = largura(d["fonte"], s, tam)
            x0 = x - d["w"] / 2 if d["ha"] == 1 else x - lw / 2          # ANCHOR_LEFT = 1
            _linha(tela, d["fonte"], s, tam, x0, topo + i * tam, cor)
    return Image.fromarray((np.clip(tela, 0, 1) * 255).astype(np.uint8))


def tema(nome, idioma, pasta):
    lua, G, _ = runtime(RAIZ / "testes" / "scripts_do_jogo" / "scripts")
    motor.preparar(lua, G)
    cenas = lua.execute((RAIZ / "testes" / "ver_tela.lua").read_text(encoding="utf-8"), str(RAIZ / "mod"), nome, idioma)
    for n, cena in sorted(cenas.items()):
        img = desenhar(cena)
        img.crop((740, 170, 1920, 1080)).save(Path(pasta) / f"{nome}_{idioma}_{n}.png")
    return nome


if __name__ == "__main__":
    args = sys.argv[1:]
    idioma = "pt"
    if "--idioma" in args:
        i = args.index("--idioma")
        idioma = args[i + 1]
        del args[i:i + 2]
    pasta, temas = args[0], args[1:] or ["pergaminho", "escuro", "sailor_moon"]
    Path(pasta).mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(max_workers=3) as juntos:
        for n in juntos.map(tema, temas, [idioma] * 9, [pasta] * 9):
            print("ok", n)
