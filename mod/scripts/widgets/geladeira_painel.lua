-- Painel do mod Ratatouille: abre, fecha e arrasta o livro (widgets/geladeira_conteudo).
-- O livro desliza da borda DIREITA. Ele é aberto por um livrinho fechado (o gatilho), que fica
-- por padrão no canto inferior direito, logo acima do botão do mapa, e pode ser ARRASTADO para
-- qualquer lugar (a posição fica salva). Também abre/fecha com L/K.
-- O livro aberto também é arrastável: segure uma aba ou qualquer parte vazia (posição salva à parte).
-- É um Widget do HUD, não uma tela modal: o jogador continua andando, atacando e
-- interagindo com o mundo com ele aberto. Só a caixa de busca segura o teclado,
-- e só enquanto se digita nela (o jogo bloqueia o movimento quando há texto sendo
-- editado: PlayerHud:HasInputFocus).
local Widget = require "widgets/widget"
local Livro  = require "widgets/geladeira_conteudo"
local P      = require "widgets/geladeira_pecas"
local T      = require("geladeira_textos").T

-- Medidas no espaço do right_root do HUD
local LARGURA_VISIVEL = Livro.LARGURA * Livro.ESCALA
local ALTURA_VISIVEL  = Livro.ALTURA * Livro.ESCALA
local MARGEM          = 14           -- espaço até a borda direita da tela
local TEMPO_ANIMACAO  = 0.25         -- igual ao menu de craft

-- Gatilho: no bottomright_root (mesmo canto do botão do mapa, que fica em (-60, 70))
local GATILHO_PADRAO  = Vector3(-60, 176, 0)
local GATILHO_L, GATILHO_A = 72, 98
local ARRASTO_MINIMO  = 8            -- pixels: menos que isso é clique, não arrasto
local ARQUIVO_POSICAO = "ratatouille_botao"
local ARQUIVO_PAINEL  = "ratatouille_livro"

local GeladeiraPainel = Class(Widget, function(self, opcoes)
    Widget._ctor(self, "GeladeiraPainel")
    self.opcoes = opcoes               -- { pedir = function(aba), raiz_gatilho = widget }
    self.aberto = false

    -- Fechado: ui_root em x=0 com o livro além da borda direita, e ESCONDIDO
    -- (nada aparece na tela). Aberto: aparece e desliza para a esquerda.
    self.pos_fechado = Vector3(0, 0, 0)
    self.pos_aberto = Vector3(-(LARGURA_VISIVEL + 2 * MARGEM), 0, 0)
    self.x_conteudo = LARGURA_VISIVEL / 2 + MARGEM

    self.ui_root = self:AddChild(Widget("geladeira_ui_root"))
    self.ui_root:SetPosition(self.pos_fechado:Get())
    self.ui_root:Hide()

    self:CriarGatilho(opcoes.raiz_gatilho or self)
    self:CarregarPosicao(ARQUIVO_PAINEL, function(x, y) self.pos_aberto = Vector3(x, y, 0) end)
end)

---------------------------------------------------------------------------
-- Gatilho arrastável: a miniatura da capa, com um balão que diz como está a fila
---------------------------------------------------------------------------
function GeladeiraPainel:CriarGatilho(raiz)
    local g = P.Botao(raiz, "gatilho", 0, 0, GATILHO_L, GATILHO_A, nil, { cresce = 1.06 })
    g:SetPosition(GATILHO_PADRAO:Get())
    g:SetHoverText(T "dica_gatilho", { offset_y = 68 })
    self.gatilho = g
    g.balao = P.Balao(g, 2, -58, 1)                -- no canto de cima, à direita

    -- Clique abre; segurar e mover arrasta. O botão trata o próprio controle de
    -- "aceitar" (clique esquerdo) para distinguir as duas coisas.
    g.OnControl = function(_, control, down)
        if control ~= CONTROL_ACCEPT then return false end
        if down then
            self:ComecarArrasto({
                widget = g,
                limitar = function(x, y) return self:LimitarNaTela(x, y) end,
                ao_mover = function(x, y) self:SalvarPosicao(ARQUIVO_POSICAO, x, y) end,
                ao_clicar = function()
                    if self.aberto then self:Fechar() else self:Abrir(self.ultima_aba or 1) end
                end })
        else
            self:TerminarArrasto()
        end
        return true
    end

    self:CarregarPosicao(ARQUIVO_POSICAO, function(x, y) g:SetPosition(self:LimitarNaTela(x, y)) end)
end

function GeladeiraPainel:AtualizarGatilho(fila)
    P.PorBalao(self.gatilho.balao, fila)
end

---------------------------------------------------------------------------
-- Livro arrastável, pelas abas e pelas partes vazias
---------------------------------------------------------------------------
-- ao_clicar: o que fazer se soltar sem mover (trocar de aba)
function GeladeiraPainel:Segurar(ao_clicar, apertado)
    if not apertado then return self:TerminarArrasto() end
    self:ComecarArrasto({
        widget = self.ui_root,
        limitar = function(x, y) return self:LimitarPainel(x, y) end,
        ao_mover = function(x, y)
            self.pos_aberto = Vector3(x, y, 0)
            self:SalvarPosicao(ARQUIVO_PAINEL, x, y)
        end,
        ao_clicar = ao_clicar })
end

-- O livro não sai pelos lados, e as abas (à direita, em cima) nunca somem em cima ou embaixo.
-- Origem: meio da borda direita da tela.
function GeladeiraPainel:LimitarPainel(x, y)
    local w, h = TheSim:GetScreenSize()
    local escala = self:PixelsPorUnidade(self.ui_root)
    local meia_l, meia_a, meia_tela = LARGURA_VISIVEL / 2, ALTURA_VISIVEL / 2, h / escala / 2
    local cx = math.min(-meia_l, math.max(-(w / escala) + meia_l, x + self.x_conteudo))
    y = math.min(math.max(0, meia_tela - meia_a), math.max(-meia_tela - meia_a + 160, y))
    return cx - self.x_conteudo, y, 0
end

-- Quantos pixels da tela valem 1 unidade do HUD neste canto (resolução + tamanho do HUD).
-- Medido na hora, comparando a posição na tela com a posição local do próprio widget.
function GeladeiraPainel:PixelsPorUnidade(widget)
    local g = widget or self.gatilho
    local pai = g.parent
    local local_x = g:GetPosition().x
    if pai ~= nil and math.abs(local_x) > 1 then
        local medido = (g:GetWorldPosition().x - pai:GetWorldPosition().x) / local_x
        if medido > 0.05 then return medido end
    end
    local w, h = TheSim:GetScreenSize()
    return math.min(w / RESOLUTION_X, h / RESOLUTION_Y, MAX_HUD_SCALE)   -- plano B
end

-- alvo = { widget, limitar(x, y), ao_mover(x, y) ao soltar, ao_clicar() se não chegou a mover }
function GeladeiraPainel:ComecarArrasto(alvo)
    if self.arrasto ~= nil then return end
    local mx, my = TheInput:GetScreenPosition():Get()
    local pos = alvo.widget:GetPosition()
    self.arrasto = { alvo = alvo, mx = mx, my = my, x = pos.x, y = pos.y,
                     escala = self:PixelsPorUnidade(alvo.widget), moveu = false }
    self.arrasto.mover = TheInput:AddMoveHandler(function(x, y)
        local a = self.arrasto
        if a == nil then return end
        if not a.moveu and math.abs(x - a.mx) + math.abs(y - a.my) < ARRASTO_MINIMO then return end
        if not a.moveu then
            a.moveu = true
            alvo.widget:CancelMoveTo()           -- pegou o painel ainda deslizando
        end
        alvo.widget:SetPosition(alvo.limitar(a.x + (x - a.mx) / a.escala, a.y + (y - a.my) / a.escala))
    end)
    -- Soltar o botão em qualquer lugar termina o arrasto (o mouse pode sair de cima do botão)
    self.arrasto.soltar = TheInput:AddMouseButtonHandler(function(botao, apertado)
        if botao == MOUSEBUTTON_LEFT and not apertado then self:TerminarArrasto() end
    end)
end

function GeladeiraPainel:TerminarArrasto(cancelado)
    local a = self.arrasto
    if a == nil then return end
    self.arrasto = nil
    if a.mover then a.mover:Remove() end
    if a.soltar then a.soltar:Remove() end
    if a.moveu then
        local p = a.alvo.widget:GetPosition()
        a.alvo.ao_mover(p.x, p.y)
    elseif not cancelado and a.alvo.ao_clicar ~= nil then
        a.alvo.ao_clicar()
    end
end

-- Mantém o gatilho inteiro dentro da tela (origem do canto: inferior direito)
function GeladeiraPainel:LimitarNaTela(x, y)
    local w, h = TheSim:GetScreenSize()
    local escala = self:PixelsPorUnidade()
    x = math.max(-(w / escala) + GATILHO_L / 2, math.min(-GATILHO_L / 2, x))
    y = math.max(GATILHO_A / 2, math.min((h / escala) - GATILHO_A / 2, y))
    return x, y, 0
end

function GeladeiraPainel:SalvarPosicao(arquivo, x, y)
    TheSim:SetPersistentString(arquivo, string.format("%.1f,%.1f", x, y), false)
end

function GeladeiraPainel:CarregarPosicao(arquivo, usar)
    TheSim:GetPersistentString(arquivo, function(ok, texto)
        if not ok or texto == nil or self.gatilho == nil then return end
        local x, y = texto:match("^(%-?[%d%.]+),(%-?[%d%.]+)$")
        if x and y then usar(tonumber(x), tonumber(y)) end
    end)
end

---------------------------------------------------------------------------
-- Abrir / fechar
---------------------------------------------------------------------------
function GeladeiraPainel:EstaAberto()
    return self.aberto
end

local function Som(nome)
    if TheFocalPoint ~= nil and TheFocalPoint.SoundEmitter ~= nil then
        TheFocalPoint.SoundEmitter:PlaySound(nome)
    end
end

-- Abre na aba indicada e pede dados novos (o mundo pode ter mudado)
function GeladeiraPainel:Abrir(aba)
    self.ultima_aba = aba or self.ultima_aba or 1
    if not self.aberto then
        self.aberto = true
        self.gatilho:Hide()                -- aberto, o gatilho não fica por cima de nada
        if self.gatilho.hovertext_root ~= nil then self.gatilho.hovertext_root:Hide() end   -- dica não fica presa
        self.ui_root:Show()
        -- a tela pode ter mudado de tamanho desde que a posição foi salva
        self.pos_aberto = Vector3(self:LimitarPainel(self.pos_aberto.x, self.pos_aberto.y))
        self.ui_root:MoveTo(self.ui_root:GetPosition(), self.pos_aberto, TEMPO_ANIMACAO)
        Som("dontstarve/HUD/craft_open")
    end
    if self.conteudo ~= nil then
        if self.conteudo.aba_indice ~= self.ultima_aba then self.conteudo:MostrarAba(self.ultima_aba) end
        self.conteudo:AvisarCarregando()
    end
    self.opcoes.pedir(self.ultima_aba)
end

function GeladeiraPainel:Fechar()
    if not self.aberto then return end
    if self.arrasto ~= nil then self:TerminarArrasto(true) end
    self.aberto = false
    if self.conteudo ~= nil then self.ultima_aba = self.conteudo.aba_indice end
    self:ClearFocus()                      -- solta a caixa de busca, se estiver digitando
    if self.conteudo ~= nil then self.conteudo:Destacar(nil) end   -- apaga o destaque no mundo
    self.gatilho:Show()
    self.pos_fechado = Vector3(0, self.pos_aberto.y, 0)      -- sai reto para a direita
    self.ui_root:MoveTo(self.ui_root:GetPosition(), self.pos_fechado, TEMPO_ANIMACAO, function()
        -- terminou de sair: esconde tudo (nada do painel fica visível na borda)
        if not self.aberto then self.ui_root:Hide() end
    end)
    Som("dontstarve/HUD/craft_close")
end

-- Teclas L/K: fechado abre; aberto na mesma aba fecha; aberto em outra aba troca
function GeladeiraPainel:Alternar(aba)
    if not self.aberto then
        self:Abrir(aba)
    elseif self.conteudo ~= nil and self.conteudo.aba_indice ~= aba then
        self.ultima_aba = aba
        self.conteudo:MostrarAba(aba)
    else
        self:Fechar()
    end
end

-- Chegaram os dados: monta o livro na primeira vez; depois só troca o que está escrito nele
function GeladeiraPainel:MostrarDados(d)
    d.ao_fechar = function() self:Fechar() end
    d.ao_segurar = function(ao_clicar, apertado) self:Segurar(ao_clicar, apertado) end
    if self.conteudo == nil then
        self.conteudo = self.ui_root:AddChild(Livro(d))
        self.conteudo:SetPosition(self.x_conteudo, 0)
    else
        self.conteudo:Receber(d)
    end
    self:AtualizarGatilho(d.fila)
end

-- O gatilho mora em outra raiz do HUD; quando o painel morre, ele vai junto
function GeladeiraPainel:Kill()
    if self.arrasto ~= nil then self:TerminarArrasto(true) end
    if self.gatilho ~= nil then self.gatilho:Kill(); self.gatilho = nil end
    Widget.Kill(self)
end

return GeladeiraPainel
