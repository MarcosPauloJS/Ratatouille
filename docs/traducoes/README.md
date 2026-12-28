# Como traduzir o Ratatouille

🇬🇧 [Read this in English](README.en.md)

Você não precisa saber programar: traduzir é copiar um arquivo e trocar o que está entre aspas.
Hoje o mod tem **português** (`pt`) e **inglês** (`en`). Corrigir uma frase nesses idiomas também ajuda.

Nomes de itens e pratos **não** se traduzem aqui: eles vêm do próprio jogo.

## 1. Crie o arquivo do idioma

Copie [`en.lua`](../../mod/scripts/ratatouille_idiomas/en.lua), na mesma pasta, com o código do idioma:

| Idioma | Código | | Idioma | Código |
|---|---|---|---|---|
| Espanhol | `es` | | Polonês | `pl` |
| Espanhol (América Latina) | `mex` | | Russo | `ru` |
| Francês | `fr` | | Turco | `tr` |
| Alemão | `de` | | Coreano | `ko` |
| Italiano | `it` | | Chinês simplificado / tradicional | `zh` / `zht` |

São os códigos do jogo. Use-os exatamente assim, para o idioma **Automático** funcionar. Salve o arquivo em **UTF-8**.

## 2. Traduza o que está entre aspas

```lua
coz_colhendo = "Collecting {prato}...",     -- antes
coz_colhendo = "Recogiendo {prato}...",     -- depois
```

- **À esquerda do `=` não muda**: é o nome que o mod procura.
- **Palavras entre chaves ficam iguais**, mesmo em português: `{prato}` vira o nome do prato. Você pode mudar a posição delas na frase.
- **Mantenha as aspas e a vírgula no fim.** Para usar aspas dentro do texto, escreva `\"`.

| Entre chaves | Vira |
|---|---|
| `{n}`, `{i}`, `{total}` | números |
| `{prato}`, `{pratos}` | nome de um ou mais pratos |
| `{lugar}`, `{lugares}` | "Geladeira 2", ou vários deles com a quantidade |
| `{estado}` | situação do prato na fila |
| `{dias}`, `{pct}` | dias no varal, porcentagem |

**Singular e plural.** `um` vale para 1 e `outros` para o resto:

```lua
qtd_varal = { um = "1 hook", outros = "{n} hooks" },
```

Se o idioma não diferencia, use um texto só: `qtd_varal = "{n} hooks"`. Se tem mais de duas formas, como russo e polonês, prefira
uma frase que sirva para qualquer número, como "Ganchos: {n}".

**Tamanho.** Abas, botões e selos têm pouco espaço. O que não cabe termina em "...". Prefira uma palavra curta e clara à tradução literal.

**Tom.** Simples e direto, falando com quem joga. Use o vocabulário da tradução do jogo para geladeira, panela, varal.

## 3. Ensine o mod a reconhecer o idioma

No começo do arquivo, ponha o nome de um ou dois itens **exatamente como o jogo escreve** no seu idioma:

```lua
reconhecer = { CARROT = "Zanahoria" },
```

Escolha palavras que **não sejam iguais em outro idioma da lista**. "Carne", por exemplo, serve para português e espanhol, e o mod
poderia escolher o errado.

## 4. Coloque o idioma na lista

1. Em [`lista.lua`](../../mod/scripts/ratatouille_idiomas/lista.lua), acrescente o código:

   ```lua
   return { "pt", "en", "es" }
   ```
2. Em [`mod/modinfo.lua`](../../mod/modinfo.lua), na opção `idioma`, acrescente uma linha **na mesma ordem** da lista:

   ```lua
   { description = "Español",   data = "es" },
   ```
3. *(Opcional)* No começo do mesmo `modinfo.lua`, copie a tabela `en = { ... }` de `TEXTOS` para o seu código e traduza. São os textos da
   tela de configuração. Sem isso, ela aparece em inglês.

## 5. Confira

**No jogo.** Copie a pasta `mod/` para `Don't Starve Together/mods/` com o nome `Ratatouille`, ative e escolha o idioma nas configurações.

**Sem abrir o jogo** (ele precisa estar instalado, com [Python e uv](../../CONTRIBUTING.md#rodando-os-testes)):

```bash
# acusa texto que falta ou sobra, {valor} trocado e textos por cima de outros
uv run --no-project --with lupa python testes/rodar.py teste_mod.lua teste_tela.lua

# salva uma imagem de cada página na pasta "previas"
uv run --no-project --with lupa --with numpy --with pillow python testes/ver_tela.py previas pergaminho --idioma es
```

- `FALHA` precisa ser corrigida.
- `cortado: ...` não é falha, mas mostra um texto que não coube. Tente encurtar.
- Nas prévias, os nomes de comida aparecem em inglês. É normal.
- As prévias não desenham alfabetos que não sejam o latino. Para esses, confira no jogo.

## 6. Envie

Abra um **pull request** com os arquivos mudados. Não usa git? Abra uma [issue](../../../../issues/new/choose), diga qual é o idioma e anexe o
seu `.lua` (se o GitHub recusar, compacte em `.zip`). Não precisa estar completa: diga o que falta. No jogo, o que faltar aparece em inglês, mas o teste acusa.

## Dúvidas comuns

**E se meu idioma não usa o alfabeto latino?** As letras dos títulos cobrem os idiomas latinos da tabela. Nos outros, o mod pede ao jogo que use
as letras dele, mas isso ainda não foi conferido com uma tradução real. Se ficar estranho, há a opção **Letra dos títulos: Do jogo**.

**A busca do Grimório ignora acentos?** Sim, os mais comuns (á, ç, ñ, ü...). Outros, como `ł` e `ş`, precisam ser digitados.

**Apareceu um texto entre colchetes, como `[aba_capa]`.** O mod não achou esse texto em nenhum idioma. É um bug: abra uma issue.
