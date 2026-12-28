"""Gera o ícone do mod na lista de mods (mod/modicon.tex/.xml) a partir de icones/icone_mod.png.

As imagens da tela (livro, abas, selos, botões) são de cada tema: ferramentas/gerar_tema.py.

uso: uv run --no-project --with numpy --with pillow python ferramentas/gerar_icones.py mod
"""
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

AQUI = Path(__file__).parent
sys.path.insert(0, str(AQUI))
import ktex  # noqa: E402
from caminhos import conversor_de_textura  # noqa: E402

MOD = Path(sys.argv[1])
MODICON = 128


def para_tex(img, destino):
    """PNG -> .tex: TextureConverter oficial da Klei se houver; senão o nosso ktex.py."""
    conv = conversor_de_textura()
    if conv is None:
        ktex.gravar(destino, img.transpose(Image.FLIP_TOP_BOTTOM))
        return
    with tempfile.TemporaryDirectory(dir=AQUI) as tmp:     # pasta do Windows (o .exe lê de lá)
        img.save(Path(tmp) / "img.png")
        subprocess.run([str(conv), "--swizzle", "--format", "bc3", "--platform", "opengl",
                        "-i", "img.png", "-o", "img.tex", "--mipmap", "--premultiply"], cwd=tmp, check=True,
                       stdout=subprocess.DEVNULL)
        destino.write_bytes((Path(tmp) / "img.tex").read_bytes())


icone = Image.open(AQUI / "icones" / "icone_mod.png").convert("RGBA").resize((MODICON, MODICON), Image.LANCZOS)
para_tex(icone, MOD / "modicon.tex")
(MOD / "modicon.xml").write_text(
    '<Atlas><Texture filename="modicon.tex" /><Elements>'
    '<Element name="modicon.tex" u1="0" u2="1" v1="0" v2="1" /></Elements></Atlas>', encoding="utf-8")
print(f"modicon {MODICON}x{MODICON} -> {MOD}")
