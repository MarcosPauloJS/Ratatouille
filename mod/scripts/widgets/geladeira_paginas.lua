-- As quatro páginas duplas do livro, e a capa. Cada função monta a sua uma vez e devolve um grupo com
-- :Atualizar(), que só troca o conteúdo das peças (nada é recriado ao virar a página).
-- livro = geladeira_conteudo: livro.dados (o que mostrar) e livro.estado (busca, ordem e filtros).
-- Medidas: x e y a partir do canto do livro, y para baixo (ver geladeira_pecas).
local P = require "widgets/geladeira_pecas"
local T = require("geladeira_textos").T
local TextEdit = require "widgets/textedit"

local Paginas = {}

local E, D = 57, 535                -- começo da coluna de cada página
local L = 408                       -- largura da coluna
local TOPO, FUNDO = 38, 568

---------------------------------------------------------------------------
-- Busca: minúsculas e sem acento ("Pétalas" acha com "petalas")
---------------------------------------------------------------------------
local SEM_ACENTO = {
    ["á"]="a", ["à"]="a", ["â"]="a", ["ã"]="a", ["Á"]="a", ["À"]="a", ["Â"]="a", ["Ã"]="a", ["ä"]="a", ["Ä"]="a",
    ["é"]="e", ["ê"]="e", ["è"]="e", ["ë"]="e", ["É"]="e", ["Ê"]="e", ["È"]="e", ["í"]="i", ["ì"]="i", ["î"]="i", ["Í"]="i",
    ["ó"]="o", ["ô"]="o", ["õ"]="o", ["ò"]="o", ["ö"]="o", ["Ó"]="o", ["Ô"]="o", ["Õ"]="o", ["Ö"]="o",
    ["ú"]="u", ["ü"]="u", ["ù"]="u", ["û"]="u", ["Ú"]="u", ["Ü"]="u", ["ç"]="c", ["Ç"]="c", ["ñ"]="n", ["Ñ"]="n",
}
local function Normaliza(s)
    return (tostring(s or ""):gsub("\195[\128-\191]", SEM_ACENTO):lower())       -- todas começam com o byte 195
end
Paginas.Normaliza = Normaliza

local function Numero(s)
    if s == nil then return nil end
    return tonumber((tostring(s):gsub("^%+", "")))
end

-- Pré-calcula o texto de busca e os números de cada item (uma vez só)
local function Preparar(itens)
    if itens.preparados then return end
    itens.preparados = true
    for i, e in ipairs(itens) do
        e._i = i
        e._nome = Normaliza(e.nome)
        e._exemplo = Normaliza(e.detalhe)
        e._texto = e._nome .. " " .. e._exemplo .. " " .. Normaliza(table.concat(e.busca or {}, " "))
        e._vida, e._fome, e._sani = Numero(e.vida), Numero(e.fome), Numero(e.sani)
    end
end

local ORDENS = { { id = "vida", icone = "vida" }, { id = "fome", icone = "fome" }, { id = "sani", icone = "sani" }, { id = "nome", icone = "az" } }
local ORDEM_PADRAO = 2

-- Aplica busca, filtros e ordem. Devolve a lista e quantos há de cada grupo (com a busca, sem os filtros).
function Paginas.Filtrar(itens, estado, com_busca)
    Preparar(itens)
    local q = com_busca and Normaliza(estado.filtro):gsub("^%s+", ""):gsub("%s+$", "") or ""
    local lista, conta, off = {}, {}, estado.grupos_off or {}
    for _, e in ipairs(itens) do
        if q == "" or e._texto:find(q, 1, true) then
            conta[e.grupo] = (conta[e.grupo] or 0) + 1
            if not off[e.grupo] then lista[#lista + 1] = e end
        end
    end
    local ordem = ORDENS[estado.ordem or ORDEM_PADRAO].id
    local campo = ordem ~= "nome" and "_" .. ordem or nil
    table.sort(lista, function(a, b)
        -- Com busca: quem tem o ingrediente no exemplo vem antes de quem só "aceita"
        if q ~= "" then
            local ea = a._nome:find(q, 1, true) or a._exemplo:find(q, 1, true)
            local eb = b._nome:find(q, 1, true) or b._exemplo:find(q, 1, true)
            if (ea ~= nil) ~= (eb ~= nil) then return ea ~= nil end
        end
        if campo then
            local va, vb = a[campo], b[campo]
            if va ~= vb then
                if va == nil then return false end
                if vb == nil then return true end
                return va > vb
            end
        elseif a._nome ~= b._nome then return a._nome < b._nome end
        return a._i < b._i
    end)
    return lista, conta
end

---------------------------------------------------------------------------
-- Partes comuns
---------------------------------------------------------------------------
local function Titulo(pai, x, texto)
    return P.Texto(pai, x, TOPO, L, 44, 36, P.Cor "tinta", { titulo = true, texto = texto })
end
-- O nome do prato fica no meio da página; se for comprido, vai para a esquerda para não passar sob a fita
local ATE_A_FITA = 360
local function NomeDoPrato(t, nome)
    P.Escrever(t, nome)
    local centro = math.min(L / 2, ATE_A_FITA - t.larg / 2)
    t:SetPosition(centro, t:GetPosition().y)
end
local function Divisoria(pai, x, y) return P.Imagem(pai, "divisoria", x, y, L, 12) end

-- Folheia uma lista fixa de linhas. Quem usa define :Linha(w, e) e :Lista().
-- A rodinha do mouse sobre a página também vira.
local function Folhear(pagina, x, y, w, por_folha)
    local f = { folha = 1, por_folha = por_folha, total = 1 }
    f.barra = P.Paginador(pagina, x, y, w, T, function(passo) f:Virar(passo) end)
    function f:Virar(passo)
        local nova = math.max(1, math.min(self.total, self.folha + passo))
        if nova == self.folha then return end
        self.folha = nova
        self.ao_virar()
    end
    -- devolve o índice do primeiro item da folha
    function f:Ajustar(n)
        self.total = math.max(1, math.ceil(n / self.por_folha))
        self.folha = math.max(1, math.min(self.total, self.folha))
        self.barra:Por(self.folha, self.total)
        return (self.folha - 1) * self.por_folha
    end
    return f
end

-- Uma página dupla vazia. O fundo de cada lado recebe o mouse: serve para saber em que lado ele
-- está e, segurado, arrasta o livro.
local function Pagina(livro)
    local p = P.Grupo(livro.raiz)
    for lado, x in pairs({ esquerda = E, direita = D }) do
        p[lado] = P.Grupo(p)
        local fundo = P.Area(p[lado], x, TOPO, L, FUNDO - TOPO)
        fundo.OnControl = function(_, control, down)
            if control ~= CONTROL_ACCEPT then return false end
            livro:Segurar(nil, down)
            return true
        end
    end
    return p
end

-- Rodinha: vira a folha da lista que está do lado do mouse
local function ComRodinha(pagina, qual)
    local antigo = pagina.OnControl
    pagina.OnControl = function(w, control, down)
        if control == CONTROL_SCROLLBACK or control == CONTROL_SCROLLFWD then
            local f = qual()
            if down and f ~= nil then f:Virar(control == CONTROL_SCROLLBACK and -1 or 1) end
            return true
        end
        return antigo(w, control, down)
    end
end

-- Lado do livro em que o mouse está: "e" ou "d". Cada lado é um grupo; o foco sobe até ele.
local function LadoDoMouse(pagina) return pagina.direita ~= nil and pagina.direita.focus and "d" or "e" end

-- Filtros (panela, fogueira...) com a contagem, e os ícones da ordem à direita
local function Filtros(pai, x, y, filtros, estado, com_rotulo, ao_mudar)
    local g = P.Grupo(pai, x, y)
    g.filtros, g.ordens = {}, {}
    estado.grupos_off = estado.grupos_off or {}
    for i, id in ipairs(filtros) do
        local f = { id = id }
        local xf = (i - 1) * 54
        f.ic = P.Imagem(g, "ic_" .. id, xf, 3, 21, 21, P.Cor "tinta")
        f.n = P.Texto(g, xf + 25, 0, 30, 27, 19, P.Cor "tinta")
        f.area = P.Area(g, xf - 3, -2, 53, 31, function()
            local off, ligados = estado.grupos_off, 0
            for _, o in ipairs(filtros) do if not off[o] then ligados = ligados + 1 end end
            if not off[id] and ligados == 1 then return end          -- deixa pelo menos um
            off[id] = not off[id] or nil
            ao_mudar()
        end)
        f.area:SetHoverText(T("filtro_" .. id), { offset_y = 34 })
        g.filtros[i] = f
    end
    if com_rotulo then P.Texto(g, L - 200, 0, 74, 27, 15, P.Cor "suave", { alinhar = "dir", texto = T "ordem" }) end
    g.anel = P.Imagem(g, "anel", 0, 0, 28)
    for j, o in ipairs(ORDENS) do
        local xo = L - 14 - (#ORDENS - j) * 31
        local b = { x = xo, ic = P.Imagem(g, "ic_" .. o.icone, xo - 9, 5, 18, 18, P.Cor "suave") }
        b.area = P.Area(g, xo - 15, -1, 30, 30, function() estado.ordem = j; ao_mudar() end)
        b.area:SetHoverText(T("ordem_" .. o.id), { offset_y = 34 })
        g.ordens[j] = b
    end
    function g:Por(conta)
        for _, f in ipairs(self.filtros) do
            local cor = estado.grupos_off[f.id] and P.Cor "apagado" or P.Cor "tinta"
            f.ic:SetTint(cor[1], cor[2], cor[3], cor[4])
            P.Escrever(f.n, tostring(conta[f.id] or 0), cor)
        end
        for j, b in ipairs(self.ordens) do
            local ativo = j == (estado.ordem or ORDEM_PADRAO)
            local cor = P.Cor(not ativo and "suave" or ORDENS[j].id == "nome" and "tinta" or ORDENS[j].id)
            b.ic:SetTint(cor[1], cor[2], cor[3], cor[4])
            if ativo then self.anel:SetPosition(b.x, -14) end
        end
    end
    return g
end

-- Nome + ícones do que vai: item sem categoria leva estrela, menos no que só assa ou seca
local function EhCru(e) return e.crus ~= nil or e.grupo == "fogueira" or e.grupo == "varal" end

---------------------------------------------------------------------------
-- 1. Ingredientes: "A despensa". Uma seção por geladeira, correndo pelas duas páginas.
---------------------------------------------------------------------------
local LADO_ITEM, PASSO_ITEM, POR_FILEIRA = 46, 51.7, 8
local CABECA_A, FILEIRA_A, VAO = 35, 52, 10

function Paginas.Ingredientes(livro)
    local p = Pagina(livro)
    Titulo(p, E, T "titulo_ingredientes")
    p.consultar = P.Botao(p, "botao_primario_150", E, 88, 150, 42, function() livro:Apertar("consultar") end,
        { texto = T "consultar", icone = "consultar", cor = P.Cor "primario_texto" })
    p.resumo = P.Texto(p, E + 164, 88, L - 164, 22, 18, P.Cor "tinta")
    p.ganchos = P.Texto(p, E + 164, 110, L - 164, 20, 16, P.Cor "suave")
    Divisoria(p, E, 140)
    -- onde cabem as seções: { grupo, x, y de cima, y de baixo }
    local COLUNAS = { { p.esquerda, E, 160, 532 }, { p.direita, D, 44, 424 } }

    local cabecas, espacos = {}, {}
    local function Cabeca(i)
        if cabecas[i] ~= nil then return cabecas[i] end
        local c = P.Grupo(p)
        c.bola = P.Imagem(c, "bola", 0, 1, 26)
        c.ic = P.Imagem(c, "ic_geladeira", 5.5, 6.5, 15, 15, { 1, 1, 1, 1 })
        c.nome = P.Texto(c, 34, 0, 220, 28, 24, P.Cor "tinta", { titulo = true })
        c.info = P.Texto(c, L - 170, 0, 170, 28, 17, P.Cor "suave", { alinhar = "dir" })
        c.fio = P.Imagem(c, "branco", 0, 14, 10, 1, P.Cor "linha")
        c.area = P.Area(c, 0, 0, L, 28, nil, function() if c.g then livro:Destacar(nil, c.g.lugar) end end,
            function() livro:Destacar(nil) end)
        cabecas[i] = c
        return c
    end
    local function Espaco(i)
        if espacos[i] ~= nil then return espacos[i] end
        espacos[i] = P.Espaco(p, 0, 0, LADO_ITEM, function(b) p.escolhido = b.e.prefab; p:Atualizar() end,
            function(b) p:Verbete(b.e.prefab); livro:Destacar({ b.e.prefab }) end,
            function() p:Verbete(p.escolhido); livro:Destacar(nil) end)
        return espacos[i]
    end

    p.folhas = Folhear(p, E, FUNDO - 30, L, 1)
    p.folhas.ao_virar = function() p:Atualizar() end
    p.vazio = P.Texto(p, E, 260, L, 60, 19, P.Cor "suave", { alinhar = "meio", texto = T "sem_geladeira" })

    -- Verbete: o item sob o mouse (ou o último clicado)
    local v = P.Grupo(p, D, 432)
    p.verbete = v
    Divisoria(v, 0, 0)
    P.Imagem(v, "redondo", 0, 22, 84)
    v.item = P.Item(v, 42, 64)
    v.nome = P.Texto(v, 100, 18, L - 100, 32, 29, P.Cor "rubrica", { titulo = true })
    v.selo = P.Imagem(v, "cat_carne", 100, 52, 26)
    v.categoria = P.Texto(v, 132, 52, L - 132, 26, 18, P.Cor "tinta")
    v.stats = P.Atributos(v, 100, 84, 16)
    v.onde = P.Texto(v, 0, 112, L, 24, 17, P.Cor "suave")

    function p:Verbete(prefab)
        local d = prefab ~= nil and livro.dados.verbete(prefab) or nil
        P.Mostrar(v, d ~= nil)
        if d == nil then return end
        P.PorItem(v.item, prefab, 56)
        P.Escrever(v.nome, d.nome)
        P.Mostrar(v.selo, d.selo ~= nil)
        if d.selo ~= nil then P.Trocar(v.selo, "cat_" .. d.selo, 26) end
        P.Escrever(v.categoria, d.categoria)
        P.PorAtributos(v.stats, d)
        P.Escrever(v.onde, d.onde)
    end

    -- Divide as seções em blocos (cabeçalho com a 1ª fileira; depois fileira a fileira) e os
    -- põe nas colunas; quando acabam as duas, continua na próxima folha.
    function p:Arrumar()
        local folha, col, y, lugares = 1, 1, COLUNAS[1][3], {}
        local function Cabe(h)
            if y + h <= COLUNAS[col][4] then return end
            col = col + 1
            if col > #COLUNAS then col, folha = 1, folha + 1 end
            y = COLUNAS[col][3]
        end
        for _, g in ipairs(livro.dados.abas[1].grupos) do
            local fileiras = math.ceil(#g.itens / POR_FILEIRA)
            Cabe(CABECA_A + (fileiras > 0 and FILEIRA_A or 0))
            lugares[#lugares + 1] = { folha = folha, col = col, y = y, g = g }
            y = y + CABECA_A
            for f = 1, fileiras do
                Cabe(FILEIRA_A)
                for k = 1, POR_FILEIRA do
                    local e = g.itens[(f - 1) * POR_FILEIRA + k]
                    if e ~= nil then
                        lugares[#lugares + 1] = { folha = folha, col = col, y = y, x = (k - 1) * PASSO_ITEM, e = e }
                    end
                end
                y = y + FILEIRA_A
            end
            y = y + VAO
        end
        return lugares, folha
    end

    function p:Atualizar()
        local aba = livro.dados.abas[1]
        P.Rotular(self.consultar, livro.dados.consultando() and T "consultando" or T "consultar")
        P.Escrever(self.resumo, aba.resumo)
        P.Escrever(self.ganchos, aba.ganchos)
        P.Mostrar(self.vazio, #aba.grupos == 0)
        local lugares, folhas = self:Arrumar()
        self.folhas:Ajustar(folhas)
        local nc, ne, tem = 0, 0, false
        for _, l in ipairs(lugares) do
            if l.folha == self.folhas.folha then
                local x = COLUNAS[l.col][2]
                if l.g ~= nil then
                    nc = nc + 1
                    local c, g = Cabeca(nc), l.g
                    c.g = g
                    c:SetPosition(x, -l.y)
                    c.bola:SetTint(g.cor[1], g.cor[2], g.cor[3], 1)
                    P.Trocar(c.ic, "ic_" .. g.icone, 15)
                    P.Escrever(c.nome, g.nome)
                    P.Escrever(c.info, g.info)
                    local fim = x == D and l.y < 76 and ATE_A_FITA or L     -- a 1ª da direita divide a linha com a fita
                    c.info.caixa.x = fim - c.info.caixa.w
                    P.Encostar(c.info)
                    local x0, x1 = 34 + c.nome.larg + 10, fim - c.info.larg - 10
                    P.Mostrar(c.fio, x1 - x0 > 8)
                    if x1 - x0 > 8 then
                        c.fio:ScaleToSize(x1 - x0, 1)
                        c.fio:SetPosition((x0 + x1) / 2, -15)
                    end
                    c:Show()
                else
                    ne = ne + 1
                    local b = Espaco(ne)
                    b.e = l.e
                    b:SetPosition(x + l.x + LADO_ITEM / 2, -(l.y + LADO_ITEM / 2))
                    P.Encher(b, l.e.prefab, l.e.n, 1, l.e.prefab == self.escolhido)
                    b:Show()
                end
            end
        end
        for i = nc + 1, #cabecas do cabecas[i]:Hide() end
        for i = ne + 1, #espacos do espacos[i]:Hide() end
        for _, g in ipairs(aba.grupos) do
            for _, e in ipairs(g.itens) do
                if self.escolhido == nil then self.escolhido = e.prefab end
                tem = tem or e.prefab == self.escolhido
            end
        end
        if not tem then self.escolhido = nil end
        self:Verbete(self.escolhido)
    end
    ComRodinha(p, function() return p.folhas end)
    return p
end

---------------------------------------------------------------------------
-- 2. Cozinha: à esquerda o que dá para fazer, à direita a página da receita escolhida
---------------------------------------------------------------------------
local RECEITAS = 6

local function LinhaDaCozinha(p, livro, x, y)
    local w = P.Grupo(p.esquerda, x, y)
    w.fundo = P.Imagem(w, "linha_62", 0, 0, L, 62)
    w.area = P.Area(w, 0, 0, L, 62, function() if w.e then livro.dados.ao_abrir(w.e) end end,
        function() if w.e then livro:Destacar(w.e.destacar or w.e.crus) end end, function() livro:Destacar(nil) end)
    P.Imagem(w, "redondo", 8, 9, 44)
    w.item = P.Item(w, 30, 31)
    w.nome = P.Texto(w, 63, 5, 250, 28, 20, P.Cor "tinta")
    w.receita = P.Receita(w, 4)
    w.stats = P.Atributos(w, 63, 38, 14)
    w.local_ = P.Imagem(w, "ic_fogueira", 0, 37, 16, 16, P.Cor "suave")
    w.qtd = P.Texto(w, L - 118, 0, 110, 62, 17, P.Cor "suave", { alinhar = "dir" })
    function w:Por(e, marcada)
        self.e = e
        P.Mostrar(self, e ~= nil)
        if e == nil then return end
        P.Mostrar(self.fundo, marcada)
        P.PorItem(self.item, e.prefab, 34)
        local cor = marcada and P.Cor "rubrica" or P.Cor "tinta"
        P.Escrever(self.qtd, e.qtd)
        P.Escrever(self.nome, e.nome, cor)
        P.PorAtributos(self.stats, e)
        P.Mostrar(self.local_, e.grupo ~= "panela")
        local x2 = 63 + self.stats.larg + 14
        if e.grupo ~= "panela" then
            P.Trocar(self.local_, "ic_" .. e.grupo, 16)
            self.local_:SetPosition(x2 + 8, -45)
            x2 = x2 + 26
        end
        -- os selos ao lado do nome; se não couberem, na linha de baixo e menores
        local larg = P.PorReceita(self.receita, e.icones, 26, EhCru(e))
        if 63 + self.nome.larg + 10 + larg <= L - 14 - self.qtd.larg - 8 then
            self.receita:SetPosition(63 + self.nome.larg + 10, -5)
            self.qtd.caixa.y, self.qtd.caixa.h = 0, 62
        else
            P.PorReceita(self.receita, e.icones, 21, EhCru(e), 6)
            self.receita:SetPosition(x2, -31)
            self.qtd.caixa.y, self.qtd.caixa.h = 5, 28
        end
        P.Encostar(self.qtd)
    end
    return w
end

-- Círculo da panela com o prato no meio. Os espaços ficam nos cantos (4) ou em cima (1).
local CANTOS = { { 110, 3 }, { 244, 3 }, { 110, 137 }, { 244, 137 } }

local function Circulo(pai, x, y)
    local g = P.Grupo(pai, x, y)
    P.Imagem(g, "circulo", 109, 2, 190)
    P.Imagem(g, "redondo", 160, 53, 88)
    g.prato = P.Item(g, 204, 97)
    return g
end

local LINHAS_ING, POR_LINHA = 3, 5
local VERSOES = 6

function Paginas.Cozinha(livro)
    local p = Pagina(livro)
    local e, d = p.esquerda, p.direita
    Titulo(e, E, T "titulo_cozinha")
    p.filtros = Filtros(e, E, 88, { "panela", "fogueira", "varal" }, livro.estado, true, function()
        p.folhas.folha = 1
        p:Atualizar()
    end)
    Divisoria(e, E, 124)
    p.linhas = {}
    for i = 1, RECEITAS do p.linhas[i] = LinhaDaCozinha(p, livro, E, 142 + (i - 1) * 65) end
    p.vazio = P.Texto(e, E, 230, L, 90, 19, P.Cor "suave", { alinhar = "meio", quebra = true })
    p.folhas = Folhear(e, E, FUNDO - 32, L, RECEITAS)
    p.folhas.ao_virar = function() p:AtualizarLista() end

    -- Página da receita
    p.convite = P.Texto(d, D + 40, 270, L - 80, 80, 20, P.Cor "suave", { alinhar = "meio", quebra = true, texto = T "escolha_receita" })
    local r = P.Grupo(d, D, 0)
    p.receita = r
    r.nome = P.Texto(r, 0, TOPO - 2, ATE_A_FITA, 48, 41, P.Cor "rubrica", { titulo = true, alinhar = "meio" })
    r.stats = P.Atributos(r, 0, 86, 17)
    -- fechada: círculo, selos e ingredientes
    local f = P.Grupo(r)
    r.fechada = f
    f.circulo = Circulo(f, 0, 110)
    f.espacos = {}
    for i = 1, 4 do
        f.espacos[i] = P.Espaco(f.circulo, CANTOS[i][1], CANTOS[i][2], 54, function() livro.dados.ao_tirar(i) end,
            function(b) if b.prefab then livro:Destacar({ b.prefab }) end end, function() livro:Destacar(nil) end)
    end
    f.da_para = P.Texto(f, 0, 178, 100, 22, 16, P.Cor "suave", { alinhar = "meio" })
    f.vezes = P.Texto(f, 0, 200, 100, 40, 33, P.Cor "tinta", { alinhar = "meio" })
    f.chance = P.Texto(f, 304, 176, 104, 24, 17, P.Cor "tinta", { alinhar = "meio" })
    f.versoes = P.Texto(f, 304, 200, 86, 24, 17, P.Cor "rubrica", { alinhar = "meio", texto = T "ver_versoes" })
    f.seta = P.Imagem(f, "ic_baixo", 390, 204, 16, 16, P.Cor "rubrica")
    f.abrir = P.Area(f, 304, 172, 104, 56, function() livro.dados.ao_abrir_versoes() end)
    f.receita = P.Receita(f, 4)
    Divisoria(f, 0, 340)
    f.linhas = {}
    for i = 1, LINHAS_ING do
        local w = P.Grupo(f, 0, 357 + (i - 1) * 47)
        w.selo = P.Imagem(w, "cat_carne", 0, 8, 28)
        w.nome = P.Texto(w, 37, 0, 108, 44, 18, P.Cor "tinta")
        w.espacos = {}
        for k = 1, POR_LINHA do
            w.espacos[k] = P.Espaco(w, 150 + (k - 1) * 51, 0, 44,
                function(b) if b.e and b.e.ao_apertar then b.e.ao_apertar() end end,
                function(b) if b.e then livro:Destacar({ b.e.prefab }); p:Recado(b.e.nome .. (b.e.aviso and " (" .. b.e.aviso .. ")" or "")) end end,
                function() livro:Destacar(nil); p:Recado(nil) end)
        end
        f.linhas[i] = w
    end
    f.folhas = Folhear(f, 208, 308, 200, LINHAS_ING)
    f.folhas.ao_virar = function() p:AtualizarReceita() end
    -- aberta: a lista de versões
    local a = P.Grupo(r)
    r.aberta = a
    a.titulo = P.Texto(a, 0, 114, 240, 30, 22, P.Cor "tinta", { titulo = true })
    a.fechar = P.Texto(a, 260, 114, 126, 30, 18, P.Cor "rubrica", { alinhar = "dir", texto = T "fechar" })
    P.Imagem(a, "ic_cima", 390, 121, 16, 16, P.Cor "rubrica")
    P.Area(a, 0, 112, L, 32, function() livro.dados.ao_abrir_versoes() end)
    P.Texto(a, 8, 146, 150, 20, 15, P.Cor "suave", { texto = T "versao_pede" })
    P.Texto(a, 190, 146, 120, 20, 15, P.Cor "suave", { texto = T "versao_usa" })
    P.Texto(a, 300, 146, 100, 20, 15, P.Cor "suave", { alinhar = "dir", texto = T "da_para" })
    a.linhas = {}
    for i = 1, VERSOES do
        local w = P.Grupo(a, 0, 168 + (i - 1) * 53)
        w.leve = P.Imagem(w, "linha_leve", 0, 0, L, 50)
        w.fundo = P.Imagem(w, "linha_48", 0, 0, L, 50)
        w.area = P.Area(w, 0, 0, L, 50, function() if w.v then w.v.ao_apertar() end end,
            function() if w.v then livro:Destacar(w.v.destacar); p:Recado(w.v.nomes) end end,
            function() livro:Destacar(nil); p:Recado(nil) end)
        w.receita = P.Receita(w, 4)
        w.marca = P.Texto(w, 8, 31, 300, 18, 13.5, P.Cor "rubrica")
        w.itens = {}
        for k = 1, 4 do
            P.Imagem(w, "espaco", 192 + (k - 1) * 35, 9, 32)
            w.itens[k] = P.Item(w, 208 + (k - 1) * 35, 25)
        end
        w.vezes = P.Texto(w, 336, 0, 64, 50, 20, P.Cor "tinta", { alinhar = "dir" })
        a.linhas[i] = w
    end
    a.folhas = Folhear(a, 100, 486, 208, VERSOES)
    a.folhas.ao_virar = function() p:AtualizarReceita() end

    r.recado = P.Texto(r, 0, 500, L, 24, 16, P.Cor "suave", { alinhar = "meio" })
    r.automatico = P.Botao(r, "botao_claro_116", 0, 526, 116, 42, function() livro:Apertar("automatico") end,
        { texto = T "automatico", tamanho = 20, cor = P.Cor "tinta" })
    r.colocar = P.Botao(r, "botao_primario_174", 124, 526, 174, 42, function() livro:Apertar("colocar") end,
        { texto = T "colocar", tamanho = 20, cor = P.Cor "primario_texto" })
    r.preparar = P.Botao(r, "botao_claro_102", 306, 526, 102, 42, function() livro:Apertar("preparar") end,
        { texto = T "preparar", tamanho = 20, cor = P.Cor "tinta" })

    -- nome de quem está sob o mouse; nil = volta a situação
    function p:Recado(texto)
        local s = livro.dados.ficha
        P.Escrever(r.recado, texto or s ~= nil and s.detalhe or "")
        -- com várias folhas de versões, a linha é das setas
        P.Mostrar(r.recado, not (s ~= nil and s.versoes and a.folhas.total > 1 and texto == nil))
        P.Mostrar(a.folhas.barra, a.folhas.total > 1 and texto == nil)
    end

    function p:Atualizar()
        self:AtualizarLista()
        self:AtualizarReceita()
    end

    function p:AtualizarLista()
        local aba, ficha = livro.dados.abas[2], livro.dados.ficha
        local lista, conta = Paginas.Filtrar(aba.itens, livro.estado)
        self.visiveis = lista
        self.filtros:Por(conta)
        local base = self.folhas:Ajustar(#lista)
        for i, w in ipairs(self.linhas) do
            local x = lista[base + i]
            w:Por(x, x ~= nil and ficha ~= nil and x.prefab == ficha.prefab and x.grupo == ficha.grupo)
        end
        P.Mostrar(self.vazio, #lista == 0)
        P.Escrever(self.vazio, livro.calculando and T "calculando" or #aba.itens == 0 and aba.vazio or T "nada_com_filtros")
    end

    -- Vai para a folha em que está a receita aberta
    function p:IrPara(prefab, grupo)
        for i, x in ipairs(Paginas.Filtrar(livro.dados.abas[2].itens, livro.estado)) do
            if x.prefab == prefab and x.grupo == grupo then self.folhas.folha = math.ceil(i / RECEITAS) end
        end
    end

    function p:AtualizarReceita()
        local s = livro.dados.ficha
        P.Mostrar(r, s ~= nil)
        P.Mostrar(self.convite, s == nil)
        if s == nil then return end
        local chave = s.grupo .. "|" .. s.prefab
        if self.chave ~= chave then self.chave, f.folhas.folha, a.folhas.folha = chave, 1, 1 end
        if self.versoes ~= s.versoes then self.versoes, a.folhas.folha = s.versoes, 1 end
        NomeDoPrato(r.nome, s.nome)
        P.PorAtributos(r.stats, s, L / 2)
        P.Rotular(r.colocar, s.colocar)
        P.Rotular(r.preparar, s.preparar)
        P.Mostrar(f, not s.versoes)
        P.Mostrar(a, s.versoes)
        if s.versoes then
            P.Escrever(a.titulo, s.n_versoes > #s.linhas and T("versoes_melhores", { n = #s.linhas, total = s.n_versoes })
                or T("versoes", { n = #s.linhas }))
            local base = a.folhas:Ajustar(#s.linhas)
            for i, w in ipairs(a.linhas) do
                local v = s.linhas[base + i]
                w.v = v
                P.Mostrar(w, v ~= nil)
                if v ~= nil then
                    P.Mostrar(w.fundo, v.atual)
                    P.Mostrar(w.leve, not v.atual)
                    P.PorReceita(w.receita, v.icones, #v.icones > 3 and 20 or 24, false, #v.icones > 3 and 3 or 7)
                    P.Escrever(w.marca, v.marca)
                    w.receita:SetPosition(8, v.marca ~= "" and -2 or -11)
                    for k, img in ipairs(w.itens) do P.PorItem(img, v.usar[k], 26) end
                    P.Escrever(w.vezes, v.vezes)
                end
            end
        else
            P.PorItem(f.circulo.prato, s.prefab, 66)
            for i, b in ipairs(f.espacos) do
                P.Mostrar(b, i <= s.espacos)
                b.prefab = s.postos[i]
                P.Encher(b, s.postos[i])
            end
            if s.espacos == 1 then f.espacos[1]:SetPosition(204, -22) else f.espacos[1]:SetPosition(CANTOS[1][1] + 27, -(CANTOS[1][2] + 27)) end
            P.Escrever(f.da_para, s.vezes == nil and "" or s.completa and T "da_para" or T "da_ate")
            P.Escrever(f.vezes, s.vezes ~= nil and "x" .. s.vezes or "")
            P.Escrever(f.chance, s.chance)
            P.Mostrar(f.versoes, s.tem_versoes)
            P.Mostrar(f.seta, s.tem_versoes)
            P.Mostrar(f.abrir, s.tem_versoes)
            local larg = P.PorReceita(f.receita, s.receita, 27, not s.tem_versoes, 13)
            local base = f.folhas:Ajustar(#s.linhas)
            -- com setas ao lado, os selos encostam à esquerda
            f.receita:SetPosition(f.folhas.total > 1 and 0 or (L - larg) / 2, -308)
            for i, w in ipairs(f.linhas) do
                local l = s.linhas[base + i]
                P.Mostrar(w, l ~= nil)
                if l ~= nil then
                    P.Mostrar(w.selo, l.selo ~= nil)
                    if l.selo ~= nil then P.Trocar(w.selo, "cat_" .. l.selo, 28) end
                    P.Escrever(w.nome, l.nome)
                    for k, b in ipairs(w.espacos) do
                        local x = l.ingredientes[k]
                        b.e = x
                        P.Mostrar(b, x ~= nil)
                        -- apagado: não dá para pôr agora. Moldura: está na panela.
                        if x ~= nil then P.Encher(b, x.prefab, x.qtd, x.ao_apertar ~= nil and 1 or 0.4, x.na_panela) end
                    end
                end
            end
        end
        self:Recado(nil)
    end
    ComRodinha(p, function()
        if LadoDoMouse(p) == "e" then return p.folhas end
        local s = livro.dados.ficha
        return s ~= nil and (s.versoes and a.folhas or f.folhas) or nil
    end)
    return p
end

---------------------------------------------------------------------------
-- 3. Grimório: o índice de todas as receitas e o verbete da escolhida
---------------------------------------------------------------------------
local INDICE = 8

function Paginas.Grimorio(livro)
    local p = Pagina(livro)
    local e, d = p.esquerda, p.direita
    Titulo(e, E, T "titulo_grimorio")
    P.Imagem(e, "caixa_busca", E, 86, L, 38)
    local cor = P.Cor "tinta"
    p.busca = e:AddChild(TextEdit(CHATFONT, 22, livro.estado.filtro or "", cor))
    p.busca:SetPosition(E + 38 + (L - 50) / 2, -105)
    p.busca:SetForceEdit(true)
    p.busca:SetIdleTextColour(cor)
    p.busca:SetEditTextColour(cor)
    p.busca:SetRegionSize(L - 50, 34)
    p.busca:SetHAlign(ANCHOR_LEFT)
    p.busca:SetEditCursorColour(cor[1], cor[2], cor[3], 1)
    p.busca:SetTextLengthLimit(30)
    p.busca:SetTextPrompt(T "buscar", P.Cor "suave")
    local function AoDigitar()
        if p.folhas == nil then return end                 -- ainda montando a página
        local txt = p.busca:GetString() or ""
        if txt ~= (livro.estado.filtro or "") then
            livro.estado.filtro = txt
            p.folhas.folha = 1
            p:Atualizar()
        end
    end
    p.busca:SetFn(AoDigitar)
    p.busca.OnTextInputted = AoDigitar
    p.busca:SetString(livro.estado.filtro or "")
    p.filtros = Filtros(e, E, 133, { "panela", "fogueira", "varal", "warly" }, livro.estado, false, function()
        p.folhas.folha = 1
        p:Atualizar()
    end)
    Divisoria(e, E, 168)
    p.linhas = {}
    for i = 1, INDICE do
        local w = P.Grupo(e, E, 184 + (i - 1) * 43.5)
        w.fundo = P.Imagem(w, "linha_43", 0, 0, L, 42)
        w.area = P.Area(w, 0, 0, L, 43, function() if w.e then p.escolhida = w.e; p:Atualizar() end end)
        w.item = P.Item(w, 24, 21)
        w.nome = P.Texto(w, 47, 6, 245, 30, 20, P.Cor "tinta")
        w.fio = P.Imagem(w, "branco", 0, 0, 10, 1, P.Cor "linha")
        w.onde = P.Imagem(w, "ic_panela", 322, 13, 16, 16, P.Cor "tinta")
        w.ic = P.Imagem(w, "ic_fome", 352, 14, 15, 15, P.Cor "fome")
        w.valor = P.Texto(w, 369, 6, 36, 30, 18, P.Cor "fome")
        p.linhas[i] = w
    end
    p.vazio = P.Texto(e, E, 280, L, 60, 19, P.Cor "suave", { alinhar = "meio", quebra = true })
    p.folhas = Folhear(e, E, FUNDO - 32, L, INDICE)
    p.folhas.ao_virar = function() p:Atualizar() end

    p.convite = P.Texto(d, D + 40, 270, L - 80, 80, 20, P.Cor "suave", { alinhar = "meio", quebra = true, texto = T "escolha_receita" })
    local r = P.Grupo(d, D, 0)
    p.receita = r
    r.nome = P.Texto(r, 0, TOPO, ATE_A_FITA, 48, 41, P.Cor "rubrica", { titulo = true, alinhar = "meio" })
    r.stats = P.Atributos(r, 0, 96, 19)
    r.circulo = Circulo(r, 0, 130)
    Divisoria(r, 0, 336)
    local function Campo(y, rotulo) P.Texto(r, 0, y, 120, 30, 23, P.Cor "tinta", { titulo = true, texto = rotulo }) end
    Campo(364, T "leva"); Campo(411, T "onde"); Campo(458, T "voce_tem")
    r.leva = P.Receita(r, 4)
    r.leva:SetPosition(124, -365)
    r.mais = P.Texto(r, 124, 364, 60, 30, 17, P.Cor "suave")
    r.ic = P.Imagem(r, "ic_panela", 124, 415, 22, 22, P.Cor "tinta")
    r.onde = P.Texto(r, 156, 411, L - 156, 30, 20, P.Cor "tinta")
    r.tem = P.Texto(r, 124, 458, L - 124, 30, 19, P.Cor "tinta")
    r.preparar = P.Botao(r, "botao_primario_240", 84, 508, 240, 42, function()
        if p.escolhida ~= nil then livro.dados.ao_preparar_esta(p.escolhida) end
    end, { texto = T "preparar_esta", cor = P.Cor "primario_texto" })

    function p:Atualizar()
        local aba = livro.dados.abas[3]
        local lista, conta = Paginas.Filtrar(aba.itens, livro.estado, true)
        self.visiveis = lista
        self.filtros:Por(conta)
        local base = self.folhas:Ajustar(#lista)
        -- a coluna da direita mostra aquilo por que a lista está ordenada
        local campo = ORDENS[livro.estado.ordem or ORDEM_PADRAO].id
        if campo == "nome" then campo = "fome" end
        for i, w in ipairs(self.linhas) do
            local x = lista[base + i]
            w.e = x
            P.Mostrar(w, x ~= nil)
            if x ~= nil then
                local marcada = x == self.escolhida
                P.Mostrar(w.fundo, marcada)
                P.PorItem(w.item, x.prefab, 32)
                P.Escrever(w.nome, x.nome, marcada and P.Cor "rubrica" or P.Cor "tinta")
                local x0 = 47 + w.nome.larg + 10
                P.Mostrar(w.fio, x0 < 300)
                if x0 < 300 then
                    w.fio:ScaleToSize(312 - x0, 1)
                    w.fio:SetPosition((x0 + 312) / 2, -22)
                end
                P.Trocar(w.onde, "ic_" .. x.grupo, 16)
                P.Trocar(w.ic, "ic_" .. campo, 15, 15, P.Cor(campo))
                P.Escrever(w.valor, x[campo] or "-", P.Cor(campo))
            end
        end
        P.Mostrar(self.vazio, #lista == 0)
        P.Escrever(self.vazio, (livro.estado.filtro or "") ~= "" and T "nada_na_busca" or T "nada_com_filtros")

        local x = self.escolhida
        P.Mostrar(r, x ~= nil)
        P.Mostrar(self.convite, x == nil)
        if x == nil then return end
        NomeDoPrato(r.nome, x.nome)
        P.PorAtributos(r.stats, x, L / 2)
        P.PorItem(r.circulo.prato, x.prefab, 66)
        local larg = P.PorReceita(r.leva, x.icones, 28, EhCru(x), 12)
        P.Escrever(r.mais, x.mais or "")
        r.mais:SetPosition(124 + larg + 8 + r.mais.larg / 2, -379)
        P.Trocar(r.ic, "ic_" .. x.grupo, 22)
        P.Escrever(r.onde, x.onde)
        local tem, pode = livro.dados.quanto_tem(x)
        P.Escrever(r.tem, tem, pode and P.Cor "tinta" or P.Cor "suave")
        P.Mostrar(r.preparar, pode)
    end
    ComRodinha(p, function() return p.folhas end)
    return p
end

---------------------------------------------------------------------------
-- 4. Legenda: os selos (clicar abre os itens de cada um) e os sinais da fila
---------------------------------------------------------------------------
local SINAIS = { "espera", "fila", "preparando", "cozinhando", "falhou", "pausado" }
local ITENS_DO_SELO = 24

function Paginas.Legenda(livro)
    local p = Pagina(livro)
    local e, d = p.esquerda, p.direita
    Titulo(e, E, T "titulo_selos")
    P.Texto(e, E, 84, L, 26, 17, P.Cor "suave", { texto = T "explica_selos" })
    Divisoria(e, E, 116)
    p.linhas = {}
    for i = 1, 10 do
        local w = P.Grupo(e, E, 134 + (i - 1) * 41)
        w.fundo = P.Imagem(w, "linha_43", -6, 0, L + 12, 40)
        w.selo = P.Imagem(w, "cat_carne", 0, 6, 28)
        w.nome = P.Texto(w, 40, 5, 128, 30, 20, P.Cor "tinta")
        w.exemplos = P.Texto(w, 174, 5, 208, 30, 16, P.Cor "suave")
        P.Imagem(w, "ic_direita", L - 20, 11, 18, 18, P.Cor "tinta")
        w.area = P.Area(w, 0, 0, L, 40, function()
            p.aberto = p.aberto ~= i and i or nil
            p.folhas.folha = 1
            p:Atualizar()
        end)
        p.linhas[i] = w
    end

    -- direita, normal
    local s = P.Grupo(d, D, 0)
    p.sinais = s
    P.Texto(s, 0, TOPO, L, 44, 36, P.Cor "tinta", { titulo = true, texto = T "titulo_sinais" })
    Divisoria(s, 0, 88)
    for i, id in ipairs(SINAIS) do
        local y = 106 + (i - 1) * 40
        P.Imagem(s, "sinal_" .. id, 0, y + 2, 26)
        P.Texto(s, 38, y, 146, 30, 19, P.Cor "tinta", { texto = T("sinal_" .. id) })
        P.Texto(s, 190, y, L - 190, 30, 16, P.Cor "suave", { texto = T("explica_" .. id) })
    end
    -- ícone e nome lado a lado, um depois do outro
    local function Fileira(y, titulo, ids, prefixo, cores)
        P.Texto(s, 0, y, L, 32, 25, P.Cor "tinta", { titulo = true, texto = titulo })
        local x = 0
        for _, id in ipairs(ids) do
            P.Imagem(s, "ic_" .. id, x, y + 41, 20, 20, P.Cor(cores and id or "tinta"))
            local t = P.Texto(s, x + 25, y + 36, 100, 30, 18, P.Cor "tinta", { texto = T(prefixo .. id) })
            x = x + 25 + math.max(t.larg, 62) + 18
        end
    end
    Fileira(366, T "onde_se_faz", { "panela", "fogueira", "varal", "warly" }, "filtro_")
    Fileira(446, T "o_que_da", { "vida", "fome", "sani" }, "ordem_", true)

    -- direita, com um selo aberto
    local a = P.Grupo(d, D, 0)
    p.aberta = a
    a.selo = P.Imagem(a, "cat_carne", 0, 44, 34)
    a.nome = P.Texto(a, 44, TOPO, L - 184, 44, 33, P.Cor "tinta", { titulo = true })
    P.Texto(a, ATE_A_FITA - 138, TOPO, 116, 44, 18, P.Cor "rubrica", { alinhar = "dir", texto = T "fechar" })
    P.Imagem(a, "ic_cima", ATE_A_FITA - 18, 52, 16, 16, P.Cor "rubrica")
    P.Area(a, ATE_A_FITA - 90, TOPO, 90, 44, function() p.aberto = nil; p:Atualizar() end)
    a.explica = P.Texto(a, 0, 84, L, 26, 17, P.Cor "suave")
    Divisoria(a, 0, 116)
    a.itens = {}
    for i = 1, ITENS_DO_SELO do
        local col, lin = (i - 1) % 2, math.floor((i - 1) / 2)
        local w = P.Grupo(a, col * 206, 138 + lin * 33)
        w.item = P.Item(w, 14, 15)
        w.nome = P.Texto(w, 34, 0, 166, 30, 17, P.Cor "tinta")
        a.itens[i] = w
    end
    p.folhas = Folhear(a, 0, FUNDO - 28, L, ITENS_DO_SELO)
    p.folhas.ao_virar = function() p:Atualizar() end

    function p:Atualizar()
        local selos = livro.dados.abas[4].selos
        for i, w in ipairs(self.linhas) do
            local x = selos[i]
            P.Mostrar(w, x ~= nil)
            if x ~= nil then
                P.Mostrar(w.fundo, self.aberto == i)
                P.Trocar(w.selo, "cat_" .. x.selo, 28)
                P.Escrever(w.nome, x.nome)
                P.Escrever(w.exemplos, x.exemplos)
            end
        end
        local x = selos[self.aberto or 0]
        P.Mostrar(s, x == nil)
        P.Mostrar(a, x ~= nil)
        if x == nil then return end
        P.Trocar(a.selo, "cat_" .. x.selo, 34)
        P.Escrever(a.nome, x.nome)
        P.Escrever(a.explica, x.explica)
        local base = self.folhas:Ajustar(#x.itens)
        for i, w in ipairs(a.itens) do
            local it = x.itens[base + i]
            P.Mostrar(w, it ~= nil)
            if it ~= nil then
                P.PorItem(w.item, it.prefab, 28)
                P.Escrever(w.nome, it.nome)
            end
        end
    end
    ComRodinha(p, function() return p.aberto ~= nil and p.folhas or nil end)
    return p
end

---------------------------------------------------------------------------
-- 5. Capa: o livro fechado, com a arte inteira. Clicar abre na última página; segurar arrasta.
---------------------------------------------------------------------------
function Paginas.Capa(livro)
    local x, y = 500, 20
    local cor = P.Cor "capa"
    local p = P.Grupo(livro.raiz)
    p.imagem = P.Imagem(p, "capa", x, y, 500, 680)
    p.imagem:SetClickable(true)
    p.imagem.OnControl = function(_, control, down)
        if control ~= CONTROL_ACCEPT then return false end
        livro:Segurar(livro.ultima_pagina or 1, down)
        return true
    end
    p.pedido = P.Texto(p, x + 100, y + cor.pedido_y - 14, 340, 28, 20, cor.pedido,
        { capa = true, alinhar = "meio", texto = T "capa_pedido" })
    p.balao = P.Balao(p, x - 24, y - 14, 1.4)
    function p:Atualizar() P.PorBalao(self.balao, livro.dados.fila) end
    return p
end

return Paginas
