# Como contribuir

Toda ajuda é bem-vinda: relatar um problema, sugerir, traduzir, criar um tema ou mexer no código.

- **Bug ou ideia:** abra uma [issue](../../issues/new/choose). O que contar está no [README](README.md#-achou-um-bug-ou-teve-uma-ideia).
- **Tradução:** siga o guia em [português](docs/traducoes/README.md) ou [inglês](docs/traducoes/README.en.md). Não precisa saber programar.
- **Aparência:** leia o [guia de estilo](docs/guia_de_estilo/README.md) antes.
- **Código:** faça a mudança, [rode os testes](#rodando-os-testes) e abra um pull request contando o que muda para quem joga.

## Rodando os testes

Os testes rodam **fora do jogo**, usando os scripts reais do DST num Lua 5.1 (via
[lupa](https://github.com/scoder/lupa)). Eles conferem as receitas e combinações, o livro (com os widgets
de verdade do jogo, clicando e arrastando: [`testes/motor.lua`](testes/motor.lua)) e o personagem cozinhando num mundo simulado, com atraso de
rede e as regras do servidor ([`testes/simulador.lua`](testes/simulador.lua)).

Você precisa de:

- o **Don't Starve Together** instalado (os testes leem `scripts.zip`, `images.zip` e `fonts.zip` em `data/databundles/`);
- **Python 3.10+** e o [**uv**](https://docs.astral.sh/uv/).

```bash
# na raiz do repositório
uv run --no-project --with lupa python testes/rodar.py               # todos os testes
uv run --no-project --with lupa python testes/rodar.py --desempenho  # mede o pior caso
uv run --no-project --with lupa python testes/rodar.py teste_tela.lua  # só um arquivo
```

Na primeira execução os scripts do jogo são extraídos para `testes/scripts_do_jogo/`
(~280 MB, ignorada pelo git). O jogo é encontrado nos lugares comuns da Steam; se o seu
estiver em outro lugar, informe a pasta:

```bash
DST_DIR="/caminho/para/Don't Starve Together" uv run --no-project --with lupa python testes/rodar.py
```

O comando termina com `TUDO OK` em cada arquivo (e código de saída 0) quando tudo passa.

## Criar um tema

As decisões de aparência, com imagens, estão no [**guia de estilo**](docs/guia_de_estilo/README.md).

Um tema é **um arquivo de cores**; as imagens são desenhadas a partir dele.

1. Copie `mod/scripts/ratatouille_temas/escuro.lua` com outro nome (por exemplo `floresta.lua`) e mude as cores.
   O que você não escrever vem do `pergaminho.lua`, que tem todas as opções comentadas: couro, páginas, abas, tinta,
   selos, sinais da fila, letra dos títulos (`GrenzeGotisch` ou `BerkshireSwash`), enfeites dos cantos,
   a capa (`capa`, que também é a miniatura do botão)...
2. Acrescente `"floresta"` em `mod/scripts/ratatouille_temas/lista.lua` e uma linha na opção `tema` do `mod/modinfo.lua`.
3. Gere as imagens:

   ```bash
   uv run --no-project --with resvg-py --with lupa --with numpy --with pillow python ferramentas/gerar_tema.py floresta
   ```
4. Veja como ficou **sem abrir o jogo**; sai um PNG de cada página (precisa do que está em
   [Rodando os testes](#rodando-os-testes)):

   ```bash
   uv run --no-project --with lupa --with numpy --with pillow python testes/ver_tela.py previas floresta
   ```

Os desenhos dos ícones são SVGs em [`ferramentas/arte/icones/`](ferramentas/arte/icones) e valem para todos os temas.

## Regerando os dados e os ícones

Os arquivos `geladeira_receitas`, `_simples`, `_comidas` e `_categorias` em `mod/scripts/` são **gerados** a partir do jogo
pelas ferramentas em [`ferramentas/`](ferramentas). Rode de novo quando uma atualização do DST
mudar receitas:

```bash
# receitas da panela (força bruta com as regras reais do cooking.lua; leva ~1 min)
uv run --no-project --with lupa python ferramentas/gerar_receitas_mod.py \
    testes/scripts_do_jogo/scripts ferramentas/panela.json mod/scripts/geladeira_receitas.lua

# fogueira e varal
python3 -I ferramentas/gerar_simples_mod.py ferramentas/simples.json mod/scripts/geladeira_simples.lua

# vida, fome e sanidade de cada comida (o 4º argumento do extrator)
uv run --no-project --with lupa python ferramentas/extract_simple.py \
    testes/scripts_do_jogo/scripts ferramentas/receitas.json ferramentas/simples.json ferramentas/comidas.json
python3 -I ferramentas/gerar_comidas_mod.py ferramentas/comidas.json mod/scripts/geladeira_comidas.lua

# ícone do mod na lista de mods (de ferramentas/icones/icone_mod.png)
uv run --no-project --with numpy --with pillow python ferramentas/gerar_icones.py mod

# imagens e letras de todos os temas
uv run --no-project --with resvg-py --with lupa --with numpy --with pillow python ferramentas/gerar_tema.py
```

Para converter para o formato do jogo (`.tex`), os geradores usam o `TextureConverter` oficial do
**Don't Starve Mod Tools** (Steam) quando ele está instalado.

## Estrutura

```
mod/                       o mod em si (é esta pasta que vai para o jogo / Workshop)
  modinfo.lua              nome, versão e configurações
  modmain.lua              junta tudo: estoque, receitas possíveis, fila e teclas
  scripts/ratatouille_temas/         um arquivo de cores por tema
  scripts/ratatouille_idiomas/       um arquivo de textos por idioma
  scripts/widgets/         o livro: painel (abrir, arrastar), conteudo (capa, abas, fila), paginas e pecas
  scripts/geladeira_area.lua         círculo, cores e memória das geladeiras
  scripts/geladeira_cozinheiro.lua   a fila e o controle do personagem
  scripts/geladeira_combinacoes.lua  o que dá para fazer na panela com os seus ingredientes
  scripts/geladeira_tema.lua, geladeira_textos.lua   carregam o tema e o idioma
  scripts/geladeira_*.lua  os demais são dados gerados (receitas, comidas, categorias)
  images/, fonts/          imagens e letras dos temas (geradas)
  modicon.tex / .xml       ícone na lista de mods
testes/                    testes fora do jogo, prévia das telas e medição de desempenho
ferramentas/               geradores dos dados, dos temas e do ícone
  arte/                    ícones (SVG) e letras (TTF, licença OFL) dos temas
docs/                      guia de estilo, guia de tradução e explicações técnicas
```
