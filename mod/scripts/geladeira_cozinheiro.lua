-- Cozinheiro: faz o personagem consultar as geladeiras e preparar uma fila de pratos.
--
-- Só usa ações que o jogador também poderia fazer (andar, abrir, mover item, cozinhar,
-- colher), pelos mesmos caminhos da interface do jogo; o servidor valida todas.
-- Tudo é assíncrono: depois de cada ação esperamos o RESULTADO aparecer (recipiente abriu,
-- item chegou) e nunca supomos que deu certo.
--
-- Convenção: as funções que esperam devolvem  true  ou  false, motivo.
--   motivo = "interrompido"  o jogador pausou, mexeu no personagem ou tirou o prato da fila
--   outro texto              o que deu errado, já traduzido, para mostrar na fila
--   (os motivos que o próprio código compara são palavras fixas: "acabou", "panela", "nao_pendurou"...)
-- Arquivos em scripts/ rodam no ambiente global do jogo, que é estrito: tudo aqui é local.
local T = require("geladeira_textos").T
local Combinacoes = require "geladeira_combinacoes"

local PASSO           = 0.1    -- intervalo das esperas
local SOSSEGO         = 1.5    -- segundos sem o jogador mexer antes de retomar sozinho
local LONGE_DEMAIS    = 12     -- passou disto além do círculo: pausa em vez de atravessar o mapa
local ESPERA_OUTRO    = 15     -- quanto espera outra pessoa fechar a geladeira de que precisamos
local BLOQUEIO        = 20     -- panela com coisas de outra pessoa: tenta de novo depois disto
local VELOCIDADE      = 4      -- (baixa de propósito) para calcular o tempo de chegar andando
local MAX_FILA        = 20
local MAX_FALHAS      = 5      -- quantos pratos que não deram certo continuam aparecendo na lista
local INTERROMPIDO    = "interrompido"

local CONTROLES_DO_JOGADOR = { CONTROL_MOVE_UP, CONTROL_MOVE_DOWN, CONTROL_MOVE_LEFT, CONTROL_MOVE_RIGHT,
                               CONTROL_ATTACK, CONTROL_ACTION }
local CLIQUES = { CONTROL_PRIMARY, CONTROL_SECONDARY }

local Cozinheiro = Class(function(self, jogador, area)
    self.jogador, self.area = jogador, area
    self.fila = {}          -- pratos: esperando, em preparo, cozinhando e os últimos que falharam
    self.proximo_id = 1
    self.status = ""                     -- o que está fazendo, para mostrar; vazio = parado
end)

local function Soma(t)
    local n = 0
    for _, v in pairs(t) do n = n + v end
    return n
end

local function Mapa(combo)                       -- { {"meat", 1}, ... } -> { meat = 1, ... }
    local m = {}
    for _, par in ipairs(combo) do m[par[1]] = (m[par[1]] or 0) + par[2] end
    return m
end

local function Cabe(menor, maior)                -- tudo de "menor" existe em "maior"?
    for p, n in pairs(menor) do if (maior[p] or 0) < n then return false end end
    return true
end

---------------------------------------------------------------------------
-- Estado visto pela interface
---------------------------------------------------------------------------
function Cozinheiro:Dizer(texto) self.status = texto end

function Cozinheiro:Trabalhando() return self.linha ~= nil end

local PENDENTE = { fila = true, preparando = true }

-- Já pode ser feito? (t.espera = colocado na fila, mas o jogador ainda não mandou preparar)
local function Liberado(t) return PENDENTE[t.estado] and not t.espera end

function Cozinheiro:Proximo()
    for _, t in ipairs(self.fila) do if Liberado(t) then return t end end
end

function Cozinheiro:TemEspera()
    for _, t in ipairs(self.fila) do if t.espera then return true end end
    return false
end

-- Ingredientes que os pratos da fila ainda vão tirar do estoque: { [prefab] = n }
function Cozinheiro:Reservado()
    local r = {}
    for _, t in ipairs(self.fila) do
        if PENDENTE[t.estado] and not t.cancelada then
            if t.crus ~= nil then
                r[t.crus[1]] = (r[t.crus[1]] or 0) + t.n - t.feitos
            else
                for p, n in pairs(Mapa((t.combo or t.escolha).it)) do
                    r[p] = (r[p] or 0) + math.max(0, n - (t.na_panela[p] or 0))
                end
            end
        end
    end
    return r
end

function Cozinheiro:Cozinhando()
    local lista = {}
    for _, t in ipairs(self.fila) do if t.estado == "cozinhando" then lista[#lista + 1] = t end end
    return lista
end

function Cozinheiro:QuantosNaFila(prato, assar)
    local n = 0
    for _, t in ipairs(self.fila) do
        if assar then
            if t.crus ~= nil and t.prato == prato and PENDENTE[t.estado] then n = n + t.n - t.feitos end
        elseif t.crus == nil and t.prato == prato and (PENDENTE[t.estado] or t.estado == "cozinhando") then n = n + 1 end
    end
    return n
end

---------------------------------------------------------------------------
-- Comandos da interface
---------------------------------------------------------------------------
-- Quantos pratos ainda cabem na fila
function Cozinheiro:Vagas()
    local ativos = 0
    for _, t in ipairs(self.fila) do if PENDENTE[t.estado] or t.estado == "cozinhando" then ativos = ativos + 1 end end
    return math.max(0, MAX_FILA - ativos)
end

-- escolha: { c = chance, it = { {prefab, n}, ... } }; destino: "inventario" | "mao" | "chao"
-- combos (opcional, de geladeira_combinacoes.lua): o que mais pode ser feito se faltar algo da escolha.
-- espera: fica na fila sem começar, até Iniciar(). Devolve true se entrou na fila.
function Cozinheiro:Adicionar(prato, nome, escolha, destino, combos, espera)
    if self:Vagas() == 0 then self:Dizer(T("coz_fila_cheia")); return false end
    if escolha == nil then self:Dizer(T("coz_sem_combinacao", { prato = nome })); return false end
    self.fila[#self.fila + 1] = { id = self.proximo_id, prato = prato, nome = nome, escolha = escolha, combo = escolha, combos = combos,
                                  destino = destino, estado = "fila", espera = espera or nil, na_panela = {},
                                  so_portatil = require("cooking").recipes.cookpot[prato] == nil }
    self.proximo_id = self.proximo_id + 1
    if not espera and not self.pausado then self:Comecar() end
    return true
end

-- Assar na fogueira: crus = prefabs que viram o produto. Pedido igual ao último da fila soma um nele
-- (só no último: a fila é feita na ordem em que foi montada).
-- secar = pendura no varal em vez de assar.
function Cozinheiro:Assar(prato, nome, crus, destino, espera, secar)
    local t = self.fila[#self.fila]
    if t ~= nil and t.crus ~= nil and t.prato == prato and t.destino == destino and (t.espera or false) == (espera or false)
        and table.concat(t.crus, ",") == table.concat(crus, ",") and PENDENTE[t.estado] and not t.cancelada then
        t.n = t.n + 1
        return true
    end
    if self:Vagas() == 0 then self:Dizer(T("coz_fila_cheia")); return false end
    self.fila[#self.fila + 1] = { id = self.proximo_id, prato = prato, nome = nome, crus = crus, secar = secar, n = 1, feitos = 0,
                                  destino = destino, estado = "fila", espera = espera or nil, na_panela = {} }
    self.proximo_id = self.proximo_id + 1
    if not espera and not self.pausado then self:Comecar() end
    return true
end

-- Libera o que foi colocado na fila e começa (ou continua, se estava pausado)
function Cozinheiro:Iniciar()
    for _, t in ipairs(self.fila) do t.espera = nil end
    self:Continuar()
end

function Cozinheiro:Remover(id)
    for i, t in ipairs(self.fila) do
        if t.id == id then
            if t.estado == "preparando" and self:Trabalhando() then
                t.cancelada = true               -- a thread guarda os itens e tira da fila
            elseif t.estado ~= "cozinhando" then
                table.remove(self.fila, i)
            end
            return
        end
    end
end

-- Um a menos: na fogueira um pedido vale vários; só o último que resta tira o pedido
function Cozinheiro:TirarUm(id)
    for _, t in ipairs(self.fila) do
        if t.id == id and t.n ~= nil and t.estado == "fila" and t.n - t.feitos > 1 then
            t.n = t.n - 1
            return
        end
    end
    self:Remover(id)
end

-- Tira tudo o que ainda não foi para o fogo (o que já está cozinhando será colhido)
function Cozinheiro:Limpar()
    for i = #self.fila, 1, -1 do
        if self.fila[i].estado ~= "cozinhando" then self:Remover(self.fila[i].id) end
    end
end

function Cozinheiro:Consultar()
    self.consulta_pedida = true
    self.pausado = false
    self:Comecar()
end

function Cozinheiro:Pausar(motivo)
    self.pausado = true
    self:Dizer(motivo or T("coz_pausado"))
end

function Cozinheiro:Continuar()
    self.pausado = false
    self:Comecar()
end

-- Os que não deram certo voltam para a fila, do ponto em que pararam
function Cozinheiro:TentarDeNovo()
    for _, t in ipairs(self.fila) do
        if t.estado == "falhou" and self:Vagas() > 0 then
            t.estado, t.motivo, t.espera, t.cancelada = "fila", nil, nil, nil
            t.combo, t.panela, t.na_panela, t.mexi = nil, nil, {}, nil
        end
    end
    self:Continuar()
end

function Cozinheiro:Comecar()
    if self.linha ~= nil then return end
    self.area:Fixar()
    self.linha = self.jogador:StartThread(function()
        self:Trabalhar()
        self.linha = nil
        self.area:Soltar()
    end)
end

---------------------------------------------------------------------------
-- Esperas e interrupções
---------------------------------------------------------------------------
function Cozinheiro:JogadorMexendo()
    local hud = self.jogador.HUD
    if hud ~= nil and hud:HasInputFocus() then return false end    -- digitando no chat, na busca...
    for _, c in ipairs(CONTROLES_DO_JOGADOR) do if TheInput:IsControlPressed(c) then return true end end
    if TheInput:GetHUDEntityUnderMouse() == nil then               -- clique no mundo, não na interface
        for _, c in ipairs(CLIQUES) do if TheInput:IsControlPressed(c) then return true end end
    end
    return false
end

function Cozinheiro:Impedido()
    if self.jogador:HasTag("playerghost") then return T("coz_pausa_morreu") end
    local montaria = self.jogador.replica.rider
    if montaria ~= nil and montaria:IsRiding() then return T("coz_pausa_montaria") end
end

function Cozinheiro:Interrompido()
    if self.pausado or (self.atual ~= nil and self.atual.cancelada and not self.arrumando) then return true end
    local impedido = self:Impedido()
    if impedido == nil and self:JogadorMexendo() then impedido = T("coz_pausa_controle") end
    if impedido ~= nil then
        self:Pausar(impedido)
        return true
    end
    return false
end

-- Espera cond() virar verdade. false (sem motivo) = passou do limite de tempo.
function Cozinheiro:Esperar(cond, limite)
    local fim = GetTime() + limite
    while true do
        if self:Interrompido() then return false, INTERROMPIDO end
        if cond() then return true end
        if GetTime() >= fim then return false end
        Sleep(PASSO)
    end
end

function Cozinheiro:InventarioOcupado()
    local inv = self.jogador.replica.inventory
    if self.jogador.components.inventory ~= nil then return false end    -- somos o servidor
    if inv.classified == nil or inv.classified:IsBusy() then return true end
    local mochila = inv:GetOverflowContainer()
    return mochila ~= nil and mochila:IsBusy()
end

---------------------------------------------------------------------------
-- Ações
---------------------------------------------------------------------------
-- Igual a clicar com o botão esquerdo no alvo: anda até ele e age. O servidor recalcula a
-- ação do clique e só aceita se for a mesma (com item no cursor, por exemplo, o clique
-- numa panela é STORE e não RUMMAGE).
function Cozinheiro:Agir(acao, alvo, item)
    local pc = self.jogador.components.playercontroller
    if pc == nil then return false, T("nao_controle") end
    local ok, motivo = self:Esperar(function() return not pc:IsBusy() and not pc:IsDoingOrWorking() end, 8)
    if not ok then return false, motivo or T("nao_ocupado") end
    if not alvo:IsValid() then return false, T("nao_alvo_sumiu") end
    local ato = BufferedAction(self.jogador, alvo, acao, item)
    if not pc.ismastersim then
        local x, _, z = alvo.Transform:GetWorldPosition()
        local plataforma, px, pz = pc:GetPlatformRelativePosition(x, z)
        local function enviar()
            local sem_forcar = pc.locomotor == nil and acao.canforce or nil     -- como no clique do jogo
            SendRPCToServer(RPC.LeftClick, acao.code, px, pz, alvo, true, nil, sem_forcar, acao.mod_name,
                plataforma, plataforma ~= nil)
        end
        -- Com previsão de movimento, o clique é enviado ao chegar; sem ela, na hora
        if pc.locomotor == nil then ato.non_preview_cb = enviar else ato.preview_cb = enviar end
    end
    pc:DoAction(ato)
    return true
end

function Cozinheiro:TempoAte(lugar)
    return 4 + self.area:Distancia(lugar) / VELOCIDADE
end

-- Quantas unidades deste item cabem nas mãos/mochila
function Cozinheiro:QuantosCabem(item)
    local inv = self.jogador.replica.inventory
    local empilha = item.replica.stackable
    local maximo = empilha ~= nil and empilha:OriginalMaxSize() or 1
    local cabem = 0
    local function olhar(rec)
        if rec == nil or not rec:CanTakeItemInSlot(item) then return end
        for slot = 1, rec:GetNumSlots() do
            local outro = rec:GetItemInSlot(slot)
            if outro == nil then
                cabem = cabem + maximo
            elseif empilha ~= nil and outro.replica.stackable ~= nil and outro.replica.stackable:CanStackWith(item) then
                cabem = cabem + math.max(0, outro.replica.stackable:MaxSize() - outro.replica.stackable:StackSize())
            end
        end
    end
    olhar(inv)
    olhar(inv:GetOverflowContainer())
    return cabem
end

-- Devolve ao inventário o que está no cursor (com ele ocupado não dá para abrir nada)
function Cozinheiro:GuardarCursor()
    local inv = self.jogador.replica.inventory
    local item = inv:GetActiveItem()
    if item == nil then return true end
    -- Sem espaço, o jogo jogaria o item no chão
    if self:QuantosCabem(item) < self.area.Quantidade(item) then
        return false, T("nao_cursor_cheio")
    end
    inv:ReturnActiveItem()
    local ok, motivo = self:Esperar(function() return inv:GetActiveItem() == nil and not self:InventarioOcupado() end, 4)
    return ok, motivo or T("nao_guardou_cursor")
end

function Cozinheiro:Abrir(lugar)
    for _ = 1, 3 do
        if not self.area:Valido(lugar) then return false, T("nao_lugar_sumiu", { lugar = lugar.nome }) end
        -- Já aberta: só espera o conteúdo chegar (clicar de novo FECHARIA)
        if not self.area:AbertaPorMim(lugar) then
            local ok, motivo = self:GuardarCursor()
            if not ok then return false, motivo end
            ok, motivo = self:Agir(ACTIONS.RUMMAGE, lugar.inst)
            if not ok then return false, motivo end
        end
        local ok, motivo = self:Esperar(function() return self.area:Pronta(lugar) end, self:TempoAte(lugar))
        if ok then return true end
        if motivo ~= nil then return false, motivo end
    end
    return false, T("nao_abriu", { lugar = lugar.nome })
end

function Cozinheiro:Fechar(lugar)
    if not self.area:AbertaPorMim(lugar) then return true end
    local ok, motivo = self:Agir(ACTIONS.RUMMAGE, lugar.inst)
    if not ok then return false, motivo end
    return self:Esperar(function() return not self.area:AbertaPorMim(lugar) end, 4)
end

-- Procura um slot com o item; prefere a menor pilha, que libera espaço antes
local function AcharSlot(itens, prefab)
    local achado, menor
    for slot, item in pairs(itens) do
        if item.prefab == prefab then
            local n = item.replica.stackable ~= nil and item.replica.stackable:StackSize() or 1
            if menor == nil or n < menor then achado, menor = slot, n end
        end
    end
    return achado, menor or 0
end

---------------------------------------------------------------------------
-- Estoque para a fila
---------------------------------------------------------------------------
function Cozinheiro:Estoque(t)
    local total = self.area:ContarNoPersonagem()
    for _, l in ipairs(self.area.geladeiras) do
        for p, e in pairs(l.itens or {}) do total[p] = (total[p] or 0) + e.n end
    end
    for p, n in pairs(t.na_panela) do total[p] = (total[p] or 0) + n end
    local cursor = self.jogador.replica.inventory:GetActiveItem()
    if t.na_mao and cursor ~= nil then             -- ingrediente a caminho da panela
        total[cursor.prefab] = (total[cursor.prefab] or 0) + self.area.Quantidade(cursor)
    end
    return total
end

-- Melhor combinação que dá para fazer agora: garantida antes de sorteio e, entre iguais,
-- a que gasta os itens mais abundantes. Mantém a que já estava em andamento.
function Cozinheiro:Escolher(t)
    local estoque = self:Estoque(t)
    local function serve(c) return Cabe(Mapa(c.it), estoque) and Cabe(t.na_panela, Mapa(c.it)) end
    if t.combo ~= nil and serve(t.combo) then return t.combo end
    if t.combos == nil then return serve(t.escolha) and t.escolha or nil end
    local c, mistura = Combinacoes.Melhor(t.combos, estoque, t.na_panela)
    return c and { c = c.c, it = mistura } or nil
end

---------------------------------------------------------------------------
-- Consultar geladeiras
---------------------------------------------------------------------------
function Cozinheiro:ConsultarTodas()
    self.area:Varrer()
    local faltam, falhas = {}, 0
    for _, l in ipairs(self.area.geladeiras) do faltam[#faltam + 1] = l end
    for _, l in ipairs(self.area.varais) do faltam[#faltam + 1] = l end      -- para saber os ganchos livres
    if #faltam == 0 then
        self:Dizer(T("sem_geladeira"))
        return true
    end
    local total = #faltam
    while #faltam > 0 do
        table.sort(faltam, function(a, b) return self.area:Distancia(a) < self.area:Distancia(b) end)
        local l = table.remove(faltam, 1)
        self:Dizer(T("coz_abrindo", { lugar = l.nome, i = total - #faltam, total = total }))
        local ok, motivo = self:Abrir(l)
        if motivo == INTERROMPIDO then return false, motivo end
        if not ok then falhas = falhas + 1 end
        if #faltam == 0 then self:Fechar(l) end
    end
    self:Dizer(falhas == 0 and T("coz_consulta_fim")
        or T("coz_nao_abriram", { n = falhas }))
    return true
end

-- Reabre as que outra pessoa mexeu (só as que já tínhamos consultado e já foram fechadas).
-- esperar = também aguarda quem ainda está com uma delas aberta.
function Cozinheiro:AtualizarVelhas(esperar)
    self.area:Varrer()
    for _, l in ipairs(self.area.geladeiras) do
        if l.consultada and l.estado ~= "ok" and (l.falhou_ate or 0) < GetTime() then
            if esperar and self.area:AbertaPorOutro(l) then
                self:Dizer(T("coz_esperando_fechar", { lugar = l.nome }))
                local _, motivo = self:Esperar(function() return not self.area:AbertaPorOutro(l) end, ESPERA_OUTRO)
                if motivo ~= nil then return false, motivo end
            end
            if not self.area:AbertaPorOutro(l) then
                self:Dizer(T("coz_conferindo", { lugar = l.nome }))
                local ok, motivo = self:Abrir(l)
                if motivo == INTERROMPIDO then return false, motivo end
                if not ok then l.falhou_ate = GetTime() + BLOQUEIO end
            end
        end
    end
    return true
end

---------------------------------------------------------------------------
-- Panelas
---------------------------------------------------------------------------
function Cozinheiro:PanelaServe(l, t)
    if not self.area:Valido(l) then return false end
    if l.prefab == "portablecookpot" and not self.jogador:HasTag("masterchef") then return false end
    -- pratos exclusivos do Warly só saem no caldeirão dele
    return not t.so_portatil or l.prefab == "portablecookpot"
end

function Cozinheiro:PanelaLivre(l)
    return l.inst.replica.container:CanBeOpened() and not l.inst:HasTag("donecooking")
        and (l.bloqueada_ate or 0) < GetTime() and not self.area:AbertaPorOutro(l)
end

-- Devolve a panela, ou nil e se vale a pena esperar por uma
function Cozinheiro:EscolherPanela(t)
    if t.panela ~= nil and self:PanelaServe(t.panela, t) then
        if self:PanelaLivre(t.panela) then return t.panela end
        -- já tem ingrediente nosso lá e alguém está olhando: espera fechar
        if t.mexi and self.area:AbertaPorOutro(t.panela) then return nil, true end
    end
    t.panela, t.na_panela, t.mexi = nil, {}, nil               -- a panela que usávamos se foi
    local melhor, existe
    for _, l in ipairs(self.area.panelas) do
        if self:PanelaServe(l, t) then
            existe = true
            if self:PanelaLivre(l) and (melhor == nil or self.area:Distancia(l) < self.area:Distancia(melhor)) then
                melhor = l
            end
        end
    end
    t.panela = melhor
    return melhor, existe
end

-- A mais perto com um prato pronto (os da própria fila são colhidos antes de chegar aqui)
function Cozinheiro:PanelaPorColher(t)
    local melhor
    for _, l in ipairs(self.area.panelas) do
        if self:PanelaServe(l, t) and l.inst:HasTag("donecooking") and (l.bloqueada_ate or 0) < GetTime()
            and (melhor == nil or self.area:Distancia(l) < self.area:Distancia(melhor)) then
            melhor = l
        end
    end
    return melhor
end

local function Conteudo(lugar)
    local m = {}
    for p, e in pairs(lugar.itens or {}) do m[p] = e.n end
    return m
end

-- Abre a panela do prato e confere se só tem o que nós pusemos.
-- t.na_panela = o que vimos lá na última vez; t.mexi = já mandamos algum item para ela (uma
-- pausa pode cair entre mandar e ver o item chegar, então na_panela sozinho não basta).
function Cozinheiro:AbrirPanela(t)
    local ok, motivo = self:Abrir(t.panela)
    if not ok then return false, motivo end
    t.panela.itens = self.area:Ler(t.panela)
    local dentro = Conteudo(t.panela)
    if not Cabe(dentro, Mapa(t.combo.it)) or (not t.mexi and next(dentro) ~= nil) then
        t.panela.bloqueada_ate = GetTime() + BLOQUEIO
        t.panela, t.na_panela, t.mexi = nil, {}, nil
        return false, "panela"                    -- tem coisa de outra pessoa: tenta outra
    end
    t.na_panela = dentro
    return true
end

function Cozinheiro:Falta(t)
    local falta = Mapa(t.combo.it)
    for p, n in pairs(t.na_panela) do falta[p] = (falta[p] or 0) - n end
    for p, n in pairs(falta) do if n <= 0 then falta[p] = nil end end
    return falta
end

---------------------------------------------------------------------------
-- Pegar e levar ingredientes
---------------------------------------------------------------------------
function Cozinheiro:Tirar(lugar, prefab, n)
    local rec = lugar.inst.replica.container
    while n > 0 do
        local ok, motivo = self:Esperar(function() return self.area:Pronta(lugar) and not self:InventarioOcupado() end, 4)
        if not ok then return false, motivo or "A geladeira fechou." end
        local slot, tem = AcharSlot(rec:GetItems(), prefab)
        if slot == nil then return false, "acabou" end
        local antes = self.area:ContarNoPersonagem()[prefab] or 0
        rec:MoveItemFromCountOfSlot(slot, self.jogador, math.min(n, tem))
        Sleep(PASSO)
        ok, motivo = self:Esperar(function() return not rec:IsBusy() and not self:InventarioOcupado() end, 4)
        if motivo ~= nil then return false, motivo end
        local veio = (self.area:ContarNoPersonagem()[prefab] or 0) - antes
        if veio <= 0 then return false, T("nao_pegou") end
        n = n - veio
        if self.area:AbertaPorMim(lugar) then lugar.itens = self.area:Ler(lugar) end
    end
    return true
end

function Cozinheiro:GeladeirasCom(buscar)
    local lista = {}
    for _, l in ipairs(self.area.geladeiras) do
        for p in pairs(buscar) do
            if l.itens ~= nil and l.itens[p] ~= nil then lista[#lista + 1] = l; break end
        end
    end
    table.sort(lista, function(a, b) return self.area:Distancia(a) < self.area:Distancia(b) end)
    return lista
end

-- Há um slot livre, ou uma pilha destes itens com lugar? (sem isto, nem adianta ir buscar)
function Cozinheiro:TemEspaco(buscar)
    local inv = self.jogador.replica.inventory
    for _, rec in pairs({ inv, inv:GetOverflowContainer() }) do
        for slot = 1, rec:GetNumSlots() do
            local item = rec:GetItemInSlot(slot)
            if item == nil then return true end
            local pilha = item.replica.stackable
            if buscar[item.prefab] and pilha ~= nil and pilha:StackSize() < pilha:MaxSize() then return true end
        end
    end
    return false
end

-- Passa pelas geladeiras juntando o que falta. Devolve true e se conseguiu pegar algo.
function Cozinheiro:Buscar(buscar)
    local pegou = false
    while Soma(buscar) > 0 do
        local l = self:GeladeirasCom(buscar)[1]
        if l == nil then return true, pegou end          -- a memória diz que não há mais
        local ok, motivo = self:Abrir(l)
        if not ok then return false, motivo end
        l.itens = self.area:Ler(l)                       -- o conteúdo de verdade
        local util = false
        for p, n in pairs(buscar) do
            local slot, _ = AcharSlot(l.inst.replica.container:GetItems(), p)
            if slot ~= nil then
                local item = l.inst.replica.container:GetItemInSlot(slot)
                local quer = math.min(n, l.itens[p].n, self:QuantosCabem(item))
                if quer > 0 then
                    ok, motivo = self:Tirar(l, p, quer)
                    if not ok then return false, motivo end
                    buscar[p] = n - quer
                    pegou, util = true, true
                end
            end
        end
        for p, n in pairs(buscar) do if n <= 0 then buscar[p] = nil end end
        if not util then
            -- nada coube (ou a memória estava errada e acabou de ser corrigida)
            if #self:GeladeirasCom(buscar) == 0 or self:GeladeirasCom(buscar)[1] == l then return true, pegou end
        end
    end
    return true, pegou
end

-- Põe na panela tudo o que falta e já está com o personagem
function Cozinheiro:Depositar(t)
    local ok, motivo = self:AbrirPanela(t)
    if not ok then return false, motivo end
    local panela = t.panela
    local rec = panela.inst.replica.container
    for p, n in pairs(self:Falta(t)) do
        for _ = 1, math.min(n, self.area:ContarNoPersonagem()[p] or 0) do
            ok, motivo = self:Esperar(function() return self.area:Pronta(panela) and not self:InventarioOcupado() end, 4)
            if not ok then return false, motivo or T("nao_panela_fechou") end
            local origem, slot
            self.area:CadaItemDoPersonagem(function(item, s, r)
                if origem == nil and item.prefab == p then origem, slot = r, s end
            end)
            if origem == nil then break end
            local antes = Conteudo({ itens = self.area:Ler(panela) })[p] or 0
            t.mexi = true
            origem:MoveItemFromCountOfSlot(slot, panela.inst, 1)      -- a panela aceita 1 por slot
            Sleep(PASSO)
            ok, motivo = self:Esperar(function() return not rec:IsBusy() and not self:InventarioOcupado() end, 4)
            if motivo ~= nil then return false, motivo end
            if not self.area:AbertaPorMim(panela) then return false, T("nao_panela_fechou") end
            panela.itens = self.area:Ler(panela)
            t.na_panela = Conteudo(panela)
            if (t.na_panela[p] or 0) <= antes then return false, T("nao_pos") end
        end
    end
    return true
end

-- Nenhum slot livre: pega UMA unidade no cursor
function Cozinheiro:PegarNaMao(t, buscar)
    local inv = self.jogador.replica.inventory
    local l = self:GeladeirasCom(buscar)[1]
    if l == nil then return false, "acabou" end
    local ok, motivo = self:Abrir(l)
    if not ok then return false, motivo end
    local prefab, slot
    for p in pairs(buscar) do
        slot = AcharSlot(l.inst.replica.container:GetItems(), p)
        if slot ~= nil then prefab = p; break end
    end
    if slot == nil then l.itens = self.area:Ler(l); return false, "acabou" end
    t.na_mao, t.pode = true, 1
    l.inst.replica.container:TakeActiveItemFromCountOfSlot(slot, 1)
    ok, motivo = self:Esperar(function()
        local a = inv:GetActiveItem()
        return a ~= nil and a.prefab == prefab and not self:InventarioOcupado()
    end, 4)
    if not ok then return false, motivo or T("nao_pegou") end
    return true
end

-- ...e leva da geladeira direto para a panela
function Cozinheiro:LevarNaMao(t, buscar)
    local ok, motivo = self:PegarNaMao(t, buscar)
    if not ok then return false, motivo end
    return self:SoltarNaPanela(t)
end

-- O item do cursor vai para a panela do prato
function Cozinheiro:SoltarNaPanela(t)
    local inv = self.jogador.replica.inventory
    local item = inv:GetActiveItem()
    local prefab, antes = item.prefab, t.na_panela[item.prefab] or 0
    for _ = 1, 2 do
        t.mexi = true
        local ok, motivo = self:Agir(ACTIONS.STORE, t.panela.inst, item)
        if not ok then return false, motivo end
        ok, motivo = self:Esperar(function()
            return inv:GetActiveItem() == nil and self.area:Pronta(t.panela)
                and (Conteudo({ itens = self.area:Ler(t.panela) })[prefab] or 0) > antes
        end, self:TempoAte(t.panela))
        if ok then
            t.panela.itens = self.area:Ler(t.panela)
            t.na_panela = Conteudo(t.panela)
            return true
        end
        if motivo ~= nil then return false, motivo end
        if inv:GetActiveItem() == nil then break end
    end
    return false, T("nao_pos")
end

-- Desistiu do prato: tira da panela o que for possível
function Cozinheiro:Esvaziar(t)
    if t.panela == nil or not t.mexi then return true end
    local ok, motivo = self:Abrir(t.panela)
    if not ok then return false, motivo end
    local rec = t.panela.inst.replica.container
    for slot = 1, rec:GetNumSlots() do
        local item = rec:GetItemInSlot(slot)
        if item ~= nil and self:QuantosCabem(item) > 0 then
            rec:MoveItemFromAllOfSlot(slot, self.jogador)
            Sleep(PASSO)
            ok, motivo = self:Esperar(function() return not rec:IsBusy() and not self:InventarioOcupado() end, 4)
            if motivo ~= nil then return false, motivo end
        end
    end
    t.na_panela, t.mexi = {}, nil
    return true
end

---------------------------------------------------------------------------
-- Um prato, do começo até o fogo
---------------------------------------------------------------------------
function Cozinheiro:Ligar(t)
    local rec = t.panela.inst.replica.container
    for _ = 1, 3 do
        local ok, motivo = self:AbrirPanela(t)
        if not ok then return false, motivo end
        if Soma(self:Falta(t)) > 0 then return false, T("nao_tiraram") end
        local pc = self.jogador.components.playercontroller
        ok, motivo = self:Esperar(function() return not rec:IsBusy() and not pc:IsBusy() end, 4)
        if motivo ~= nil then return false, motivo end
        if ok then rec:GetWidget().buttoninfo.fn(t.panela.inst, self.jogador) end   -- o botão "Cozinhar"
        ok, motivo = self:Esperar(function() return not rec:CanBeOpened() end, 3)
        if ok then return true end
        if motivo ~= nil then return false, motivo end
    end
    return false, T("nao_acendeu")
end

function Cozinheiro:Preparar(t)
    local inv = self.jogador.replica.inventory
    t.estado = "preparando"
    -- Retomando depois de uma pausa: vê o que de fato chegou à panela
    if t.mexi and t.combo ~= nil and inv:GetActiveItem() == nil then
        local ok, motivo = self:AbrirPanela(t)
        if not ok then return false, motivo end
    end
    for _ = 1, 24 do                                    -- cada volta é uma viagem
        local ok, motivo = self:AtualizarVelhas(false)
        if not ok then return false, motivo end
        local combo = self:Escolher(t)
        if combo == nil then
            -- talvez esteja numa geladeira que alguém está mexendo agora
            ok, motivo = self:AtualizarVelhas(true)
            if not ok then return false, motivo end
            combo = self:Escolher(t)
        end
        if combo == nil and t.mexi then
            ok, motivo = self:Esvaziar(t)                -- tenta outra combinação do mesmo prato
            if not ok then return false, motivo end
            combo = self:Escolher(t)
        end
        if combo == nil then return false, T("nao_faltou") end
        t.combo = combo

        local panela, existe = self:EscolherPanela(t)
        if panela == nil then
            if existe then return false, "panela" end
            return false, t.so_portatil and T("nao_portatil") or T("nao_sem_panela")
        end

        local falta = self:Falta(t)
        if Soma(falta) == 0 then return self:Ligar(t) end

        -- Ficou um ingrediente no cursor (pausa no meio do caminho): termina de levar
        local cursor = inv:GetActiveItem()
        if cursor ~= nil and t.na_mao and falta[cursor.prefab] ~= nil and self.area.Quantidade(cursor) == 1 then
            ok, motivo = self:SoltarNaPanela(t)
            if not ok then return false, motivo end
        else
            local comigo = self.area:ContarNoPersonagem()
            local buscar = {}
            for p, n in pairs(falta) do
                if n > (comigo[p] or 0) then buscar[p] = n - (comigo[p] or 0) end
            end
            ok = true
            if next(buscar) ~= nil and self:TemEspaco(buscar) then
                self:Dizer(T("coz_pegando", { prato = t.nome }))
                ok, motivo = self:Buscar(buscar)
                if not ok and motivo ~= "acabou" then return false, motivo end
            end
            -- leva o que já tem; se não coube nada, vai de um em um na mão
            comigo = self.area:ContarNoPersonagem()
            local tem_algo = false
            for p in pairs(falta) do if (comigo[p] or 0) > 0 then tem_algo = true end end
            if tem_algo then
                self:Dizer(T("coz_levando", { prato = t.nome, lugar = t.panela.nome }))
                ok, motivo = self:Depositar(t)
            elseif #self:GeladeirasCom(buscar) > 0 then
                self:Dizer(T("coz_um_por_um", { prato = t.nome }))
                -- a panela é conferida antes de encher o cursor (com ele cheio não dá para abrir)
                if not t.mexi then ok, motivo = self:AbrirPanela(t) end
                if ok then ok, motivo = self:LevarNaMao(t, buscar) end
                if motivo == "acabou" then ok = true end -- a próxima volta escolhe de novo
            else
                ok = true
            end
            if not ok and motivo ~= "panela" then return false, motivo end
        end
    end
    return false, T("nao_viagens")
end

---------------------------------------------------------------------------
-- Fogueira: com o cru no cursor, cada clique na fogueira assa uma unidade
---------------------------------------------------------------------------
function Cozinheiro:EscolherFogueira()
    local melhor
    for _, l in ipairs(self.area.fogueiras) do
        if self.area:Acesa(l) and (melhor == nil or self.area:Distancia(l) < self.area:Distancia(melhor)) then
            melhor = l
        end
    end
    if melhor ~= nil then return melhor end
    return nil, #self.area.fogueiras > 0 and T("nao_fogueira_apagada") or T("nao_sem_fogueira")
end

-- Unidades deste item com o personagem, contando o cursor
function Cozinheiro:TotalComigo(prefab)
    local n = self.area:ContarNoPersonagem()[prefab] or 0
    local cursor = self.jogador.replica.inventory:GetActiveItem()
    if cursor ~= nil and cursor.prefab == prefab then n = n + self.area.Quantidade(cursor) end
    return n
end

-- Deixa no cursor um dos crus. t.pode = quantas unidades do cursor é permitido gastar
function Cozinheiro:PorCruNoCursor(t)
    local inv = self.jogador.replica.inventory
    local cursor = inv:GetActiveItem()
    if cursor ~= nil and (t.pode or 0) > 0 then
        for _, cru in ipairs(t.crus) do if cursor.prefab == cru then return true end end
    end
    t.pode = 0
    local ok, motivo = self:GuardarCursor()
    if not ok then return false, motivo end
    ok, motivo = self:AtualizarVelhas(false)
    if not ok then return false, motivo end

    local function MeuCru()
        local comigo = self.area:ContarNoPersonagem()
        for _, cru in ipairs(t.crus) do if (comigo[cru] or 0) > 0 then return cru, comigo[cru] end end
    end
    local cru, pode = MeuCru()
    if cru == nil then
        local buscar = {}
        for tentativa = 1, 2 do
            local falta = t.n - t.feitos
            for _, c in ipairs(t.crus) do
                for _, l in ipairs(self.area.geladeiras) do
                    local tem = l.itens ~= nil and l.itens[c] ~= nil and math.min(falta, l.itens[c].n) or 0
                    if tem > 0 then buscar[c], falta = (buscar[c] or 0) + tem, falta - tem end
                end
            end
            if next(buscar) ~= nil or tentativa == 2 then break end
            ok, motivo = self:AtualizarVelhas(true)      -- pode estar na que alguém está mexendo
            if not ok then return false, motivo end
        end
        if next(buscar) == nil then return false, T("nao_faltou") end
        self:Dizer(T("coz_pegando", { prato = t.nome }))
        if not self:TemEspaco(buscar) then
            ok, motivo = self:PegarNaMao(t, buscar)
            return ok, motivo == "acabou" and T("nao_faltou") or motivo
        end
        ok, motivo = self:Buscar(buscar)
        if not ok and motivo ~= "acabou" then return false, motivo end
        cru, pode = MeuCru()
        if cru == nil then return false, T("nao_faltou") end
    end
    ok, motivo = self:Esperar(function() return not self:InventarioOcupado() end, 4)
    if not ok then return false, motivo or T("nao_inventario") end
    local rec, slot = self:SlotDoPersonagem(cru)
    if rec == nil then return false, T("nao_faltou") end
    t.pode = math.min(pode, self.area.Quantidade(rec:GetItemInSlot(slot)))
    rec:TakeActiveItemFromAllOfSlot(slot)
    ok, motivo = self:Esperar(function()
        local a = inv:GetActiveItem()
        return a ~= nil and a.prefab == cru and not self:InventarioOcupado()
    end, 4)
    return ok, motivo or T("nao_pegou")
end

-- Contabiliza a unidade que estava indo para o fogo, se ela foi mesmo gasta
function Cozinheiro:ConferirAssado(t)
    local a = t.assando
    if a == nil or self:TotalComigo(a.cru) >= a.antes then return false end
    t.assando = nil
    t.feitos, t.pode = t.feitos + 1, t.pode - 1
    return true
end

function Cozinheiro:EntregarAssado(t)
    if t.destino == "chao" then self:SoltarNoChao(t.prato, 1) end
    if t.destino == "mao" then self.para_mao = t.prato end
end

function Cozinheiro:AssarItens(t)
    local inv = self.jogador.replica.inventory
    t.estado = "preparando"
    -- Pausou bem na hora de assar: o jogo pode ter terminado a ação sem nós
    if self:ConferirAssado(t) then self:EntregarAssado(t) end
    t.assando = nil
    local falhas = 0
    while t.feitos < t.n do
        self.area:Varrer()
        local fogueira, sem = self:EscolherFogueira()
        if fogueira == nil then return false, sem end
        local ok, motivo = self:PorCruNoCursor(t)
        if not ok then return false, motivo end
        self:Dizer(T("coz_assando", { prato = t.nome, i = t.feitos + 1, total = t.n }))
        local item = inv:GetActiveItem()
        local produto_antes = self:TotalComigo(t.prato)
        t.assando = { cru = item.prefab, antes = self:TotalComigo(item.prefab) }
        ok, motivo = self:Agir(ACTIONS.COOK, fogueira.inst, item)
        if not ok then return false, motivo end
        ok, motivo = self:Esperar(function() return self:ConferirAssado(t) end, self:TempoAte(fogueira) + 2)
        if motivo ~= nil then return false, motivo end
        if ok then
            falhas = 0
            self:Esperar(function() return self:TotalComigo(t.prato) > produto_antes and not self:InventarioOcupado() end, 2)
            self:EntregarAssado(t)
        else
            falhas = falhas + 1
            if falhas >= 3 then return false, T("nao_assou") end
        end
    end
    -- o que sobrou da pilha volta para o inventário (o assado pode já estar no cursor: destino Mão)
    local cursor = inv:GetActiveItem()
    if cursor ~= nil and cursor.prefab ~= t.prato then self:GuardarCursor() end
    return true
end

---------------------------------------------------------------------------
-- Varal: um recipiente com 1 item por gancho. Secar leva minutos, então o personagem só pendura
-- nos ganchos livres; recolher fica com o jogador.
---------------------------------------------------------------------------
-- A unidade que estava indo para o varal saiu mesmo do personagem?
function Cozinheiro:ConferirPendurado(t)
    local p = t.pendurando
    if p == nil or self:TotalComigo(p.cru) >= p.antes then return false end
    t.pendurando = nil
    t.feitos = t.feitos + 1
    return true
end

-- O varal mais perto que passa em serve(l)
function Cozinheiro:VaralPerto(serve)
    local melhor
    for _, l in ipairs(self.area.varais) do
        if serve(l) and (melhor == nil or self.area:Distancia(l) < self.area:Distancia(melhor)) then melhor = l end
    end
    return melhor
end

local function TemVaga(l) return (l.vagas or 0) > 0 end

-- Quantos ganchos livres conhecemos, abrindo varais ainda não olhados até dar para "falta".
-- nil, motivo = não há onde pendurar.
function Cozinheiro:AcharVagas(t, falta)
    if #self.area.varais == 0 then return nil, T("sem_varal") end
    while true do
        local vagas = 0
        for _, l in ipairs(self.area.varais) do vagas = vagas + (l.vagas or 0) end
        if vagas >= falta or (vagas > 0 and t.na_mao) then return vagas end     -- cursor cheio não abre nada
        local novo = self:VaralPerto(function(l) return l.vagas == nil and (l.falhou_ate or 0) < GetTime() end)
        if novo == nil then
            if vagas > 0 then return vagas end
            return nil, T("nao_varais_cheios")
        end
        self:Dizer(T("coz_olhando", { prato = t.nome, lugar = novo.nome }))
        local ok, motivo = self:Abrir(novo)
        if motivo == INTERROMPIDO then return nil, motivo end
        if not ok then novo.falhou_ate = GetTime() + BLOQUEIO end
    end
end

-- Pendura em l o que o personagem tem, um por gancho
function Cozinheiro:Pendurar(t, l)
    local ok, motivo = self:Abrir(l)
    if not ok then return false, motivo end
    self.area:Ler(l)
    local cru, rec = t.crus[1], l.inst.replica.container
    while t.feitos < t.n and TemVaga(l) do
        ok, motivo = self:Esperar(function() return self.area:Pronta(l) and not self:InventarioOcupado() end, 4)
        if not ok then return false, motivo or "varal_fechou" end
        local origem, slot = self:SlotDoPersonagem(cru)
        if origem == nil then break end
        t.pendurando = { cru = cru, antes = self:TotalComigo(cru) }
        origem:MoveItemFromCountOfSlot(slot, l.inst, 1)
        Sleep(PASSO)
        ok, motivo = self:Esperar(function() return not rec:IsBusy() and not self:InventarioOcupado() end, 4)
        if motivo ~= nil then return false, motivo end
        if self.area:AbertaPorMim(l) then l.itens = self.area:Ler(l) end
        if not self:ConferirPendurado(t) then
            t.pendurando = nil
            return false, "nao_pendurou"
        end
    end
    return true
end

-- Sem espaço nenhum: a unidade do cursor vai direto para o varal
function Cozinheiro:PendurarDaMao(t)
    local l = self:VaralPerto(TemVaga)
    if l == nil then return false, T("nao_varais_cheios") end
    local item, vagas = self.jogador.replica.inventory:GetActiveItem(), l.vagas
    t.pendurando = { cru = item.prefab, antes = self:TotalComigo(item.prefab) }
    local ok, motivo = self:Agir(ACTIONS.STORE, l.inst, item)
    if not ok then return false, motivo end
    ok, motivo = self:Esperar(function() return self:ConferirPendurado(t) end, self:TempoAte(l))
    if motivo ~= nil then return false, motivo end
    if not ok then
        t.pendurando = nil
        l.vagas = 0                                      -- encheram enquanto íamos
        return false, "nao_pendurou"
    end
    t.na_mao = nil
    l.vagas = vagas - 1
    return true
end

-- Uma viagem: junta o que falta (até o que cabe nos varais) e pendura
function Cozinheiro:ViagemAoVaral(t)
    local inv, cru = self.jogador.replica.inventory, t.crus[1]
    local cursor = inv:GetActiveItem()
    t.na_mao = t.na_mao and cursor ~= nil and cursor.prefab == cru and self.area.Quantidade(cursor) == 1 or nil
    local vagas, motivo = self:AcharVagas(t, t.n - t.feitos)
    if vagas == nil then return false, motivo end
    if t.na_mao then return self:PendurarDaMao(t) end
    local ok
    ok, motivo = self:GuardarCursor()
    if not ok then return false, motivo end
    ok, motivo = self:AtualizarVelhas(false)
    if not ok then return false, motivo end

    local comigo = self.area:ContarNoPersonagem()[cru] or 0
    local buscar = { [cru] = math.min(t.n - t.feitos, vagas) - comigo }
    if buscar[cru] > 0 then
        if comigo == 0 and #self:GeladeirasCom(buscar) == 0 then
            ok, motivo = self:AtualizarVelhas(true)      -- pode estar na que alguém está mexendo
            if not ok then return false, motivo end
            if #self:GeladeirasCom(buscar) == 0 then return false, T("nao_faltou") end
        end
        self:Dizer(T("coz_pegando", { prato = t.nome }))
        if self:TemEspaco(buscar) then
            ok, motivo = self:Buscar(buscar)
            if not ok and motivo ~= "acabou" then return false, motivo end
        elseif comigo == 0 then
            ok, motivo = self:PegarNaMao(t, buscar)
            if not ok then return false, motivo == "acabou" and T("nao_faltou") or motivo end
            return self:PendurarDaMao(t)
        end
    end
    if self:TotalComigo(cru) == 0 then return false, T("nao_faltou") end
    self:Dizer(T("coz_pendurando", { prato = t.nome, i = t.feitos + 1, total = t.n }))
    return self:Pendurar(t, self:VaralPerto(TemVaga))
end

function Cozinheiro:SecarItens(t)
    t.estado = "preparando"
    self:ConferirPendurado(t)                            -- pausou bem na hora de pendurar
    t.pendurando = nil
    local falhas = 0
    while t.feitos < t.n do
        self.area:Varrer()
        local ok, motivo = self:ViagemAoVaral(t)
        if ok then falhas = 0
        elseif motivo == "nao_pendurou" or motivo == "varal_fechou" then
            falhas = falhas + 1
            if falhas >= 3 then return false, T(motivo) end
        else return false, motivo end
    end
    local ultimo = self:VaralPerto(function(l) return self.area:AbertaPorMim(l) end)
    if ultimo ~= nil then self:Fechar(ultimo) end
    return true
end

-- Ganchos que ainda dá para pedir: os livres menos os que a fila vai ocupar
function Cozinheiro:GanchosLivres()
    local n = self.area:GanchosLivres()
    for _, t in ipairs(self.fila) do
        if t.secar and PENDENTE[t.estado] and not t.cancelada then n = n - (t.n - t.feitos) end
    end
    return math.max(0, n)
end

---------------------------------------------------------------------------
-- Colher e entregar
---------------------------------------------------------------------------
-- Larga n unidades, uma por uma (o que o personagem já tinha do mesmo prato fica)
function Cozinheiro:SoltarNoChao(produto, n)
    local inv = self.jogador.replica.inventory
    local pc = self.jogador.components.playercontroller
    for _ = 1, n do
        self:Esperar(function() return not pc:IsBusy() and not pc:IsDoingOrWorking()
            and not self:InventarioOcupado() end, 4)
        local cursor = inv:GetActiveItem()       -- com o inventário cheio, o prato vem para o cursor
        local _, _, item = self:SlotDoPersonagem(produto)
        if cursor ~= nil and cursor.prefab == produto then item = cursor end
        if item == nil then return end
        local tinha = self:TotalComigo(produto)
        inv:DropItemFromInvTile(item, true)      -- true = só um da pilha
        self:Esperar(function() return self:TotalComigo(produto) < tinha end, 4)
    end
end

function Cozinheiro:SlotDoPersonagem(prefab)
    local rec, slot, item
    self.area:CadaItemDoPersonagem(function(i, s, r)
        if rec == nil and i.prefab == prefab then rec, slot, item = r, s, i end
    end)
    return rec, slot, item
end

-- Colhe a panela e entrega no destino. Devolve true e o produto (nil se não deu para ver).
function Cozinheiro:ColherPanela(panela, nome, destino)
    local inst = panela.inst
    self:Dizer(T("coz_colhendo", { prato = nome }))
    local ok, motivo = self:GuardarCursor()              -- com o cursor cheio, o clique não colhe
    if not ok then return false, motivo end
    local antes = self.area:ContarNoPersonagem()
    for _ = 1, 2 do
        if inst:HasTag("donecooking") then
            ok, motivo = self:Agir(ACTIONS.HARVEST, inst)
            if not ok then return false, motivo end
            ok, motivo = self:Esperar(function() return not inst:IsValid() or not inst:HasTag("donecooking") end,
                self:TempoAte(panela))
            if motivo ~= nil then return false, motivo end
        end
    end
    if inst:IsValid() and inst:HasTag("donecooking") then return false, T("nao_colheu") end

    -- O que chegou? (num empate pode ter saído outro prato)
    local produto, n
    self:Esperar(function()
        for p, q in pairs(self.area:ContarNoPersonagem()) do
            if q > (antes[p] or 0) then produto, n = p, q - (antes[p] or 0) end
        end
        return produto ~= nil and not self:InventarioOcupado()
    end, 2)
    if produto ~= nil and destino == "mao" then
        self.para_mao = produto                          -- só no fim: cursor cheio trava a fila
    elseif produto ~= nil and destino == "chao" then
        self:SoltarNoChao(produto, n)
    end
    return true, produto
end

-- Prato entregue: sai da fila
function Cozinheiro:Concluir(t)
    t.estado = "pronto"
    for i, x in ipairs(self.fila) do if x == t then table.remove(self.fila, i); break end end
end

function Cozinheiro:EntregarNaMao()
    local produto = self.para_mao
    self.para_mao = nil
    if produto == nil or self.jogador.replica.inventory:GetActiveItem() ~= nil then return end
    local ok = self:Esperar(function() return not self:InventarioOcupado() end, 4)
    local rec, slot = self:SlotDoPersonagem(produto)
    if ok and rec ~= nil then rec:TakeActiveItemFromAllOfSlot(slot) end
end

---------------------------------------------------------------------------
-- Laço principal
---------------------------------------------------------------------------
function Cozinheiro:Encerrar(t, motivo)
    if t.cancelada or motivo ~= INTERROMPIDO then
        self.arrumando = true                            -- a arrumação não é cancelada junto
        self:Esvaziar(t)
        if t.crus ~= nil then self:GuardarCursor() end
        self.arrumando = nil
        if t.cancelada then
            for i, x in ipairs(self.fila) do if x == t then table.remove(self.fila, i); break end end
        else
            t.estado, t.motivo = "falhou", motivo
        end
    else
        t.estado = "fila"                                -- pausa: continua deste prato depois
    end
end

function Cozinheiro:PodarFalhas()
    local falhas = 0
    for i = #self.fila, 1, -1 do
        if self.fila[i].estado == "falhou" then
            falhas = falhas + 1
            if falhas > MAX_FALHAS then table.remove(self.fila, i) end
        end
    end
end

-- Uma tarefa que já pode ser feita agora: função, ou nil para continuar esperando
function Cozinheiro:ProximoPasso()
    if self.consulta_pedida then
        return function()
            if self:ConsultarTodas() then self.consulta_pedida = nil end
        end
    end
    for _, t in ipairs(self:Cozinhando()) do
        local inst = t.panela.inst
        if not self.area:Valido(t.panela) then
            t.estado, t.motivo = "falhou", T("nao_panela_sumiu")
        elseif inst:HasTag("donecooking") then
            return function()
                local ok, r = self:ColherPanela(t.panela, t.nome, t.destino)
                if ok then self:Concluir(t)
                elseif r ~= INTERROMPIDO then t.estado, t.motivo = "falhou", r end
            end
        elseif inst.replica.container:CanBeOpened() then
            t.estado, t.motivo = "falhou", T("nao_outro_colheu")
        end
    end
    -- O primeiro da fila que já pode ser feito: a fogueira e o varal não esperam panela livre
    if self:Proximo() ~= nil then self.area:Varrer() end
    for _, t in ipairs(self.fila) do
        local panela, existe
        if Liberado(t) and t.crus == nil then panela, existe = self:EscolherPanela(t) end
        if Liberado(t) and (panela ~= nil or not existe) then
            return function()
                self.atual = t
                local ok, motivo
                if t.secar then ok, motivo = self:SecarItens(t)
                elseif t.crus ~= nil then ok, motivo = self:AssarItens(t)
                else ok, motivo = self:Preparar(t) end
                if ok and t.crus ~= nil then
                    self:Concluir(t)
                elseif ok then
                    t.estado, t.na_panela = "cozinhando", {}
                elseif motivo == "panela" then           -- ocuparam a panela: volta a esperar
                    t.estado = "fila"
                else
                    self:Encerrar(t, motivo)
                end
                self.atual = nil
            end
        end
        -- Nenhuma livre, mas há uma com prato pronto que não é da fila: colhe para poder usar
        local ocupada = Liberado(t) and t.crus == nil and self:PanelaPorColher(t)
        if ocupada then
            return function()
                local ok, r = self:ColherPanela(ocupada, T("coz_prato_alheio", { lugar = ocupada.nome }), t.destino)
                if not ok and r ~= INTERROMPIDO then ocupada.bloqueada_ate = GetTime() + BLOQUEIO end
            end
        end
    end
end

function Cozinheiro:Trabalhar()
    local ultimo_mexeu, teve_prato = -math.huge, false
    while not self.pausado do
        self:PodarFalhas()
        local impedido = self:Impedido()
        if impedido ~= nil then return self:Pausar(impedido) end

        teve_prato = teve_prato or self:Proximo() ~= nil or #self:Cozinhando() > 0
        local passo = self:ProximoPasso()
        if passo == nil and self:Proximo() == nil and #self:Cozinhando() == 0 then
            self:EntregarNaMao()
            -- pode ter entrado um pedido novo enquanto o prato ia para a mão
            if self:Proximo() == nil and not self.consulta_pedida then
                if teve_prato then self:Dizer(T("coz_fila_fim")) end
                return
            end
        end
        -- Enquanto a panela cozinha, o jogador anda à vontade; só retomamos quando ele parar
        if self:JogadorMexendo() then ultimo_mexeu = GetTime() end
        if passo ~= nil and GetTime() - ultimo_mexeu >= SOSSEGO then
            if self.area:DistanciaDoCentro() > self.area.raio + LONGE_DEMAIS then
                return self:Pausar(T("coz_pausa_longe"))
            end
            passo()
        elseif passo == nil then
            self:Dizer(self:Proximo() ~= nil and T("coz_esperando_panela") or T("coz_esperando_cozinhar"))
        end
        Sleep(PASSO * 2)
    end
end

return Cozinheiro
