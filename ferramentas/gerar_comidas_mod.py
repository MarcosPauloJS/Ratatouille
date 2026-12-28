"""Gera scripts/geladeira_comidas.lua para o mod: vida/fome/sanidade de cada item comestível.

O mod roda só no cliente, e o componente "edible" só existe no servidor. Por isso os valores
vão como tabela, lida dos prefabs do jogo por extract_simple.py (4º argumento).
Só entra o que é da dieta humana (FOODGROUP.OMNI): pedra, madeira e engrenagem ficam fora.

uso: python -I gerar_comidas_mod.py <comidas.json> <saida.lua>
"""
import json
import sys
from pathlib import Path

ENTRADA, OUT = Path(sys.argv[1]), Path(sys.argv[2])
DIETA_HUMANA = {"MEAT", "VEGGIE", "INSECT", "SEEDS", "GENERIC", "GOODIES"}


def num(v):
    return "nil" if v is None else repr(round(float(v), 2))


comidas = {k: c for k, c in json.loads(ENTRADA.read_text(encoding="utf-8")).items() if c["ty"] in DIETA_HUMANA}
linhas = ["-- GERADO por ferramentas/gerar_comidas_mod.py a partir dos prefabs do jogo. Não edite à mão.",
          "-- [prefab] = { vida, fome, sanidade }: valores base, sem estragar e sem dieta de personagem",
          "return {"]
for k, c in sorted(comidas.items()):
    linhas.append(f'  ["{k}"] = {{ {num(c["h"])}, {num(c["u"])}, {num(c["s"])} }},')
linhas.append("}")
OUT.write_text("\n".join(linhas) + "\n", encoding="utf-8")
print(f"{len(comidas)} comidas -> {OUT}")
