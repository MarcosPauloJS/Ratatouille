"""O que os testes de tela (motor.lua) leem do jogo: letras e atlas de ícones."""
import io
import re
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

from caminhos import pacote_do_jogo

RAIZ = Path(__file__).resolve().parent.parent
DO_JOGO = {"bellefair": "bellefair50", "hammerhead": "hammerhead50", "bellefair_outline": "bellefair50_outline",
           "spirequal": "bellefair50", "spirequal_outline": "bellefair50_outline"}          # spirequal: só as dicas do mouse
_imagens = None


def ler_do_jogo(nome):
    """Arquivo de images.zip (bytes) ou None"""
    global _imagens
    _imagens = _imagens or zipfile.ZipFile(pacote_do_jogo("images"))
    return _imagens.read(nome) if nome in _imagens.namelist() else None


def fontes():
    """apelido -> zip da letra (as do jogo e as do mod)"""
    pacote = zipfile.ZipFile(pacote_do_jogo("fonts"))
    r = {a: zipfile.ZipFile(io.BytesIO(pacote.read(f"fonts/{n}.zip"))) for a, n in DO_JOGO.items()}
    for z in (RAIZ / "mod" / "fonts").glob("*.zip"):
        r[z.stem] = zipfile.ZipFile(z)
    return r


def medidas(z):
    """tamanho, lineHeight, base e { letra: atributos }"""
    # as fontes do jogo têm ids fora do Unicode (ícones de controle): ficam de fora
    x = ET.fromstring(re.sub(rb"&(?!amp;|lt;|gt;|quot;|apos;|#)", b"&amp;", z.read("font.fnt")))
    comum = x.find("common").attrib
    letras = {chr(int(c.get("id"))): {k: int(v) for k, v in c.attrib.items()} for c in x.iter("char") if 0 < int(c.get("id")) < 0x110000}
    return abs(int(x.find("info").get("size"))), int(comum["lineHeight"]), int(comum["base"]), letras


def preparar(lua, G):
    t = {}
    for apelido, z in fontes().items():
        tam, _, _, letras = medidas(z)
        t[apelido] = lua.table_from({"tamanho": tam, "avanco": lua.table_from({c: a["xadvance"] for c, a in letras.items()})})
    G.FONTES_DO_JOGO = lua.table_from(t)

    def ler(nome):
        d = ler_do_jogo(nome)
        return d.decode("utf-8") if d else None
    G.LER_DO_JOGO = ler
