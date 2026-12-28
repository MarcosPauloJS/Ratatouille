-- O livro aberto do mod Ratatouille: capa, abas, a fila em cima do couro e a página dupla da
-- aba escolhida (widgets/geladeira_paginas). É um Widget comum (não uma tela modal): vive dentro
-- do HUD, então o jogador continua andando e interagindo com o mundo com ele aberto. Quem o
-- desliza para dentro e para fora da tela é o widgets/geladeira_painel.
-- Arquivos em scripts/ rodam no ambiente global do jogo, que é estrito: declare antes de usar.
--
-- dados = {
--   abrir = índice da aba, estado = { ordem, filtro, grupos_off } (sobrevive aos dados novos),
--   abas = {
--     { id = "ingredientes", grupos = { {nome, info, cor, icone, lugar, itens = { {prefab, nome, n} } } }, resumo, ganchos },
--     { id = "cozinha", itens = { {prefab, nome, grupo, icones, vida, fome, sani, qtd, destacar, crus} }, vazio },
--     { id = "grimorio", itens = { {..., onde, mais, busca} } },
--     { id = "legenda", selos = { {selo, nome, exemplos, explica, itens} } } },
--   ficha = nil ou a receita aberta na Cozinha: { prefab, nome, grupo, vida, fome, sani, espacos, postos, receita, vezes,
--     completa, chance, detalhe, tem_versoes, versoes = lista aberta, n_versoes = quantas há ao todo, colocar, preparar = textos dos botões,
--     linhas = { {selo, nome, ingredientes = { {prefab, nome, qtd, aviso, na_panela, ao_apertar} } } }
--              ou, com versoes, { {icones, usar, marca, vezes, atual, nomes, destacar, ao_apertar} } },
--   fila = { estado, mensagem, destino, principal = {id, texto, icone} ou nil, pausar, limpar,
--     itens = { {prefab, nome, n, estado, detalhe, id} } }: primeiro os que andam, depois os que esperam,
--   verbete(prefab), quanto_tem(receita), consultando(), ao_abrir(receita), ao_preparar_esta(receita),
--   ao_apertar_botao(id), ao_tirar(i), ao_abrir_versoes(), ao_tirar_da_fila(id), ao_destacar(prefabs, lugar),
--   ao_fechar(), ao_segurar(ao_clicar, apertado) }
-- icones = { {prefab, n, selo}, ... }: selo = categoria; sem selo, só aquele item serve
local Widget  = require "widgets/widget"
local P       = require "widgets/geladeira_pecas"
local Paginas = require "widgets/geladeira_paginas"
local T       = require("geladeira_textos").T

local LARGURA, ALTURA = 1140, 720
local ESCALA          = 0.8
local PRATOS          = 5          -- cabem na barra da fila; o resto vira "+3"
local ABAS = { "ingredientes", "cozinha", "grimorio", "legenda", "capa" }
local MONTAR = { Paginas.Ingredientes, Paginas.Cozinha, Paginas.Grimorio, Paginas.Legenda, Paginas.Capa }
local CAPA = 5                     -- nesta o livro se fecha: somem as páginas e a barra da fila

local Livro = Class(Widget, function(self, dados)
    Widget._ctor(self, "GeladeiraConteudo")
    self.dados = dados
    self.estado = dados.estado or {}
    self.janela = self:AddChild(Widget("livro"))
    self.janela:SetScale(ESCALA)
    self.raiz = P.Grupo(self.janela, -LARGURA / 2, -ALTURA / 2)

    -- Segurar uma parte vazia do livro arrasta. Clicar não faz nada (mas o clique não vai para o mundo).
    self.couro = P.Imagem(self.raiz, "livro", 0, 0, 1000, 720)
    self.couro:SetClickable(true)
    self.couro.OnControl = function(_, control, down)
        if control ~= CONTROL_ACCEPT then return false end
        self:Segurar(nil, down)
        return true
    end

    self.abas = {}
    for i, id in ipairs(ABAS) do self.abas[i] = self:CriarAba(i, id) end
    self:CriarFila()
    self.paginas = {}
    self:MostrarAba(dados.abrir or 1)
    self:AtualizarFila(dados.fila)
    self:CriarFita()
end)
Livro.LARGURA, Livro.ALTURA, Livro.ESCALA = LARGURA, ALTURA, ESCALA

---------------------------------------------------------------------------
-- Abas: adesivos colados na beira da página
---------------------------------------------------------------------------
function Livro:CriarAba(i, id)
    local y = 68 + (i - 1) * 74
    local capa = i == CAPA                          -- a capa vai mais para a direita que a página
    local a = P.Grupo(self.raiz, 945, y)
    a.fechada, a.aberta = P.Grupo(a, 32, 0), P.Grupo(a, 6, 0)
    P.Imagem(a.fechada, "aba_" .. id, 0, 0, 96, 70)
    P.Imagem(a.aberta, "aba_" .. id .. "_aberta", 0, 0, 134, 70)
    local nome = T("aba_" .. id)
    P.Texto(a.fechada, 8, 35, 84, 26, 17.5, P.Cor "aba_texto", { titulo = true, alinhar = "meio", texto = nome })
    P.Texto(a.aberta, capa and 57 or 36, 35, capa and 70 or 90, 26, 17.5, P.Cor "aba_texto_aberta", { titulo = true, alinhar = "meio", texto = nome })
    a.area = P.Area(a, 32, 0, 108, 66)
    -- Clicar troca de aba; segurar e mover arrasta o livro (quem decide é o painel)
    a.area.OnControl = function(_, control, down)
        if control ~= CONTROL_ACCEPT then return false end
        self:Segurar(i, down)
        return true
    end
    return a
end

-- O fechar: uma fita marca-página que sai do alto da página direita. Com o mouse em cima, ela desce um pouco.
function Livro:CriarFita()
    local g = P.Grupo(self.raiz, 902, -16)
    self.fita = g
    g:MoveToFront()
    g.imagem = P.Imagem(g, "fechar", 0, 0, 40, 94)
    local alto = g.imagem:GetPosition()
    local function Puxar(quanto) g.imagem:SetPosition(alto.x, alto.y - quanto) end
    g.area = P.Area(g, 0, 0, 40, 92, function() self:Fechar() end, function() Puxar(5) end, function() Puxar(0) end)
    g.area:SetHoverText(T "fechar", { offset_y = -60 })
    self:ArrumarCapa()
end

-- Livro fechado ou aberto: o que aparece, e o que muda de lugar para não ficar embaixo da capa
function Livro:ArrumarCapa()
    local capa = self.aba_indice == CAPA
    P.Mostrar(self.couro, not capa)
    P.Mostrar(self.fila, not capa)
    for _, a in ipairs(self.abas) do a.fechada:SetPosition(capa and 46 or 32, 0) end
    if self.fita ~= nil then self.fita:SetPosition(capa and 872 or 902, capa and -4 or 16) end
end

function Livro:Segurar(aba, apertado)
    if self.dados.ao_segurar ~= nil then
        -- pela aba de AGORA: os dados podem ter mudado com o botão apertado
        self.dados.ao_segurar(function() if aba ~= nil then self:MostrarAba(aba) end end, apertado)
    elseif aba ~= nil and not apertado then
        self:MostrarAba(aba)
    end
end

function Livro:MostrarAba(i)
    if MONTAR[i] == nil then return end
    self:Destacar(nil)                             -- trocou de aba: apaga o destaque no mundo
    self.aba_indice = i
    if i ~= CAPA then self.ultima_pagina = i end   -- onde a capa abre
    for j, a in ipairs(self.abas) do
        P.Mostrar(a.aberta, i == j)
        P.Mostrar(a.fechada, i ~= j)
    end
    if self.paginas[i] == nil then
        self.paginas[i] = MONTAR[i](self)
        -- por cima da página nova: a aba colada na capa e a fita
        if i == CAPA then self.abas[CAPA]:MoveToFront() end
        if self.fita ~= nil then self.fita:MoveToFront() end
    end
    for j in ipairs(ABAS) do
        if self.paginas[j] ~= nil then P.Mostrar(self.paginas[j], i == j) end
    end
    self.pagina = self.paginas[i]
    self:ArrumarCapa()
    self.pagina:Atualizar()
end

---------------------------------------------------------------------------
-- A fila, em cima do couro
---------------------------------------------------------------------------
function Livro:CriarFila()
    local g = P.Grupo(self.raiz, 62, 612)
    self.fila = g
    g.borda = P.Imagem(g, "fila_borda", 0, 0, 876, 88)
    g.sinal = P.Imagem(g, "sinal_fila", 18, 18, 24)
    g.mensagem = P.Texto(g, 50, 16, 268, 28, 20, P.Cor "fila_texto")
    g.rotulo = P.Texto(g, 18, 48, 120, 24, 16, P.Cor "fila_suave", { texto = T "vai_para" })
    local x = 18 + g.rotulo.larg + 6
    g.destino = P.Texto(g, x, 48, 120, 24, 17, P.Cor "fila_texto")
    g.seta = P.Imagem(g, "ic_baixo", 0, 52, 15, 15, P.Cor "fila_texto")
    g.trocar = P.Area(g, 12, 46, 230, 28, function() self:Apertar("destino") end)
    g.trocar:SetHoverText(T "trocar_destino", { offset_y = 30 })

    g.pratos = {}
    for i = 1, PRATOS do
        local b
        b = P.Botao(g, "prato", 0, 18, 52, 52, function()
            if b.e ~= nil and b.e.id ~= nil then self.dados.ao_tirar_da_fila(b.e.id) end
        end, { cresce = 1.05 })
        b.item = P.Item(b, 0, -5)
        b.base = P.Imagem(b, "branco", 0, 0, 10, 10, P.Cor "claro")
        b.n = P.Texto(b, -24, 6, 47, 20, 17, P.Cor "tinta", { alinhar = "dir" })
        b.borda = P.Imagem(b, "prato_borda", -26, -26, 52)
        b.sinal = P.Imagem(b, "sinal_fila", -33, -33, 23)
        b:SetOnGainFocus(function() self:Mensagem(b.e) end)
        b:SetOnLoseFocus(function() self:Mensagem(nil) end)
        g.pratos[i] = b
    end
    g.divisa = P.Imagem(g, "branco", 0, 19, 2, 50, P.Cor("sinais").espera[1])
    g.resto = P.Texto(g, 0, 18, 40, 52, 19, P.Cor "fila_texto")

    local function Escuro(icone, id, dica)
        local b = P.Botao(g, "botao_escuro_42", 0, 23, 42, 42, function() self:Apertar(id) end,
            { icone = icone, cor = P.Cor "fila_texto", cresce = 1.06 })
        b:SetHoverText(dica, { offset_y = 40 })
        return b
    end
    g.limpar = Escuro("lixo", "limpar", T "limpar_fila")
    g.pausar = Escuro("pausa", "pausar", T "pausar")
    g.principal = P.Botao(g, "botao_dourado_160", 0, 23, 160, 42, function() self:Apertar(g.principal.id) end,
        { texto = T "comecar", icone = "comecar", cor = P.Cor "dourado_texto" })
end

-- e = prato sob o mouse; nil = o que está acontecendo
function Livro:Mensagem(e)
    local g, f = self.fila, self.dados.fila
    if f == nil then return end
    local estado = e ~= nil and e.estado or f.estado
    local sinal = estado ~= nil and P.Cor("sinais")[estado] or nil
    P.Mostrar(g.sinal, sinal ~= nil)
    if sinal ~= nil then P.Trocar(g.sinal, "sinal_" .. estado, 24) end
    local x = sinal ~= nil and 50 or 18
    g.mensagem.caixa.x, g.mensagem.caixa.w = x, 318 - x
    P.Escrever(g.mensagem, e ~= nil and e.detalhe or f.mensagem, estado == "falhou" and P.Cor "falhou_texto" or sinal ~= nil and sinal[1] or P.Cor "fila_texto")
    P.Encostar(g.mensagem)
end

function Livro:AtualizarFila(f)
    self.dados.fila = f
    if self.aba_indice == CAPA then self.pagina:Atualizar() end
    local g = self.fila
    self:Mensagem(nil)
    local cor = f.estado ~= nil and P.Cor("sinais")[f.estado][1] or P.Cor "fila_borda"
    g.borda:SetTint(cor[1], cor[2], cor[3], cor[4])
    P.Escrever(g.destino, f.destino)
    g.seta:SetPosition(g.destino.caixa.x + g.destino.larg + 13, -60)

    -- botões, da direita para a esquerda
    local x = 876 - 18
    local function Encaixar(b, sim, w)
        P.Mostrar(b, sim)
        if not sim then return end
        b:SetPosition(x - w / 2, -44)
        x = x - w - 8
    end
    Encaixar(g.limpar, f.limpar, 42)
    Encaixar(g.pausar, f.pausar, 42)
    Encaixar(g.principal, f.principal ~= nil, 160)
    if f.principal ~= nil then
        g.principal.id = f.principal.id
        P.Rotular(g.principal, f.principal.texto, f.principal.icone)
    end

    -- pratos: os que andam | os que esperam você
    local xp, cabem, separou = 338, 0, false
    g.divisa:Hide()
    for i, b in ipairs(g.pratos) do
        local e = f.itens[i]
        local espera = e ~= nil and e.estado == "espera"
        local novo = espera and not separou and i > 1
        if e ~= nil and xp + (novo and 10 or 0) + 54 > x - (#f.itens > i and 34 or 0) then e = nil end
        if e == nil or cabem < i - 1 then
            b.e = nil
            b:Hide()
        else
            if novo then
                separou = true
                g.divisa:SetPosition(xp + 1, -44)
                g.divisa:Show()
                xp = xp + 10
            end
            cabem = i
            b.e = e
            b:SetPosition(xp + 32, -44)
            xp = xp + 65
            local c = P.Cor("sinais")[e.estado][1]
            P.Trocar(b.borda, espera and "prato_borda_tracejada" or "prato_borda", 52, 52, c)
            P.Trocar(b.sinal, "sinal_" .. e.estado, 23)
            P.PorItem(b.item, e.prefab, 38)
            local f_ = e.estado == "falhou" and 0.72 or 1            -- não deu: papel avermelhado
            b:SetImageNormalColour(1, f_, f_, 1)
            b:SetImageFocusColour(1, f_, f_, 1)
            P.Escrever(b.n, "x" .. e.n)
            P.PorBase(b.base, b.n, true)
            b:Show()
        end
    end
    local resto = #f.itens - cabem
    g.resto.caixa.x = xp + 2
    P.Escrever(g.resto, resto > 0 and "+" .. resto or "")
    P.Encostar(g.resto)
end

---------------------------------------------------------------------------
-- Dados novos
---------------------------------------------------------------------------
-- Tudo de novo (o estoque mudou), continuando onde estava
function Livro:Receber(dados)
    self.dados, self.estado = dados, dados.estado or self.estado
    self.calculando = nil
    self:AtualizarFila(dados.fila)
    if dados.abrir ~= self.aba_indice then self:MostrarAba(dados.abrir) else self.pagina:Atualizar() end
end

function Livro:AtualizarAba(i, aba)
    self.dados.abas[i] = aba
    if self.aba_indice == i then self.pagina:Atualizar() end
end

-- A receita aberta na Cozinha mudou (nil = nenhuma). ir = mostra a folha da lista em que ela está
function Livro:AtualizarFicha(ficha, ir)
    self.dados.ficha = ficha
    local p = self.paginas[2]
    if p == nil then return end
    if ir and ficha ~= nil then p:IrPara(ficha.prefab, ficha.grupo) end
    if self.aba_indice == 2 then p:Atualizar() end
end

-- Recalculando em segundo plano: só avisa se não há nada na lista para mostrar enquanto isso
function Livro:AvisarCarregando()
    self.calculando = true
    if self.aba_indice == 2 and #self.dados.abas[2].itens == 0 then self.pagina:AtualizarLista() end
end

function Livro:Apertar(id)
    self.dados.ao_apertar_botao(id)
    if id == "consultar" then self.pagina:Atualizar() end
end

-- Destaca no mundo as geladeiras que têm esses itens, ou um lugar. nil = apaga.
function Livro:Destacar(prefabs, lugar)
    if self.dados.ao_destacar ~= nil then self.dados.ao_destacar(prefabs, lugar) end
end

function Livro:Kill()
    self:Destacar(nil)
    Widget.Kill(self)
end

function Livro:Fechar()
    if self.dados.ao_fechar ~= nil then self.dados.ao_fechar() end
end

return Livro
