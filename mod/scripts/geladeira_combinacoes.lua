-- O que dá para fazer na panela com um conjunto de ingredientes, em formato compacto.
--
-- As regras são as do jogo: testamos TODAS as misturas de 4 com GetCandidateRecipes (cooking.lua). São até
-- 17.550, e a maioria só troca um ingrediente por outro que dá no mesmo. Por isso, em cada prato, os itens
-- que podem ser trocados entre si sem mudar nenhum resultado viram um GRUPO, e guardamos só as
-- combinações de grupos. Quem é trocável sai dos próprios resultados, não de uma lista: receita nova do
-- jogo ou de outro mod funciona sozinha.
--
--   combinação = { c = chance, rv = "prato1,prato2" (com quem empata), cl = { { itens = { prefab, ... }, n = 2 }, ... } }
--   mistura    = { { prefab, n }, ... }  (uma combinação com os itens já escolhidos)
--
-- Nada aqui depende da QUANTIDADE que você tem, só dos tipos: comer uma cenoura não refaz o teste.
local Combinacoes = {}

Combinacoes.MAX_TIPOS = 24

-- Cada tipo vale um número, e a soma dos 4 identifica a mistura em qualquer ordem. Assim, trocar p por q é só
-- "soma - p + q". (teste_mod.lua confere que nenhuma soma se repete.)
local PESO = {}
do
    local v = 1
    for i = 1, Combinacoes.MAX_TIPOS do
        v = v * 48271 % 2147483647
        PESO[i] = v
    end
end
Combinacoes.PESO = PESO

-- Testa todas as misturas de 4. tipos = prefabs (até MAX_TIPOS); cozinha = "cookpot" ou "portablecookpot";
-- nome_de(prefab) = o nome dele em cooking.lua; categoria_de(prefab): só junta itens da mesma categoria;
-- pausar() é chamada dentro dos laços, para dividir o trabalho entre frames.
-- Devolve { [prato] = { receita, combos } }.
function Combinacoes.Testar(tipos, cozinha, nome_de, categoria_de, pausar)
    local ingredientes = require("cooking").ingredients
    local n = #tipos
    local nomes, tags_de = {}, {}
    for i, p in ipairs(tipos) do
        nomes[i] = nome_de(p)
        tags_de[i] = {}
        for tag, v in pairs(ingredientes[nomes[i]].tags) do table.insert(tags_de[i], { tag, v }) end
    end

    -- resultado = a lista de pratos que empatam nessa mistura; o mesmo empate é sempre a mesma tabela
    local resultados, pratos = {}, {}
    local function Resultado(grupo)
        if #grupo == 1 and resultados[grupo[1].name] ~= nil then return resultados[grupo[1].name] end
        table.sort(grupo, function(a, b) return a.name < b.name end)
        local partes, total = {}, 0
        for i, r in ipairs(grupo) do partes[i] = r.name; total = total + (r.weight or 1) end
        local chave = table.concat(partes, ",")
        local res = resultados[chave]
        if res == nil then
            res = {}
            for i, r in ipairs(grupo) do
                local rivais = {}
                for _, o in ipairs(grupo) do if o ~= r then rivais[#rivais + 1] = o.name end end
                res[i] = { receita = r, c = (r.weight or 1) / total, rv = table.concat(rivais, ",") }
            end
            resultados[chave] = res
        end
        return res
    end

    local function Avaliar(a, b, c, d)
        local names, tags = {}, {}
        for k = 1, 4 do
            local i = k == 1 and a or k == 2 and b or k == 3 and c or d
            names[nomes[i]] = (names[nomes[i]] or 0) + 1
            for _, t in ipairs(tags_de[i]) do tags[t[1]] = (tags[t[1]] or 0) + t[2] end
        end
        -- só as receitas de maior prioridade que passam
        local res = Resultado(GetCandidateRecipes(cozinha, { names = names, tags = tags }))
        local soma = PESO[a] + PESO[b] + PESO[c] + PESO[d]
        for _, r in ipairs(res) do
            local nome = r.receita.name
            if nome ~= "wetgoop" then
                local prato = pratos[nome]
                if prato == nil then
                    prato = { receita = r.receita, deu = {}, com = {}, misturas = {} }
                    for i = 1, n do prato.com[i] = {} end
                    pratos[nome] = prato
                end
                prato.deu[soma] = res                                  -- o que sai de cada mistura
                table.insert(prato.com[a], soma)                       -- as misturas que levam cada item
                if b ~= a then table.insert(prato.com[b], soma) end
                if c ~= b then table.insert(prato.com[c], soma) end
                if d ~= c then table.insert(prato.com[d], soma) end
                table.insert(prato.misturas, ((a * 32 + b) * 32 + c) * 32 + d)
            end
        end
        pausar()
    end
    for a = 1, n do for b = a, n do for c = b, n do for d = c, n do Avaliar(a, b, c, d) end end end end

    -- p e q são trocáveis num prato se toda mistura com p dá o mesmo resultado com q no lugar
    local function Trocaveis(prato, p, q)
        local com_p, deu, muda = prato.com[p], prato.deu, PESO[q] - PESO[p]
        if #com_p ~= #prato.com[q] then return false end
        for _, soma in ipairs(com_p) do
            if deu[soma + muda] ~= deu[soma] then return false end
        end
        return true
    end

    local saida = {}
    for nome, prato in pairs(pratos) do
        local grupos, grupo_do = {}, {}                                -- grupo_do[i] = o grupo, se i é o 1º dele
        for i = 1, n do
            if #prato.com[i] > 0 then
                local achou = nil
                for _, g in ipairs(grupos) do
                    if g.categoria == categoria_de(tipos[i]) and Trocaveis(prato, g.primeiro, i) then achou = g; break end
                    pausar()
                end
                if achou == nil then
                    achou = { primeiro = i, categoria = categoria_de(tipos[i]), itens = {} }
                    grupos[#grupos + 1], grupo_do[i] = achou, achou
                end
                table.insert(achou.itens, tipos[i])
            end
        end
        -- cada combinação de grupos aparece uma vez só com o 1º item de cada um
        local combos = {}
        for _, m in ipairs(prato.misturas) do
            local d = m % 32; m = (m - d) / 32
            local c = m % 32; m = (m - c) / 32
            local b = m % 32
            local a = (m - b) / 32
            if grupo_do[a] and grupo_do[b] and grupo_do[c] and grupo_do[d] then
                local cl = { { itens = grupo_do[a].itens, n = 1 } }
                local ultimo = a
                for k = 2, 4 do
                    local i = k == 2 and b or k == 3 and c or d
                    if i == ultimo then cl[#cl].n = cl[#cl].n + 1
                    else cl[#cl + 1] = { itens = grupo_do[i].itens, n = 1 }; ultimo = i end
                end
                for _, r in ipairs(prato.deu[PESO[a] + PESO[b] + PESO[c] + PESO[d]]) do
                    if r.receita == prato.receita then combos[#combos + 1] = { c = r.c, rv = r.rv, cl = cl } end
                end
            end
            pausar()
        end
        saida[nome] = { receita = prato.receita, combos = combos }
    end
    return saida
end

---------------------------------------------------------------------------
-- Escolher com um estoque. livre = { [prefab] = n }; postos = { [prefab] = n } já na panela (contados em livre)
---------------------------------------------------------------------------
-- Põe um grupo até ficar com n itens. render = a escolha que mais se repete; sem ele, os itens mais fartos
-- (sobra o raro). Devolve usa ({ [prefab] = n }), custo (quanto pesa no estoque) e vezes.
local function Encher(itens, n, livre, postos, render)
    local usa, falta = {}, n
    for _, p in ipairs(itens) do
        usa[p] = postos ~= nil and postos[p] or 0
        falta = falta - usa[p]
    end
    for _ = 1, falta do
        local melhor, valor = nil, 0
        for _, p in ipairs(itens) do
            local l = livre[p] or 0
            if l > usa[p] then
                local v = render and l / (usa[p] + 1) or l
                if v > valor then melhor, valor = p, v end
            end
        end
        usa[melhor] = usa[melhor] + 1
    end
    local custo, vezes = 0, math.huge
    for _, p in ipairs(itens) do
        if usa[p] > 0 then
            custo = custo + usa[p] / livre[p]
            vezes = math.min(vezes, math.floor(livre[p] / usa[p]))
        end
    end
    return usa, custo, vezes
end

-- Centenas de combinações dividem poucos grupos: a conta de cada grupo é feita uma vez e reaproveitada.
-- Devolve conta(itens) = { tem, ja = quantos já postos (nil = não cabem), custo = {}, vezes = {} (por n) }.
local function Contas(livre, postos)
    local feitas = {}
    return function(itens)
        local r = feitas[itens]
        if r == nil then
            r = { tem = 0, ja = 0, custo = {}, vezes = {} }
            for _, p in ipairs(itens) do
                local l, k = livre[p] or 0, postos ~= nil and postos[p] or 0
                if l > 0 then r.tem = r.tem + l end
                if k > l then r.ja = nil; break end
                r.ja = r.ja + k
            end
            feitas[itens] = r
        end
        return r
    end
end

local function Serve(combo, contas, n_postos)
    local usados = 0
    for _, g in ipairs(combo.cl) do
        local r = contas(g.itens)
        if r.ja == nil or r.ja > g.n or r.tem < g.n then return false end
        usados = usados + r.ja
    end
    return usados == n_postos                                         -- sobrou algum posto que ela não leva?
end

local function Custo(combo, contas, livre, postos)
    local custo = 0
    for _, g in ipairs(combo.cl) do
        local r = contas(g.itens)
        if r.custo[g.n] == nil then
            local _, c = Encher(g.itens, g.n, livre, postos)
            r.custo[g.n] = c
        end
        custo = custo + r.custo[g.n]
    end
    return custo
end

local function Vezes(combo, contas, livre, postos)
    local vezes = math.huge
    for _, g in ipairs(combo.cl) do
        local r = contas(g.itens)
        if r.vezes[g.n] == nil then
            local _, _, v = Encher(g.itens, g.n, livre, postos, true)
            r.vezes[g.n] = v
        end
        vezes = math.min(vezes, r.vezes[g.n])
    end
    return vezes
end

local function Contar(postos)
    local n = 0
    for _, k in pairs(postos or {}) do n = n + k end
    return n
end

-- As combinações que dá para fazer e que levam tudo o que já está posto, na mesma ordem
function Combinacoes.Filtrar(combos, livre, postos)
    local contas, n, lista = Contas(livre, postos), Contar(postos), {}
    for _, c in ipairs(combos) do
        if Serve(c, contas, n) then lista[#lista + 1] = c end
    end
    return lista
end

-- Os itens de uma combinação que serve (ver Encher). Devolve mistura, vezes.
function Combinacoes.Montar(combo, livre, postos, render)
    local mistura, vezes = {}, math.huge
    for _, g in ipairs(combo.cl) do
        local usa, _, v = Encher(g.itens, g.n, livre, postos, render)
        for _, p in ipairs(g.itens) do
            if usa[p] > 0 then mistura[#mistura + 1] = { p, usa[p] } end
        end
        vezes = math.min(vezes, v)
    end
    return mistura, vezes
end

-- Quantas vezes cada combinação da lista (que servem) dá para fazer, no melhor caso: { [combinação] = vezes }
function Combinacoes.Vezes(combos, livre, postos)
    local contas, saida = Contas(livre, postos), {}
    for _, c in ipairs(combos) do saida[c] = Vezes(c, contas, livre, postos) end
    return saida
end

-- A melhor: maior chance e, entre iguais, a que gasta o que mais sobra. Devolve combinação, mistura.
function Combinacoes.Melhor(combos, livre, postos)
    local contas, n = Contas(livre, postos), Contar(postos)
    local melhor, melhor_custo
    for _, c in ipairs(combos) do
        if (melhor == nil or c.c > melhor.c - 0.001) and Serve(c, contas, n) then
            local custo = Custo(c, contas, livre, postos)
            if melhor == nil or c.c > melhor.c + 0.001 or custo < melhor_custo then melhor, melhor_custo = c, custo end
        end
    end
    if melhor == nil then return nil end
    return melhor, (Combinacoes.Montar(melhor, livre, postos))
end

-- Quantas panelas o estoque rende. Achar o máximo exato é caro; repartimos de dois jeitos e vale o que rendeu
-- mais: a cada passo, a mistura que gasta os itens mais fartos (até acabar algum) ou a que mais se repete.
-- Só as garantidas contam; se o prato não tem nenhuma, usa as de empate ("até N"). Devolve total, garantido.
function Combinacoes.Quantas(combos, estoque, pausar)
    local garantido = false
    for _, c in ipairs(combos) do if c.c >= 0.999 then garantido = true; break end end
    -- parte = um grupo com a quantidade dele ("2 destas carnes"). Poucas partes se repetem em centenas de
    -- combinações, então cada passo só refaz a conta das partes que usam algum item que mudou.
    local partes, parte_de, todas = {}, {}, {}
    for _, c in ipairs(combos) do
        if not garantido or c.c >= 0.999 then
            local u = { combo = c }
            for k, g in ipairs(c.cl) do
                local do_grupo = parte_de[g.itens]
                if do_grupo == nil then do_grupo = {}; parte_de[g.itens] = do_grupo end
                if do_grupo[g.n] == nil then
                    do_grupo[g.n] = { itens = g.itens, n = g.n }
                    partes[#partes + 1] = do_grupo[g.n]
                end
                u[k] = do_grupo[g.n]
            end
            todas[#todas + 1] = u
        end
    end
    local function Repartir(render)
        local usar, resta, total, mudou = todas, {}, 0, nil
        for p, n in pairs(estoque) do resta[p] = n end
        while true do
            for _, parte in ipairs(partes) do
                local refaz, tem = mudou == nil, 0
                for _, p in ipairs(parte.itens) do
                    refaz = refaz or mudou[p]
                    tem = tem + (resta[p] or 0)
                end
                if refaz then
                    parte.cabe = tem >= parte.n
                    if parte.cabe then
                        local _, custo, vezes = Encher(parte.itens, parte.n, resta)
                        if render then _, _, vezes = Encher(parte.itens, parte.n, resta, nil, true) end
                        parte.custo, parte.vezes = custo, vezes
                    end
                end
            end
            local melhor, melhor_nota = nil, -math.huge
            local cabem = {}                                          -- o estoque só diminui: o que não cabe mais sai
            for _, u in ipairs(usar) do
                local cabe, custo, vezes = true, 0, math.huge
                for k = 1, #u do
                    local parte = u[k]
                    if not parte.cabe then cabe = false; break end
                    custo = custo + parte.custo
                    if parte.vezes < vezes then vezes = parte.vezes end
                end
                if cabe then
                    cabem[#cabem + 1] = u
                    local nota = render and 100 * vezes - custo or -custo      -- empate no que mais se repete: o que gasta menos
                    if nota > melhor_nota then melhor, melhor_nota = u.combo, nota end
                end
                pausar()
            end
            if melhor == nil then return total end
            local mistura, vezes = Combinacoes.Montar(melhor, resta, nil, render)
            if render then vezes = math.ceil(vezes / 2) end           -- metade por passo: o que sobra é reavaliado
            mudou = {}
            for _, par in ipairs(mistura) do
                resta[par[1]] = resta[par[1]] - par[2] * vezes
                mudou[par[1]] = true
            end
            total, usar = total + vezes, cabem
        end
    end
    return math.max(Repartir(false), Repartir(true)), garantido
end

return Combinacoes
