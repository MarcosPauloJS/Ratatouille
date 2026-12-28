-- Pausa o cozinheiro em centenas de instantes (varal) e confere que nada se perde nem é feito a mais.
-- Mundo simulado: simulador.lua.
local dir = ...
local real = _G
require("cooking")
local novo_mundo = dofile(dir .. "/../testes/simulador.lua")
local falhas = 0
local function confere(cond, msg)
    print((cond and "  ok   " or "  FALHA ") .. msg)
    if not cond then falhas = falhas + 1 end
end

local function Cozinha(raio)
    local S = novo_mundo(dir, real)
    S.area = S.Carregar("geladeira_area")(S.jogador, { raio = raio or 20, incluir_sal = true })
    S.coz = S.Carregar("geladeira_cozinheiro")(S.jogador, S.area)
    S.todas = {}                  -- tudo o que já entrou na fila (o que fica pronto sai dela)
    for _, m in ipairs({ "Adicionar", "Assar" }) do
        local original = S.coz[m]
        S.coz[m] = function(self, ...)
            original(self, ...)
            local t = self.fila[#self.fila]
            if t ~= nil and t ~= S.todas[#S.todas] then S.todas[#S.todas + 1] = t end
        end
    end
    function S.Fim(limite) return S.Ate(function() return not S.coz:Trabalhando() end, limite or 300) end
    function S.Consultar() S.coz:Consultar(); return S.Fim() end
    function S.Lugar(e) for _, l in pairs(S.area.conhecidos) do if l.inst == e then return l end end end
    function S.Log(prefixo) local t = {} for _, x in ipairs(S.log) do if x:find("^" .. prefixo) then t[#t + 1] = x end end return t end
    function S.Conta(slots, p) local n = 0 for _, i in pairs(slots) do if i.prefab == p then n = n + i.n end end return n end
    return S
end
local function Secar(S, n, cru)
    for _ = 1, n do S.coz:Assar(cru and "kelp_dried" or "meat_dried", "Charque", { cru or "meat" }, "inventario", nil, true) end
end
local function Encher(S, livres) for i = 1, 15 - livres do S.J.slots[i] = S.Item("rocks", 40) end end

print("== Pausar em qualquer instante")
-- PARTE=1 ou 2 (variável de ambiente) roda só um caso; sem ela, os dois
local parte = os.getenv("PARTE")
for _, cheio in ipairs(parte == "1" and { false } or parte == "2" and { true } or { false, true }) do
    local ruins = {}
    for passo = 1, 200 do
        local S = Cozinha(20)
        local g = S.Geladeira("g1", 5, 0, { { "kelp", 5 } }); local v = S.Varal("v1", -5, 0)
        if cheio then Encher(S, 0) end
        S.Consultar(); Secar(S, 2, "kelp")
        S.Avancar(passo * (cheio and 0.1 or 0.05))
        S.coz:Pausar(); S.Avancar(3); S.coz:Continuar(); S.Fim(60)
        if S.Conta(v.slots, "kelp") ~= 2 or S.Conta(g.slots, "kelp") + S.Conta(S.J.slots, "kelp") ~= 3 or #S.coz.fila > 0 then
            ruins[#ruins + 1] = passo .. "(" .. S.coz.status .. ")"
        end
    end
    confere(#ruins == 0, (cheio and "inventário cheio" or "com espaço") .. ": 200 instantes, pendura sempre 2. Falharam: " .. table.concat(ruins, " "))
end

print(falhas == 0 and "TUDO OK" or (falhas .. " FALHA(S)"))
if falhas > 0 then error(falhas .. " teste(s) falharam", 0) end
