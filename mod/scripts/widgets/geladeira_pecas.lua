-- Peças com que as páginas do livro são montadas: imagem, texto, botão, espaço com item...
-- Medidas do desenho: x para a direita e y para BAIXO, a partir do canto de cima à esquerda
-- de quem contém a peça (Grupo). Um livro inteiro tem 1140 x 720.
local Widget      = require "widgets/widget"
local Text        = require "widgets/text"
local Image       = require "widgets/image"
local ImageButton = require "widgets/imagebutton"
local Tema        = require "geladeira_tema"

local P = {}

function P.Cor(nome) return Tema.cor[nome] end

function P.Grupo(pai, x, y)
    local g = pai:AddChild(Widget("grupo"))
    g:SetPosition(x or 0, -(y or 0))
    return g
end

function P.Mostrar(w, sim) if sim then w:Show() else w:Hide() end end

---------------------------------------------------------------------------
-- Imagens
---------------------------------------------------------------------------
-- Peça do tema (ferramentas/gerar_tema.py). cor: para as brancas (ícones, bordas), que são pintadas aqui.
function P.Imagem(pai, nome, x, y, w, h, cor)
    local i = pai:AddChild(Image(nome == "capa" and Tema.atlas_capa or Tema.atlas, nome .. ".tex"))
    i:ScaleToSize(w, h or w)
    i:SetPosition(x + w / 2, -(y + (h or w) / 2))
    i:SetClickable(false)
    if cor then i:SetTint(cor[1], cor[2], cor[3], cor[4]) end
    return i
end

function P.Trocar(i, nome, w, h, cor)
    i:SetTexture(Tema.atlas, nome .. ".tex")
    i:ScaleToSize(w, h or w)
    if cor then i:SetTint(cor[1], cor[2], cor[3], cor[4]) end
end

-- Ícone do inventário de um prefab. Cebola e tomate usam a imagem com outro nome
-- ("quagmire_onion.tex"), herdada do evento Gorge.
-- Confere de verdade: GetInventoryItemAtlas guarda as respostas numa tabela do jogo, e se
-- outro mod perguntou antes SEM no_fallback, fica guardado "inventoryimages4" para um ícone
-- que não existe lá (ex.: onion.tex). A imagem não troca e a peça reaproveitada continua
-- mostrando o ícone anterior.
local function AtlasQueTem(tex)
    local atlas = GetInventoryItemAtlas(tex, true)
    if atlas ~= nil and TheSim:AtlasContains(atlas, tex) then return atlas end
    return nil
end

local icone_do_prefab = {}     -- prefab -> { atlas, tex } (ou false se não tem ícone)
function P.AtlasDoItem(prefab)
    local r = icone_do_prefab[prefab]
    if r == nil then
        local tex = prefab .. ".tex"
        local atlas = AtlasQueTem(tex)
        if atlas == nil then
            tex = "quagmire_" .. tex
            atlas = AtlasQueTem(tex)
        end
        r = atlas and { atlas, tex } or false
        icone_do_prefab[prefab] = r
    end
    if r then return r[1], r[2] end
    return nil
end

-- Lugar para o desenho de um item do jogo, com centro em x, y
function P.Item(pai, x, y)
    local i = pai:AddChild(Image())
    i:SetPosition(x, -y)
    i:SetClickable(false)
    i:Hide()
    return i
end

function P.PorItem(i, prefab, lado, forca)
    local atlas, tex = nil, nil
    if prefab ~= nil then atlas, tex = P.AtlasDoItem(prefab) end
    if atlas == nil then i:Hide(); return false end
    i:SetTexture(atlas, tex)
    i:ScaleToSize(lado, lado)
    i:SetTint(1, 1, 1, forca or 1)
    i:Show()
    return true
end

---------------------------------------------------------------------------
-- Textos: cada um tem uma caixa. O que não cabe nela encolhe um pouco e, se ainda não
-- couber, termina em "..." (a tradução pode ser bem mais comprida que o original).
---------------------------------------------------------------------------
-- alinhar = "esq" (padrão), "meio" ou "dir"; titulo = usa a letra do tema; capa = a do texto da capa;
-- quebra = várias linhas
function P.Texto(pai, x, y, w, h, tamanho, cor, opcoes)
    opcoes = opcoes or {}
    local fonte = opcoes.titulo and Tema.fonte or opcoes.capa and Tema.fonte_capa or CHATFONT
    local tam = opcoes.titulo and Tema.Titulo(tamanho) or tamanho * (fonte == CHATFONT and 1.22 or 1.315)
    local t = pai:AddChild(Text(fonte, tam, ""))
    t.tam = tam
    t.caixa = { x = x, y = y, w = w, h = h, alinhar = opcoes.alinhar or "esq", quebra = opcoes.quebra }
    t:SetColour(cor)
    t:SetClickable(false)
    if opcoes.quebra then
        t:SetRegionSize(w, h)
        t:EnableWordWrap(true)
        t:SetHAlign(opcoes.alinhar == "meio" and ANCHOR_MIDDLE or ANCHOR_LEFT)
        t:SetVAlign(ANCHOR_TOP)
        t:SetPosition(x + w / 2, -(y + h / 2))
    end
    if opcoes.texto then P.Escrever(t, opcoes.texto) end
    return t
end

function P.Escrever(t, s, cor)
    if cor then t:SetColour(cor) end
    s = s or ""
    if t.escrito == s then return end
    t.escrito = s
    local c = t.caixa
    if c.quebra then t:SetString(s); return end
    t:SetSize(t.tam)
    t:SetString(s)
    local larg = s == "" and 0 or t:GetRegionSize()
    if larg > c.w then
        t:SetSize(t.tam * math.max(0.78, c.w / larg * 0.98))
        larg = t:GetRegionSize()
        if larg > c.w then
            t:SetTruncatedString(s, c.w, nil, true)
            larg = t:GetRegionSize()
        end
    end
    t.larg = larg
    P.Encostar(t)
end

function P.Encostar(t)
    local c = t.caixa
    t:SetPosition(c.alinhar == "meio" and c.x + c.w / 2 or c.alinhar == "dir" and c.x + c.w - t.larg / 2 or c.x + t.larg / 2,
        -(c.y + c.h / 2))
end

---------------------------------------------------------------------------
-- Botões
---------------------------------------------------------------------------
local function Preparado(b, w, h, cresce)
    -- Tamanho forçado x escala. Sem isto o ImageButton aplica a escala de foco sobre o tamanho
    -- ORIGINAL da textura (imagem gigante). ForceImageSize por último: SetNormalScale mexe na imagem.
    b.ignore_standard_scaling = true
    b:SetNormalScale(1, 1)
    b:SetFocusScale(cresce, cresce)
    b:ForceImageSize(w, h)
end

-- opcoes: texto, tamanho, cor (do texto e do ícone), icone (nome da peça sem "ic_"), titulo, cresce
function P.Botao(pai, nome, x, y, w, h, ao_clicar, opcoes)
    opcoes = opcoes or {}
    local b = pai:AddChild(ImageButton(Tema.atlas, nome .. ".tex"))
    b.w, b.h = w, h
    Preparado(b, w, h, opcoes.cresce or 1.03)
    b:SetPosition(x + w / 2, -(y + h / 2))
    b:SetOnClick(ao_clicar)
    local lado = opcoes.icone and (opcoes.lado or 18) or 0
    if opcoes.icone then b.ic = P.Imagem(b, "ic_" .. opcoes.icone, -lado / 2, -lado / 2, lado, lado, opcoes.cor) end
    if opcoes.texto then
        b.rotulo = P.Texto(b, -w / 2 + 8, -h / 2, w - 16, h, opcoes.tamanho or 21, opcoes.cor,
            { titulo = opcoes.titulo ~= false, alinhar = "meio" })
        b.lado = lado
        P.Rotular(b, opcoes.texto)
    end
    return b
end

-- Texto do botão, com o ícone (se houver) à esquerda dele, os dois centrados juntos
function P.Rotular(b, texto, icone, cor)
    local com = b.ic ~= nil
    if com and icone then P.Trocar(b.ic, "ic_" .. icone, b.lado, b.lado, cor) end
    local c = b.rotulo.caixa
    local sobra = com and b.lado + 8 or 0
    c.w = b.w - 16 - sobra
    c.x = -b.w / 2 + 8 + sobra
    P.Escrever(b.rotulo, texto, cor)
    if com then
        local x0 = -(b.rotulo.larg + sobra) / 2
        b.ic:SetPosition(x0 + b.lado / 2, 0)
        b.rotulo:SetPosition(x0 + sobra + b.rotulo.larg / 2, 0)
    end
end

-- Área invisível que recebe o mouse
function P.Area(pai, x, y, w, h, ao_clicar, ao_focar, ao_sair)
    local b = pai:AddChild(ImageButton("images/ui.xml", "blank.tex"))
    Preparado(b, w, h, 1)
    b.move_on_click = false
    b:SetPosition(x + w / 2, -(y + h / 2))
    b:SetOnClick(ao_clicar)
    if ao_focar then b:SetOnGainFocus(ao_focar); b:SetOnLoseFocus(ao_sair) end
    return b
end

-- Papelzinho do tamanho do número escrito, para ele não se misturar com o desenho
function P.PorBase(base, numero, sim, forca)
    P.Mostrar(base, sim)
    if not sim then return end
    local c, cor = numero.caixa, P.Cor "claro"
    base:SetTint(cor[1], cor[2], cor[3], cor[4] * 0.85 * (forca or 1))
    base:ScaleToSize(numero.larg + 4, c.h * 0.78)
    base:SetPosition(c.x + c.w - numero.larg / 2, -(c.y + c.h / 2))
end

-- Quadrado com um item dentro e, no canto, um número. b.entrada é de quem usa.
function P.Espaco(pai, x, y, lado, ao_clicar, ao_focar, ao_sair)
    local b
    b = P.Botao(pai, "espaco", x, y, lado, lado, function() ao_clicar(b) end, { cresce = 1.08 })
    b.lado = lado
    b.item = P.Item(b, 0, -lado * 0.03)
    b.base = P.Imagem(b, "branco", 0, 0, 10, 10, P.Cor "claro")       -- atrás do número, para dar leitura
    b.numero = P.Texto(b, -lado / 2 + 2, lado / 2 - lado * 0.44, lado - 6, lado * 0.44, lado * 0.37, P.Cor "tinta", { alinhar = "dir" })
    if ao_focar then
        b:SetOnGainFocus(function() ao_focar(b) end)
        b:SetOnLoseFocus(function() ao_sair(b) end)
    end
    return b
end

function P.Encher(b, prefab, numero, forca, marcado)
    forca = forca or 1
    if b.marcado ~= marcado then
        b.marcado = marcado
        b:SetTextures(Tema.atlas, marcado and "espaco_marcado.tex" or "espaco.tex")
        b:ForceImageSize(b.lado, b.lado)
    end
    b:SetImageNormalColour(1, 1, 1, forca)
    b:SetImageFocusColour(1, 1, 1, forca)
    P.PorItem(b.item, prefab, b.lado * 0.8, forca)
    P.Escrever(b.numero, numero ~= nil and tostring(numero) or "")
    P.PorBase(b.base, b.numero, numero ~= nil, forca)
end

---------------------------------------------------------------------------
-- Conjuntos
---------------------------------------------------------------------------
-- "2x [selo]": um ingrediente da receita. ic = { prefab, n, selo = categoria ou nil }.
-- Sem categoria só aquele item serve: o desenho dele com uma estrelinha.
function P.Ingrediente(pai)
    local g = P.Grupo(pai)
    g.n = P.Texto(g, 0, 0, 24, 28, 17, P.Cor "suave")
    g.selo = P.Imagem(g, "cat_carne", 0, 0, 28)
    g.item = P.Item(g, 0, 14)
    g.estrela = P.Imagem(g, "cat_especifico", 0, 0, 14)
    return g
end

-- Devolve a largura ocupada. sem_estrela: já está claro que é o item (o que assa vira outra coisa).
function P.PorIngrediente(g, ic, lado, sem_estrela)
    P.Mostrar(g, ic ~= nil)
    if ic == nil then return 0 end
    P.Escrever(g.n, (ic.n or 0) > 0 and ic.n .. "x" or "")
    local x = (ic.n or 0) > 0 and g.n.larg + 3 or 0
    P.Mostrar(g.selo, ic.selo ~= nil)
    P.Mostrar(g.estrela, ic.selo == nil and not sem_estrela)
    if ic.selo ~= nil then
        P.Trocar(g.selo, "cat_" .. ic.selo, lado, lado)
        g.selo:SetPosition(x + lado / 2, -14)
        g.item:Hide()
    else
        P.PorItem(g.item, ic.prefab, lado)
        g.item:SetPosition(x + lado / 2, -14)
        g.estrela:SetPosition(x + lado - 2, -14 - lado / 2 + 5)
    end
    return x + lado + (ic.selo == nil and not sem_estrela and 4 or 0)        -- a estrela sai um pouco
end

-- Fileira de até n ingredientes
function P.Receita(pai, n)
    local r = P.Grupo(pai)
    r.lugares = {}
    for i = 1, n do r.lugares[i] = P.Ingrediente(r) end
    return r
end

function P.PorReceita(r, icones, lado, sem_estrela, vao)
    local x = 0
    for i, g in ipairs(r.lugares) do
        g:SetPosition(x, 0)
        local l = P.PorIngrediente(g, icones and icones[i], lado, sem_estrela)
        if l > 0 then x = x + l + (vao or 9) end
    end
    r.larg = math.max(0, x - (vao or 9))
    return r.larg
end

-- Vida, fome e sanidade com os ícones
local STATS = { "vida", "fome", "sani" }
function P.Atributos(pai, x, y, tamanho)
    local g = P.Grupo(pai, x, y)
    g.tam, g.x0, g.y0 = tamanho, x, y
    for _, k in ipairs(STATS) do
        g[k] = { ic = P.Imagem(g, "ic_" .. k, 0, 0, tamanho, tamanho, P.Cor(k)),
                 t = P.Texto(g, 0, 0, 60, tamanho, tamanho + 3, P.Cor(k)) }
    end
    return g
end

-- centro: centra o conjunto nesse x
function P.PorAtributos(g, e, centro)
    local x = 0
    for _, k in ipairs(STATS) do
        local a, valor = g[k], e[k]
        P.Mostrar(a.ic, valor ~= nil)
        P.Escrever(a.t, valor)
        if valor ~= nil then
            a.ic:SetPosition(x + g.tam / 2, -g.tam / 2)
            a.t.caixa.x = x + g.tam + 3
            P.Encostar(a.t)
            x = x + g.tam + 3 + a.t.larg + g.tam * 0.8
        end
    end
    g.larg = math.max(0, x - g.tam * 0.8)
    if centro then g:SetPosition(centro - g.larg / 2, -g.y0) end
    return g.larg
end

-- Balão "2 pratos na fila", para quando a barra da fila não está à vista. k = tamanho (1 = 42 x 27)
function P.Balao(pai, x, y, k)
    local b = P.Grupo(pai, x, y)
    b.k = k
    b.fundo = P.Imagem(b, "balao", 0, 0, 42 * k, 27 * k)
    b.ic = P.Imagem(b, "ic_ampulheta", 5 * k, 6 * k, 15 * k)
    b.n = P.Texto(b, 20 * k, 0, 18 * k, 27 * k, 17 * k, P.Cor "tinta", { alinhar = "meio" })
    b:Hide()
    return b
end

-- Quantos pratos e se é preciso fazer algo (nada na fila = sem balão)
local ICONE_DO_ESTADO = { espera = "ampulheta", falhou = "falha", pausado = "pausa" }
function P.PorBalao(b, fila)
    local n = 0
    for _, e in ipairs(fila.itens) do
        if fila.estado ~= "falhou" and fila.estado ~= "espera" or e.estado == fila.estado then n = n + e.n end
    end
    P.Mostrar(b, n > 0)
    if n == 0 then return end
    local estado = fila.estado or "fila"
    local cor = P.Cor("sinais")[estado]
    b.fundo:SetTint(cor[1][1], cor[1][2], cor[1][3], 1)
    P.Trocar(b.ic, "ic_" .. (ICONE_DO_ESTADO[estado] or "passos"), 15 * b.k, 15 * b.k, cor[2])
    P.Escrever(b.n, tostring(n), cor[2])
end

-- "< página 1 de 2 >". Some quando é uma página só.
function P.Paginador(pai, x, y, w, T, ao_virar)
    local g = P.Grupo(pai, x, y)
    local meio = w / 2
    g.texto = P.Texto(g, meio - 62, 0, 124, 28, 17, P.Cor "suave", { alinhar = "meio" })
    local function Seta(nome, cx, passo)
        local ic = P.Imagem(g, "ic_" .. nome, cx - 10, 4, 20, 20, P.Cor "tinta")
        local b = P.Area(g, cx - 20, -3, 40, 34, function() ao_virar(passo) end)
        b.ic = ic
        return b
    end
    g.antes, g.depois = Seta("esquerda", meio - 80, -1), Seta("direita", meio + 80, 1)
    function g:Por(pagina, total)
        P.Mostrar(self, total > 1)
        P.Escrever(self.texto, T("pagina", { i = pagina, total = total }))
        local c, a = P.Cor "tinta", P.Cor "apagado"
        local e, d = pagina > 1 and c or a, pagina < total and c or a
        self.antes.ic:SetTint(e[1], e[2], e[3], e[4])
        self.depois.ic:SetTint(d[1], d[2], d[3], d[4])
    end
    return g
end

return P
