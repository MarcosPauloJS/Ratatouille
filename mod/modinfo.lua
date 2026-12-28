name = "Ratatouille"

-- modinfo.lua roda num ambiente isolado: sem ipairs/pairs/string/table e sem ler outros arquivos.
-- Use apenas Lua puro (for numérico, #, ..). Por isso os textos desta tela ficam aqui, e não em
-- scripts/ratatouille_idiomas/. Para traduzir: acrescente uma tabela com o código do idioma.
local TEXTOS = {
    pt = {
        descricao = [[Seu livro de receitas e ajudante de cozinha. O personagem consulta as geladeiras por perto,
mostra o que dá para fazer com elas e prepara uma fila de pratos sozinho.
L abre em Ingredientes, K na Cozinha; a mesma tecla fecha. Mexer o personagem pausa a fila.
Só do cliente: funciona em qualquer servidor.]],
        tema = "Tema", tema_dica = "A aparência do livro.",
        idioma = "Idioma", idioma_dica = "Automático: o idioma em que estão os nomes do jogo.", auto = "Automático",
        letra = "Letra dos títulos", letra_dica = "Se os títulos aparecerem errados ou difíceis de ler, use a do jogo.",
        do_tema = "Do tema", do_jogo = "Do jogo",
        tecla = "Tecla", tecla_dica = "Abre o livro em Ingredientes.",
        cozinha = "Tecla da Cozinha", cozinha_dica = "Abre o livro na Cozinha.",
        mostrar = "Mostrar em", mostrar_dica = "No chat não há botões: sem consulta nem fila.", janela = "Livro", chat = "Chat",
        alcance = "Alcance", alcance_dica = "Raio do círculo em volta do personagem: só é usado o que está dentro dele.",
        perto = "Perto", medio = "Médio", grande = "Grande", base = "Base",
        sal = "Incluir Caixa de Sal", sim = "Sim", nao = "Não",
    },
    en = {
        descricao = [[Your cookbook and kitchen helper. Your character checks the fridges nearby, shows what
you can make with them and cooks a queue of dishes on their own.
L opens Ingredients, K opens the Kitchen; the same key closes. Moving pauses the queue.
Client only: works on any server.]],
        tema = "Theme", tema_dica = "How the book looks.",
        idioma = "Language", idioma_dica = "Automatic: the language of the game's item names.", auto = "Automatic",
        letra = "Title font", letra_dica = "If titles look wrong or are hard to read, use the game's font.",
        do_tema = "From theme", do_jogo = "From game",
        tecla = "Key", tecla_dica = "Opens the book at Ingredients.",
        cozinha = "Kitchen key", cozinha_dica = "Opens the book at the Kitchen.",
        mostrar = "Show in", mostrar_dica = "The chat has no buttons: no checking and no queue.", janela = "Book", chat = "Chat",
        alcance = "Range", alcance_dica = "Radius of the circle around you: only what is inside is used.",
        perto = "Near", medio = "Medium", grande = "Large", base = "Base",
        sal = "Include Salt Box", sim = "Yes", nao = "No",
    },
}
-- O jogo só informa os idiomas dele. O português do PC vem de um mod de tradução, e aí "locale" diz
-- "en": por isso, em inglês, a tela mostra os dois.
local function T(chave)
    if locale ~= nil and locale ~= "en" then return (TEXTOS[locale] or TEXTOS.en)[chave] or TEXTOS.en[chave] end
    local pt, en = TEXTOS.pt[chave], TEXTOS.en[chave]
    if pt == en then return pt end
    return pt .. (chave == "descricao" and "\n\n" or " / ") .. en
end

description = T("descricao")
author = "Marcos"
-- Durante o desenvolvimento NÃO mude a versão com o mundo aberto: o c_reset() derruba
-- o mundo (SERVER_MODS_NOT_ON_WORKSHOP) quando a versão no disco difere da carregada.
-- Troque só entre lançamentos, com o jogo fechado.
version = "2.0.0"
api_version = 10

-- ícone na lista de mods (gerado por ferramentas/gerar_icones.py)
icon_atlas = "modicon.xml"
icon = "modicon.tex"

dst_compatible = true
dont_starve_compatible = false
reign_of_giants_compatible = false

-- Só no cliente: não precisa estar no servidor nem nos outros jogadores
all_clients_require_mod = false
client_only_mod = true

local key_names = { "L", "K", "J", "O", "P", "G", "H", "F1", "F2", "F3", "F4", "F5" }
local keys = {}
for i = 1, #key_names do
    keys[i] = { description = key_names[i], data = "KEY_" .. key_names[i] }
end

configuration_options = {
    {
        name = "tema", label = T("tema"), hover = T("tema_dica"), default = "pergaminho",
        -- um para cada nome em scripts/ratatouille_temas/lista.lua
        options = {
            { description = "Pergaminho",  data = "pergaminho" },
            { description = "Escuro",      data = "escuro" },
            { description = "Sailor Moon", data = "sailor_moon" },
        },
    },
    {
        name = "idioma", label = T("idioma"), hover = T("idioma_dica"), default = "auto",
        -- "auto" e um para cada nome em scripts/ratatouille_idiomas/lista.lua
        options = {
            { description = T("auto"),   data = "auto" },
            { description = "Português", data = "pt" },
            { description = "English",   data = "en" },
        },
    },
    {
        name = "letra", label = T("letra"), hover = T("letra_dica"), default = "tema",
        options = {
            { description = T("do_tema"), data = "tema" },
            { description = T("do_jogo"), data = "jogo" },
        },
    },
    { name = "key", label = T("tecla"), hover = T("tecla_dica"), options = keys, default = "KEY_L" },
    { name = "key_receitas", label = T("cozinha"), hover = T("cozinha_dica"), options = keys, default = "KEY_K" },
    {
        name = "display", label = T("mostrar"), hover = T("mostrar_dica"), default = "janela",
        options = {
            { description = T("janela"), data = "janela" },
            { description = T("chat"),   data = "chat" },
        },
    },
    {
        name = "alcance", label = T("alcance"), hover = T("alcance_dica"), default = 20,
        options = {
            { description = T("perto") .. " (12)",  data = 12 },
            { description = T("medio") .. " (20)",  data = 20 },
            { description = T("grande") .. " (30)", data = 30 },
            { description = T("base") .. " (40)",   data = 40 },
        },
    },
    {
        name = "include_saltbox", label = T("sal"), default = true,
        options = {
            { description = T("sim"), data = true },
            { description = T("nao"), data = false },
        },
    },
}
