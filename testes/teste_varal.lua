-- Varal: pendurar só nos ganchos livres, falta, pouco espaço. Mundo simulado: simulador.lua.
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

print("== Pendura e termina")
do
    local S = Cozinha(20)
    local g = S.Geladeira("g1", 5, 0, { { "meat", 5 } }); local v = S.Varal("v1", -5, 0)
    S.Entidade("bau", "treasurechest", "chest", 9, { structure = true }, 2, 2)
    S.area:Varrer()
    confere(#S.area.varais == 1 and #S.area.geladeiras == 1, "acha o varal pelo prefab (baú não)")
    confere(S.coz:GanchosLivres() == 3, "varal nunca aberto: supõe os 3 ganchos")
    S.Consultar(); S.log = {}
    Secar(S, 3); confere(S.coz:GanchosLivres() == 0, "3 na fila: nenhum gancho sobra")
    S.Fim()
    confere(S.Conta(v.slots, "meat") == 3 and S.Conta(g.slots, "meat") == 2 and #S.Log("eu:abriu:g1") == 1, "3 carnes penduradas numa viagem")
    confere(#S.coz.fila == 0 and not S.coz:Trabalhando() and next(v.aberto) == nil, "saiu da fila, varal fechado, personagem livre: " .. S.coz.status)
    confere(S.coz:GanchosLivres() == 0, "varal cheio: nenhum gancho livre")
    v.slots = {}; S.J.x, S.J.z = -5, 0; S.Abrir(v, "eu"); S.Avancar(1)
    confere(S.coz:GanchosLivres() == 3, "você recolheu: os ganchos voltam")
end
print("== Consultar abre os varais")
do
    local S = Cozinha(20)
    S.Geladeira("g1", 5, 0, { { "meat", 9 } })
    local v1, v2 = S.Varal("v1", -5, 0, { "meat_dried" }), S.Varal("v2", -5, 5, { "fish" }, "meatrack_hermit_multi")
    S.Varal("v3", -8, 0, { "fish" }, "meatrack_hermit")
    S.Consultar()
    confere(S.coz:GanchosLivres() == 10, "2 + 8 + 0 ganchos livres")
    S.log = {}; Secar(S, 5); S.Fim()
    confere(S.Conta(v1.slots, "meat") == 2 and S.Conta(v2.slots, "meat") == 3 and S.Conta(v1.slots, "meat_dried") == 1, "usa os dois varais e não mexe no que já estava lá")
end
print("== Encheram o varal depois, falta, sem varal")
do
    local S = Cozinha(20)
    local g = S.Geladeira("g1", 5, 0, { { "meat", 5 } }); local v = S.Varal("v1", -5, 0)
    Secar(S, 0); S.Consultar(); v.slots = { S.Item("fish", 1), S.Item("fish", 1) }
    Secar(S, 3); S.Fim()
    confere(S.Conta(v.slots, "meat") == 1 and S.coz.fila[1].motivo == "Varais cheios." and S.coz.fila[1].n - S.coz.fila[1].feitos == 2, "pendura 1 e avisa das outras 2")
    confere(S.Conta(g.slots, "meat") + S.Conta(S.J.slots, "meat") == 4, "nenhuma carne se perde")
    local S2 = Cozinha(20); S2.Geladeira("g1", 5, 0, { { "kelp", 2 } }); local v2 = S2.Varal("v1", -5, 0)
    S2.Consultar(); Secar(S2, 3, "kelp"); S2.Fim()
    confere(S2.coz.fila[1].motivo == "Faltou ingrediente." and S2.Conta(v2.slots, "kelp") == 2, "pediu 3 com 2: pendura 2 e avisa")
    local S3 = Cozinha(20); S3.Geladeira("g1", 5, 0, { { "meat", 1 } }); S3.Consultar(); Secar(S3, 1); S3.Fim()
    confere(S3.coz.fila[1].motivo == "Nenhum varal no círculo." and S3.coz:GanchosLivres() == 0, "sem varal: avisa")
end
print("== Pouco espaço; junto com a panela; rede lenta")
do
    local S = Cozinha(20)
    S.Geladeira("g1", 5, 0, { { "meat", 3 } }); local v = S.Varal("v1", -5, 0)
    Encher(S, 0); S.Consultar(); Secar(S, 2); S.Fim()
    confere(S.Conta(v.slots, "meat") == 2 and #S.J.chao == 0 and S.J.cursor == nil, "sem espaço: leva uma por uma na mão")
    S = Cozinha(20)
    S.Geladeira("g1", 5, 0, { { "meat", 5 }, { "ice", 6 } }); S.Panela("p1", -5, 0); v = S.Varal("v1", -5, 5)
    local A = { { c = 1, it = { { "meat", 1 }, { "ice", 3 } } } }
    S.Consultar(); S.Adicionar("meatballs", "A", A, "inventario"); Secar(S, 2); S.Adicionar("meatballs", "B", A, "inventario"); S.Fim()
    confere(S.Conta(S.J.slots, "meatballs") == 2 and S.Conta(v.slots, "meat") == 2 and #S.coz.fila == 0, "pendura enquanto a panela cozinha")
    S = Cozinha(20); S.atraso = 1
    S.Geladeira("g1", 5, 0, { { "meat", 5 } }); v = S.Varal("v1", -5, 0)
    S.Consultar(); Secar(S, 3); S.Fim()
    confere(S.Conta(v.slots, "meat") == 3 and #S.coz.fila == 0, "rede com 1 s de atraso")
end

print(falhas == 0 and "TUDO OK" or (falhas .. " FALHA(S)"))
if falhas > 0 then error(falhas .. " teste(s) falharam", 0) end
