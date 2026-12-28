-- Mede o custo do mod no PIOR caso (com a TELA, motor.lua): 3 geladeiras cheias com 27 tipos diferentes
-- de ingrediente, já consultadas. Roda no Lua 5.1 interpretado (sem JIT), o mesmo tipo de Lua
-- do DST. Os tempos dependem da máquina, e aqui a parte em C++ da interface é um faz de conta em Lua.
local dir = ...
local real = _G
local cooking = require("cooking")
local clock = os.clock

-- 27 ingredientes de panela diferentes, com nome no jogo e comida de gente
local escolhidos = {}
for nome, _ in pairs(cooking.ingredients) do
    if real.STRINGS.NAMES[nome:upper()] then escolhidos[#escolhidos + 1] = nome end
end
table.sort(escolhidos)                                       -- sempre os mesmos: a ordem de pairs muda

local M = dofile(dir .. "/../testes/jogo_falso.lua")(dir, real)
local S = M.S
for g = 0, 2 do
    local itens = {}
    for k = 1, 9 do itens[k] = { escolhidos[(g * 9 + k) * 2], 10 } end
    S.Geladeira("g" .. g, g * 5, 0, itens)
end
M.Ligar()
local function Tempo(fn) local t0 = clock(); fn(); return (clock() - t0) * 1000 end

print(string.format("Abrir o livro pela 1ª vez: %.1f ms", Tempo(M.teclas[108])))
M.Dados().ao_apertar_botao("consultar")
S.Avancar(20)
M.painel:Fechar()
S.Avancar(1)
for vez = 1, 3 do
    M.frames = {}
    -- 2ª: mudou só uma quantidade; 3ª: nada mudou
    if vez == 2 then S.J.slots[1] = S.Item(escolhidos[2], 1) end
    local direto = Tempo(function() M.painel.opcoes.pedir(2) end)
    local pior, total = 0, 0
    if #M.frames == 0 then M.frames[1] = direto / 1000 end
    for _, t in ipairs(M.frames) do pior, total = math.max(pior, t), total + t end
    print(string.format("%s: %d pratos", ({ "1ª vez", "Mudou uma quantidade", "Nada mudou" })[vez], #M.Dados().abas[2].itens))
    print(string.format("  tempo total de CPU: %.0f ms, espalhado em %d frames (~%.1f s a 30 FPS)", total * 1000, #M.frames, #M.frames / 30))
    print(string.format("  pior frame: %.1f ms  (a 30 FPS cada frame tem 33 ms)", pior * 1000))
end
M.teclas[107]()
for i, nome in ipairs({ "Ingredientes", "Cozinha", "Grimório", "Legenda", "Capa" }) do
    print(string.format("Aba %s: %.1f ms na 1ª vez, %.1f ms nas próximas", nome, Tempo(function() M.Aba(i) end), Tempo(function() M.Aba(i) end)))
end
-- Cliques na receita: o que mais demora (tudo num frame só)
M.Aba(2)
do
    local pior = { t = 0 }
    for _, e in ipairs(M.Dados().abas[2].itens) do
        if e.grupo == "panela" then
            local function Medir(o_que, fn)
                local t = Tempo(fn)
                if t > pior.t then pior = { t = t, o_que = o_que, nome = e.nome } end
            end
            Medir("abrir", function() M.Dados().ao_abrir(e) end)
            Medir("versões", M.Dados().ao_abrir_versoes)
            Medir("fechar versões", M.Dados().ao_abrir_versoes)
            Medir("automático", function() M.Dados().ao_apertar_botao("automatico") end)
            Medir("colocar na fila", function() M.Dados().ao_apertar_botao("colocar") end)
            M.Dados().ao_apertar_botao("limpar")
        end
    end
    print(string.format("Receita, clique mais lento: %.1f ms (%s em %s)", pior.t, pior.o_que, pior.nome))
end
-- O que roda o tempo todo, com o livro fechado
M.painel:Fechar()
for _, p in ipairs({ S.periodicas[1], S.periodicas[2] }) do
    local t = Tempo(function() for _ = 1, 500 do p.fn() end end) / 500
    print(string.format("Tarefa de fundo: %.3f ms a cada %.1f s", t, p.t or p.intervalo or 0))
end
