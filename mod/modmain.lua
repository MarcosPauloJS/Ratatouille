local G = GLOBAL
-- O ambiente do modmain só traz pairs, ipairs, print, math, table, type,
-- string, tostring, require e Class. O resto do Lua vem de GLOBAL.
local next = G.next

local Textos = require "geladeira_textos"       -- textos por idioma: scripts/ratatouille_idiomas/
local Tema   = require "geladeira_tema"         -- cores e imagens: scripts/ratatouille_temas/
local Combinacoes = require "geladeira_combinacoes"     -- o que dá para fazer na panela
local T = Textos.T

local KEY              = G[GetModConfigData("key")] or G.KEY_L
local KEY_RECEITAS     = G[GetModConfigData("key_receitas")] or G.KEY_K
local ALCANCE          = GetModConfigData("alcance") or 20
local INCLUDE_SALTBOX  = GetModConfigData("include_saltbox")
local MOSTRAR_EM       = GetModConfigData("display") or "janela"
local LETRA_DO_TEMA    = GetModConfigData("letra") ~= "jogo"
Tema.Usar(GetModConfigData("tema") or "pergaminho")

Assets = {
    G.Asset("ANIM", "anim/firefighter_placement.zip"),       -- círculo do alcance (arte do jogo)
    G.Asset("ANIM", "anim/reticuleaoe.zip"),                 -- anel colorido de cada lugar (arte do jogo)
}
-- Só as imagens do tema escolhido. Caminho RELATIVO, igual ao que os widgets usam: o jogo resolve
-- os dois do mesmo jeito e acha a textura carregada. (Com MODROOT na frente ele resolve para outro
-- texto e não acha: "Invalid resource handle for atlas ... did you remember to load the asset?")
for _, a in ipairs(Tema.Arquivos(LETRA_DO_TEMA)) do table.insert(Assets, G.Asset(a[1], a[2])) end

local MAX_CHAT      = 20   -- no chat, mostra menos por aba para não lotar

---------------------------------------------------------------------------
-- Desempenho: o trabalho pesado (varrer o mundo, testar combinações da panela)
-- roda numa thread e PAUSA quando gastou ~3 ms no frame. PC rápido termina em
-- poucos frames; PC fraco espalha por mais frames em vez de engasgar o jogo.
---------------------------------------------------------------------------
local ORCAMENTO_FRAME = 0.003                       -- segundos de CPU por frame
local relogio = G.os and G.os.clock                 -- o profiler do jogo usa os.clock()
local inicio_do_frame = 0
local passos = 0

local function ComecarFrame()
    inicio_do_frame = relogio and relogio() or 0
    passos = 0
end

-- Chamar dentro dos laços pesados. Só olha o relógio a cada 16 passos (é barato).
local function TalvezPausar()
    passos = passos + 1
    if passos % 16 ~= 0 then return end
    if relogio then
        if relogio() - inicio_do_frame < ORCAMENTO_FRAME then return end
    elseif passos < 160 then
        return                                      -- sem relógio: pausa a cada 160 passos
    end
    G.Yield()
    ComecarFrame()
end

-- Abas do livro, na ordem em que aparecem; a tecla L abre a primeira e a K a segunda
local ABA_INGREDIENTES, ABA_COZINHA, ABA_GRIMORIO = 1, 2, 3
local ABA_DA_TECLA = { listar = ABA_INGREDIENTES, receitas = ABA_COZINHA }

local function NomeDoItem(prefab)
    return G.STRINGS.NAMES[string.upper(prefab)] or prefab
end

-- Número curto: inteiro quando dá, senão 1 casa; "+" opcional para vida/sanidade
local function Num(v, com_sinal)
    if v == nil then return nil end
    local r = math.floor(v * 10 + 0.5) / 10
    local s = (r == math.floor(r)) and string.format("%d", r) or string.format("%.1f", r)
    if com_sinal and r > 0 then s = "+" .. s end
    return s
end

-- Copia vida/fome/sanidade (valores base, sem estragar e sem dieta de personagem) para a entrada
local function ComAtributos(e, vida, fome, sani)
    e.vida, e.fome, e.sani = Num(vida, true), Num(fome), Num(sani, true)
    return e
end

-- Categorias de ingrediente (scripts/geladeira_categorias.lua, gerado junto com as receitas).
-- O nome de cada uma é o texto "cat_<id>"; o selo é a imagem de mesmo nome no tema.
local categorias = nil
local function Categorias()
    if categorias == nil then
        categorias = { lista = require "geladeira_categorias", por_id = {} }
        for _, c in ipairs(categorias.lista) do categorias.por_id[c.id] = c end
    end
    return categorias
end

-- "Varal (2 dias)"
local function OndeSimples(r)
    if r.metodo ~= "varal" then return T "filtro_fogueira" end
    return r.dias ~= nil and T("varal_dias", { n = r.dias, dias = Num(r.dias) }) or T "filtro_varal"
end

-- Até 4 crus que dão o mesmo produto; o resto vira "+N"
local function IconesDosCrus(crus)
    local icones = {}
    for i = 1, math.min(#crus, 4) do icones[i] = { prefab = crus[i], n = 0 } end
    return icones, #crus > 4 and "+" .. #crus - 4 or nil
end

---------------------------------------------------------------------------
-- Aba Grimório: todas as receitas do jogo, montada uma vez.
-- scripts/geladeira_receitas.lua é gerado por ferramentas/gerar_receitas_mod.py:
-- para cada prato, um exemplo de combinação e os ingredientes que servem nele.
---------------------------------------------------------------------------
local aba_grimorio = nil
local function AbaGrimorio()
    if aba_grimorio ~= nil then return aba_grimorio end
    local CAT = Categorias().por_id
    local receitas = require("cooking").recipes.portablecookpot
    local aba = { id = "grimorio", itens = {} }
    for nome, d in pairs(require "geladeira_receitas") do
        local r = receitas[nome]
        if r ~= nil then
            -- d.cat[p] = "legume", "meio_legume"...: qualquer item dessa categoria serve no lugar de p.
            -- Itens da mesma categoria viram uma entrada só (cebola + berinjela = "2x Legume").
            local cat = {}
            for p, id in pairs(d.cat or {}) do if CAT[id] then cat[p] = id end end
            local conta, ordem, rep = {}, {}, {}
            for _, p in ipairs(d.exemplo) do
                local k = cat[p] or p
                if conta[k] == nil then ordem[#ordem + 1] = k; rep[k] = p end
                conta[k] = (conta[k] or 0) + 1
            end
            local partes, icones, busca = {}, {}, {}
            for i, k in ipairs(ordem) do
                partes[i] = CAT[k] and T("cat_" .. k) or NomeDoItem(k)
                icones[i] = { prefab = rep[k], n = conta[k], selo = CAT[k] and k or nil }
            end
            for i, p in ipairs(d.usa) do busca[i] = NomeDoItem(p) end
            for _, id in pairs(cat) do busca[#busca + 1] = T("cat_" .. id) end
            aba.itens[#aba.itens + 1] = ComAtributos({
                prefab = nome, nome = NomeDoItem(nome), icones = icones, busca = busca,
                detalhe = table.concat(partes, ", "),              -- só para a busca
                grupo = d.warly and "warly" or "panela", onde = d.warly and T "so_warly" or T "filtro_panela",
            }, r.health, r.hunger, r.sanity)
        end
    end

    -- Fogueira e varal (scripts/geladeira_simples.lua, gerado por ferramentas/gerar_simples_mod.py).
    -- Vários crus podem dar o MESMO produto (todas as sementes -> Sementes tostadas,
    -- tromba de verão/inverno -> Bife de tromba): vira UMA linha por produto+método.
    local por_produto, ordem_simples = {}, {}
    for _, r in ipairs(require "geladeira_simples") do
        local chave = r.metodo .. "|" .. r.produto
        local g = por_produto[chave]
        if g == nil then
            g = { r = r, crus = {} }
            por_produto[chave] = g
            ordem_simples[#ordem_simples + 1] = g
        end
        g.crus[#g.crus + 1] = r.cru
    end
    for _, g in ipairs(ordem_simples) do
        local nomes = {}
        for i, cru in ipairs(g.crus) do nomes[i] = NomeDoItem(cru) end
        local icones, mais = IconesDosCrus(g.crus)
        aba.itens[#aba.itens + 1] = ComAtributos({
            prefab = g.r.produto, nome = NomeDoItem(g.r.produto), grupo = g.r.metodo, onde = OndeSimples(g.r),
            icones = icones, mais = mais, detalhe = table.concat(nomes, ", "), busca = nomes,
        }, g.r.vida, g.r.fome, g.r.sani)
    end
    table.sort(aba.itens, function(a, b)
        if a.nome ~= b.nome then return a.nome < b.nome end
        return a.grupo .. a.prefab < b.grupo .. b.prefab
    end)
    aba_grimorio = aba
    return aba
end

-- Aba Legenda: os selos de categoria e os itens de cada um
local aba_legenda = nil
local function AbaLegenda()
    if aba_legenda ~= nil then return aba_legenda end
    local aba = { id = "legenda", selos = {} }
    local function Selo(id, explica, prefabs)
        local itens, nomes = {}, {}
        for i, p in ipairs(prefabs) do itens[i] = { prefab = p, nome = NomeDoItem(p) } end
        for i = 1, math.min(#itens, 3) do nomes[i] = itens[i].nome end
        aba.selos[#aba.selos + 1] = { selo = id, nome = T("cat_" .. id), explica = explica, itens = itens,
                                      exemplos = table.concat(nomes, ", ") }
    end
    for _, c in ipairs(Categorias().lista) do Selo(c.id, c.valor < 1 and T "selo_meio" or T "selo_inteiro", c.itens) end
    -- Item específico: os itens que aparecem nos exemplos SEM selo (não valem pela categoria)
    local vistos, especificos = {}, {}
    for _, d in pairs(require "geladeira_receitas") do
        for _, p in ipairs(d.exemplo) do
            if not (d.cat and d.cat[p]) and not vistos[p] then
                vistos[p] = true
                especificos[#especificos + 1] = p
            end
        end
    end
    table.sort(especificos, function(a, b) return NomeDoItem(a) < NomeDoItem(b) end)
    Selo("especifico", T "selo_especifico", especificos)
    aba_legenda = aba
    return aba
end

---------------------------------------------------------------------------
-- mostra o resultado (livro ou chat)
---------------------------------------------------------------------------
local GeladeiraPainel = require "widgets/geladeira_painel"

local function TelaAtiva()
    return G.TheFrontEnd:GetActiveScreen()
end

local function MostrarNoChat(d)
    local function Dizer(s) G.ChatHistory:SendCommandResponse(s) end
    local function Secao(titulo, itens, texto)
        Dizer("[" .. titulo .. "]")
        local linha, n = {}, math.min(#itens, MAX_CHAT)
        for i = 1, n do
            linha[#linha + 1] = texto(itens[i])
            if #linha == 4 or i == n then Dizer("  " .. table.concat(linha, ", ")); linha = {} end
        end
        if #itens > MAX_CHAT then Dizer("  " .. T("chat_mais", { n = #itens - MAX_CHAT })) end
    end
    for _, g in ipairs(d.abas[ABA_INGREDIENTES].grupos) do
        Secao(g.nome .. ": " .. g.info, g.itens, function(e) return e.nome .. " x" .. e.n end)
    end
    Secao(T "titulo_cozinha", d.abas[ABA_COZINHA].itens, function(e) return e.nome .. " (" .. e.qtd .. ")" end)
end

-- O painel vive no HUD do jogador (criado em AddClassPostConstruct mais abaixo)
local function Painel()
    local hud = G.ThePlayer ~= nil and G.ThePlayer.HUD or nil
    return hud ~= nil and hud.controls ~= nil and hud.controls.geladeira_painel or nil
end

---------------------------------------------------------------------------
-- Estado que sobrevive quando chegam dados novos
-- destino: para onde vai o prato pronto; grupos_off: filtros desligados
---------------------------------------------------------------------------
local ESTADO = { ordem = nil, filtro = "", destino = "inventario", grupos_off = {} }
local PROXIMO_DESTINO = { inventario = "mao", mao = "chao", chao = "inventario" }

local Area = require "geladeira_area"
local Cozinheiro = require "geladeira_cozinheiro"
local area, cozinheiro = nil, nil       -- criados junto com o HUD do jogador

---------------------------------------------------------------------------
-- Estoque: memória das geladeiras do círculo + personagem e mochila equipada
---------------------------------------------------------------------------
local COMIDAS = require "geladeira_comidas"     -- [prefab] = { vida, fome, sanidade }
local SIMPLES = require "geladeira_simples"     -- fogueira e varal
local por_cru = {}
for _, r in ipairs(SIMPLES) do
    por_cru[r.cru] = por_cru[r.cru] or {}
    table.insert(por_cru[r.cru], r)
end

-- Item do personagem entra só se servir de comida: ingrediente de panela, comida de gente
-- (COMIDAS só tem a dieta humana: pedra, madeira e engrenagem ficam fora) ou algo que se
-- assa na fogueira / seca no varal.
local function ServeDeComida(prefab)
    return COMIDAS[prefab] ~= nil or por_cru[prefab] ~= nil or require("cooking").IsCookingIngredient(prefab)
end

-- estoque[prefab] = quantidade somada; grupos = o mesmo por lugar, na ordem da lista:
-- { lugar = geladeira (nil = personagem), itens = { [prefab] = { n, nome } } }
local function CollectStock()
    area:Varrer()
    local meus = {}
    local function do_personagem(item)
        if item == nil or not ServeDeComida(item.prefab) then return end
        meus[item.prefab] = meus[item.prefab] or { n = 0, nome = item:GetBasicDisplayName() }
        meus[item.prefab].n = meus[item.prefab].n + Area.Quantidade(item)
    end
    area:CadaItemDoPersonagem(do_personagem)
    do_personagem(area.jogador.replica.inventory:GetActiveItem())      -- item segurado no cursor

    local grupos, lidas = {}, 0
    for _, l in ipairs(area.geladeiras) do
        grupos[#grupos + 1] = { lugar = l, itens = l.itens or {} }
        if l.itens ~= nil then lidas = lidas + 1 end
    end
    if next(meus) ~= nil then grupos[#grupos + 1] = { itens = meus } end

    local estoque, names = {}, {}
    for _, g in ipairs(grupos) do
        for prefab, e in pairs(g.itens) do
            estoque[prefab] = (estoque[prefab] or 0) + e.n
            names[prefab] = names[prefab] or e.nome
        end
    end
    local partes = {}
    for prefab, n in pairs(estoque) do partes[#partes + 1] = prefab .. n end
    table.sort(partes)
    local ganchos = area:GanchosLivres()
    partes[#partes + 1] = "ganchos" .. ganchos
    local warly = area.jogador.prefab == "warly"
    if warly then partes[#partes + 1] = "warly" end
    return { estoque = estoque, ganchos = ganchos, assinatura = table.concat(partes, ","), names = names, grupos = grupos, lidas = lidas, total = #area.geladeiras,
             warly = warly }
end

local function AtributosDoPrefab(prefab)
    local c = COMIDAS[prefab]
    if c ~= nil then return c[1], c[2], c[3] end
    local r = require("cooking").recipes.portablecookpot[prefab]      -- prato pronto guardado
    if r ~= nil then return r.health, r.hunger, r.sanity end
end

---------------------------------------------------------------------------
-- Aba Ingredientes: uma seção por geladeira e outra para o que está com você
---------------------------------------------------------------------------
local COR_DO_PERSONAGEM = { 0.42, 0.29, 0.18 }

-- "Varal: 2 ganchos livres"
local function TextoDosGanchos()
    if #area.varais == 0 then return T "sem_varal" end
    for _, l in ipairs(area.varais) do if l.vagas == nil then return T "varal_consulte" end end
    return T("varal_ganchos", { n = cozinheiro:GanchosLivres() })
end

local function AbaIngredientes(s)
    local aba = { id = "ingredientes", grupos = {}, resumo = T("resumo_geladeiras", { n = s.lidas, total = s.total }),
                  ganchos = TextoDosGanchos() }
    for i, g in ipairs(s.grupos) do
        local l = g.lugar
        local itens = {}
        for prefab, e in pairs(g.itens) do itens[#itens + 1] = { prefab = prefab, nome = e.nome, n = e.n } end
        table.sort(itens, function(a, b)
            if a.n ~= b.n then return a.n > b.n end
            if a.nome ~= b.nome then return a.nome < b.nome end
            return a.prefab < b.prefab
        end)
        aba.grupos[i] = { itens = itens, nome = l and l.nome or T "com_voce", cor = l and l.cor or COR_DO_PERSONAGEM,
                          icone = l and "geladeira" or "mochila", lugar = l and l.chave,
                          info = l ~= nil and l.itens == nil and (l.estado == "velha" and T "info_velha" or T "info_nunca")
                              or #itens == 0 and T "info_vazia" or T("info_tipos", { n = #itens }) }
    end
    return aba
end

---------------------------------------------------------------------------
-- Aba Cozinha: panela (regras de verdade do cooking.lua, todas as combinações de 4)
---------------------------------------------------------------------------
-- Mesmos apelidos de cooking.lua (a tabela de lá é local)
local APELIDOS = { cookedsmallmeat = "smallmeat_cooked", cookedmonstermeat = "monstermeat_cooked", cookedmeat = "meat_cooked" }

-- Vale a primeira tag que o item tem (peixe também conta como carne): { tag, inteira, metade }.
-- "ovo" e "laticinio" só separam as versões entre si; na tela são itens específicos.
local GRUPO_DA_TAG = { { "fish", "peixe", "meio_peixe" }, { "egg", "ovo", "ovo" }, { "meat", "carne", "meio_carne" },
                       { "veggie", "legume", "meio_legume" }, { "fruit", "fruta", "meio_fruta" },
                       { "sweetener", "adocante", "adocante" }, { "dairy", "laticinio", "laticinio" } }

local function GrupoDe(prefab)
    local dados = require("cooking").ingredients[APELIDOS[prefab] or prefab]
    for _, s in ipairs(GRUPO_DA_TAG) do
        local valor = dados ~= nil and dados.tags[s[1]]
        if valor then return valor < 1 and s[3] or s[2] end
    end
    return "outros"
end

-- Testar as misturas é a parte cara, e só depende de QUAIS ingredientes há: o último teste fica guardado.
local testado, testado_de = nil, nil

local function AbaPanela(s)
    local cooking = require("cooking")
    -- Warly cozinha no Caldeirão Portátil: regras "portablecookpot" (comuns + exclusivas dele)
    local cozinha = s.warly and "portablecookpot" or "cookpot"
    local aba = { itens = {}, combos = {} }

    -- Tipos que vão na panela: se forem demais, só os mais abundantes
    local tipos = {}
    for prefab in pairs(s.estoque) do
        if cooking.IsCookingIngredient(prefab) then tipos[#tipos + 1] = prefab end
    end
    table.sort(tipos, function(a, b)
        if s.estoque[a] ~= s.estoque[b] then return s.estoque[a] > s.estoque[b] end
        return a < b
    end)
    for i = #tipos, Combinacoes.MAX_TIPOS + 1, -1 do tipos[i] = nil end
    table.sort(tipos)
    local de = cozinha .. "|" .. table.concat(tipos, ",")
    if testado_de ~= de then
        testado = Combinacoes.Testar(tipos, cozinha, function(p) return APELIDOS[p] or p end, GrupoDe, TalvezPausar)
        testado_de = de
    end

    local selos = {}
    for _, e in ipairs(AbaGrimorio().itens) do
        if e.grupo == "panela" or e.grupo == "warly" then selos[e.prefab] = e.icones end
    end
    for dish, t in pairs(testado) do
        local combos = Combinacoes.Filtrar(t.combos, s.estoque)
        TalvezPausar()
        if #combos > 0 then
            aba.combos[dish] = combos
            local usados = {}
            local _, mistura = Combinacoes.Melhor(combos, s.estoque)
            for i, par in ipairs(mistura) do usados[i] = par[1] end
            local r = t.receita
            local panelas, garantido = Combinacoes.Quantas(combos, s.estoque, TalvezPausar)
            aba.itens[#aba.itens + 1] = ComAtributos({
                prefab = dish, nome = NomeDoItem(dish), grupo = "panela",
                -- os mesmos selos do Grimório; o mouse destaca o que VOCÊ tem para ele
                icones = selos[dish], destacar = usados,
                -- quantas panelas dá para fazer (não garantido = só com sorte, empata com outro prato)
                n = panelas, garantido = garantido, qtd = garantido and T("qtd_panela", { n = panelas }) or T("qtd_talvez", { n = panelas }),
            }, r.health, r.hunger, r.sanity)
        end
    end
    return aba
end

---------------------------------------------------------------------------
-- Fogueira e varal (tabela gerada dos prefabs: o cliente não vê cookable / dryable)
---------------------------------------------------------------------------
local function JuntarSimples(s, itens)
    -- Uma linha por produto+método, mesmo que venha de crus diferentes
    -- (ex.: duas sementes diferentes -> Sementes tostadas): soma as quantidades.
    local grupos, ordem = {}, {}
    for prefab, qtd in pairs(s.estoque) do
        for _, r in ipairs(por_cru[prefab] or {}) do
            local chave = r.metodo .. "|" .. r.produto
            local g = grupos[chave]
            if g == nil then
                g = { produto = r.produto, metodo = r.metodo, crus = {}, qtd = 0 }
                grupos[chave] = g
                ordem[#ordem + 1] = g
            end
            g.crus[#g.crus + 1] = prefab
            g.qtd = g.qtd + qtd
        end
    end
    for _, g in ipairs(ordem) do
        table.sort(g.crus)
        local texto = nil
        if g.metodo == "varal" then
            g.qtd = math.min(g.qtd, s.ganchos)
            texto = g.qtd > 0 and T("qtd_varal", { n = g.qtd }) or T "qtd_sem_gancho"
        end
        itens[#itens + 1] = ComAtributos({ prefab = g.produto, nome = NomeDoItem(g.produto), grupo = g.metodo, crus = g.crus,
            icones = IconesDosCrus(g.crus), n = g.qtd, qtd = texto or T("qtd_panela", { n = g.qtd }) },
            AtributosDoPrefab(g.produto))
    end
end

-- Aba Cozinha: panela + fogueira + varal juntos (os filtros só escondem)
local function AbaCozinha(s)
    local aba = AbaPanela(s)
    JuntarSimples(s, aba.itens)
    table.sort(aba.itens, function(a, b)
        if a.nome ~= b.nome then return a.nome < b.nome end
        return a.grupo .. a.prefab < b.grupo .. b.prefab
    end)
    aba.id = "cozinha"
    aba.vazio = next(s.estoque) == nil and T "sem_ingredientes" or T "nada_a_fazer"
    return aba
end

---------------------------------------------------------------------------
-- A fila, como aparece em cima do couro
---------------------------------------------------------------------------
-- Iguais seguidos no mesmo estado viram um só (almôndega, espetinho, almôndega são três), para a
-- ordem ficar certa. Primeiro os que andam, depois os que não deram e, por fim, os que esperam você.
local function FilaDoLivro()
    local andam, falhas, esperam = {}, {}, {}
    local n_espera = 0
    for _, t in ipairs(cozinheiro.fila) do
        local estado = t.espera and "espera" or t.estado
        local lista = estado == "falhou" and falhas or estado == "espera" and esperam or andam
        local g = lista[#lista]
        if g == nil or g.prefab ~= t.prato or g.estado ~= estado or g.motivo ~= t.motivo then
            g = { prefab = t.prato, nome = t.nome, estado = estado, motivo = t.motivo, n = 0 }
            lista[#lista + 1] = g
        end
        local n = t.n ~= nil and t.n - t.feitos or 1       -- fogueira: um pedido vale várias unidades
        g.n = g.n + n
        if estado == "espera" then n_espera = n_espera + n end
        if estado ~= "cozinhando" then g.id = t.id end     -- o que sai no clique; cozinhando não sai
    end
    local ultima = falhas[#falhas]
    for _, l in ipairs({ falhas, esperam }) do
        for _, g in ipairs(l) do andam[#andam + 1] = g end
    end
    for _, g in ipairs(andam) do
        g.detalhe = T("fila_prato", { prato = g.nome, estado = g.motivo or T("sinal_" .. g.estado) })
    end

    local trabalhando = cozinheiro:Trabalhando() and not cozinheiro.pausado
    local parado = cozinheiro.pausado and (cozinheiro:Proximo() ~= nil or #cozinheiro:Cozinhando() > 0 or cozinheiro.consulta_pedida)
    local estado, mensagem = nil, cozinheiro.status ~= "" and cozinheiro.status or T "nada_na_fila"
    if trabalhando then
        estado = cozinheiro.atual == nil and #cozinheiro:Cozinhando() > 0 and "cozinhando" or "preparando"
    elseif parado then estado = "pausado"
    elseif n_espera > 0 then estado, mensagem = "espera", T("pratos_esperando", { n = n_espera })
    elseif ultima ~= nil then estado, mensagem = "falhou", ultima.detalhe
    elseif cozinheiro.pausado then mensagem = T "nada_na_fila" end
    -- Os que esperam podem começar a qualquer hora, mesmo com outros na panela
    local principal = n_espera > 0 and { id = "comecar", icone = "comecar", texto = T "comecar" }
        or parado and { id = "continuar", icone = "comecar", texto = T "continuar" }
        or ultima ~= nil and not trabalhando and { id = "repetir", icone = "repetir", texto = T "tentar_de_novo" } or nil
    return { itens = andam, estado = estado, mensagem = mensagem, principal = principal, pausar = trabalhando,
             limpar = #andam > 0, destino = T("destino_" .. ESTADO.destino) }
end

---------------------------------------------------------------------------
-- Calcula o relatório e entrega ao painel (ou ao chat)
---------------------------------------------------------------------------
local ocupado, de_novo = false, nil
local ultimos_pratos = {}          -- "grupo|prefab" -> linha da aba Cozinha
local ultimos_combos = {}          -- combinações por prato do último cálculo (geladeira_combinacoes.lua)
local ultimo_estoque = nil         -- o estoque usado nele
local ultima_cozinha = nil         -- e a aba Cozinha que saiu

local Pedir

---------------------------------------------------------------------------
-- A página da receita (à direita, na Cozinha): os espaços da panela em volta do prato (1 na
-- fogueira e no varal), a situação e, embaixo, os seus ingredientes por categoria. Todos os que
-- servem para o prato ficam sempre no mesmo lugar; o que não combina com a escolha fica apagado.
---------------------------------------------------------------------------
-- "Colocar na fila" não começa nada; Preparar põe (se falta pôr) e começa.
-- { chave, prato, nome, crus (fogueira e varal), secar (varal), ganchos (livres), combos, espacos, postos = { prefab, ... }, livre = { [prefab] = n },
--   automatico = os espaços vieram do botão Automático, nova = a escolha ainda não foi para a fila, recado,
--   versoes = a lista de versões está aberta }
local seletor = nil
local POR_LINHA = 5                -- ingredientes em cada linha
local MAX_VERSOES = 10             -- a lista de versões mostra só as melhores

-- Seções: as categorias da Legenda, inteira e meia separadas
local SECOES = { "carne", "meio_carne", "peixe", "meio_peixe", "legume", "meio_legume", "fruta", "meio_fruta", "adocante", "especifico" }
local function SecaoDe(prefab)
    local g = GrupoDe(prefab)
    return Categorias().por_id[g] ~= nil and g or "especifico"
end

-- O que sobra para escolher: o estoque de agora menos o que os pratos da fila vão usar
local function AtualizarLivre()
    local s, reservado = CollectStock(), cozinheiro:Reservado()
    local partes = {}
    for p, n in pairs(reservado) do
        s.estoque[p] = (s.estoque[p] or 0) - n
        partes[#partes + 1] = p .. n
    end
    table.sort(partes)
    seletor.livre, seletor.names = s.estoque, s.names
    seletor.livre_e = s.assinatura .. "|" .. table.concat(partes, ",")
    if seletor.secar then                          -- no varal, no máximo um por gancho livre
        seletor.ganchos = cozinheiro:GanchosLivres()
        for _, cru in ipairs(seletor.crus) do
            seletor.livre[cru] = math.min(seletor.livre[cru] or 0, seletor.ganchos)
        end
    end
end

-- Por que não dá para mais um
local function SemMais()
    if not seletor.secar or seletor.ganchos > 0 then return T "sem_mais" end
    return #area.varais == 0 and T "sem_varal" or T "sem_gancho"
end

local function ContarPostos()
    local conta = {}
    for _, p in ipairs(seletor.postos) do conta[p] = (conta[p] or 0) + 1 end
    return conta
end

-- Combinações que contêm o que já foi posto e que ainda cabem no estoque. A página pergunta mais de
-- uma vez: a resposta fica guardada enquanto a escolha e o estoque forem os mesmos.
local function CombosDaEscolha()
    local de = seletor.livre_e .. "|" .. table.concat(seletor.postos, ",")
    if seletor.servem_de ~= de then
        seletor.servem, seletor.servem_de = Combinacoes.Filtrar(seletor.combos, seletor.livre, ContarPostos()), de
    end
    return seletor.servem
end

-- Preenche os espaços: a combinação de maior chance e, entre elas, a que gasta o que mais sobra
local function Preencher()
    seletor.postos = {}
    local _, mistura = Combinacoes.Melhor(CombosDaEscolha(), seletor.livre)
    for _, par in ipairs(mistura or {}) do
        for _ = 1, par[2] do table.insert(seletor.postos, par[1]) end
    end
end

-- O estoque mudou ou o prato foi para a fila: a escolha ainda cabe? Senão esvazia (ou, no Automático,
-- escolhe outra). Devolve false se mudou.
local function ConferirEscolha()
    AtualizarLivre()
    if #seletor.postos == 0 or #CombosDaEscolha() > 0 then return true end
    seletor.postos = {}
    if seletor.automatico then Preencher() end
    return false
end

-- "50%: pode sair Espetinho"
local function TextoDaChance(c)
    local rivais = {}
    for id in string.gmatch(c.rv, "[^,]+") do rivais[#rivais + 1] = NomeDoItem(id) end
    return T("pode_sair", { pct = math.floor(c.c * 100 + 0.5), pratos = table.concat(rivais, ", ") })
end

-- As melhores versões que dá para fazer, da mais garantida para a menos (a principal vem antes das de
-- mesma chance). Uma versão = quantos de cada CATEGORIA (2x Carne + 2x Legume), com qualquer item delas;
-- c = a combinação dela que mais vale a pena, it = os itens. Só é calculado com a lista aberta.
-- Devolve lista, quantas existem ao todo.
local function Versoes()
    if seletor.lista_de == seletor.livre_e then return seletor.lista, seletor.lista_total end    -- o estoque é o mesmo
    -- Item que o prato exige (a berinjela da Berinjela Recheada) não vira categoria: tem ícone próprio
    -- na receita principal e está, cru ou assado, em todas as combinações.
    local function Cru(p) return (string.gsub(p, "_cooked$", "")) end
    local exigido = {}
    for _, ic in ipairs(seletor.icones or {}) do
        if ic.selo == nil then exigido[Cru(ic.prefab)] = true end
    end
    for p in pairs(exigido) do
        for _, c in ipairs(seletor.combos) do
            local tem = false
            -- (os itens de um grupo são trocáveis: se um é exigido, todos ali são ele, cru ou assado)
            for _, g in ipairs(c.cl) do if Cru(g.itens[1]) == p then tem = true; break end end
            if not tem then exigido[p] = nil; break end
        end
    end
    local function Id(p) return exigido[Cru(p)] and Cru(p) or GrupoDe(p) end     -- a categoria (ou o próprio item, se exigido)
    local function Chave(conta)                    -- { carne = 2, ... } -> "carne:2;legume:2", sem depender da ordem
        local partes = {}
        for id, n in pairs(conta) do partes[#partes + 1] = id .. ":" .. n end
        table.sort(partes)
        return table.concat(partes, ";")
    end
    -- São centenas de combinações: em vez de montar um texto para cada, cada categoria vale uma potência de 5
    -- (cabem no máximo 4 de cada) e a soma identifica a versão.
    local id_de, peso_do_id, proximo = {}, {}, 1       -- id_de[itens do grupo] = a categoria deles
    local function IdDoGrupo(itens)
        local id = id_de[itens]
        if id == nil then
            id = Id(itens[1])
            id_de[itens] = id
            if peso_do_id[id] == nil then peso_do_id[id] = proximo; proximo = proximo * 5 end
        end
        return id
    end
    local versoes, lista = {}, {}
    local servem = Combinacoes.Filtrar(seletor.combos, seletor.livre)
    local rende = Combinacoes.Vezes(servem, seletor.livre)
    for _, c in ipairs(servem) do
        local vezes = rende[c]
        local soma = 0
        for _, g in ipairs(c.cl) do soma = soma + g.n * peso_do_id[IdDoGrupo(g.itens)] end
        local v = versoes[soma]
        if v == nil then
            local conta = {}
            for _, g in ipairs(c.cl) do conta[IdDoGrupo(g.itens)] = (conta[IdDoGrupo(g.itens)] or 0) + g.n end
            v = { chave = Chave(conta), conta = conta, c = c, vezes = vezes }
            versoes[soma] = v
            lista[#lista + 1] = v
        elseif c.c > v.c.c + 0.001 or (c.c > v.c.c - 0.001 and vezes > v.vezes) then
            v.c, v.vezes = c, vezes
        end
    end
    local principal = {}
    for _, ic in ipairs(seletor.icones or {}) do
        principal[Id(ic.prefab)] = (principal[Id(ic.prefab)] or 0) + ic.n
    end
    principal = Chave(principal)
    table.sort(lista, function(a, b)
        if math.abs(a.c.c - b.c.c) > 0.001 then return a.c.c > b.c.c end
        if (a.chave == principal) ~= (b.chave == principal) then return a.chave == principal end
        if a.vezes ~= b.vezes then return a.vezes > b.vezes end
        return a.chave < b.chave
    end)
    local total = #lista
    for i = total, MAX_VERSOES + 1, -1 do
        -- a receita principal sempre aparece, mesmo que outras sejam mais garantidas
        if lista[i].chave == principal then lista[MAX_VERSOES] = lista[i] end
        lista[i] = nil
    end
    for _, v in ipairs(lista) do
        v.principal = v.chave == principal
        v.icones, v.usar, v.nomes, v.destacar = {}, {}, {}, {}
        local feito = {}
        v.it = Combinacoes.Montar(v.c, seletor.livre, nil, true)
        for _, par in ipairs(v.it) do
            local p, id = par[1], Id(par[1])
            v.nomes[#v.nomes + 1] = par[2] .. "x " .. (seletor.names[p] or NomeDoItem(p))
            v.destacar[#v.destacar + 1] = p
            for _ = 1, par[2] do v.usar[#v.usar + 1] = p end
            if Categorias().por_id[id] == nil then     -- sem selo na Legenda (ovo, gelo...): o próprio item
                v.icones[#v.icones + 1] = { prefab = p, n = par[2] }
            elseif not feito[id] then
                feito[id] = true
                v.icones[#v.icones + 1] = { prefab = p, n = v.conta[id], selo = id }
            end
        end
        v.nomes = table.concat(v.nomes, ", ")
    end
    seletor.lista, seletor.lista_total, seletor.lista_de = lista, total, seletor.livre_e
    return lista, total
end

local AtualizarSeletor

local function LinhasDasVersoes()
    local conta, linhas = ContarPostos(), {}
    for i, v in ipairs(Versoes()) do
        local atual = #seletor.postos == seletor.espacos
        for _, par in ipairs(v.it) do atual = atual and conta[par[1]] == par[2] end
        local marcas = {}
        if atual then marcas[#marcas + 1] = T "versao_atual" end
        if v.principal then marcas[#marcas + 1] = T "versao_principal" end
        if v.c.c < 0.999 then marcas[#marcas + 1] = TextoDaChance(v.c) end
        linhas[i] = {
            icones = v.icones, usar = v.usar, nomes = v.nomes, destacar = v.destacar, vezes = "x" .. v.vezes,
            marca = table.concat(marcas, ", "), atual = atual, principal = v.principal, chance = v.c.c,
            ao_apertar = function()
                seletor.postos = {}
                for k, p in ipairs(v.usar) do seletor.postos[k] = p end
                seletor.versoes, seletor.automatico, seletor.nova, seletor.recado = false, false, true, nil
                AtualizarSeletor()
            end,
        }
    end
    return linhas
end

local function LinhasDosIngredientes()
    local conta, cheio = ContarPostos(), #seletor.postos == seletor.espacos
    -- chance[p] = a melhor chance do prato se p entrar agora
    local chance, servem = {}, CombosDaEscolha()
    for _, c in ipairs(servem) do
        for _, g in ipairs(c.cl) do
            local ja = 0
            for _, p in ipairs(g.itens) do ja = ja + (conta[p] or 0) end
            if ja < g.n then
                for _, p in ipairs(g.itens) do if c.c > (chance[p] or 0) then chance[p] = c.c end end
            end
        end
    end
    if seletor.existe == nil then                  -- todos os que servem para o prato
        seletor.existe = {}
        for _, c in ipairs(seletor.combos) do
            for _, g in ipairs(c.cl) do
                for _, p in ipairs(g.itens) do seletor.existe[p] = true end
            end
        end
    end
    local por_secao = {}
    for p in pairs(seletor.existe) do
        local secao = SecaoDe(p)
        local resta = math.max(0, (seletor.livre[p] or 0) - (conta[p] or 0))
        local e = { prefab = p, nome = seletor.names[p] or NomeDoItem(p), qtd = resta, na_panela = conta[p] ~= nil }
        if cheio then e.aviso = T("aviso_cheio", { n = seletor.espacos })
        elseif resta <= 0 then e.aviso = seletor.secar and seletor.ganchos == 0 and T "aviso_sem_gancho" or T "aviso_acabou"
        elseif #servem == 0 then e.aviso = T "aviso_nao_basta"
        elseif chance[p] == nil then e.aviso = T "aviso_nao_combina"
        else
            e.aviso = chance[p] < 0.999 and T "aviso_outro_prato" or nil
            e.ao_apertar = function()
                table.insert(seletor.postos, p)
                seletor.automatico, seletor.nova, seletor.recado = false, true, nil
                AtualizarSeletor()
            end
        end
        por_secao[secao] = por_secao[secao] or {}
        table.insert(por_secao[secao], e)
    end
    local linhas = {}
    for _, secao in ipairs(SECOES) do
        local lista = por_secao[secao] or {}
        table.sort(lista, function(a, b)
            if a.nome ~= b.nome then return a.nome < b.nome end
            return a.prefab < b.prefab
        end)
        for j, e in ipairs(lista) do
            local col = (j - 1) % POR_LINHA + 1
            if col == 1 then                               -- o nome da categoria só na 1ª linha dela
                linhas[#linhas + 1] = { nome = j == 1 and T("cat_" .. secao) or "", selo = j == 1 and secao or nil, ingredientes = {} }
            end
            linhas[#linhas].ingredientes[col] = e
        end
    end
    return linhas
end

-- Tudo o que a página da receita mostra
local function Ficha()
    local n, falta = #seletor.postos, seletor.espacos - #seletor.postos
    local detalhe, chance = nil, ""
    local servem = CombosDaEscolha()
    if falta == 0 then chance = servem[1].c >= 0.999 and T "garantida" or T("chance", { pct = math.floor(servem[1].c * 100 + 0.5) }) end
    if seletor.recado ~= nil then detalhe = seletor.recado
    elseif falta == 0 then
        detalhe = servem[1].c < 0.999 and TextoDaChance(servem[1]) or seletor.secar and T("ganchos_livres", { n = seletor.ganchos }) or T "pronto"
    elseif seletor.secar then
        detalhe = seletor.ganchos == 0 and SemMais() or T "escolha_secar"
    elseif seletor.espacos == 1 then detalhe = T "escolha_assar"
    else detalhe = T("escolha_ingredientes", { i = n, total = seletor.espacos }) end
    -- quantas vezes dá para fazer com o que já está nos espaços (faltando algum, no melhor caso)
    local vezes = nil
    if n > 0 then
        vezes = 0
        for _, v in pairs(Combinacoes.Vezes(servem, seletor.livre, ContarPostos())) do vezes = math.max(vezes, v) end
    end
    local prato = seletor.linha
    local da_panela = seletor.crus == nil
    local linhas = seletor.versoes and LinhasDasVersoes() or LinhasDosIngredientes()
    return { prefab = seletor.prato, nome = seletor.nome, grupo = prato.grupo, vida = prato.vida, fome = prato.fome, sani = prato.sani,
             espacos = seletor.espacos, postos = seletor.postos, receita = seletor.icones, vezes = vezes, completa = falta == 0,
             chance = chance, detalhe = detalhe, tem_versoes = da_panela, versoes = seletor.versoes,
             colocar = falta == 0 and T "colocar" or T("faltam", { n = falta }),
             preparar = seletor.secar and T "secar" or da_panela and T "preparar" or T "assar",
             linhas = linhas, n_versoes = seletor.versoes and seletor.lista_total or nil }
end

function AtualizarSeletor(ir)
    ConferirEscolha()
    local livro = Painel().conteudo
    livro:AtualizarFicha(Ficha(), ir)
    livro:AtualizarFila(FilaDoLivro())
end

local function ChaveDoPrato(e) return (e.grupo == "warly" and "panela" or e.grupo) .. "|" .. e.prefab end

-- Prepara a página da receita com os dados de agora. false = não dá mais para fazer.
local function CarregarReceita()
    local prato = ultimos_pratos[seletor.chave]
    if prato == nil then seletor = nil; return false end
    seletor.linha, seletor.crus, seletor.icones, seletor.secar = prato, prato.crus, prato.icones, prato.grupo == "varal" or nil
    if prato.crus ~= nil then
        seletor.espacos, seletor.combos = 1, { { c = 1, rv = "", cl = { { itens = prato.crus, n = 1 } } } }
    else
        seletor.espacos, seletor.combos = 4, ultimos_combos[prato.prefab]
    end
    seletor.lista_de, seletor.servem_de, seletor.existe = nil, nil, nil
    return true
end

local function AbrirReceita(e, ir)
    local chave = ChaveDoPrato(e)
    if seletor ~= nil and seletor.chave == chave then       -- já aberta: não perde a escolha
        if ir then AtualizarSeletor(ir) end
        return
    end
    seletor = { chave = chave, prato = e.prefab, nome = e.nome, postos = {}, versoes = false }
    if not CarregarReceita() then return end
    AtualizarLivre()
    -- um cru só (carne -> carne assada): não há o que escolher
    if seletor.crus ~= nil and #seletor.crus == 1 then
        Preencher()
        seletor.nova = #seletor.postos > 0
    end
    AtualizarSeletor(ir)
end

-- "6 versões": abre ou fecha a lista
local function AlternarVersoes()
    if seletor == nil or seletor.crus ~= nil then return end
    seletor.versoes = not seletor.versoes
    AtualizarSeletor()
end

-- Clique num espaço: tira o que está nele
local function TirarDoEspaco(i)
    if seletor == nil or seletor.postos[i] == nil then return end
    table.remove(seletor.postos, i)
    seletor.automatico, seletor.nova, seletor.recado = false, true, nil
    AtualizarSeletor()
end

-- Põe a escolha na fila, sem começar. Escolhida à mão, só serve ela; vinda do Automático, o
-- cozinheiro pode trocar de combinação se faltar algo no caminho.
local function Enfileirar()
    local t, ok = seletor, nil
    if t.crus ~= nil then
        ok = cozinheiro:Assar(t.prato, t.nome, { t.postos[1] }, ESTADO.destino, true, t.secar)
    else
        local certa, mistura = CombosDaEscolha()[1], {}
        for p, n in pairs(ContarPostos()) do mistura[#mistura + 1] = { p, n } end
        ok = cozinheiro:Adicionar(t.prato, t.nome, { c = certa.c, it = mistura }, ESTADO.destino, t.automatico and t.combos or nil, true)
    end
    if ok then t.nova = false else t.recado = T "coz_fila_cheia" end
    return ok
end

-- "Na fila: 2. Clique de novo para mais um."
local function RecadoDaFila()
    local n = cozinheiro:QuantosNaFila(seletor.prato, seletor.crus ~= nil)
    local igual = ConferirEscolha()
    seletor.recado = T("na_fila", { n = n }) .. " " .. (igual and T "mais_um"
        or #seletor.postos > 0 and T "mais_um_outros"
        or #CombosDaEscolha() > 0 and T "mais_um_escolha"
        or SemMais())
end

-- Os espaços continuam cheios: clicar de novo põe mais um igual
local function ColocarNaFila()
    if not ConferirEscolha() or #seletor.postos < seletor.espacos then return AtualizarSeletor() end
    if Enfileirar() then RecadoDaFila() end
    AtualizarSeletor()
end

local function Automatico()
    AtualizarLivre()
    Preencher()
    seletor.versoes, seletor.automatico, seletor.nova = false, true, #seletor.postos > 0
    seletor.recado = not seletor.nova and SemMais() or nil
    AtualizarSeletor()
end

-- Começa a fila. A escolha completa entra junto, a menos que já tenha sido colocada nela.
local function PrepararFila()
    if not ConferirEscolha() then return AtualizarSeletor() end
    if #seletor.postos == seletor.espacos and (seletor.nova or not cozinheiro:TemEspera()) then
        if not Enfileirar() then return AtualizarSeletor() end
        RecadoDaFila()
    end
    if cozinheiro:TemEspera() then cozinheiro:Iniciar() end
    AtualizarSeletor()
end

-- Mexeram na fila: o que estava reservado voltou, então a página da receita também muda
local function FilaMudou()
    if seletor ~= nil then
        seletor.recado = nil                       -- "Na fila: 2" não vale mais
        return AtualizarSeletor()
    end
    Painel().conteudo:AtualizarFila(FilaDoLivro())
end

local function TirarDaFila(id)
    cozinheiro:TirarUm(id)
    FilaMudou()
end

local ACOES = {
    consultar  = function() cozinheiro:Consultar() end,
    destino    = function() ESTADO.destino = PROXIMO_DESTINO[ESTADO.destino]; FilaMudou() end,
    comecar    = function() cozinheiro:Iniciar(); FilaMudou() end,
    continuar  = function() cozinheiro:Continuar(); FilaMudou() end,
    repetir    = function() cozinheiro:TentarDeNovo(); FilaMudou() end,
    pausar     = function() cozinheiro:Pausar(); FilaMudou() end,
    limpar     = function() cozinheiro:Limpar(); FilaMudou() end,
    -- da página da receita
    colocar    = function() if seletor ~= nil then ColocarNaFila() end end,
    automatico = function() if seletor ~= nil then Automatico() end end,
    preparar   = function() if seletor ~= nil then PrepararFila() end end,
}

-- O que se sabe de um item da despensa: { nome, selo, categoria, vida, fome, sani, onde }
local function Verbete(s, prefab)
    local total, lugares, nome = 0, {}, nil
    for _, g in ipairs(s.grupos) do
        local e = g.itens[prefab]
        if e ~= nil then
            total, nome = total + e.n, nome or e.nome
            lugares[#lugares + 1] = g.lugar and T("verbete_lugar", { n = e.n, lugar = g.lugar.nome }) or T("verbete_voce", { n = e.n })
        end
    end
    if total == 0 then return nil end
    local vai = require("cooking").IsCookingIngredient(prefab)
    local ultimo = #lugares > 1 and table.remove(lugares) or nil
    return ComAtributos({ nome = nome, selo = vai and SecaoDe(prefab) or nil,
        categoria = vai and T("cat_" .. SecaoDe(prefab)) or T "fora_da_panela",
        onde = T("verbete_onde", { total = total, lugares = table.concat(lugares, ", ") .. (ultimo and T "lista_e" .. ultimo or "") }) },
        AtributosDoPrefab(prefab))
end

local personagem_dos_filtros = nil
local function Mostrar(d, s)
    if MOSTRAR_EM == "chat" then return MostrarNoChat(d) end   -- as outras abas são grandes demais para o chat
    d.abas[ABA_GRIMORIO], d.abas[4] = AbaGrimorio(), AbaLegenda()
    -- Filtro Warly do Grimório: começa ligado se o personagem é o Warly, desligado se não é
    if personagem_dos_filtros ~= area.jogador.prefab then
        personagem_dos_filtros = area.jogador.prefab
        ESTADO.grupos_off.warly = (not s.warly) or nil
    end
    d.estado = ESTADO
    d.ao_destacar = function(prefabs, lugar)
        if prefabs == nil and lugar == nil then return area:Focar(nil) end
        local chaves = {}
        if lugar ~= nil then chaves[lugar] = true end
        for _, p in ipairs(prefabs or {}) do
            for _, l in ipairs(area.geladeiras) do
                if l.itens ~= nil and l.itens[p] ~= nil then chaves[l.chave] = true end
            end
        end
        area:Focar(chaves)
    end
    d.ao_apertar_botao = function(id) ACOES[id]() end
    d.ao_abrir = AbrirReceita
    d.ao_tirar = TirarDoEspaco
    d.ao_abrir_versoes = AlternarVersoes
    d.ao_tirar_da_fila = TirarDaFila
    d.consultando = function() return cozinheiro.consulta_pedida == true end
    d.verbete = function(prefab) return Verbete(CollectStock(), prefab) end
    -- Grimório: quanto dá para fazer desta receita agora
    d.quanto_tem = function(e)
        local prato = ultimos_pratos[ChaveDoPrato(e)]
        if prato == nil then return T "nao_tem", false end
        return prato.qtd, true
    end
    d.ao_preparar_esta = function(e)
        local prato = ultimos_pratos[ChaveDoPrato(e)]
        if prato == nil then return end
        ESTADO.grupos_off[prato.grupo] = nil                    -- a lista tem de mostrar a receita
        Painel().conteudo:MostrarAba(ABA_COZINHA)
        AbrirReceita(prato, true)
    end
    d.fila = FilaDoLivro()
    if seletor ~= nil and CarregarReceita() then                -- continua escolhendo
        ConferirEscolha()
        d.ficha = Ficha()
    end
    local painel = Painel()
    if painel == nil then return MostrarNoChat(d) end
    if painel.conteudo ~= nil then d.abrir = painel.conteudo.aba_indice end     -- pode ter trocado de aba enquanto calculava
    painel:MostrarDados(d)
end

function Pedir(aba)
    if area == nil then return end
    if ocupado then de_novo = aba or 1; return end      -- já calculando: refaz quando terminar
    local painel = Painel()
    -- Mesmo estoque do último cálculo (abriu o livro de novo): a Cozinha não mudou
    if ultimo_estoque ~= nil then
        local s = CollectStock()
        if s.assinatura == ultimo_estoque.assinatura then
            return Mostrar({ abrir = aba or 1, abas = { AbaIngredientes(s), ultima_cozinha } }, s)
        end
    end
    ocupado = true
    if painel ~= nil and painel.conteudo == nil then    -- primeira vez: o livro abre já, e a Cozinha vem depois
        local s = CollectStock()
        Mostrar({ abrir = aba or 1, abas = { AbaIngredientes(s), { id = "cozinha", itens = {}, vazio = "" } } }, s)
        if painel.conteudo ~= nil then painel.conteudo:AvisarCarregando() end
    end
    -- Thread: a panela pode testar milhares de combinações, então divide entre frames
    G.StartThread(function()
        ComecarFrame()
        local s = CollectStock()
        local d = { abrir = aba or 1, abas = { AbaIngredientes(s), AbaCozinha(s) } }
        ocupado = false
        if not area.jogador:IsValid() then return end
        if de_novo ~= nil then
            local proxima = de_novo
            de_novo = nil
            return Pedir(proxima)
        end
        ultima_cozinha, ultimo_estoque, ultimos_pratos = d.abas[ABA_COZINHA], s, {}
        ultimos_combos = ultima_cozinha.combos
        for _, e in ipairs(d.abas[ABA_COZINHA].itens) do ultimos_pratos[ChaveDoPrato(e)] = e end
        Mostrar(d, s)
    end, "ratatouille")
end

---------------------------------------------------------------------------
-- Liga a área e o cozinheiro ao jogador
---------------------------------------------------------------------------
-- Resumos, para só redesenhar quando algo mudou
local function AssinaturaDosGrupos(aba)
    local partes = { aba.resumo, aba.ganchos }
    for _, g in ipairs(aba.grupos) do
        partes[#partes + 1] = g.nome .. "|" .. g.info
        for _, e in ipairs(g.itens) do partes[#partes + 1] = e.prefab .. e.n end
    end
    return table.concat(partes, "\n")
end
local function AssinaturaDaFila(f)
    local partes = { f.destino, f.mensagem, tostring(f.estado), tostring(f.pausar), f.principal and f.principal.id or "" }
    for _, e in ipairs(f.itens) do partes[#partes + 1] = e.detalhe .. "|" .. e.n .. "|" .. tostring(e.id) end
    return table.concat(partes, "\n")
end

local function IniciarCozinha(jogador)
    if area ~= nil and area.jogador == jogador then return end      -- HUD recriado, mesmo jogador
    local assinatura, assinatura_itens, estoque_visto, consultava = nil, nil, nil, nil
    ocupado, de_novo, seletor = false, nil, nil
    ultimos_pratos, ultimos_combos, ultimo_estoque = {}, {}, nil
    area = Area(jogador, { raio = ALCANCE, incluir_sal = INCLUDE_SALTBOX })
    cozinheiro = Cozinheiro(jogador, area)
    -- Mantém o livro em dia: o que mudou no círculo, a fila e o estoque
    jogador:DoPeriodicTask(0.5, function()
        local painel = Painel()
        local aberto = painel ~= nil and painel:EstaAberto()
        area:Mostrar(aberto or cozinheiro:Trabalhando())
        if painel == nil then return end
        local conteudo = painel.conteudo
        -- A fila: na barra do livro ou, com ele fechado, no balão do gatilho
        local fila = FilaDoLivro()
        local nova = AssinaturaDaFila(fila)
        if nova ~= assinatura then
            assinatura = nova
            painel:AtualizarGatilho(fila)
            if conteudo ~= nil then conteudo:AtualizarFila(fila) end
        end
        if not aberto or conteudo == nil then return end
        area:Varrer()
        -- Ingredientes é barato: refaz sempre que algo muda (inclusive o que você pega no chão)
        if conteudo.aba_indice == ABA_INGREDIENTES then
            local aba = AbaIngredientes(CollectStock())
            local agora = AssinaturaDosGrupos(aba)
            if agora ~= assinatura_itens or consultava ~= cozinheiro.consulta_pedida then
                assinatura_itens, consultava = agora, cozinheiro.consulta_pedida
                conteudo:AtualizarAba(ABA_INGREDIENTES, aba)
            end
        end
        -- Cozinha testa milhares de combinações: só quando o estoque é outro, parou de mudar
        -- e o personagem não está no meio de um preparo (que mexe nele o tempo todo)
        local precisa = conteudo.aba_indice == ABA_COZINHA or conteudo.aba_indice == ABA_GRIMORIO
        if precisa and not ocupado and cozinheiro.atual == nil then
            local agora = CollectStock().assinatura
            local parou = agora == estoque_visto
            estoque_visto = agora
            if parou and (ultimo_estoque == nil or agora ~= ultimo_estoque.assinatura) then
                conteudo:AvisarCarregando()
                Pedir(conteudo.aba_indice)
            end
        end
    end)
end

---------------------------------------------------------------------------
-- O livro no HUD (como o menu de craft, mas na borda direita)
---------------------------------------------------------------------------
AddClassPostConstruct("widgets/controls", function(controls)
    -- Só agora: uma tradução instalada como mod já trocou os nomes do jogo, e é por eles que
    -- o "automático" reconhece o idioma
    Textos.Usar(GetModConfigData("idioma") or "auto")
    IniciarCozinha(controls.owner)
    if MOSTRAR_EM == "chat" then return end
    if LETRA_DO_TEMA then Tema.CarregarLetra() end
    -- livro na borda direita; o gatilho arrastável no canto inferior direito (acima do mapa)
    controls.geladeira_painel = controls.right_root:AddChild(GeladeiraPainel({
        pedir = Pedir, raiz_gatilho = controls.bottomright_root }))
end)

---------------------------------------------------------------------------
-- rodinha do mouse em cima do painel rola a lista, não dá zoom na câmera.
-- O jogo só faz essa exceção para o menu de craft (PlayerController:DoCameraControl
-- checa controls.craftingmenu.focus). Para o nosso painel: enquanto o mouse está
-- sobre ele (o foco sobe até o painel), dizemos que "acabou de dar zoom", e o jogo
-- espera ZOOM_REPEAT (0,1 s) para o próximo. A rotação da câmera não é afetada.
---------------------------------------------------------------------------
AddComponentPostInit("playercontroller", function(self)
    local DoCameraControl_original = self.DoCameraControl
    self.DoCameraControl = function(pc, ...)
        local painel = Painel()
        if painel ~= nil and painel:EstaAberto() and painel.focus then
            pc.lastzoomtime = G.GetStaticTime()
        end
        return DoCameraControl_original(pc, ...)
    end
end)

---------------------------------------------------------------------------
-- teclas. Fechado: abre na aba da tecla. Aberto na mesma aba: fecha.
-- Aberto em outra aba: só troca de aba (sem recalcular).
---------------------------------------------------------------------------
local function BindKey(key, rpc_name)
    G.TheInput:AddKeyUpHandler(key, function()
        if G.ThePlayer == nil then return end
        if G.TheFrontEnd.forceProcessText then return end   -- digitando na busca (ou no chat)
        local tela = TelaAtiva()
        if not (tela and tela.name == "HUD") then return end -- mapa, menu de pausa etc.
        local painel = Painel()
        if painel ~= nil then
            painel:Alternar(ABA_DA_TECLA[rpc_name])
        else
            Pedir(ABA_DA_TECLA[rpc_name])                    -- modo chat
        end
    end)
end

BindKey(KEY, "listar")
if KEY_RECEITAS ~= KEY then
    BindKey(KEY_RECEITAS, "receitas")
end
