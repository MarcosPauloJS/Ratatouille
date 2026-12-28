<div align="center">

<img src="ferramentas/icones/capa_steam.png" alt="Ratatouille: um grimório de couro com uma panela no fogo" width="300">

# Ratatouille

**Um grimório de cozinha para o Don't Starve Together.**<br>
Ele mostra o que dá para cozinhar com o que você tem e prepara os pratos para você.

[**Assinar na Steam Workshop**](https://steamcommunity.com/sharedfiles/filedetails/?id=3841505024) · [Como usar](#-como-usar) · [Contribuir](#-contribuir)

</div>

![O livro aberto na Cozinha](docs/imagens/cozinha.png)

O livro abre na lateral da tela, **sem pausar o jogo**. O personagem consulta as geladeiras por perto, você escolhe os pratos
e ele pega os ingredientes, põe na panela e colhe, uma fila inteira de uma vez.

É um mod **só do cliente**: funciona em qualquer mundo, sem instalar nada no servidor nem nos outros jogadores.

## ✨ O que ele faz

- **Mostra o que dá para fazer agora** na panela, na fogueira e no varal, e quantas vezes o estoque rende.
- **Cozinha uma fila de pratos**: vai às geladeiras, enche as panelas, espera e colhe.
- **Lembra o que há em cada geladeira**, com a mesma cor no livro e no mundo.
- **Compara as versões de uma receita**, da mais garantida para a menos.
- **Traz todas as receitas do jogo**, com busca por prato ou ingrediente, inclusive as do Warly.
- **Segue as regras do próprio jogo**: usa o `cooking.lua` dele, então prioridades e chances são as de verdade.
- **Três temas** e dois idiomas, português e inglês.

![Os temas Pergaminho, Escuro e Sailor Moon](docs/imagens/temas.png)

## 📦 Instalação

**Pela Steam (recomendado):** [assine na Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3841505024) e ative em **Mods**, no menu principal.

**Manual:** baixe o `.zip` em [**Releases**](../../releases), extraia a pasta `Ratatouille` em `Don't Starve Together/mods/` e ative em **Mods**.
A versão do GitHub pode estar à frente da que está na Workshop.

> Alguns servidores proíbem mods que controlam o personagem. Respeite as regras de onde você joga.

## 🎮 Como usar

| Tecla | O que abre |
|---|---|
| **L** | O livro em **Ingredientes** |
| **K** | O livro na **Cozinha** |

A mesma tecla fecha. Também dá para clicar no livrinho no canto da tela. Os dois podem ser arrastados e lembram onde você os deixou.

### Seu primeiro prato

1. **Abra o livro perto da cozinha.** Um círculo no chão mostra o alcance, e tudo que o mod pode usar dentro dele ganha uma cor.
2. **Clique em Consultar**, em Ingredientes. O personagem abre cada geladeira para ver o que há nela.
3. **Escolha um prato** na Cozinha. Ponha os ingredientes você mesmo ou clique em **Automático**.
4. **Clique em Preparar.** Para fazer vários, use **Colocar na fila** em cada um e depois **Começar**.

### As páginas

| Aba | O que mostra |
|---|---|
| **Ingredientes** | O que há em cada geladeira e com você. Passe o mouse para ver vida, fome, sanidade e onde o item está. |
| **Cozinha** | O que dá para fazer agora e a receita escolhida. |
| **Grimório** | Todas as receitas, com busca, filtros e ordenação. **Preparar esta** leva à Cozinha. |
| **Legenda** | O que cada selo e cada sinal quer dizer. Clique num selo para ver os itens dele. |
| **Capa** | A capa inteira do tema. Clique para voltar à última página. |

<details>
<summary>Ver as páginas Ingredientes e Grimório</summary>

![Ingredientes](docs/imagens/ingredientes.png)

![Grimório](docs/imagens/grimorio.png)

</details>

### A fila

A fila fica embaixo, no couro, em todas as páginas menos na Capa. Cada prato tem um sinal, e o motivo aparece quando algo dá errado.
Clique num prato para tirá-lo, e use **Vai para** para escolher entre Inventário, Mão e Chão.

**Quer parar?** Mexa o personagem: a fila pausa na hora, e **Continuar** retoma. Enquanto as panelas cozinham, ande à vontade.

<details>
<summary><b>Perguntas comuns</b></summary>

- **Outra pessoa mexeu na geladeira. E agora?** O mod esquece o que havia nela. Durante a fila o personagem confere de novo sozinho; fora dela, clique em Consultar.
- **Por que o mod esqueceu uma geladeira?** Ele só percebe que alguém a abriu enquanto você está por perto. Longe demais, prefere esquecer a mostrar algo errado.
- **E se faltar ingrediente?** O prato fica marcado como "Não deu certo" e a fila segue para o próximo.
- **A panela já tem um prato pronto?** Se não houver outra livre, o personagem colhe e usa essa.
- **E com o inventário cheio?** Ele faz mais viagens, levando um item por vez se precisar.
- **A fogueira não assa.** Ela precisa estar acesa: o mod não põe combustível.
- **O varal não é recolhido?** Não. Secar leva de 2 a 16 minutos, então o personagem só pendura, no máximo um item por gancho livre.
- **Escolhi "Mão" e o prato só veio no fim.** Com o cursor ocupado o jogo não deixa abrir geladeiras, então ele espera a fila terminar.
- **Pesa no jogo?** O trabalho pesado é dividido em pedaços de até ~4 ms por frame. [Como foi feito](docs/desempenho_14ms_para_4ms.md).

</details>

### Configurações

| Opção | O que muda |
|---|---|
| **Tema** | Pergaminho, Escuro ou Sailor Moon |
| **Idioma** | Automático (o dos nomes do jogo), Português ou English |
| **Letra dos títulos** | A do tema ou a do jogo, se a do tema for difícil de ler |
| **Tecla** e **Tecla da Cozinha** | As teclas que abrem o livro |
| **Mostrar em** | Livro ou chat. No chat não há botões de consultar nem de preparar. |
| **Alcance** | Raio do círculo: 12, 20 (padrão), 30 ou 40 |
| **Incluir Caixa de Sal** | Conta a Caixa de Sal junto com as geladeiras |

## 🤝 Contribuir

| Quero | Por onde começar |
|---|---|
| **Traduzir o mod** | Guia em [português](docs/traducoes/README.md) ou [English](docs/traducoes/README.en.md). Não precisa programar. |
| **Criar um tema** | [Passo a passo](CONTRIBUTING.md#criar-um-tema) e o [guia de estilo](docs/guia_de_estilo/README.md) |
| **Mexer no código** | [CONTRIBUTING.md](CONTRIBUTING.md), com os testes e a estrutura do projeto |

## 🐛 Achou um bug ou teve uma ideia?

Abra uma [**issue**](../../issues/new/choose) contando **o que você fez**, **o que esperava** e **o que aconteceu**. Prints ajudam muito.

- Diga se jogava sozinho, como host ou em servidor dedicado, e se usava outros mods.
- Se o jogo travou, anexe o log: `Documentos/Klei/DoNotStarveTogether/client_log.txt`.

## ❤️ Gostou?

Este mod é feito no tempo livre, por amor ao Don't Starve. Se ele salvou o jantar da sua base, você pode:

- ⭐ **favoritar e avaliar** na [Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3841505024), o que ajuda outras pessoas a encontrá-lo;
- 🍲 **mostrar** para quem joga com você;
- 🌟 **dar uma estrela** aqui no GitHub;
- ☕ **pagar um café**:

<a href="https://buymeacoffee.com/marcospaulojs" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="45"></a>

Obrigado por jogar! Não morra de fome. 🔥

---

<sub>Código sob a [licença MIT](LICENSE). Ratatouille é um mod feito por fã e não tem relação com a Klei Entertainment.
Don't Starve Together é marca da Klei Entertainment.</sub>
