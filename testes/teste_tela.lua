-- Testa o livro na TELA (motor.lua): mouse, teclas de digitar, arrastar, folhear, filtros, busca;
-- e, em todos os idiomas e temas, se algum texto sai da caixa ou fica por cima de outro.
local dir = ...
local real = _G
require("cooking")
local falhas = 0
local function confere(cond, msg)
    print((cond and "  ok   " or "  FALHA ") .. msg)
    if not cond then falhas = falhas + 1 end
end

local function Mundo(opcoes, muitas)
    local M = dofile(dir .. "/../testes/jogo_falso.lua")(dir, real)
    local S = M.S
    S.Geladeira("g1", 5, 0, { { "meat", 6 }, { "berries", 10 }, { "ice", 8 }, { "monstermeat", 2 }, { "eggplant", 4 }, { "honey", 12 }, { "butter", 1 } })
    S.Geladeira("g2", 0, 9, { { "carrot", 123 }, { "dragonfruit", 3 }, { "twigs", 5 }, { "fishmeat", 2 }, { "red_cap", 7 }, { "bird_egg", 6 }, { "goatmilk", 2 }, { "onion", 3 } })
    S.Panela("p1", -5, 0); S.Fogueira("f", -5, 5); S.Varal("v", 5, -5, { "fish" })
    S.J.slots[1], S.J.slots[2] = S.Item("seeds", 5), S.Item("meat", 2)
    if muitas then
        for i = 1, 9 do
            local itens = {}
            for k, p in ipairs({ "meat", "carrot", "berries", "ice", "honey", "corn", "potato", "garlic", "pepper" }) do itens[k] = { p, i } end
            S.Geladeira("m" .. i, -8 + i, 12, itens)
        end
    end
    M.Ligar(opcoes)
    M.teclas[108]()
    M.Dados().ao_apertar_botao("consultar"); S.Avancar(muitas and 120 or 60)
    return M
end

local M = Mundo({})
local S, Tela = M.S, M.Tela
local livro, dados = M.Livro, M.Dados
local function clicar(texto, exato) Tela.Clicar(Tela.Achar(texto, exato)) end
local function pagina() return livro().pagina end
local function visiveis() local t = {} for _, w in ipairs(pagina().linhas) do if w.shown then t[#t + 1] = w.e.nome end end return table.concat(t, " | ") end

print("== Abas")
for i, nome in ipairs({ "Ingredientes", "Cozinha", "Grimório", "Legenda", "Capa" }) do
    Tela.Clicar(livro().abas[i].area)
    local abertas = 0
    for _, a in ipairs(livro().abas) do if a.aberta.shown then abertas = abertas + 1 end end
    confere(livro().aba_indice == i and livro().abas[i].aberta.shown and abertas == 1, "clicar em " .. nome .. " abre só ela")
end

print("== Capa")
do
    local capa = pagina()
    confere(capa.shown and not livro().couro.shown and not livro().fila.shown, "o livro se fecha: somem as páginas e a barra da fila")
    confere(Tela.Achar("Gostou? Favorite na Steam e deixe uma avaliação!", true) ~= nil, "o pedido de favoritar e avaliar cabe inteiro no pé da capa")
    local fim = Tela.Meio(capa.imagem) + 250
    local livres = true
    for i = 1, 4 do
        for _, d in ipairs(Tela.Desenho()) do
            if d.tipo == "texto" and d.texto == ({ "Ingredientes", "Cozinha", "Grimório", "Legenda" })[i] then livres = livres and d.x - d.w / 2 >= fim - 2 end
        end
    end
    confere(livres, "os nomes das abas não ficam embaixo dela")
    M.Aba(3); M.Aba(5)
    Tela.Clicar(capa.imagem)
    confere(livro().aba_indice == 3 and livro().couro.shown and livro().fila.shown and not capa.shown, "clicar na capa abre na última página usada")
    M.Aba(5)
    local x, y = Tela.Meio(capa.imagem)
    Tela.Mouse(x, y); Tela.Controle(CONTROL_ACCEPT, true); Tela.Mouse(x - 50, y); Tela.ao_botao(MOUSEBUTTON_LEFT, false)
    confere(livro().aba_indice == 5, "segurar e mover arrasta, sem abrir")
    Tela.Mouse(x - 50, y); Tela.Controle(CONTROL_ACCEPT, true); Tela.Mouse(x, y); Tela.ao_botao(MOUSEBUTTON_LEFT, false)
    local fila = dados().fila
    confere(not capa.balao.shown, "fila vazia: sem balão")
    livro():AtualizarFila({ itens = { { prefab = "meatballs", nome = "x", n = 3, estado = "preparando", detalhe = "x", id = 1 } }, estado = "preparando", mensagem = "x", destino = "x" })
    confere(capa.balao.shown and capa.balao.n:GetString() == "3", "com fila: o balão mostra 3")
    livro():AtualizarFila(fila)
    M.teclas[107](); confere(livro().aba_indice == 2 and M.painel:EstaAberto(), "K na capa vai para a Cozinha")
    M.Aba(5); Tela.Clicar(livro().fita.area); confere(not M.painel:EstaAberto(), "a fita fecha")
    Tela.Clicar(M.painel.gatilho); confere(M.painel:EstaAberto() and livro().aba_indice == 5, "o livrinho reabre onde parou")
    M.Aba(4)
end

print("== Arrastar")
do
    local raiz = M.painel.ui_root
    local function Arrastar(w, dx, dy)
        local x, y = Tela.Meio(w)
        Tela.Mouse(x, y); Tela.Controle(CONTROL_ACCEPT, true)
        Tela.Mouse(x + dx, y + dy)
        Tela.ao_botao(MOUSEBUTTON_LEFT, false)
    end
    local antes = raiz:GetPosition()
    Arrastar(livro().abas[2].area, -125, 0)
    confere(math.abs(raiz:GetPosition().x - antes.x + 100) < 1 and livro().aba_indice == 4, "segurar uma aba e mover arrasta o livro (125 px = 100 unidades) e não troca de aba")
    Arrastar(livro().fila.borda, 0, 0)
    Tela.Mouse(Tela.Meio(livro().fila.borda)); Tela.Controle(CONTROL_ACCEPT, true)
    confere(M.painel.arrasto ~= nil, "o couro também arrasta")
    Tela.ao_botao(MOUSEBUTTON_LEFT, false)
    M.Aba(2)
    Tela.Mouse(Tela.Meio(Tela.Achar("Escolha uma receita"))); Tela.Controle(CONTROL_ACCEPT, true)
    confere(M.painel.arrasto ~= nil, "e uma parte vazia da página")
    Tela.ao_botao(MOUSEBUTTON_LEFT, false)
    Arrastar(livro().abas[1].area, 9000, 9000)
    local x = raiz:GetWorldPosition().x + M.painel.x_conteudo * Tela.ESCALA_HUD
    local y = raiz:GetWorldPosition().y
    confere(x + 570 <= 1921 and y + 360 <= 1081, "não sai da tela")
    confere(Tela.salvos.ratatouille_livro ~= nil, "a posição fica salva: " .. tostring(Tela.salvos.ratatouille_livro))
    Arrastar(livro().abas[1].area, -300, -100)
    -- apertou, arrastou e o jogador fechou com a tecla no meio
    Tela.Mouse(Tela.Meio(livro().abas[1].area)); Tela.Controle(CONTROL_ACCEPT, true)
    M.painel:Fechar()
    confere(M.painel.arrasto == nil and Tela.ao_mover == nil and Tela.ao_botao == nil, "fechar no meio do arrasto solta o mouse")
end

print("== Gatilho e X")
do
    local g = M.painel.gatilho
    confere(g.shown and not M.painel.ui_root.shown, "fechado: só o livrinho")
    Tela.Clicar(g)
    confere(M.painel:EstaAberto() and not g.shown, "clicar nele abre o livro e o esconde")
    for i = 1, 5 do                                                -- a fita tem de ficar por cima de todas as páginas
        M.Aba(i)
        Tela.Clicar(livro().fita.area)
        confere(not M.painel:EstaAberto() and g.shown, "a fita fecha o livro na aba " .. i)
        Tela.Clicar(g)
    end
    M.Aba(4)
    local fita = livro().fita
    local alto = fita.imagem:GetPosition().y
    Tela.Mouse(Tela.Meio(fita.area)); confere(fita.imagem:GetPosition().y < alto, "mouse em cima: a fita desce um pouco")
    Tela.Mouse(5, 5); confere(fita.imagem:GetPosition().y == alto, "mouse fora: ela volta")
    Tela.Clicar(fita.area)
    local antes = g:GetPosition()
    local x, y = Tela.Meio(g)
    Tela.Mouse(x, y); Tela.Controle(CONTROL_ACCEPT, true); Tela.Mouse(x - 200, y + 100); Tela.ao_botao(MOUSEBUTTON_LEFT, false)
    confere(math.abs(g:GetPosition().x - antes.x + 160) < 1 and not M.painel:EstaAberto(), "arrastar move sem abrir")
    M.teclas[107]()
end

print("== Filtros, ordem e folhas da Cozinha")
do
    local f = pagina().filtros
    local function n(i) return tonumber(f.filtros[i].n:GetString()) end
    confere(n(1) > 0 and n(2) > 0 and n(3) > 0, string.format("contagem: panela %d, fogueira %d, varal %d", n(1), n(2), n(3)))
    Tela.Clicar(f.filtros[1].area); Tela.Clicar(f.filtros[2].area)
    local so_varal = true
    for _, e in ipairs(pagina().visiveis) do so_varal = so_varal and e.grupo == "varal" end
    confere(so_varal and #pagina().visiveis == n(3), "só o varal ligado: " .. visiveis())
    Tela.Clicar(f.filtros[3].area)
    confere(#pagina().visiveis == n(3), "não deixa desligar o último")
    Tela.Clicar(f.filtros[1].area); Tela.Clicar(f.filtros[2].area)
    local function Ordenado(campo)
        local ultimo
        for _, e in ipairs(pagina().visiveis) do
            local v = e[campo]
            if ultimo ~= nil and v ~= nil and (campo == "_nome" and v < ultimo or campo ~= "_nome" and v > ultimo) then return false end
            ultimo = v or ultimo
        end
        return true
    end
    confere(Ordenado("_fome"), "começa pela fome")
    for i, campo in ipairs({ "_vida", "_fome", "_sani", "_nome" }) do
        Tela.Clicar(f.ordens[i].area)
        confere(Ordenado(campo), "ordena por " .. campo)
    end
    local p1 = visiveis()
    Tela.Mouse(Tela.Meio(pagina().linhas[3].area))
    Tela.Controle(CONTROL_SCROLLFWD, true)
    confere(visiveis() ~= p1 and Tela.Achar("página 2 de"), "a rodinha vira a folha")
    Tela.Controle(CONTROL_SCROLLBACK, true); Tela.Controle(CONTROL_SCROLLBACK, true)
    confere(visiveis() == p1, "volta, e para na primeira")
    Tela.Clicar(pagina().folhas.barra.depois)
    confere(pagina().folhas.folha == 2, "a seta também")
    M.painel.opcoes.pedir(2)
    confere(pagina().folhas.folha == 2, "dados novos: continua na mesma folha")
    Tela.Clicar(f.filtros[1].area)
    confere(pagina().folhas.folha == 1, "mudar o filtro volta para a primeira")
    Tela.Clicar(f.filtros[1].area)
end

print("== Escolher com o mouse")
do
    Tela.Clicar(pagina().linhas[2].area)
    local nome = pagina().linhas[2].e.nome
    confere(dados().ficha ~= nil and dados().ficha.nome == nome and pagina().linhas[2].fundo.shown, "clicar na linha abre " .. nome .. " e marca a linha")
    for _, e in ipairs(dados().abas[2].itens) do if e.prefab == "meatballs" then dados().ao_abrir(e) end end
    local b = pagina().receita.fechada.linhas[1].espacos[1]
    Tela.Mouse(Tela.Meio(b))
    confere(Tela.Achar(b.e.nome) ~= nil, "mouse no ingrediente: a linha de baixo diz o nome (" .. b.e.nome .. ")")
    Tela.Clicar(b)
    confere(#dados().ficha.postos == 1, "clicar põe na panela")
    Tela.Clicar(pagina().receita.fechada.espacos[1])
    confere(#dados().ficha.postos == 0, "clicar no espaço tira")
    clicar("versões"); confere(dados().ficha.versoes, "clicar em \"versões\" abre a lista")
    local w = pagina().receita.aberta.linhas[2]
    Tela.Mouse(Tela.Meio(w.area)); Tela.Controle(CONTROL_SCROLLFWD, true)
    confere(pagina().receita.aberta.folhas.folha == 2 and pagina().folhas.folha == 1, "a rodinha à direita vira as versões, não a lista da esquerda")
    Tela.Clicar(w.area)
    confere(not dados().ficha.versoes and #dados().ficha.postos == 4, "clicar numa versão preenche os 4 espaços")
    clicar("Colocar na fila")
    Tela.Mouse(Tela.Meio(livro().fila.pratos[1]))
    confere(Tela.Achar("Almôndegas: Esperando você") or Tela.Achar("Meatballs: Esperando você"), "mouse no prato da fila diz a situação")
    Tela.Clicar(livro().fila.pratos[1])
    confere(#dados().fila.itens == 0, "clicar tira da fila")
end

print("== Barra da fila cheia")
do
    local itens = {}
    for i, e in ipairs({ "cozinhando", "preparando", "fila", "fila", "falhou", "espera", "espera", "espera" }) do
        itens[i] = { prefab = "meatballs", nome = "x", n = i, estado = e, detalhe = "x", id = i }
    end
    livro():AtualizarFila({ itens = itens, estado = "preparando", mensagem = "x", destino = "Inventário", pausar = true, limpar = true,
                            principal = { id = "comecar", icone = "comecar", texto = "Começar" } })
    local mostra, direita = 0, 0
    for _, b in ipairs(livro().fila.pratos) do if b.shown then mostra = mostra + 1; direita = math.max(direita, Tela.Meio(b) + 26) end end
    confere(livro().fila.resto:GetString() == "+" .. 8 - mostra, mostra .. " pratos e " .. livro().fila.resto:GetString())
    confere(direita < Tela.Meio(livro().fila.principal) - 80, "nenhum fica embaixo dos botões")
    dados().ao_apertar_botao("limpar")
end

print("== Busca no Grimório")
do
    M.Aba(3)
    local busca = pagina().busca
    Tela.Clicar(busca)
    confere(busca.editing and Tela.frente.forceProcessText == true, "clicar na caixa começa a digitar (e segura o teclado)")
    local todos = #pagina().visiveis
    for c in ("tallBIRD"):gmatch(".") do busca:OnTextInput(c) end
    confere(#pagina().visiveis > 0 and #pagina().visiveis < todos, "digitar filtra na hora, sem ligar para maiúsculas: " .. visiveis())
    local cor = busca.colour
    local tinta = S.Carregar("geladeira_tema").cor.tinta
    confere(cor[1] == tinta[1], "o que se digita tem a cor da tinta do tema")
    busca:SetEditing(false)
    busca:SetString("zzz")
    confere(#pagina().visiveis == 0 and Tela.Achar("Nada encontrado."), "sem resultado, avisa")
    busca:SetString("")
    confere(#pagina().visiveis == todos, "apagou: volta tudo")
    confere(S.Carregar("widgets/geladeira_paginas").Normaliza("Pétalas À Ç") == "petalas a c", "acentos não atrapalham a busca")
    Tela.Clicar(pagina().linhas[1].area)
    confere(pagina().receita.shown and Tela.Achar("Você tem"), "clicar mostra o verbete")
end

print("== Legenda")
do
    M.Aba(4)
    Tela.Clicar(pagina().linhas[3].area)
    confere(Tela.Achar("Legume") and pagina().aberta.shown and not pagina().sinais.shown, "clicar no selo abre os itens dele à direita")
    Tela.Clicar(pagina().linhas[3].area)
    confere(pagina().sinais.shown, "de novo fecha")
end

print("== Ingredientes: muitas geladeiras")
do
    local m = Mundo({}, true)
    local p = m.Livro().pagina
    local vistos, total = {}, 0
    for i = 1, p.folhas.total do
        p.folhas.folha = i; p:Atualizar()
        for _, d in ipairs(m.Tela.Desenho()) do
            if d.tipo == "texto" and d.texto:find("^Geladeira %d+$") and not vistos[d.texto] then vistos[d.texto] = true; total = total + 1 end
        end
    end
    confere(total == 11 and p.folhas.total > 1, "11 geladeiras em " .. p.folhas.total .. " folhas, nenhuma some")
    p.folhas.folha = 1; p:Atualizar()
    m.Tela.Mouse(m.Tela.Meio(m.Tela.Achar("Geladeira 1", true)))
    m.Tela.Controle(CONTROL_SCROLLFWD, true)
    confere(p.folhas.folha == 2, "a rodinha vira a folha")
end

print("== Ícone que o jogo guarda com outro nome")
do
    local P = S.Carregar("widgets/geladeira_pecas")
    confere(select(2, P.AtlasDoItem("onion")) == "quagmire_onion.tex", "cebola usa quagmire_onion.tex")
    confere(P.AtlasDoItem("nao_existe") == nil, "item sem ícone não quebra")
end

print("== Todos os temas e idiomas: nada sai da caixa nem fica por cima de outro texto")
local casos = { { "pergaminho", "pt" }, { "escuro", "en" }, { "sailor_moon", "en" }, { "sailor_moon", "pt", "jogo" } }
for _, c in ipairs(S.Require("ratatouille_idiomas/lista")) do          -- as traduções novas entram sozinhas
    if c ~= "pt" and c ~= "en" then casos[#casos + 1] = { "pergaminho", c }; casos[#casos + 1] = { "sailor_moon", c } end
end
for _, x in ipairs(casos) do
    local m = Mundo({ tema = x[1], idioma = x[2], letra = x[3] or "tema" })
    local ruins, cortados = {}, {}
    local function Olhar(onde)
        local textos = {}
        for _, d in ipairs(m.Tela.Desenho()) do if d.tipo == "texto" then textos[#textos + 1] = d end end
        local fita = nil
        for _, d in ipairs(m.Tela.Desenho()) do if d.tex == "fechar.tex" then fita = d end end
        for i, a in ipairs(textos) do
            local c = a.inst.widget.caixa
            if math.abs(a.x - fita.x) < (a.w + fita.w) / 2 - 3 and math.abs(a.y - fita.y) < (fita.h + a.h * 0.6) / 2 - 3 then
                ruins[#ruins + 1] = onde .. ": embaixo da fita: " .. a.texto
            end
            if c ~= nil and not c.quebra and a.inst.widget.larg > c.w + 0.5 then ruins[#ruins + 1] = onde .. ": sai da caixa: " .. a.texto end
            if c ~= nil and a.inst.widget.escrito ~= a.texto then cortados[a.inst.widget.escrito .. "  ->  " .. a.texto] = true end
            if a.texto:find("^%[") then ruins[#ruins + 1] = onde .. ": texto que não existe: " .. a.texto end
            for j = i + 1, #textos do
                local b = textos[j]
                -- altura da letra de verdade é uns 60% da linha
                if math.abs(a.x - b.x) < (a.w + b.w) / 2 - 1 and math.abs(a.y - b.y) < (a.h + b.h) * 0.3 then
                    ruins[#ruins + 1] = onde .. ": \"" .. a.texto .. "\" em cima de \"" .. b.texto .. "\""
                end
            end
        end
    end
    Olhar("ingredientes")
    m.Aba(2); m.S.Avancar(2); Olhar("cozinha")
    for _, e in ipairs(m.Dados().abas[2].itens) do
        m.Dados().ao_abrir(e); Olhar(e.prefab)
        m.Dados().ao_apertar_botao("automatico"); Olhar(e.prefab .. " cheio")
        if e.grupo == "panela" then m.Dados().ao_abrir_versoes(); Olhar(e.prefab .. " versões") end
    end
    for i = 1, m.Livro().pagina.folhas.total do m.Livro().pagina.folhas.folha = i; m.Livro().pagina:Atualizar(); Olhar("cozinha " .. i) end
    m.Dados().ao_apertar_botao("colocar"); Olhar("fila"); m.Dados().ao_apertar_botao("preparar"); m.S.Avancar(3); Olhar("fila andando")
    m.Aba(3)
    for _, e in ipairs(m.Dados().abas[3].itens) do m.Livro().pagina.escolhida = e; m.Livro().pagina:Atualizar(); Olhar(e.prefab) end
    for i = 1, m.Livro().pagina.folhas.total do m.Livro().pagina.folhas.folha = i; m.Livro().pagina:Atualizar(); Olhar("grimório " .. i) end
    m.Aba(4); Olhar("legenda")
    for i = 1, 10 do m.Livro().pagina.aberto = i; m.Livro().pagina:Atualizar(); Olhar("selo " .. i) end
    m.Aba(5); Olhar("capa")
    confere(#ruins == 0, table.concat(x, ", ") .. ": " .. #ruins .. " problema(s)")
    for k in pairs(cortados) do print("         cortado: " .. k) end
    local ja = {}
    for _, r in ipairs(ruins) do
        local k = r:gsub("^[^:]*: ", "")
        if not ja[k] and #ja < 14 then ja[k] = true; ja[#ja + 1] = k; print("         " .. r) end
    end
end

print("== No chat, sem livro")
do
    local m = dofile(dir .. "/../testes/jogo_falso.lua")(dir, real)
    m.S.J.slots[1], m.S.J.slots[2] = m.S.Item("meat", 3), m.S.Item("berries", 9)
    m.Ligar({ display = "chat" })
    m.teclas[107]()
    local tudo = table.concat(m.chat, "\n")
    confere(m.painel == nil and tudo:find("[Com você: 2 tipos]", 1, true) and tudo:find("Meatballs (dá para 3)", 1, true), "lista os ingredientes e os pratos: " .. #m.chat .. " linhas")
end

print("== Textos e temas")
do
    local function Chaves(c) local t = {} for k in pairs(S.Require("ratatouille_idiomas/" .. c)) do t[k] = true end return t end
    local pt, usadas, literais = Chaves("pt"), {}, {}
    for _, c in ipairs(S.Require("ratatouille_idiomas/lista")) do
        local falta, sobra = {}, {}
        for k in pairs(pt) do if not Chaves(c)[k] then falta[#falta + 1] = k end end
        for k in pairs(Chaves(c)) do if not pt[k] then sobra[#sobra + 1] = k end end
        confere(#falta == 0 and #sobra == 0, c .. " tem os mesmos textos (faltam: " .. table.concat(falta, " ") .. "; sobram: " .. table.concat(sobra, " ") .. ")")
        -- as mesmas palavras entre chaves
        local a, b = S.Require("ratatouille_idiomas/pt"), S.Require("ratatouille_idiomas/" .. c)
        local function V(t) if type(t) == "table" then t = t.outros or "" end local v = {} for x in t:gmatch("{[%w_]+}") do v[#v + 1] = x end table.sort(v) return table.concat(v) end
        local dif = {}
        for k in pairs(pt) do if k ~= "reconhecer" and b[k] ~= nil and V(a[k]) ~= V(b[k]) then dif[#dif + 1] = k end end
        confere(#dif == 0, c .. ": os mesmos {valores} em cada texto " .. table.concat(dif, " "))
    end
    local faltam = {}
    for _, f in ipairs({ "modmain.lua", "scripts/geladeira_area.lua", "scripts/geladeira_cozinheiro.lua", "scripts/widgets/geladeira_painel.lua",
                         "scripts/widgets/geladeira_conteudo.lua", "scripts/widgets/geladeira_paginas.lua", "scripts/widgets/geladeira_pecas.lua" }) do
        local h = io.open(dir .. "/" .. f); local fonte = h:read("*a"); h:close()
        fonte = fonte:gsub("%-%-[^\n]*", "")
        for k in fonte:gmatch("[^%w_]T%(?%s*\"([%w_]+)\"") do
            usadas[k] = true
            local prefixo = k:sub(-1) == "_"
            local tem = pt[k]
            if prefixo then for x in pairs(pt) do tem = tem or x:sub(1, #k) == k end end
            if not tem then faltam[#faltam + 1] = k end
        end
        fonte = fonte:gsub("local SEM_ACENTO = %b{}", "")
        for s in fonte:gmatch("\"([^\"\n]*)\"") do if s:find("[\128-\255]") then literais[#literais + 1] = f .. ": " .. s end end
    end
    confere(#faltam == 0, "todo texto usado no código existe " .. table.concat(faltam, " "))
    confere(#literais == 0, "nenhum texto com acento escrito direto no código " .. table.concat(literais, " | "))
    local parados = {}
    for k in pairs(pt) do
        local usa = usadas[k] or k == "reconhecer" or k == "nao_pendurou" or k == "varal_fechou"
        for u in pairs(usadas) do if u:sub(-1) == "_" and k:sub(1, #u) == u then usa = true end end
        if not usa then parados[#parados + 1] = k end
    end
    confere(#parados == 0, "nenhum texto sobrando no idioma " .. table.concat(parados, " "))

    local Textos = S.Carregar("geladeira_textos")
    Textos.Usar("auto"); confere(Textos.codigo == "en", "automático, jogo em inglês: en")
    local N = real.STRINGS.NAMES
    local antes = N.CARROT
    N.CARROT = "Cenoura"; Textos.Usar("auto"); confere(Textos.codigo == "pt", "automático, com o mod de tradução: pt")
    N.CARROT = antes; Textos.Usar("xx"); confere(Textos.codigo == "en", "idioma que não existe: cai no automático")
    Textos.Usar("pt")
    confere(Textos.T("varal_ganchos", { n = 1 }) == "Varal: 1 gancho livre" and Textos.T("varal_ganchos", { n = 3 }) == "Varal: 3 ganchos livres", "singular e plural")
    confere(Textos.T("nao_existe") == "[nao_existe]", "chave errada aparece entre colchetes, não derruba")

    -- toda peça usada existe em todos os temas (o motor.lua já acusa a que for desenhada)
    local base
    for _, t in ipairs(S.Require("ratatouille_temas/lista")) do
        local h = io.open(dir .. "/images/ratatouille_" .. t .. ".xml"); local xml = h:read("*a"); h:close()
        local n = {}
        for tex in xml:gmatch('<Element name="([^"]+)"') do n[#n + 1] = tex end
        table.sort(n); n = table.concat(n, " ")
        base = base or n
        confere(n == base, "tema " .. t .. ": as mesmas peças que os outros")
    end
end

print(falhas == 0 and "TUDO OK" or (falhas .. " FALHA(S)"))
if falhas > 0 then error(falhas .. " teste(s) falharam", 0) end
