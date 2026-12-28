-- Motor de tela falso: a parte em C++ do jogo de que os widgets precisam, para rodar os widgets DE
-- VERDADE do jogo (widget, text, image, imagebutton, textedit) com o livro de verdade do mod.
-- Confere o que o motor só acusaria no jogo: peça que não existe no atlas e letra desconhecida.
--   Tela.raiz                   raiz do HUD (tela de 1920 x 1080, y para cima)
--   Tela.Desenho()              o que está visível, na ordem de pintura (é o que ver_tela.py pinta)
--   Tela.Achar(texto)           widget visível com esse texto (ou nil)
--   Tela.Mouse(x, y)            põe o mouse num ponto: o foco vai para o widget de cima
--   Tela.Clicar(widget)         clica no meio do widget, como o jogador faria
return function(dir, real, S)
    local FONTES, LER = rawget(real, "FONTES_DO_JOGO"), rawget(real, "LER_DO_JOGO")      -- vêm do motor.py
    real.require("fonts")
    local Tela = { largura = 1920, altura = 1080, ESCALA_HUD = 1.25, mouse = real.Vector3(0, 0, 0) }

    -----------------------------------------------------------------------
    -- Textos: largura somando o avanço de cada letra
    -----------------------------------------------------------------------
    local function Letras(s)
        local t = {}
        for c in string.gmatch(s, "[%z\1-\127\194-\244][\128-\191]*") do t[#t + 1] = c end
        return t
    end
    function string.utf8len(s) return #Letras(s) end
    function string.utf8sub(s, i, j)
        local t = Letras(s)
        j = j or -1
        if j < 0 then j = #t + 1 + j end
        return table.concat(t, "", i, math.max(i - 1, math.min(j, #t)))
    end
    local function Largura(fonte, tam, s)
        local f = assert(FONTES[fonte], "letra desconhecida: " .. tostring(fonte))
        local n = 0
        for _, c in ipairs(Letras(s)) do n = n + (f.avanco[c] or f.avanco["n"]) end
        return n * tam / f.tamanho
    end

    -----------------------------------------------------------------------
    -- Imagens: o tamanho sai do .xml do atlas
    -----------------------------------------------------------------------
    local atlas = {}
    local function Atlas(nome)
        if atlas[nome] == nil then
            local f = io.open(dir .. "/" .. nome, "r")
            local xml = f ~= nil and f:read("*a") or LER(nome)
            assert(xml, "atlas não existe: " .. nome)
            if f ~= nil then f:close() end
            local do_mod, a = f ~= nil, {}
            for tex, u1, u2, v1, v2 in xml:gmatch('<Element name="([^"]+)" u1="([%d%.e%-]+)" u2="([%d%.e%-]+)" v1="([%d%.e%-]+)" v2="([%d%.e%-]+)"') do
                a[tex] = do_mod and { (u2 - u1) * 2048 + 1, (v2 - v1) * 2048 + 1 } or { 64, 64 }
            end
            atlas[nome] = a
        end
        return atlas[nome]
    end
    local function TamanhoDaImagem(nome, tex)
        if nome == "images/ui.xml" or nome == "images/frontend.xml" then return { 64, 64 } end
        local t = Atlas(nome)[tex]
        assert(t, "não existe " .. tostring(tex) .. " em " .. nome)
        return t
    end

    -----------------------------------------------------------------------
    -- Entidades da interface
    -----------------------------------------------------------------------
    local function Nada() end
    local function Mudo(t) return setmetatable(t, { __index = function() return Nada end }) end
    local function CreateEntity()
        local inst = { components = {}, filhos = {}, x = 0, y = 0, sx = 1, sy = 1, mostra = true, clicavel = true }
        inst.UITransform = Mudo({
            SetPosition = function(_, x, y) inst.x, inst.y = x, y end,
            GetLocalPosition = function() return inst.x, inst.y, 0 end,
            GetWorldPosition = function() local x, y = Tela.Mundo(inst); return x, y, 0 end,
            SetScale = function(_, x, y) inst.sx, inst.sy = x, y end,
            GetScale = function() return inst.sx, inst.sy, 1 end,
            GetWorldScale = function() local _, _, sx, sy = Tela.Mundo(inst); return sx, sy, 1 end,
        })
        inst.entity = Mudo({
            SetParent = function(_, pai)
                if inst.pai ~= nil then
                    for i, f in ipairs(inst.pai.filhos) do if f == inst then table.remove(inst.pai.filhos, i); break end end
                end
                inst.pai = pai and pai.inst or nil
                if inst.pai ~= nil then table.insert(inst.pai.filhos, inst) end
            end,
            inst = inst,
            Show = function() inst.mostra = true end,
            Hide = function() inst.mostra = false end,
            SetClickable = function(_, v) inst.clicavel = v end,
            MoveToBack = function() inst.entity:SetParent(inst.pai and inst.pai.entity); if inst.pai then
                table.remove(inst.pai.filhos); table.insert(inst.pai.filhos, 1, inst) end end,
            MoveToFront = function() inst.entity:SetParent(inst.pai and inst.pai.entity) end,
            AddImageWidget = function()
                inst.tint = { 1, 1, 1, 1 }
                inst.ImageWidget = Mudo({
                    SetTexture = function(_, a, t)
                        local velho = inst.tex
                        inst.atlas, inst.tex = a, t
                        -- SetSize fica valendo; sem ele o tamanho é o da textura
                        if not inst.forcado or velho == nil then inst.w, inst.h = unpack(TamanhoDaImagem(a, t)) end
                    end,
                    SetSize = function(_, w, h) inst.w, inst.h, inst.forcado = w, h, true end,
                    GetSize = function() return inst.w or 0, inst.h or 0 end,
                    SetTint = function(_, r, g, b, a) assert(r and g and b and a, "cor incompleta"); inst.tint = { r, g, b, a } end,
                })
            end,
            AddTextWidget = function()
                inst.texto, inst.cor, inst.ha, inst.va = "", { 1, 1, 1, 1 }, real.ANCHOR_MIDDLE, real.ANCHOR_MIDDLE
                inst.TextWidget = Mudo({
                    SetFont = function(_, f) assert(FONTES[f], "letra desconhecida: " .. tostring(f)); inst.fonte = f end,
                    SetSize = function(_, t) inst.tam = t end,
                    SetString = function(_, s) assert(type(s) == "string"); inst.texto = s end,
                    GetString = function() return inst.texto end,
                    SetColour = function(_, r, g, b, a) assert(r and g and b, "cor incompleta"); inst.cor = { r, g, b, a or 1 } end,
                    SetRegionSize = function(_, w, h) inst.regiao = { w, h } end,
                    ResetRegionSize = function() inst.regiao = nil end,
                    GetRegionSize = function()
                        if inst.regiao ~= nil then return inst.regiao[1], inst.regiao[2] end
                        return Largura(inst.fonte, inst.tam, inst.texto), inst.tam
                    end,
                    SetHAnchor = function(_, a) inst.ha = a end,
                    SetVAnchor = function(_, a) inst.va = a end,
                    EnableWordWrap = function(_, v) inst.quebra = v end,
                })
            end,
            AddTextEditWidget = function()
                inst.TextEditWidget = Mudo({ SetString = function(_, s) inst.texto = s end, GetString = function() return inst.texto end,
                    OnTextInput = function(_, s) inst.texto = inst.texto .. s end })
            end,
        })
        function inst:AddTag() end
        function inst:IsValid() return not inst.morto end
        function inst:Remove()
            if inst.pai ~= nil then inst.entity:SetParent(nil) end
            inst.morto = true
        end
        function inst:AddComponent(nome)
            assert(nome == "uianim")
            inst.components.uianim = Mudo({ MoveTo = function(_, _, para, _, fim)      -- a animação chega na hora
                inst.x, inst.y = para.x, para.y
                if fim then fim() end
            end })
        end
        for _, m in ipairs({ "DoPeriodicTask", "DoTaskInTime", "DoStaticPeriodicTask", "DoStaticTaskInTime" }) do inst[m] = Nada end
        return inst
    end

    function Tela.Mundo(inst)
        if inst.pai == nil then return inst.x, inst.y, inst.sx, inst.sy end
        local px, py, psx, psy = Tela.Mundo(inst.pai)
        return px + inst.x * psx, py + inst.y * psy, psx * inst.sx, psy * inst.sy
    end

    -----------------------------------------------------------------------
    -- O que o jogo oferece aos widgets e ao mod
    -----------------------------------------------------------------------
    local som = { PlaySound = Nada }
    local frente = Mudo({ GetFadeLevel = function() return 0 end, GetSound = function() return som end, isprimary = true,
        GetActiveScreen = function() return { name = Tela.tela or "HUD" } end,
        SetForceProcessTextInput = function(self, sim) self.forceProcessText = sim or false end, forceProcessText = false })
    Tela.frente = frente
    rawset(real, "CreateEntity", CreateEntity)
    rawset(real, "resolvefilepath", function(f) return f end)
    rawset(real, "softresolvefilepath", function(f)
        local h = io.open(dir .. "/" .. f, "r")
        if h ~= nil then h:close(); return f end
    end)
    rawset(real, "TheFrontEnd", frente)
    rawset(real, "ClickMouseoverSoundReduction", Nada)
    rawset(real, "LOC", { GetTextScale = function() return 1 end, GetLocaleCode = function() return Tela.locale or "en" end })
    rawset(real, "TheInput", Mudo({ ResolveVirtualControls = function(_, c) return c end }))
    local salvos = {}
    Tela.salvos = salvos
    local function Contem(a, t) return Atlas(a)[t] ~= nil end
    local extra = S.extra
    extra.TheFrontEnd, extra.TheFocalPoint = frente, { SoundEmitter = som }
    local sim = extra.TheSim
    sim.AtlasContains = function(_, a, t) return Contem(a, t) end
    sim.GetScreenSize = function() return Tela.largura, Tela.altura end
    sim.SetPersistentString = function(_, nome, s) salvos[nome] = s end
    sim.GetPersistentString = function(_, nome, fn) fn(salvos[nome] ~= nil, salvos[nome]) end
    sim.LoadFont = function(_, arquivo, apelido) assert(FONTES[apelido], "não achei " .. arquivo); Tela.letra = arquivo end
    sim.SetupFontFallbacks = Nada
    local entrada = extra.TheInput
    entrada.GetScreenPosition = function() return Tela.mouse end
    entrada.AddMoveHandler = function(_, fn) Tela.ao_mover = fn; return { Remove = function() Tela.ao_mover = nil end } end
    entrada.AddMouseButtonHandler = function(_, fn) Tela.ao_botao = fn; return { Remove = function() Tela.ao_botao = nil end } end
    -- Como no jogo com outro mod instalado: a resposta guardada para onion.tex é "inventoryimages4",
    -- mas o ícone NÃO está lá (só quagmire_onion.tex).
    extra.GetInventoryItemAtlas = function(tex)
        for _, n in ipairs({ "1", "2", "3", "4" }) do
            local a = "images/inventoryimages" .. n .. ".xml"
            if Contem(a, tex) then return a end
        end
        return "images/inventoryimages4.xml"
    end

    -----------------------------------------------------------------------
    -- Raízes do HUD, como em widgets/controls.lua
    -----------------------------------------------------------------------
    local Widget = real.require("widgets/widget")
    Tela.raiz = Widget("hud")
    Tela.raiz.is_screen = true
    local function Raiz(x, y)
        local r = Tela.raiz:AddChild(Widget("raiz"))
        r:SetPosition(x, y)
        r:SetScale(Tela.ESCALA_HUD)
        return r
    end
    Tela.direita, Tela.canto = Raiz(Tela.largura, Tela.altura / 2), Raiz(Tela.largura, 0)

    -----------------------------------------------------------------------
    -- Olhar e mexer
    -----------------------------------------------------------------------
    function Tela.Desenho()
        local lista = {}
        local function Ver(inst)
            if not inst.mostra then return end
            local x, y, sx, sy = Tela.Mundo(inst)
            if inst.ImageWidget ~= nil and inst.tex ~= nil then
                lista[#lista + 1] = { tipo = "imagem", inst = inst, x = x, y = y, w = inst.w * sx, h = inst.h * sy, atlas = inst.atlas, tex = inst.tex, cor = inst.tint }
            elseif inst.TextWidget ~= nil and inst.texto ~= "" then
                local w, h = inst.TextWidget:GetRegionSize()
                lista[#lista + 1] = { tipo = "texto", inst = inst, x = x, y = y, w = w * sx, h = h * sy, texto = inst.texto, fonte = inst.fonte,
                                      tam = inst.tam * sy, cor = inst.cor, ha = inst.ha, va = inst.va, quebra = inst.quebra or false }
            end
            for _, f in ipairs(inst.filhos) do Ver(f) end
        end
        Ver(Tela.raiz.inst)
        return lista
    end
    function Tela.Textos()
        local t = {}
        for _, d in ipairs(Tela.Desenho()) do if d.tipo == "texto" then t[#t + 1] = d.texto end end
        return t
    end
    function Tela.Achar(texto, exato)
        for _, d in ipairs(Tela.Desenho()) do
            if d.tipo == "texto" and (d.texto == texto or not exato and d.texto:find(texto, 1, true)) then return d.inst.widget end
        end
    end
    function Tela.Mouse(x, y)
        local alvo
        for _, d in ipairs(Tela.Desenho()) do
            if d.inst.clicavel and math.abs(x - d.x) <= d.w / 2 and math.abs(y - d.y) <= d.h / 2 then alvo = d.inst.widget end
        end
        Tela.mouse = real.Vector3(x, y, 0)
        if Tela.ao_mover ~= nil then Tela.ao_mover(x, y) end
        -- o jogo dá o foco ao widget; a imagem do botão passa para o botão
        if alvo == nil then Tela.raiz:ClearFocus() elseif not alvo.focus then alvo:SetFocus() end
        return alvo
    end
    function Tela.Controle(c, down) return Tela.raiz:OnControl(c, down) end
    function Tela.Meio(w)
        local p = w:GetWorldPosition()
        return p.x, p.y
    end
    function Tela.Clicar(w)
        assert(w ~= nil, "clicou em nada")
        Tela.Mouse(Tela.Meio(w))
        Tela.Controle(real.CONTROL_ACCEPT, true)
        Tela.Controle(real.CONTROL_ACCEPT, false)
    end
    return Tela
end
