# Guia de estilo

Como o Ratatouille deve parecer e por quê. Leia antes de mexer na tela, desenhar um ícone ou criar um tema.

As imagens são do protótipo no OpenPencil. Elas mostram a ideia, não o jogo: os ícones de comida são provisórios
(no mod são os do próprio Don't Starve), alguns textos mudaram depois, e as telas mais antigas ainda têm o X
redondo que a [fita](#fechar) substituiu. Quando protótipo e mod discordarem, vale o mod.

- [A ideia: um grimório de cozinha](#a-ideia-um-grimório-de-cozinha)
- [As páginas](#as-páginas)
- [Abas](#abas) · [Selos](#selos-de-cera) · [Fila](#a-fila) · [Fechar](#fechar) · [Capa e botão](#capa-e-botão) · [Capa da Steam](#capa-da-steam-e-ícone-do-mod)
- [Cores](#cores) · [Letras](#letras) · [Ícones](#ícones) · [Textos](#textos)
- [Temas](#temas)
- [Antes de enviar uma mudança](#antes-de-enviar-uma-mudança)

## A ideia: um grimório de cozinha

A primeira interface era um painel estreito de papel, com uma tela para a lista e outra para preparar. Funcionava,
mas parecia uma janela de programa e obrigava a ir e voltar entre as duas.

![O painel antigo, em quatro telas](imagens/painel_antes.png)

O livro resolve as duas coisas. Ele combina com o mundo do jogo, e um livro aberto tem **duas páginas**: a lista fica
de um lado e o detalhe do outro, sem trocar de tela.

![O livro aberto na Cozinha](imagens/cozinha.png)

Daí saem as regras que valem para tudo:

1. **Tudo é parte de um livro.** Um controle novo deve ser algo que um livro teria: adesivo, fita, selo, costura.
   Um botão solto por cima quebra a ilusão.
2. **À esquerda se escolhe, à direita se faz.** A lista fica na página esquerda e o detalhe, com as ações, na direita.
3. **O jogo continua.** O livro abre na lateral, não pausa e não prende o personagem.
4. **O livro é cenário.** Manchas, luas e cantoneiras ficam atrás e nunca disputam com o texto.

## As páginas

| Página | Esquerda | Direita |
|---|---|---|
| Ingredientes | Geladeiras do círculo e o que está com você | Continuação e o verbete do item sob o mouse |
| Cozinha | O que dá para fazer agora | A receita, os espaços da panela e as ações |
| Grimório | Todas as receitas, com busca | O verbete do prato |
| Legenda | Selos de categoria | Sinais da fila, onde se faz e o que dá |
| Capa | O livro fechado, com a capa inteira | |

**Ingredientes** agrupa por geladeira, na mesma cor que ela tem no mundo, porque a pergunta é "onde está?".

![Ingredientes](imagens/ingredientes.png)

**Cozinha** põe os quatro espaços da panela em volta do prato, como um círculo de invocação. Embaixo, os ingredientes
são separados pelas categorias da Legenda. O que não combina com a escolha fica apagado, em vez de sumir.

**Versões** abre no lugar dos ingredientes e compara o que a receita *pede* com o que ela *vai usar*. Aparecem no máximo
as 10 melhores: com o estoque cheio a lista passaria de 40 e ninguém leria.

![Cozinha com as versões abertas](imagens/versoes.png)

**Grimório** é um índice: uma linha por prato e o verbete ao lado.

![Grimório](imagens/grimorio.png)

**Legenda** explica cada símbolo. Todo símbolo novo na tela precisa aparecer aqui.

![Legenda](imagens/legenda.png)

## Abas

As abas são **adesivos colados na página**. As primeiras (à esquerda) eram abas comuns e pareciam flutuar.

![Abas antes e depois](imagens/abas_antes_e_depois.png)

- Ícone em cima, texto embaixo: cabe em idiomas de palavras longas e deixa o adesivo compacto.
- Uma cor fixa para cada aba. A aberta fica mais clara, avança sobre a página e mostra a parte colada.
- A sombra é curta e fica só junto da folha. Sombra larga em volta faz o adesivo flutuar de novo.
- A Capa é a última, para as outras não mudarem de lugar.

## Selos de cera

Os selos dizem o que a receita pede. Precisam ser reconhecidos em tamanho mínimo, ao lado do nome do prato.

| Antes | Depois |
|---|---|
| ![Selos antes](imagens/selos_antes.png) | ![Selos agora](imagens/selos.png) |

- **Cera inteira** vale um. **Cera até a metade** vale meio, então são precisos dois.
- A divisão é uma **onda suave**, como cera derramada. A linha reta era seca demais; respingos sujavam o desenho pequeno.
- A **estrela** quer dizer "só este item serve" e acompanha o desenho do item. Ovo e laticínio não têm selo próprio:
  são poucos itens, e a estrela já diz o necessário.
- Carne e peixe usam os mesmos desenhos da capa.
- Cor e desenho andam juntos. Nenhum selo depende só da cor.

## A fila

A fila mora no **couro da capa**, embaixo, e por isso aparece em todas as páginas. Só na Capa e com o livro fechado ela vira um balão.

- Cada prato tem um **sinal**, com cor e símbolo: esperando você, na fila, preparando, cozinhando, não deu certo, pausado.
- A borda da faixa acompanha a situação: azul se falta você clicar, vermelha se algo falhou.
- Nada fica parado sem explicação. Se algo deu errado, o motivo aparece escrito e o botão vira **Tentar de novo**.
- **Dourado** é reservado para a ação da fila: Começar, Continuar, Tentar de novo.

## Fechar

O X redondo ficava solto na quina. Entre três ideias, foi escolhida a **B, a fita marca-página**: ela sai de dentro do livro.

![Três ideias para fechar o livro](imagens/fechar.png)

Nenhum texto pode ficar embaixo da fita; os testes conferem isso.

## Capa e botão

A capa inteira é detalhada demais para um botão. Por isso existem duas versões: a **miniatura**, com poucos traços
grossos, e a **capa inteira**, que tem uma aba só dela.

![O botão nos três temas](imagens/botao.png)

![A capa inteira nos três temas](imagens/capas.png)

- A miniatura guarda só a cor do couro, a panela no círculo e as cantoneiras (e o laço, no Sailor Moon).
- O balão laranja mostra quantos pratos faltam.
- No mod, a frase abaixo do título saiu. No pé da capa há um pedido para favoritar e avaliar na Steam. Ele é texto do
  jogo, não parte da imagem, porque muda com o idioma.

## Capa da Steam e ícone do mod

A Steam usa uma imagem só e a reduz em cada lugar. A primeira proposta tinha selos, abas, costura e brilhos, que viravam
sujeira quando pequenos. A aprovada ficou só com o **nome, a panela e o livro**, em traços grossos.

![Capa da Steam e ícone do mod, e como ficam reduzidos](imagens/capa_steam.png)

- **Capa** ([`capa_steam.png`](../../ferramentas/icones/capa_steam.png)): o único texto é o nome, para servir em qualquer idioma.
- **Ícone** ([`icone_mod.png`](../../ferramentas/icones/icone_mod.png)): sem o nome, que a lista de mods já escreve ao lado.
- Ao mudar qualquer um dos dois, confira em 128 e 64 px antes de aprovar.

## Cores

As cores de cada tema ficam em um arquivo de [`mod/scripts/ratatouille_temas/`](../../mod/scripts/ratatouille_temas),
e o que um tema não disser vem do `pergaminho.lua`. Cada cor tem **um papel**, com o mesmo nome em todos os temas:

| Papel | Nome no tema | Pergaminho | Escuro | Sailor Moon |
|---|---|---|---|---|
| Página (centro) | `pagina[2]` | `#EFDDB7` | `#312925` | `#FBF5F3` |
| Texto | `tinta` | `#2A1910` | `#EFE2C8` | `#3A3157` |
| Texto secundário | `suave` | `#5B3D26` | `#B8A588` | `#6F6288` |
| Destaque e nome do prato | `rubrica` | `#8C1D18` | `#F0806C` | `#A3446A` |
| Botão principal | `primario` | `#7A1A16` | `#8E2A22` | `#A34F73` |
| Ação da fila | `dourado[1]` | `#E6C675` | `#D2AE68` | `#EFDFB4` |
| Couro | `couro[1]` | `#5E2420` | `#221C1B` | `#6E6796` |

- Só **um botão principal** por página. Os outros são claros, com borda.
- Vida, fome e sanidade têm a cor da família (vermelho, marrom ou âmbar, azul) em todos os temas.
- **Contraste**: texto sobre a página precisa de pelo menos **4,5:1**. Hoje o menor é 5,1:1 (`suave` no Sailor Moon).
  `apagado` fica abaixo de propósito: serve só para o que não dá para usar.

## Letras

| Onde | Pergaminho e Escuro | Sailor Moon |
|---|---|---|
| Títulos, abas e botões | Grenze Gotisch | Berkshire Swash |
| Texto corrido | a do jogo | a do jogo |
| Pedido no pé da capa | IM Fell Italic | IM Fell Italic |

- A letra enfeitada é só para textos **curtos**. Frases usam a letra do jogo, que se lê melhor e tem todos os alfabetos.
- O jogador pode trocar a letra dos títulos pela do jogo, nas configurações.
- Uma letra nova precisa de licença livre (as atuais são OFL) e da licença ao lado, em `ferramentas/arte/fontes/`.

## Ícones

Os desenhos são SVGs em [`ferramentas/arte/icones/`](../../ferramentas/arte/icones) e valem para todos os temas; a cor vem do tema.

- Uma cor só, formas cheias, sem detalhes finos.
- Teste no menor tamanho em que ele aparece, não só ampliado.
- O mesmo desenho sempre quer dizer a mesma coisa.
- Itens e pratos usam o ícone do próprio jogo.

## Textos

- **Curtos e diretos**: "Colocar na fila", "Falta 1".
- **Do ponto de vista de quem joga**: "Esperando você", e não "Pendente".
- **O erro diz o motivo**: "A fogueira está apagada."
- **Nomes de abas dizem o que há nelas.** "Itens" virou Ingredientes, "Disponível" virou Cozinha e "Todas" virou Grimório.
- Nenhum texto fica no código: todos vão para os arquivos de idioma. Veja o [guia de tradução](../traducoes/README.md).

## Temas

Um tema muda cores, letra dos títulos e enfeites. **Não muda** o lugar das coisas, os desenhos dos selos nem o sentido dos sinais.

**Escuro**: páginas de carvão, couro preto e metal envelhecido, para jogar de noite sem ofuscar.

![Tema Escuro](imagens/tema_escuro.png)

**Sailor Moon**: rosa antigo, lilás e dourado claro, com luas, corações e um laço.

![Tema Sailor Moon](imagens/tema_sailor_moon.png)

Duas versões foram descartadas antes. A primeira era saturada demais, com uma lua grande na capa que disputava com a panela.
A segunda vestia o livro de uniforme, tinha cor em toda parte e ficou pior. A atual voltou à primeira e
**suavizou as cores, tirou a lua da capa e deixou o círculo mais discreto**.

![As versões descartadas](imagens/tema_sailor_moon_descartes.png)

O que isso ensina para os próximos temas:

- "Colorido" não é "saturado". O livro fica aberto durante o jogo e não pode cansar.
- A referência aparece em **detalhes** (laço, coração na divisória), não cobrindo o livro.
- A capa tem um só centro de atenção: a panela.

O passo a passo está em [Criar um tema](../../CONTRIBUTING.md#criar-um-tema).

## Antes de enviar uma mudança

- [ ] Parece parte do livro?
- [ ] Funciona nos **três temas** e em todos os idiomas?
- [ ] Texto com contraste de 4,5:1 ou mais?
- [ ] Símbolo novo está na Legenda?
- [ ] Você olhou as prévias e rodou os [testes](../../CONTRIBUTING.md#rodando-os-testes)?
