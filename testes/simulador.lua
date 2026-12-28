-- Mundo falso para testar a área e o cozinheiro fora do jogo.
-- Imita as regras do SERVIDOR do DST que importam para o mod (conferidas nos scripts do jogo):
--   * o conteúdo de um recipiente só é visível para quem o abriu, e chega com atraso;
--   * abrir fecha o outro recipiente do mesmo tipo; a mais de 3 unidades ele fecha sozinho;
--   * clicar num recipiente já aberto por você FECHA; com item no cursor o clique é STORE;
--   * a panela aceita 1 item por slot; colher exige a panela pronta e o cursor vazio;
--   * a animação do recipiente é vista por todos.
-- uso: local S = dofile("simulador.lua")(dir_do_mod, ambiente_real)
return function(dir, real)
    local S = { agora = 0, ents = {}, tarefas = {}, periodicas = {}, controles = {}, log = {}, atraso = 0.2 }
    local DT = 0.05
    local cooking = real.require("cooking")
    local ACTIONS = { RUMMAGE = { code = 1 }, STORE = { code = 2 }, HARVEST = { code = 3 }, COOK = { code = 4 } }

    -----------------------------------------------------------------------
    -- Relógio, threads e tarefas periódicas
    -----------------------------------------------------------------------
    local depois = {}
    local function Depois(t, fn) depois[#depois + 1] = { em = S.agora + t, fn = fn } end
    S.Depois = Depois
    function S.Avancar(segundos)
        local fim = S.agora + segundos
        while S.agora < fim - 1e-9 do
            S.agora = S.agora + DT
            S.Fisica()
            for i = #depois, 1, -1 do
                local d = depois[i]
                if d and S.agora >= d.em then table.remove(depois, i); d.fn() end
            end
            for _, p in ipairs(S.periodicas) do
                if not p.cancelada and S.agora >= p.proxima then p.proxima = S.agora + p.intervalo; p.fn() end
            end
            for i = #S.tarefas, 1, -1 do
                local th = S.tarefas[i]
                if S.agora >= th.acorda then
                    local ok, espera = coroutine.resume(th.co)
                    if not ok then error(debug.traceback(th.co, espera), 0) end
                    if coroutine.status(th.co) == "dead" then table.remove(S.tarefas, i)
                    else th.acorda = S.agora + (espera or 0) end
                end
            end
        end
    end
    -- avança até a condição (ou estoura o limite)
    function S.Ate(cond, limite)
        local fim = S.agora + (limite or 120)
        while S.agora < fim do
            if cond() then return true end
            S.Avancar(DT)
        end
        return cond() and true or false
    end
    local function Thread(fn)
        S.tarefas[#S.tarefas + 1] = { co = coroutine.create(fn), acorda = S.agora }
        return S.tarefas[#S.tarefas]
    end
    S.Thread = Thread

    -----------------------------------------------------------------------
    -- Itens
    -----------------------------------------------------------------------
    local function Item(prefab, n)
        local it = { prefab = prefab, n = n or 1 }
        it.GetBasicDisplayName = function() return prefab end
        it.replica = { stackable = {
            StackSize = function() return it.n end, MaxSize = function() return 40 end,
            OriginalMaxSize = function() return 40 end,
            CanStackWith = function(_, o) return o.prefab == prefab end } }
        return it
    end
    S.Item = Item
    -- põe em slots; devolve quanto NÃO coube
    local function Guardar(slots, total, item, um_por_slot)
        if not um_por_slot then
            for i = 1, total do
                local s = slots[i]
                if s and s.prefab == item.prefab and s.n < 40 then
                    local q = math.min(40 - s.n, item.n); s.n = s.n + q; item.n = item.n - q
                    if item.n == 0 then return 0 end
                end
            end
        end
        for i = 1, total do
            if slots[i] == nil then
                if um_por_slot then slots[i] = Item(item.prefab, 1); item.n = item.n - 1; return item.n end
                slots[i] = Item(item.prefab, item.n); item.n = 0
                return 0
            end
        end
        return item.n
    end

    -----------------------------------------------------------------------
    -- Jogador
    -----------------------------------------------------------------------
    local J = { x = 0, z = 0, slots = {}, n_slots = 15, cursor = nil, tags = {}, chao = {}, ocupado_ate = 0 }
    S.J = J
    local inv = {}
    local function InvOcupado() return S.agora < J.ocupado_ate end
    local function Mover(origem_slots, slot, n, destino, destino_total, um)
        local it = origem_slots[slot]
        if it == nil then return end
        n = math.min(n, it.n)
        local parte = Item(it.prefab, n)
        local sobra
        if type(destino) == "function" then sobra = destino(parte) else sobra = Guardar(destino, destino_total, parte, um) end
        it.n = it.n - (n - sobra)
        if it.n <= 0 then origem_slots[slot] = nil end
    end
    local function NoInventario(item)
        local sobra = Guardar(J.slots, J.n_slots, item)
        if sobra > 0 and J.mochila then sobra = Guardar(J.mochila.slots, J.mochila.total, item) end
        return sobra
    end
    function inv:GetItems() return J.slots end
    function inv:GetItemInSlot(i) return J.slots[i] end
    function inv:GetNumSlots() return J.n_slots end
    function inv:CanTakeItemInSlot() return true end
    function inv:GetActiveItem() return J.cursor end
    function inv:GetOverflowContainer() return J.mochila and J.mochila.rec or nil end
    function inv:ReturnActiveItem()
        if NoInventario(J.cursor) > 0 then J.chao[#J.chao + 1] = J.cursor.prefab; S.log[#S.log + 1] = "CAIU" end
        J.cursor = nil; J.ocupado_ate = S.agora + S.atraso
    end
    function inv:MoveItemFromCountOfSlot(slot, alvo, n)
        assert(not InvOcupado(), "mexeu no inventário ocupado")
        if alvo.aberto.eu and S.Dist(alvo) <= 3 then Mover(J.slots, slot, n, alvo.slots, alvo.total, alvo.um) end
        alvo.ocupado_ate = S.agora + S.atraso; J.ocupado_ate = S.agora + S.atraso
    end
    function inv:TakeActiveItemFromAllOfSlot(slot) J.cursor = J.slots[slot]; J.slots[slot] = nil end
    function inv:DropItemFromInvTile(item, um)
        if item == J.cursor then
            J.chao[#J.chao + 1] = item.prefab
            item.n = item.n - 1
            if item.n <= 0 then J.cursor = nil end
        end
        for i, s in pairs(J.slots) do
            if s == item then
                local n = um and 1 or s.n
                for _ = 1, n do J.chao[#J.chao + 1] = s.prefab end
                s.n = s.n - n
                if s.n <= 0 then J.slots[i] = nil end
            end
        end
        J.ocupado_ate = S.agora + S.atraso
    end
    inv.classified = { IsBusy = InvOcupado }

    local pc = { ismastersim = false, locomotor = {} }
    function pc:IsBusy() return S.agora < (J.agindo_ate or 0) end
    function pc:IsDoingOrWorking() return J.destino ~= nil end
    function pc:GetPlatformRelativePosition(x, z) return nil, x, z end
    function pc:DoAction(ato) J.destino = ato end
    local jogador = { prefab = "wilson", components = { playercontroller = pc }, replica = { inventory = inv },
        Transform = { GetWorldPosition = function() return J.x, 0, J.z end },
        IsValid = function() return true end, HasTag = function(_, t) return J.tags[t] == true end,
        StartThread = function(_, fn) return Thread(fn) end }
    function jogador:DoPeriodicTask(intervalo, fn)
        local p = { intervalo = intervalo, proxima = S.agora + intervalo, fn = fn }
        p.Cancel = function() p.cancelada = true end
        S.periodicas[#S.periodicas + 1] = p
        return p
    end
    S.jogador = jogador
    function S.Mochila(total)
        J.mochila = { slots = {}, total = total }
        local rec = {}
        function rec:GetItems() return J.mochila.slots end
        function rec:GetItemInSlot(i) return J.mochila.slots[i] end
        function rec:GetNumSlots() return total end
        function rec:CanTakeItemInSlot() return true end
        function rec:IsBusy() return InvOcupado() end
        function rec:MoveItemFromCountOfSlot(slot, alvo, n)
            if alvo.aberto.eu then Mover(J.mochila.slots, slot, n, alvo.slots, alvo.total, alvo.um) end
            alvo.ocupado_ate = S.agora + S.atraso; J.ocupado_ate = S.agora + S.atraso
        end
        J.mochila.rec = rec
        return J.mochila
    end

    -----------------------------------------------------------------------
    -- Geladeiras e panelas
    -----------------------------------------------------------------------
    function S.Dist(e) return math.sqrt((e.x - J.x) ^ 2 + (e.z - J.z) ^ 2) end
    local function Anim(e) return e.anim end
    function S.Abrir(e, quem)
        if quem == "eu" then
            for _, o in ipairs(S.ents) do if o ~= e and o.tipo == e.tipo and o.aberto.eu then S.Fechar(o, "eu") end end
            e.visivel_em = S.agora + S.atraso
        end
        e.aberto[quem] = true
        if not e.varal then e.anim = e.tipo == "chest" and "open" or "cooking_pre_loop" end      -- o varal não mostra
        S.log[#S.log + 1] = quem .. ":abriu:" .. e.id
    end
    function S.Fechar(e, quem)
        e.aberto[quem] = nil
        -- a animação de fechar chega ao cliente com atraso, como na rede
        Depois(quem == "eu" and S.atraso or 0, function()
            if next(e.aberto) == nil and e.valida and not e.cozinhando and not e.varal then e.anim = e.tipo == "chest" and "close" or "idle_empty" end
        end)
    end
    local function Entidade(id, prefab, tipo, total, tags, x, z)
        local e = { id = id, prefab = prefab, tipo = tipo, total = total, tags = tags, x = x, z = z, slots = {},
                    aberto = {}, anim = tipo == "chest" and "closed" or "idle_empty", ocupado_ate = 0, valida = true, cor = 0,
                    um = tipo == "cooker" }
        e.Transform = { GetWorldPosition = function() return x, 0, z end }
        e.AnimState = { IsCurrentAnimation = function(_, a) return Anim(e) == a end,
                        SetAddColour = function(_, r, g, b) e.cor = r + g + b end,
                        GetMultColour = function() return e.tinta[1], e.tinta[2], e.tinta[3], e.tinta[4] end,
                        SetMultColour = function(_, r, g, b, a) e.tinta = { r, g, b, a } end }
        e.tinta = { 1, 1, 1, 1 }
        e.IsValid = function() return e.valida end
        e.HasTag = function(_, t) return e.tags[t] == true end
        local rec = {}
        local function vejo() return e.aberto.eu and S.agora >= e.visivel_em end
        function rec:IsOpenedBy() return vejo() end
        function rec:IsBusy() return not vejo() or S.agora < e.ocupado_ate end
        -- a referência aos itens chega um pouco depois de abrir
        function rec:GetItems() return vejo() and S.agora >= e.visivel_em + 0.1 and e.slots or {} end
        function rec:GetItemInSlot(i) return rec:GetItems()[i] end
        function rec:GetNumSlots() return total end
        function rec:CanBeOpened() return not e.cozinhando and not e.tags.donecooking end
        function rec:MoveItemFromCountOfSlot(slot, alvo, n)
            assert(not rec:IsBusy() and not InvOcupado(), "mexeu num recipiente ocupado")
            assert(alvo == jogador)
            Mover(e.slots, slot, n, NoInventario)
            e.ocupado_ate = S.agora + S.atraso; J.ocupado_ate = S.agora + S.atraso
        end
        function rec:MoveItemFromAllOfSlot(slot, alvo) rec:MoveItemFromCountOfSlot(slot, alvo, 99) end
        function rec:TakeActiveItemFromCountOfSlot(slot, n)
            assert(J.cursor == nil)
            Mover(e.slots, slot, n, function(p) J.cursor = p; return 0 end)
            e.ocupado_ate = S.agora + S.atraso; J.ocupado_ate = S.agora + S.atraso
        end
        function rec:GetWidget() return { buttoninfo = { fn = function() S.Cozinhar(e) end } } end
        e.replica = { container = rec }
        S.ents[#S.ents + 1] = e
        return e
    end
    function S.Geladeira(id, x, z, itens)
        local e = Entidade(id, "icebox", "chest", 9, { fridge = true, structure = true }, x, z)
        for i, it in ipairs(itens or {}) do e.slots[i] = Item(it[1], it[2]) end
        return e
    end
    function S.Panela(id, x, z, prefab)
        return Entidade(id, prefab or "cookpot", "cooker", 4, { stewer = true, structure = true }, x, z)
    end
    S.Entidade = Entidade
    -- Fogueira: não é recipiente; apagada tem a tag fueldepleted
    function S.Fogueira(id, x, z, apagada, prefab)
        local e = Entidade(id, prefab or "firepit", "fogo", 0, { cooker = true, campfire = true, fueldepleted = apagada or nil }, x, z)
        e.replica = {}
        return e
    end
    local assa = {}
    for _, r in ipairs(dofile(dir .. "/scripts/geladeira_simples.lua")) do
        if r.metodo == "fogueira" then assa[r.cru] = r.produto end
    end
    -- Varal: do mesmo tipo da geladeira (abrir um fecha a outra), 1 item por gancho
    function S.Varal(id, x, z, itens, prefab)
        local e = Entidade(id, prefab or "meatrack", "chest", prefab == "meatrack_hermit_multi" and 9 or 3, { structure = true }, x, z)
        e.varal, e.um, e.anim = true, true, "idle"
        for i, p in ipairs(itens or {}) do e.slots[i] = Item(p, 1) end
        return e
    end
    S.tempo_de_cozinhar = 10
    function S.Cozinhar(e)
        local nomes = {}
        for i = 1, 4 do if e.slots[i] == nil then return end; nomes[i] = e.slots[i].prefab end
        if not e.aberto.eu then return end
        table.sort(nomes)
        S.log[#S.log + 1] = "cozinhou:" .. e.id .. ":" .. table.concat(nomes, ",")
        e.produto = cooking.CalculateRecipe(e.prefab, nomes)
        e.slots, e.cozinhando, e.aberto, e.anim = {}, true, {}, "cooking_loop"
        Depois(S.tempo_de_cozinhar, function() e.cozinhando = nil; e.tags.donecooking = true; e.anim = "idle_full" end)
    end

    -- O clique chegou ao servidor: calcula a ação de verdade e só faz se for a pedida
    local function Clique(codigo, e)
        local certa
        if e.tipo == "fogo" then
            local produto = J.cursor ~= nil and assa[J.cursor.prefab]
            if codigo ~= ACTIONS.COOK.code or not produto or e.tags.fueldepleted or S.Dist(e) > 3 then return end
            J.agindo_ate = S.agora + 1
            Depois(1, function()                       -- a ação demora; o gasto chega no fim
                S.log[#S.log + 1] = "assou:" .. J.cursor.prefab
                J.cursor.n = J.cursor.n - 1
                if J.cursor.n <= 0 then J.cursor = nil end
                local p = Item(produto, 1)
                if NoInventario(p) > 0 then
                    if J.cursor == nil then J.cursor = p else J.chao[#J.chao + 1] = produto end
                end
                J.ocupado_ate = S.agora + S.atraso
            end)
            return
        end
        if J.cursor ~= nil then certa = e.replica.container:CanBeOpened() and ACTIONS.STORE or nil
        elseif e.tags.donecooking then certa = ACTIONS.HARVEST
        elseif e.replica.container:CanBeOpened() then certa = ACTIONS.RUMMAGE end
        if certa == nil or certa.code ~= codigo or S.Dist(e) > 3 then return end
        J.agindo_ate = S.agora + 0.2
        if certa == ACTIONS.RUMMAGE then
            if e.aberto.eu then S.Fechar(e, "eu") else S.Abrir(e, "eu") end
        elseif certa == ACTIONS.STORE then
            S.Abrir(e, "eu")
            if Guardar(e.slots, e.total, J.cursor, e.um) == 0 then J.cursor = nil end
        else
            e.tags.donecooking = nil; e.anim = "idle_empty"
            local p = Item(e.produto, 1)
            if NoInventario(p) > 0 then J.chao[#J.chao + 1] = e.produto end
            S.log[#S.log + 1] = "colheu:" .. e.produto
        end
    end

    function S.Fisica()
        local ato = J.destino
        if ato ~= nil then
            local e = ato.target
            local d = S.Dist(e)
            if d > 1.5 then
                local passo = math.min(6 * DT, d - 1.5 + 0.01)
                J.x, J.z = J.x + (e.x - J.x) / d * passo, J.z + (e.z - J.z) / d * passo
            else
                J.destino = nil
                ato.preview_cb()
            end
        end
        for _, e in ipairs(S.ents) do
            if e.aberto.eu and S.Dist(e) > 3 then S.Fechar(e, "eu") end
        end
    end

    -----------------------------------------------------------------------
    -- Ambiente dos scripts do mod (estrito, como no jogo)
    -----------------------------------------------------------------------
    S.circulos, S.aneis = 0, 0
    local extra = {
        ACTIONS = ACTIONS, RPC = { LeftClick = "LeftClick" }, FRAMES = 1 / 30,
        GetTime = function() return S.agora end,
        Sleep = function(t) coroutine.yield(t) end,
        BufferedAction = function(doer, target, action, item) return { doer = doer, target = target, action = action, invobject = item } end,
        SendRPCToServer = function(rpc, codigo, x, z, alvo)
            assert(rpc == "LeftClick" and alvo ~= nil)
            Depois(S.atraso, function() Clique(codigo, alvo) end)
        end,
        TheInput = { IsControlPressed = function(_, c) return S.controles[c] == true end,
                     GetHUDEntityUnderMouse = function() return S.mouse_na_interface and {} or nil end },
        TheSim = { FindEntities = function(_, x, _, z, r, _, _, algum)
            local t = {}
            for _, e in ipairs(S.ents) do
                local tem = false
                for _, tag in ipairs(algum) do tem = tem or e.tags[tag] == true end
                if e.valida and tem and not e.tags.burnt and (e.x - x) ^ 2 + (e.z - z) ^ 2 <= r * r then t[#t + 1] = e end
            end
            return t
        end },
        CreateEntity = function()
            local arte
            local anim = setmetatable({ SetBank = function(_, b)
                arte = b
                if b == "reticuleaoe" then S.aneis = S.aneis + 1 else S.circulos = S.circulos + 1 end
            end }, { __index = function() return function() end end })
            local qualquer = setmetatable({}, { __index = function() return function() end end })
            return { entity = qualquer, AddTag = function() end, AnimState = anim,
                     Transform = { SetPosition = function(_, x, _, z) if arte ~= "reticuleaoe" then S.circulo = { x = x, z = z } end end },
                     Remove = function()
                         if arte == "reticuleaoe" then S.aneis = S.aneis - 1 else S.circulos = S.circulos - 1 end
                     end }
        end,
    }
    S.env = setmetatable({}, { __index = function(_, k)
        if extra[k] ~= nil then return extra[k] end
        local v = rawget(real, k)
        if v == nil then error("variable '" .. tostring(k) .. "' is not declared", 2) end
        return v
    end, __newindex = function(_, k) error("escreveu na global " .. tostring(k), 2) end })
    S.extra = extra
    extra.LOC = { GetLocaleCode = function() return "en" end }
    -- Os arquivos do mod entram neste ambiente; o resto é do jogo
    function S.Require(nome)
        if nome:find("^geladeira_") or nome:find("^ratatouille_") or nome:find("^widgets/geladeira_") then return S.Carregar(nome) end
        return real.require(nome)
    end
    extra.require = S.Require
    local carregados = {}
    function S.Carregar(nome)
        if carregados[nome] == nil then
            local chunk = assert(loadfile(dir .. "/scripts/" .. nome .. ".lua"))
            setfenv(chunk, S.env)
            carregados[nome] = chunk()
        end
        return carregados[nome]
    end

    -- Põe um prato na fila do S.coz. combos = misturas aceitas: { { c = chance, it = { {prefab, n}, ... } }, ... };
    -- combo (opcional) = a preferida; sem ela, a melhor com o estoque de agora.
    function S.Adicionar(prato, nome, combos, destino, combo, espera)
        local C = S.Require("geladeira_combinacoes")
        local grupos = {}
        for i, c in ipairs(combos) do
            local cl = {}
            for k, par in ipairs(c.it) do cl[k] = { itens = { par[1] }, n = par[2] } end
            grupos[i] = { c = c.c, rv = c.rv, cl = cl }
        end
        if combo == nil then
            local c, mistura = C.Melhor(grupos, S.coz:Estoque({ na_panela = {} }))
            combo = c and { c = c.c, it = mistura } or combos[1]
        end
        return S.coz:Adicionar(prato, nome, combo, destino, grupos, espera)
    end
    return S
end
