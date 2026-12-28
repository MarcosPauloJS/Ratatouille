"""Desenha as imagens do livro (capa, páginas, abas, botões, selos...) com as cores de cada tema.

Um tema é um arquivo em mod/scripts/ratatouille_temas/ (só cores e escolhas de enfeite);
o que ele não disser vem do pergaminho.lua. Saída, por tema:
    mod/images/ratatouille_<tema>.tex / .xml      todas as peças num atlas de 2048x2048
    mod/images/ratatouille_<tema>_capa.tex / .xml a capa inteira (aba Capa), sozinha num de 1024x1024
    mod/fonts/ratatouille_<letra>.zip             a letra dos títulos e a do texto da capa

uso (na raiz do repositório):
    uv run --no-project --with resvg-py --with lupa --with numpy --with pillow \
        python ferramentas/gerar_tema.py [tema ...] [--previa pasta]
sem nomes, refaz todos os da lista.lua.
"""
import io
import math
import re
import subprocess
import sys
import tempfile
import zipfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import lupa.lua51 as lua51
import numpy as np
import resvg_py
from PIL import Image, ImageDraw, ImageFont

RAIZ = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RAIZ / "ferramentas"))
import ktex  # noqa: E402
from caminhos import conversor_de_textura  # noqa: E402

TEMAS = RAIZ / "mod" / "scripts" / "ratatouille_temas"
ARTE = RAIZ / "ferramentas" / "arte"
LADO = 2048
LETRA_DA_CAPA = "IMFellItalic"                 # texto da capa, igual em todos os temas
LETRAS = [str(f) for f in sorted((ARTE / "fontes").glob("*.ttf"))]


# --------------------------------------------------------------------------- dados
def _py(v):
    if lua51.lua_type(v) != "table":
        return v
    chaves = list(v.keys())
    if chaves and all(isinstance(k, int) for k in chaves):
        return [_py(v[i]) for i in range(1, len(chaves) + 1)]
    return {k: _py(v[k]) for k in chaves}


def _lua(arquivo):
    return _py(lua51.LuaRuntime().execute(arquivo.read_text(encoding="utf-8")))


def _juntar(base, novo):
    r = dict(base)
    for k, v in novo.items():
        r[k] = _juntar(r[k], v) if isinstance(v, dict) and isinstance(r.get(k), dict) else v
    return r


def tema(nome):
    base = _lua(TEMAS / "pergaminho.lua")
    return base if nome == "pergaminho" else _juntar(base, _lua(TEMAS / f"{nome}.lua"))


# --------------------------------------------------------------------------- SVG
def cor(c, atributo="fill"):
    """'#RRGGBBAA' -> fill="#RRGGBB" fill-opacity="0.5" """
    if c is None:
        return f'{atributo}="none"'
    a = int(c[7:9], 16) / 255 if len(c) == 9 else 1
    return f'{atributo}="{c[:7]}" {atributo}-opacity="{a:.3f}"'


def ret(x, y, w, h, f=None, s=None, sw=0, r=0, mais=""):
    """Retângulo com a borda por DENTRO, como no desenho."""
    m = sw / 2 if s else 0
    return (f'<rect x="{x + m}" y="{y + m}" width="{w - 2 * m}" height="{h - 2 * m}" rx="{max(0, r - m)}" '
            f'{cor(f)} {cor(s, "stroke")} stroke-width="{sw}" {mais}/>')


def elipse(x, y, w, h, f=None, s=None, sw=0, mais=""):
    m = sw / 2 if s else 0
    return (f'<ellipse cx="{x + w / 2}" cy="{y + h / 2}" rx="{w / 2 - m}" ry="{h / 2 - m}" '
            f'{cor(f)} {cor(s, "stroke")} stroke-width="{sw}" {mais}/>')


def caminho(d, f=None, s=None, sw=0, mais=""):
    return f'<path d="{d}" {cor(f)} {cor(s, "stroke")} stroke-width="{sw}" stroke-linejoin="round" {mais}/>'


_ids = [0]


def degrade(paradas, deitado=True):
    """Devolve (definição, referência). paradas = [(cor, posição), ...]"""
    _ids[0] += 1
    i = f"g{_ids[0]}"
    fim = 'x2="1" y2="0"' if deitado else 'x2="0" y2="1"'
    corpo = "".join(f'<stop offset="{p}" {cor(c, "stop-color").replace("stop-color-opacity", "stop-opacity")}/>'
                    for c, p in paradas)
    return f'<linearGradient id="{i}" x1="0" y1="0" {fim}>{corpo}</linearGradient>', i


def ret_deg(x, y, w, h, paradas, deitado=True, s=None, sw=0, r=0):
    d, i = degrade(paradas, deitado)
    m = sw / 2 if s else 0
    return (f'<defs>{d}</defs><rect x="{x + m}" y="{y + m}" width="{w - 2 * m}" height="{h - 2 * m}" rx="{max(0, r - m)}" '
            f'fill="url(#{i})" {cor(s, "stroke")} stroke-width="{sw}"/>')


_icones = {}


def icone(nome, x, y, lado, c):
    if nome not in _icones:
        t = (ARTE / "icones" / f"{nome}.svg").read_text(encoding="utf-8")
        vb = float(re.search(r'viewBox="0 0 ([\d.]+)', t).group(1))
        _icones[nome] = (vb, re.sub(r"^<svg[^>]*>|</svg>\s*$", "", t))
    vb, corpo = _icones[nome]
    return f'<g transform="translate({x} {y}) scale({lado / vb})">{corpo.replace("currentColor", c[:7])}</g>'


def desenhar(w, h, corpo, escala):
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w * escala}" height="{h * escala}" '
           f'viewBox="0 0 {w} {h}">{corpo}</svg>')
    return Image.open(io.BytesIO(bytes(resvg_py.svg_to_bytes(svg_string=svg, skip_system_fonts=True, font_files=LETRAS)))).convert("RGBA")


# --------------------------------------------------------------------------- selos de cera
def _ponto(s, k, a):
    r = .95 + .02 * math.sin(7 * a + k) + .018 * math.sin(4 * a + k * 2) + .012 * math.sin(11 * a + k * 3)
    return s / 2 + s / 2 * r * math.cos(a), s / 2 + s / 2 * r * math.sin(a)


def _linha(pontos):
    return "M" + "L".join(f"{x:.2f} {y:.2f}" for x, y in pontos)


def _inteira(s, k):
    return _linha(_ponto(s, k, i / 48 * math.tau) for i in range(48)) + "Z"


def _metade(s, k):
    """Metade de baixo coberta de cera; a borda de cima ondula de leve."""
    p = [_ponto(s, k, math.pi * i / 28) for i in range(29)]
    (ex, ey), (bx, by) = p[-1], p[0]
    for i in range(1, 40):
        t = i / 40
        p.append((ex + (bx - ex) * t,
                  ey + (by - ey) * t + s * .04 * math.sin(9.5 * t + .4) * math.sin(math.pi * t)))
    return _linha(p) + "Z"


def estrela(cx, cy, r, dentro=.42, giro=-math.pi / 2):
    return _linha((cx + (r if i % 2 == 0 else r * dentro) * math.cos(giro + i * math.pi / 5),
                   cy + (r if i % 2 == 0 else r * dentro) * math.sin(giro + i * math.pi / 5)) for i in range(10)) + "Z"


def selo(t, tipo, meia, s=28):
    cera, tinta = t["selos"][tipo]
    k = {"carne": 0, "legume": .9, "fruta": 1.7, "peixe": 3.1, "adocante": 4.2, "especifico": 2.4}[tipo]
    borda = t["selo_contorno"]
    if tipo == "especifico":
        return caminho(_inteira(s, k), cera, tinta, .9) + caminho(estrela(s / 2, s * .51, s * .33), tinta)
    m, l = s * .18, s * .64
    if not meia:
        return caminho(_inteira(s, k), cera, borda, 1) + icone(tipo, m, m, l, tinta)
    forma = _metade(s, k)
    return (caminho(_inteira(s, k), t["selo_papel"]) + icone(tipo, m, m, l, t["selo_papel_tinta"])
            + f'<clipPath id="c"><path d="{forma}"/></clipPath><g clip-path="url(#c)">'
            + ret(0, 0, s, s, cera) + icone(tipo, m, m, l, tinta) + "</g>"
            + caminho(_inteira(s, k), None, borda, 1))


# --------------------------------------------------------------------------- o livro
CANTO = ("M2 44 V12 Q2 2 12 2 H44 M8 34 Q8 8 34 8 M2 44 Q9 41 8 34 M44 2 Q41 9 34 8 "
         "M8 20 Q18 18 20 8 M14 14 L22 22")
METAL = "M0 16 Q0 0 16 0 H62 Q54 14 40 16 Q30 18 26 26 Q18 30 16 40 Q14 54 0 62 Z"


def espelhar(x, y, lado, fx, fy, corpo):
    return (f'<g transform="translate({x + (lado if fx else 0)} {y + (lado if fy else 0)}) '
            f'scale({-1 if fx else 1} {-1 if fy else 1})">{corpo}</g>')


def pagina(t, x, n):
    p = t["pagina"]
    paradas = [(p[0], 0), (p[1], .25), (p[2], .8), (p[3], 1)] if n == 1 else [(p[3], 0), (p[2], .2), (p[1], .75), (p[0], 1)]
    c = f'<clipPath id="p{n}"><rect width="476" height="580" rx="3"/></clipPath><g transform="translate({x} 20)"><g clip-path="url(#p{n})">'
    c += ret_deg(0, 0, 476, 580, paradas)
    # sombra para dentro: moldura grossa e borrada, cortada pela folha
    c += (f'<filter id="s{n}" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="20"/></filter>'
          f'<rect x="-20" y="-20" width="516" height="620" {cor(None)} {cor(t["pagina_sombra"], "stroke")} stroke-width="40" filter="url(#s{n})"/>')
    if t["enfeite"] == "luas":
        for ic, ex, ey, el, tom in [("lua", 24 if n == 1 else 352, 452 if n == 1 else 26, 100, t["mancha"])] + [
                ("brilho", *e, t["marca"]) for e in ([(140, 474, 18), (392, 505, 22)] if n == 1 else [(30, 60, 14), (424, 240, 14)])]:
            c += f'<g opacity="{int(tom[7:9] or "FF", 16) / 255:.2f}">' + icone(ic, ex, ey, el, tom) + "</g>"
    else:
        c += (f'<filter id="m{n}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="7"/></filter>'
              + elipse(-50 if n == 1 else 380, 460 if n == 1 else -40, 170, 150, t["mancha"], mais=f'filter="url(#m{n})"')
              + elipse(372 if n == 1 else 26, 470 if n == 1 else 486, 84, 84, None, t["marca"], 4))
    c += ret(14, 14, 448, 552, None, t["moldura"], 1, mais='opacity=".55"')
    for cx, cy, fx, fy in ((11, 11, 0, 0), (419, 11, 1, 0), (11, 523, 0, 1), (419, 523, 1, 1)):
        c += espelhar(cx, cy, 46, fx, fy, caminho(CANTO, None, t["moldura"], 1.5))
    return c + "</g>" + ret(0, 0, 476, 580, None, t["pagina_borda"], 1, 3) + "</g>"


def livro(t):
    c = ret_deg(0, 0, 1000, 720, [(t["couro"][0], 0), (t["couro"][1], .5), (t["couro"][2], 1)], s=t["couro_borda"], sw=3, r=18)
    c += ret(9, 9, 982, 702, None, t["costura"], 1.5, 12, 'stroke-dasharray="8 6" opacity=".58"')
    for i in range(3):
        c += ret(14 + i * 3, 24 + i, 972 - i * 6, 580 - i * 2, t["folhas"][i], t["folhas_borda"], .75, 3)
    c += pagina(t, 23, 1) + pagina(t, 501, 2)
    d = t["dobra"]
    c += ret_deg(455, 20, 90, 580, [(d[:7] + "00", 0), (d, .5), (d[:7] + "00", 1)])
    dm, im = degrade([(t["metal"][0], 0), (t["metal"][1], 1)])
    canto = (f'<path d="{METAL}" fill="url(#{im})" {cor(t["metal_borda"], "stroke")} stroke-width="1.5"/>')
    canto += (icone("coracao", 6, 6, 16, t["pino"][0]) if t["divisoria"] == "coracao"
              else elipse(9, 9, 9, 9, t["pino"][0], t["pino"][1], 1))
    c += f"<defs>{dm}</defs>"
    for x, y, fx, fy in ((0, 0, 0, 0), (938, 0, 1, 0), (0, 658, 0, 1), (938, 658, 1, 1)):
        c += espelhar(x, y, 62, fx, fy, canto)
    return c + ret(62, 612, 876, 88, t["fila"], None, 0, 6)


# --------------------------------------------------------------------------- abas: adesivos colados na página
ICONE_DA_ABA = {"ingredientes": "geladeira", "cozinha": "panela", "grimorio": "grimorio", "capa": "capa"}


def _aba(x, w, h, c, borda, r=7):
    d = f"M{x} 0 H{x + w - r} Q{x + w} 0 {x + w} {r} V{h - r} Q{x + w} {h} {x + w - r} {h} H{x} Z"
    return caminho(d, c, borda, 1 if borda else 0)


def aba(t, nome, aberta):
    fechada, borda, clara = t["abas"][nome]
    ic = ICONE_DA_ABA.get(nome, t["icone_legenda"])
    preto = [("#00000088", 0), ("#00000000", 1)]
    if not aberta:
        return (96, 70, ret_deg(1, 65, 22, 4, preto) + _aba(.5, 95, 65.5, fechada, borda)
                + ret_deg(0, 0, 7, 66, [("#00000099", 0), ("#00000000", 1)]) + icone(ic, 36.5, 9, 25, t["aba_texto"]))
    if nome == "capa":        # colada na capa, que vai até x = 49 (as páginas vão até 26)
        return (134, 70, ret(0, 0, 26, 66, clara + "8C") + ret(0, 1, 1, 64, borda + "88") + _aba(26, 108, 66, clara, None)
                + ret_deg(49, 0, 4, 66, [("#00000044", 0), ("#00000000", 1)])
                + ret(55, 5, 74, 56, None, t["aba_filete"], 1, 4) + icone(ic, 79.5, 9, 25, t["aba_texto_aberta"]))
    return (134, 70, ret_deg(27, 65, 22, 4, preto) + ret(0, 0, 26, 66, clara + "8C") + ret(0, 1, 1, 64, borda + "88")
            + _aba(26, 108, 66, clara, None) + ret(25, 0, 1, 66, borda + "AA")
            + ret_deg(26, 0, 4, 66, [("#00000044", 0), ("#00000000", 1)])
            + ret(32, 5, 97, 56, None, t["aba_filete"], 1, 4) + icone(ic, 68, 9, 25, t["aba_texto_aberta"]))


# --------------------------------------------------------------------------- livro fechado: a capa e a miniatura
METAL_DA_CAPA = ("M0 20 Q0 0 20 0 H84 Q72 20 54 22 Q40 24 34 34 Q24 40 22 54 Q20 72 0 84 Z")
LACO = ("M48 14 C32 1.33 17.67 -2 5 4 C1 13.33 1.33 22.33 6 31 C19.33 33.67 33.33 31 48 23 "
        "C62.67 31 76.67 33.67 90 31 C94.67 22.33 95 13.33 91 4 C78.33 -2 64 1.33 48 14 Z")


def _corpo_da_capa(t, w, h, r, sw):
    """O couro da capa fechada, com a lombada à esquerda"""
    k = t["capa"]
    c = ret_deg(0, 0, w, h, [tuple(p) for p in k["fundo"]], not k["fundo_em_pe"], k["borda"], sw, r)
    if k["lombada"]:
        l, s = w * (.104 if w > 200 else .119), k["lombada"]
        d, i = degrade([(s + "88", 0), (s + "11", .7), (s + "66", 1)])
        c += (f'<defs>{d}</defs><path d="M{l} 0 H{r} Q0 0 0 {r} V{h - r} Q0 {h} {r} {h} H{l} Z" fill="url(#{i})"/>')
    return c


def _brilho(k, x, y, lado, desfoque, forca):
    """Brasa atrás do emblema"""
    if not k["brasa"]:
        return ""
    return (f'<filter id="br" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="{desfoque}"/></filter>'
            + elipse(x, y, lado, lado, k["brasa"], mais=f'opacity="{forca}" filter="url(#br)"'))


def _disco(k, x, y, lado, sw):
    return (f'<radialGradient id="di"><stop offset="0" stop-color="{k["disco"][0]}"/><stop offset="1" stop-color="{k["disco"][1]}"/>'
            f'</radialGradient><circle cx="{x + lado / 2}" cy="{y + lado / 2}" r="{lado / 2 - sw / 2}" fill="url(#di)" '
            f'{cor(k["linha"], "stroke")} stroke-width="{sw}"/>')


def _cantos(t, x, h, lado, sw, forma, base, pino):
    m, i = degrade([(t["capa"]["metal"][0], 0), (t["capa"]["metal"][1], 1)])
    e = lado / base
    canto = (f'<g transform="scale({e})"><path d="{forma}" fill="url(#{i})" {cor(t["metal_borda"], "stroke")} '
             f'stroke-width="{sw / e}"/>{pino}</g>')
    return f"<defs>{m}</defs>" + espelhar(x, 0, lado, 1, 0, canto) + espelhar(x, h - lado, lado, 1, 1, canto)


def capa(t):
    """A capa inteira. O pedido no pé fica de fora: quem escreve é o jogo, porque ele muda com o idioma."""
    k, coracao = t["capa"], t["divisoria"] == "coracao"
    o = k["linha"]
    c = _corpo_da_capa(t, 500, 680, 14, 3)
    if k["desenho"] == "laco":
        c += "".join(f'<g opacity=".7">{icone("estrela4", x, y, l, k["panela"])}</g>' for x, y, l in ((112, 64, 13), (406, 226, 13), (108, 486, 12)))
        c += ret(62, 16, 422, 648, None, o, 1.5, 10, 'stroke-dasharray="8 6" opacity=".45"')
        c += ret(78, 36, 386, 608, None, o, 1.5, 18, 'opacity=".8"')
        c += elipse(171, 262, 200, 200, None, o, 1.5, 'opacity=".75"') + elipse(180, 271, 182, 182, None, o, 1, 'stroke-dasharray="2 6" opacity=".6"')
        c += icone("panela", 217, 306, 108, k["panela"])
        c += ('<g transform="translate(223 494)">' + caminho(LACO, k["laco"][0], k["laco"][1], 1.5)
              + caminho("M39 17 C30.33 12.33 22 10.33 14 11 M39 21 C31 23 23 24 15 24 M57 17 C65.67 12.33 74 10.33 82 11 "
                        "M57 21 C65 23 73 24 81 24", None, k["laco"][2], 1.25) + icone("coracao", 39, 9, 18, o) + "</g>")
        meio, y0, passo, lado = 271, 578, 58, 30
    else:
        c += ret(56, 16, 428, 648, None, o, 1.5, 10, f'stroke-dasharray="8 6" opacity="{k["costura_forca"]}"')
        c += ret(76, 36, 388, 608, None, o, 2, 6)
        c += _brilho(k, 170, 276, 200, 18, .35)
        c += elipse(140, 246, 260, 260, None, o, 3) + elipse(152, 258, 236, 236, None, o, 1.5, 'stroke-dasharray="3 6"')
        q = ret(187, 293, 166, 166, None, o, 1.5, mais='opacity=".7"')
        c += q + f'<g transform="rotate(45 270 376)">{q}</g>' + _disco(k, 192, 298, 156, 2.5) + icone("panela", 220, 326, 100, k["panela"])
        meio, y0, passo, lado = 270, 548, 58, 32
    for i, ic in enumerate(("carne", "legume", "fruta", "peixe", "adocante")):
        c += icone(ic, meio + (i - 2) * passo - lado / 2, y0, lado, k["categorias"])
    familia, tam, base = k["titulo_letra"], k["titulo_tamanho"], k["titulo_base"]
    c += f'<text x="{meio}" y="{base}" font-family="{familia}" font-size="{tam}" text-anchor="middle" {cor(k["titulo"])}>Ratatouille</text>'
    pino = icone("coracao", 7, 7, 13, t["pino"][0]) if coracao else elipse(12, 12, 11, 11, t["pino"][0], t["pino"][1], 1)
    return c + _cantos(t, 416, 680, 84, 1.5, *((METAL, 62) if coracao else (METAL_DA_CAPA, 84)), pino)


def miniatura(t):
    """O botão: a mesma capa só com o que dá para ver em tamanho pequeno"""
    k = t["capa"]
    o, laco = k["linha"], k["desenho"] == "laco"
    c = _corpo_da_capa(t, 84, 114, 5, 1.5) + ret(15, 6, 63, 102, None, o, 1.3, 5 if laco else 2)
    y = 22 if laco else 30.5
    c += _brilho(k, 20, y, 53, 3.5, .45) + elipse(20, y, 53, 53, None, o, 1.6)
    if laco:
        c += icone("panela", 28.5, 30, 36, k["panela"]) + icone("estrela4", 19, 11, 7, k["panela"])
        c += (f'<g transform="translate(31 83) scale(.323)">{caminho(LACO, k["laco"][0], k["laco"][1], 3.1)}</g>'
              + icone("coracao", 42.5, 85, 8, k["panela"]))
    else:
        fraco = 'opacity=".8"'
        c += f'<g transform="rotate(45 46.5 57)">{ret(28, 38.5, 37, 37, None, o, 1, mais=fraco)}</g>'
        c += _disco(k, 27, 37.5, 39, 1.3) + icone("panela", 32.5, 42.5, 28, k["panela"])
        c += ret(36, 17, 21, 1.5, o) + ret(36, 95.5, 21, 1.5, o)
    return c + _cantos(t, 62, 114, 22, .9, METAL, 62, "")


# --------------------------------------------------------------------------- fita marca-página: o fechar
def fita(t):
    d, i = degrade([(t["fita"][0], 0), (t["fita"][1], .25), (t["fita"][2], 1)], deitado=False)
    forma = "M4 1 H36 V88 L20 75 L4 88 Z"
    return (40, 94, f'<defs>{d}<filter id="sf" x="-30%" y="-10%" width="160%" height="130%"><feGaussianBlur stdDeviation="1.6"/></filter></defs>'
            f'<path d="{forma}" transform="translate(1 3)" fill="#000000" fill-opacity="0.4" filter="url(#sf)"/>'
            f'<path d="{forma}" fill="url(#{i})" {cor(t["fita_borda"], "stroke")} stroke-linejoin="round"/>'
            + "".join(caminho(f"M{x} 1 V{y}", None, t["fita_costura"], 1, 'stroke-dasharray="4 3"') for x, y in ((8, 82), (32, 82)))
            + caminho("M14 42 L26 54 M26 42 L14 54", None, t["fita_texto"], 2.6, 'stroke-linecap="round"'))


# --------------------------------------------------------------------------- peças
def pecas(t):
    """{ nome: (largura, altura, svg, escala) }"""
    red = t["redondo"]
    p = {}

    def por(nome, w, h, corpo, escala=2):
        assert nome not in p, nome
        p[nome] = (w, h, corpo, escala)

    por("livro", 1000, 720, livro(t), 1.5)
    por("fila_borda", 876, 88, ret(0, 0, 876, 88, None, "#FFFFFF", 2, 6), 1.5)
    for nome in ("ingredientes", "cozinha", "grimorio", "legenda", "capa"):
        por(f"aba_{nome}", *aba(t, nome, False))
        por(f"aba_{nome}_aberta", *aba(t, nome, True))

    def dourado(w, h, r, sw):
        return ret_deg(0, 0, w, h, [(t["dourado"][0], 0), (t["dourado"][1], 1)], s=t["metal_borda"], sw=sw, r=r)

    por("fechar", *fita(t))
    # botões: um desenho por largura, para a borda não esticar
    for w in (102, 116):
        por(f"botao_claro_{w}", w, 42, ret(0, 0, w, 42, t["claro"], t["claro_borda"], 1.5, 21 if red else 3))
    for w in (150, 174, 240):
        por(f"botao_primario_{w}", w, 42, ret(0, 0, w, 42, t["primario"], t["primario_borda"], 2, 21 if red else 3))
    por("botao_dourado_160", 160, 42, dourado(160, 42, 4, 1.5))
    por("botao_escuro_42", 42, 42, ret(0, 0, 42, 42, t["escuro"], t["escuro_borda"], 1.5, 4))
    # espaços e molduras
    r = 7 if red else 0
    por("espaco", 54, 54, ret(0, 0, 54, 54, t["claro"], t["claro_borda"], 2, r))
    por("espaco_marcado", 54, 54, ret(0, 0, 54, 54, t["claro"], t["rubrica"], 3.5, r))
    por("prato", 52, 52, ret(0, 0, 52, 52, t["claro"]))
    por("prato_borda", 52, 52, ret(0, 0, 52, 52, None, "#FFFFFF", 3))
    por("prato_borda_tracejada", 52, 52, ret(0, 0, 52, 52, None, "#FFFFFF", 3, mais='stroke-dasharray="6 4"'))
    por("redondo", 88, 88, elipse(0, 0, 88, 88, t["claro"], t["claro_borda"], 2.5))
    por("anel", 28, 28, elipse(0, 0, 28, 28, None, t["rubrica"], 1.5))
    r = 10 if red else 2
    for h in (62, 43, 48):
        por(f"linha_{h}", 408, h, ret(0, 0, 408, h, t["selecao"], t["selecao_borda"], 1.5, r))
    por("linha_leve", 408, 48, ret(0, 0, 408, 48, t["claro"][:7] + "55", t["linha"] + "55", 1, r))
    por("caixa_busca", 408, 38, ret(0, 0, 408, 38, t["claro"], t["claro_borda"], 1.5, 19 if red else 2)
        + icone("busca", 12, 10.5, 17, t["suave"]))
    por("divisoria", 408, 12, ret(0, 5.5, 196, 1, t["linha"]) + ret(212, 5.5, 196, 1, t["linha"])
        + (icone("coracao", 198, 0, 12, t["rubrica"]) if t["divisoria"] == "coracao"
           else f'<rect x="200.5" y="2.5" width="7" height="7" transform="rotate(45 204 6)" {cor(t["rubrica"])}/>'))
    # círculo da panela
    if t["circulo"] == "estrela":
        dentro = caminho(estrela(95, 95, 84, .382), None, t["costura"], 1.5, 'opacity=".55"')
    else:
        q = ret(35, 35, 120, 120, None, t["suave"], 1, mais='opacity=".6"')
        dentro = q + f'<g transform="rotate(45 95 95)">{q}</g>'
    por("circulo", 190, 190, elipse(0, 0, 190, 190, None, t["suave"], 1.5)
        + elipse(8, 8, 174, 174, None, t["rubrica"], 1, 'stroke-dasharray="3 5"') + dentro)
    # sinais da fila
    for nome, ic in (("espera", "ampulheta"), ("fila", "lista"), ("preparando", "passos"), ("cozinhando", "fogo"),
                     ("falhou", "falha"), ("pausado", "pausa")):
        c, tinta = t["sinais"][nome]
        por(f"sinal_{nome}", 26, 26, elipse(0, 0, 26, 26, c, "#160B08", 1.5) + icone(ic, 5.5, 5.5, 15, tinta))
    # selos de cera
    for tipo in t["selos"]:
        por(f"cat_{tipo}", 28, 28, selo(t, tipo, False), 4)
        if tipo in ("carne", "legume", "fruta", "peixe"):
            por(f"cat_meio_{tipo}", 28, 28, selo(t, tipo, True), 4)
    # brancos: o jogo pinta com a cor que quiser
    por("branco", 8, 8, ret(-1, -1, 10, 10, "#FFFFFF"))
    por("bola", 28, 28, elipse(0, 0, 28, 28, "#FFFFFF", "#1A1210", 1.5))
    por("balao", 44, 30, ret(0, 0, 44, 30, "#FFFFFF", "#0F0A07", 1.5, 15))
    for ic in ("vida", "fome", "sani", "az", "panela", "fogueira", "varal", "warly", "geladeira", "mochila", "ampulheta",
               "falha", "passos", "esquerda", "direita", "cima", "baixo", "pausa", "comecar", "lixo", "repetir", "consultar"):
        por(f"ic_{ic}", 24, 24, icone(ic, 0, 0, 24, "#FFFFFF"), 3)
    # livro fechado: o botão que abre o painel
    por("gatilho", 84, 114, miniatura(t), 3)
    return p


def para_tex(img, destino):
    """O conversor oficial da Klei, se houver; senão o nosso ktex.py."""
    conv = conversor_de_textura()
    if conv is None:
        return ktex.gravar(destino, img.transpose(Image.FLIP_TOP_BOTTOM))
    with tempfile.TemporaryDirectory(dir=RAIZ / "ferramentas") as tmp:      # o .exe só lê pasta do Windows
        img.save(Path(tmp) / "img.png")
        subprocess.run([str(conv), "--swizzle", "--format", "bc3", "--platform", "opengl", "-i", "img.png", "-o", "img.tex",
                        "--mipmap", "--premultiply"], cwd=tmp, check=True, stdout=subprocess.DEVNULL)
        Path(destino).write_bytes((Path(tmp) / "img.tex").read_bytes())


def gravar(nome, atlas, imgs, lugares, previa):
    lado = atlas.width
    linhas = [f'<Atlas><Texture filename="ratatouille_{nome}.tex" /><Elements>']
    for n, im in imgs:
        x, y = lugares[n]
        u = [(x + .5) / lado, (x + im.width - .5) / lado, 1 - (y + im.height - .5) / lado, 1 - (y + .5) / lado]
        linhas.append(f'<Element name="{n}.tex" u1="{u[0]:.6f}" u2="{u[1]:.6f}" v1="{u[2]:.6f}" v2="{u[3]:.6f}" />')
    linhas.append("</Elements></Atlas>")
    saida = RAIZ / "mod" / "images"
    para_tex(atlas, saida / f"ratatouille_{nome}.tex")
    (saida / f"ratatouille_{nome}.xml").write_text("\n".join(linhas) + "\n", encoding="utf-8")
    if previa:
        atlas.save(Path(previa) / f"{nome}.png")


def montar(nome, previa=None):
    t = tema(nome)
    imgs = [(n, desenhar(w, h, c, e)) for n, (w, h, c, e) in pecas(t).items()]
    folga = 4
    # o livro no canto; o resto em prateleiras à direita dele e, depois, embaixo
    atlas = Image.new("RGBA", (LADO, LADO), (0, 0, 0, 0))
    lugares = {"livro": (0, 0)}
    atlas.paste(imgs[0][1], (0, 0))
    lw, lh = imgs[0][1].size
    areas = [(lw + folga, 0, LADO, lh), (0, lh + folga, LADO, LADO)]
    resto = sorted(imgs[1:], key=lambda a: (-a[1].height, -a[1].width))
    for x0, y0, x1, y1 in areas:
        y, sobra = y0, []
        while resto:
            x, alto, ficou = x0, 0, []
            for n, im in resto:
                if x + im.width <= x1 and y + (alto or im.height) <= y1 and (alto == 0 or im.height <= alto):
                    alto = alto or im.height
                    atlas.paste(im, (x, y))
                    lugares[n] = (x, y)
                    x += (im.width + folga + 3) // 4 * 4        # blocos de 4x4 do DXT não se misturam
                else:
                    ficou.append((n, im))
            if len(ficou) == len(resto):
                sobra = resto
                break
            resto, y = ficou, y + (alto + folga + 3) // 4 * 4
        else:
            sobra = []
        resto = sobra
    assert not resto, f"não coube: {[n for n, _ in resto]}"
    gravar(nome, atlas, imgs, lugares, previa)
    # a capa inteira não cabe junto das outras: folha própria
    grande = desenhar(500, 680, capa(t), 1.45)
    folha = Image.new("RGBA", (LADO // 2, LADO // 2), (0, 0, 0, 0))
    folha.paste(grande, (0, 0))
    gravar(f"{nome}_capa", folha, [("capa", grande)], {"capa": (0, 0)}, previa)
    print(f"{nome}: {len(imgs)} peças e a capa")
    return t["letra"]


# --------------------------------------------------------------------------- letra dos títulos
def letra(nome):
    """TTF -> font.fnt + font.tex num zip, no formato das fontes do próprio jogo."""
    f = ImageFont.truetype(str(ARTE / "fontes" / f"{nome}.ttf"), 38)
    codigos = [c for c in list(range(33, 127)) + list(range(161, 0x180)) if c != 173]
    vazio = f.getmask("\uFFFE").getbbox(), f.getlength("\uFFFE")
    base = 38
    L, A = 1024, 512
    img = Image.new("L", (L, A), 0)
    d = ImageDraw.Draw(img)
    x = y = 1
    alto = 0
    linhas = ['    <char id="32" x="1018" y="506" width="3" height="3" xoffset="-1" yoffset="37" '
              f'xadvance="{round(f.getlength(" "))}" page="0" chnl="15" />']
    subida = f.getmetrics()[0]
    for c in codigos:
        s = chr(c)
        x0, y0, x1, y1 = f.getbbox(s)
        if (f.getmask(s).getbbox(), f.getlength(s)) == vazio or x1 <= x0:
            continue                                         # a letra não tem este caractere
        w, h = x1 - x0 + 2, y1 - y0 + 2
        if x + w + 2 > L:
            x, y, alto = 1, y + alto + 2, 0
        assert y + h < 504, "a letra não coube na textura"
        d.text((x + 1 - x0, y + 1 - y0), s, font=f, fill=255)
        linhas.append(f'    <char id="{c}" x="{x}" y="{y}" width="{w}" height="{h}" xoffset="{x0 - 1}" '
                      f'yoffset="{base - subida + y0 - 1}" xadvance="{round(f.getlength(s))}" page="0" chnl="15" />')
        x, alto = x + w + 2, max(alto, h)
    fnt = f'''<?xml version="1.0"?>
<font>
  <info face="{nome}" size="50" bold="0" italic="0" charset="" unicode="1" stretchH="100" smooth="1" aa="1" padding="1,1,1,1" spacing="2,2" outline="0"/>
  <common lineHeight="50" base="{base}" scaleW="{L}" scaleH="{A}" pages="1" packed="0" alphaChnl="1" redChnl="0" greenChnl="0" blueChnl="0"/>
  <pages>
    <page id="0" file="font.tex" />
  </pages>
  <chars count="{len(linhas)}">
{chr(10).join(linhas)}
  </chars>
</font>
'''.replace("\n", "\r\n")
    a = np.asarray(img)
    rgba = Image.fromarray(np.dstack([np.full_like(a, 255)] * 3 + [a]))
    pasta = RAIZ / "mod" / "fonts"
    pasta.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        para_tex(rgba, Path(tmp) / "font.tex")
        with zipfile.ZipFile(pasta / f"ratatouille_{nome.lower()}.zip", "w", zipfile.ZIP_DEFLATED) as z:
            z.writestr("font.fnt", fnt)
            z.write(Path(tmp) / "font.tex", "font.tex")
            z.write(ARTE / "fontes" / f"{nome}-OFL.txt", "license.txt")
    print(f"letra {nome}: {len(linhas)} caracteres")


if __name__ == "__main__":
    args = sys.argv[1:]
    previa = None
    if "--previa" in args:
        i = args.index("--previa")
        previa = args[i + 1]
        del args[i:i + 2]
    with ProcessPoolExecutor(max_workers=3) as juntos:
        letras = set(juntos.map(montar, args or _lua(TEMAS / "lista.lua"), [previa] * 99))
        list(juntos.map(letra, sorted(letras | {LETRA_DA_CAPA})))
