-- Área da cozinha: quais geladeiras, panelas, fogueiras e varais estão no alcance, a cor de cada um, o
-- círculo no chão e a MEMÓRIA do que cada geladeira tem.
--
-- O mod roda só no cliente, e o servidor só conta o conteúdo de um recipiente a quem está
-- com ele aberto. Por isso:
--   * com a geladeira aberta por nós, copiamos o conteúdo para a memória;
--   * fechada, continuamos olhando a animação dela. "open" sem ser nossa quer dizer que
--     outra pessoa abriu: não dá para saber o que mudou, então a memória é descartada
--     e é preciso abrir de novo;
--   * a memória vive só nesta sessão (nada vai para o disco).
-- Arquivos em scripts/ rodam no ambiente global do jogo, que é estrito: tudo aqui é local.

local T = require("geladeira_textos").T
local INTERVALO       = 0.1     -- de quanto em quanto tempo olha as geladeiras
local ESPERA_CONTEUDO = 0.3     -- depois de abrir, os itens ainda estão chegando do servidor
local GRACA_FECHAR    = 1.5     -- ao fecharmos, a animação "open" demora a sumir (lag)
local LONGE           = 45      -- além disto o cliente pode parar de receber a animação
local ESCALA_CIRCULO  = 1888 / 150 / 2   -- arte do círculo do jogo (storage_robot.lua)

-- Cores bem diferentes entre si; depois da última, recomeça
local CORES = {
    { 0.95, 0.25, 0.20 }, { 0.20, 0.55, 1.00 }, { 0.25, 0.85, 0.30 }, { 1.00, 0.80, 0.10 },
    { 0.80, 0.30, 0.95 }, { 0.10, 0.85, 0.85 }, { 1.00, 0.50, 0.10 }, { 1.00, 0.45, 0.70 },
    { 0.60, 0.80, 0.15 }, { 0.45, 0.40, 1.00 }, { 0.75, 0.50, 0.30 }, { 0.85, 0.85, 0.85 },
}

local Area = Class(function(self, jogador, opcoes)
    self.jogador = jogador
    self.raio = opcoes.raio
    self.incluir_sal = opcoes.incluir_sal
    self.conhecidos = {}                  -- chave -> lugar (guarda cor e número a sessão toda)
    self.geladeiras, self.panelas, self.fogueiras, self.varais = {}, {}, {}, {}
    self.contagem = {}
    self.n_cores = 0
    self.pintados = {}                    -- entidade -> cor original e anel no chão
    self.tarefa = jogador:DoPeriodicTask(INTERVALO, function() self:Vigiar() end)
end)

---------------------------------------------------------------------------
-- Alcance
---------------------------------------------------------------------------
-- Parado, o círculo acompanha o jogador. Durante uma consulta ou preparo ele fica preso
-- onde começou; senão, andar até uma geladeira mudaria a lista no meio do trabalho.
function Area:Centro()
    if self.fixo ~= nil then return self.fixo.x, self.fixo.z end
    local x, _, z = self.jogador.Transform:GetWorldPosition()
    return x, z
end

function Area:Fixar()
    if self.fixo == nil then
        local x, z = self:Centro()
        self.fixo = { x = x, z = z }
    end
end

function Area:Soltar() self.fixo = nil end

function Area:DistanciaDoCentro()
    local cx, cz = self:Centro()
    local x, _, z = self.jogador.Transform:GetWorldPosition()
    return math.sqrt((x - cx) ^ 2 + (z - cz) ^ 2)
end

function Area:Distancia(lugar)
    local x, _, z = self.jogador.Transform:GetWorldPosition()
    return math.sqrt((x - lugar.x) ^ 2 + (z - lugar.z) ^ 2)
end

---------------------------------------------------------------------------
-- O que existe na área
---------------------------------------------------------------------------
-- Os varais não têm tag própria no cliente: só dá para reconhecer pelo prefab. Valor = ganchos
local VARAIS = { meatrack = 3, meatrack_hermit = 1, meatrack_hermit_multi = 9 }

-- "g" geladeira ou Caixa de Sal, "p" panela, "f" fogueira (acesa ou não), "v" varal, nil = não interessa.
-- Chester e Bolsa Térmica têm a tag "fridge", mas não "structure".
function Area:Tipo(inst)
    if inst:HasTag("burnt") then return nil end
    if inst:HasTag("cooker") then
        -- poço de lava e isqueiro também assam, mas não são da cozinha; dangerouscooker é só do Warly
        local serve = (inst:HasTag("campfire") or inst:HasTag("structure")) and not inst:HasTag("dangerouscooker")
        return serve and "f" or nil
    end
    if inst.replica.container == nil then return nil end       -- inclui o varal abandonado da ilha
    if VARAIS[inst.prefab] then return "v" end
    if inst:HasTag("stewer") then return not inst:HasTag("spicer") and "p" or nil end
    if inst:HasTag("fridge") then return inst:HasTag("structure") and "g" or nil end
    if inst:HasTag("saltbox") then return self.incluir_sal and "g" or nil end
    return nil
end

-- Nome de cada lugar: o texto "lugar_<nome aqui>" do idioma
local NOMES = { icebox = "geladeira", saltbox = "caixa_de_sal", cookpot = "panela", portablecookpot = "caldeirao",
                archive_cookpot = "panela_antiga", campfire = "fogueira", firepit = "fogueira_de_pedra",
                portablefirepit = "fogueira_portatil", dragonflyfurnace = "fornalha", meatrack = "varal",
                meatrack_hermit = "varal", meatrack_hermit_multi = "varal_grande" }
local NOME_DO_TIPO = { g = "geladeira", p = "panela", f = "fogueira", v = "varal" }

function Area:Lugar(inst, tipo)
    local x, _, z = inst.Transform:GetWorldPosition()
    -- tipo + posição: o GUID da entidade muda quando ela sai e volta para o alcance da rede
    local chave = string.format("%s@%.1f,%.1f", inst.prefab, x, z)
    local lugar = self.conhecidos[chave]
    if lugar == nil then
        local base = NOMES[inst.prefab] or NOME_DO_TIPO[tipo]
        self.contagem[base] = (self.contagem[base] or 0) + 1
        self.n_cores = self.n_cores + 1
        lugar = { chave = chave, prefab = inst.prefab, tipo = tipo, x = x, z = z,
                  nome = T("lugar_" .. base, { n = self.contagem[base] }), ordem = self.n_cores,
                  cor = CORES[(self.n_cores - 1) % #CORES + 1], estado = "nunca" }
        self.conhecidos[chave] = lugar
    end
    lugar.inst = inst
    return lugar
end

function Area:Varrer()
    local cx, cz = self:Centro()
    local listas = { g = {}, p = {}, f = {}, v = {} }
    self.geladeiras, self.panelas, self.fogueiras, self.varais = listas.g, listas.p, listas.f, listas.v
    for _, inst in ipairs(TheSim:FindEntities(cx, 0, cz, self.raio, nil, { "INLIMBO", "burnt", "wall" },
                                              { "fridge", "saltbox", "stewer", "cooker", "structure" })) do
        local tipo = self:Tipo(inst)
        if tipo ~= nil then
            local lista = listas[tipo]
            lista[#lista + 1] = self:Lugar(inst, tipo)
        end
    end
    local function por_ordem(a, b) return a.ordem < b.ordem end
    for _, lista in pairs(listas) do table.sort(lista, por_ordem) end
end

---------------------------------------------------------------------------
-- Memória das geladeiras
---------------------------------------------------------------------------
function Area:Valido(lugar) return lugar.inst ~= nil and lugar.inst:IsValid() end

function Area:AbertaPorMim(lugar)
    return lugar.tipo ~= "f" and self:Valido(lugar) and lugar.inst.replica.container:IsOpenedBy(self.jogador) and true or false
end

-- Fogueira com combustível (sem ele o jogo não deixa assar)
function Area:Acesa(lugar) return self:Valido(lugar) and not lugar.inst:HasTag("fueldepleted") end

function Area:AbertaPorOutro(lugar)
    return self:Valido(lugar) and not self:AbertaPorMim(lugar)
        and lugar.inst.AnimState:IsCurrentAnimation(lugar.tipo == "g" and "open" or "cooking_pre_loop")
end

-- Aberta por nós e com o conteúdo já lido depois de abrir
function Area:Pronta(lugar)
    return self:AbertaPorMim(lugar) and lugar.lida_desde_que_abriu == true
        and not lugar.inst.replica.container:IsBusy()
end

local function Quantidade(item)
    local s = item.replica.stackable
    return s ~= nil and s:StackSize() or 1
end
Area.Quantidade = Quantidade

-- No varal também conta os ganchos livres (vagas)
function Area:Ler(lugar)
    local itens = {}
    local vagas = VARAIS[lugar.prefab]
    for _, item in pairs(lugar.inst.replica.container:GetItems()) do
        if vagas ~= nil then vagas = vagas - 1 end
        local e = itens[item.prefab]
        if e == nil then
            e = { n = 0, nome = item:GetBasicDisplayName() }
            itens[item.prefab] = e
        end
        e.n = e.n + Quantidade(item)
    end
    lugar.vagas = vagas
    return itens
end

-- Ganchos livres nos varais do círculo; os que ainda não foram abertos contam como vazios
function Area:GanchosLivres()
    local n = 0
    for _, l in ipairs(self.varais) do n = n + (l.vagas or VARAIS[l.prefab]) end
    return n
end

function Area:Perder(lugar)
    if lugar.estado ~= "ok" then return end
    lugar.estado, lugar.itens = "velha", nil
end

function Area:Vigiar()
    if not self.jogador:IsValid() then return end
    local agora = GetTime()
    for _, lugar in pairs(self.conhecidos) do
        if not self:Valido(lugar) or self:Distancia(lugar) > LONGE then
            lugar.aberta_desde, lugar.lida_desde_que_abriu = nil, nil
            self:Perder(lugar)
        elseif self:AbertaPorMim(lugar) then
            lugar.graca = nil
            if lugar.aberta_desde == nil then lugar.aberta_desde = agora end
            if agora - lugar.aberta_desde >= ESPERA_CONTEUDO and not lugar.inst.replica.container:IsBusy() then
                lugar.lida_desde_que_abriu = true
                lugar.itens = self:Ler(lugar)
                if lugar.tipo == "g" then lugar.estado, lugar.consultada = "ok", true end
            end
        else
            if lugar.aberta_desde ~= nil then
                lugar.aberta_desde, lugar.lida_desde_que_abriu = nil, nil
                lugar.graca = agora + GRACA_FECHAR
            end
            if lugar.tipo == "g" then
                local anim = lugar.inst.AnimState
                local aberta = anim:IsCurrentAnimation("open")
                if lugar.graca ~= nil and (not aberta or agora > lugar.graca) then lugar.graca = nil end
                -- "hit" = levou martelada, e isso derruba tudo o que estava dentro
                if anim:IsCurrentAnimation("hit") or (aberta and lugar.graca == nil) then self:Perder(lugar) end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Itens do personagem
---------------------------------------------------------------------------
-- Percorre mãos/inventário e mochila equipada: fn(item, slot, recipiente), onde recipiente é
-- a réplica do inventário ou a da mochila (as duas têm os mesmos métodos de mover item).
function Area:CadaItemDoPersonagem(fn)
    local inv = self.jogador.replica.inventory
    if inv == nil then return end
    for slot, item in pairs(inv:GetItems()) do fn(item, slot, inv) end
    local mochila = inv:GetOverflowContainer()
    if mochila ~= nil then
        for slot, item in pairs(mochila:GetItems()) do fn(item, slot, mochila) end
    end
end

function Area:ContarNoPersonagem()
    local conta = {}
    self:CadaItemDoPersonagem(function(item)
        conta[item.prefab] = (conta[item.prefab] or 0) + Quantidade(item)
    end)
    return conta
end

---------------------------------------------------------------------------
-- Destaque no mundo: cada lugar fica tingido na cor dele e ganha um anel grosso no chão, que
-- aparece até de noite. A cor original é guardada e devolvida (a Fornalha, por exemplo, tem a
-- dela). O brilho de quando o mouse passa em cima usa outro canal e não é afetado.
---------------------------------------------------------------------------
local ESCALA_ANEL = 1.35                  -- arte de 220 px: raio de ~1 unidade

local function CriarAnel(lugar)
    local inst = CreateEntity()
    inst.entity:SetCanSleep(false)
    inst.persists = false
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst:AddTag("FX")
    inst:AddTag("NOCLICK")
    inst.AnimState:SetBank("reticuleaoe")     -- arte branca do jogo: aceita qualquer cor
    inst.AnimState:SetBuild("reticuleaoe")
    inst.AnimState:PlayAnimation("idle_target_1")
    inst.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
    inst.AnimState:SetLayer(LAYER_WORLD_BACKGROUND)
    inst.AnimState:SetSortOrder(3)
    inst.AnimState:SetLightOverride(1)
    inst.Transform:SetPosition(lugar.x, 0, lugar.z)
    return inst
end

function Area:Focar(chaves)               -- { [chave] = true }: esses pulsam mais forte
    self.foco = chaves
end

local function Despintar(inst, p)
    p.anel:Remove()
    if inst:IsValid() then
        inst.AnimState:SetAddColour(0, 0, 0, 0)
        inst.AnimState:SetMultColour(p.r, p.g, p.b, p.a)
    end
end

function Area:Pintar(t)
    local novos = {}
    local pulso = 0.5 + 0.5 * math.sin(t * 7)          -- 0 a 1
    for _, lista in ipairs({ self.geladeiras, self.panelas, self.fogueiras, self.varais }) do
        for _, l in ipairs(lista) do
            if self:Valido(l) then
                local p = self.pintados[l.inst]
                if p == nil then
                    p = { anel = CriarAnel(l) }
                    p.r, p.g, p.b, p.a = l.inst.AnimState:GetMultColour()
                end
                -- brilho = luz somada; tinta = quanto da cor original é trocada pela do lugar
                local brilho, tinta, alfa, escala = 0.35, 0.55, 0.9, ESCALA_ANEL
                if self.foco ~= nil then
                    if self.foco[l.chave] then
                        brilho, tinta, alfa = 0.45 + 0.45 * pulso, 0.7, 1
                        escala = ESCALA_ANEL * (1.1 + 0.25 * pulso)
                    else
                        brilho, tinta, alfa = 0.05, 0.15, 0.3
                    end
                end
                local r, g, b = l.cor[1], l.cor[2], l.cor[3]
                local resto = 1 - tinta
                l.inst.AnimState:SetMultColour(p.r * (resto + tinta * r), p.g * (resto + tinta * g),
                                               p.b * (resto + tinta * b), p.a)
                l.inst.AnimState:SetAddColour(r * brilho, g * brilho, b * brilho, 0)
                p.anel.AnimState:SetMultColour(r, g, b, alfa)
                p.anel.AnimState:SetScale(escala, escala)
                novos[l.inst] = p
            end
        end
    end
    for inst, p in pairs(self.pintados) do
        if not novos[inst] then Despintar(inst, p) end
    end
    self.pintados = novos
end

local function CriarCirculo(raio)
    local inst = CreateEntity()
    inst.entity:SetCanSleep(false)        -- entidade só deste cliente, não vai para a rede
    inst.persists = false
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst:AddTag("CLASSIFIED")
    inst:AddTag("NOCLICK")
    inst:AddTag("placer")
    inst.AnimState:SetBank("firefighter_placement")
    inst.AnimState:SetBuild("firefighter_placement")
    inst.AnimState:PlayAnimation("idle")
    inst.AnimState:SetAddColour(0.75, 0.50, 0.05, 0)
    inst.AnimState:SetLightOverride(1)
    inst.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
    inst.AnimState:SetLayer(LAYER_WORLD_BACKGROUND)
    inst.AnimState:SetSortOrder(3)
    local escala = raio / ESCALA_CIRCULO
    inst.AnimState:SetScale(escala, escala)
    return inst
end

-- Liga/desliga o círculo e as cores (painel aberto ou personagem cozinhando)
function Area:Mostrar(visivel)
    if visivel == (self.animacao ~= nil) then return end
    if visivel then
        self:Varrer()
        self.circulo = CriarCirculo(self.raio)
        local t = 0
        self.animacao = self.jogador:DoPeriodicTask(FRAMES, function()
            t = t + FRAMES
            local x, z = self:Centro()
            self.circulo.Transform:SetPosition(x, 0, z)
            self:Pintar(t)
        end)
    else
        self.animacao:Cancel()
        self.animacao = nil
        self.circulo:Remove()
        self.circulo = nil
        self.foco = nil
        for inst, p in pairs(self.pintados) do Despintar(inst, p) end
        self.pintados = {}
    end
end

return Area
