-- Testa a área (círculo, memória, cores) e o cozinheiro (consulta, fila, viagens, pausa)
-- num mundo simulado com atraso de rede e as regras do servidor (ver simulador.lua).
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
local ALMONDEGAS = { { c = 1, it = { { "meat", 1 }, { "ice", 3 } } }, { c = 1, it = { { "meat", 1 }, { "berries", 3 } } } }

print("== Área: o que entra, cores e círculo")
do
    local S = Cozinha(20)
    local g1, g2 = S.Geladeira("g1", 5, 0), S.Geladeira("g2", 0, 8)
    local longe = S.Geladeira("longe", 25, 0)
    local p1 = S.Panela("p1", -5, 0)
    S.Entidade("chester", "chester", "chest", 9, { fridge = true, chester = true }, 1, 1)
    S.Entidade("bolsa", "icepack", "chest", 6, { fridge = true }, 1, 2)
    S.Entidade("tempero", "portablespicer", "cooker", 2, { stewer = true, spicer = true }, 2, 2)
    S.area:Mostrar(true)
    S.Avancar(0.2)
    confere(#S.area.geladeiras == 2 and #S.area.panelas == 1, "2 geladeiras e 1 panela (Chester, Bolsa Térmica, moedor e a de longe ficam fora)")
    local l1, l2, lp = S.Lugar(g1), S.Lugar(g2), S.Lugar(p1)
    confere(l1.cor ~= l2.cor and l1.cor ~= lp.cor and l2.cor ~= lp.cor, "cada uma com a sua cor")
    confere(g1.cor > 0 and p1.cor > 0 and longe.cor == 0, "as do círculo brilham; a de longe não")
    confere(S.aneis == 3 and g1.tinta[2] < 0.8 and longe.tinta[2] == 1, "cada uma tingida e com um anel no chão")
    confere(S.circulos == 1 and S.circulo.x == 0, "círculo no chão em volta do jogador")
    S.area:Focar({ [l1.chave] = true }); S.Avancar(0.1)
    confere(g1.cor > g2.cor * 3, "mouse numa linha: a dela brilha mais que as outras")
    S.J.x = 10; S.Avancar(0.1)
    confere(S.circulo.x == 10, "parado, o círculo acompanha o jogador")
    S.area:Mostrar(false)
    confere(S.circulos == 0 and S.aneis == 0 and g1.cor == 0 and p1.cor == 0 and g1.tinta[2] == 1, "painel fechado: sem círculo e sem cores")
end

print("== Consultar: abre cada geladeira e lembra")
do
    local S = Cozinha(20)
    local g1 = S.Geladeira("g1", 5, 0, { { "meat", 3 }, { "ice", 10 } })
    local g2 = S.Geladeira("g2", 0, 12, { { "berries", 7 } })
    confere(S.Consultar(), "a consulta termina")
    confere(table.concat(S.Log("eu:abriu"), " ") == "eu:abriu:g1 eu:abriu:g2", "abriu as duas, a mais perto antes: " .. table.concat(S.Log("eu"), " "))
    local l1, l2 = S.Lugar(g1), S.Lugar(g2)
    confere(l1.itens.meat.n == 3 and l1.itens.ice.n == 10 and l2.itens.berries.n == 7, "conteúdo lembrado")
    S.Avancar(5)
    confere(l1.estado == "ok" and l2.estado == "ok" and next(g2.aberto) == nil,
        "fechou a última, e a animação atrasada da NOSSA abertura não conta como acesso de outro")
    print("-- outra pessoa abre a g1")
    S.Abrir(g1, "outro"); S.Avancar(0.3)
    confere(l1.estado == "velha" and l1.itens == nil, "perde os ingredientes da g1")
    confere(l2.estado == "ok", "a g2 continua lembrada")
    S.Fechar(g1, "outro"); S.Avancar(3)
    confere(l1.estado == "velha", "fechou: continua perdida até abrir de novo")
    S.Consultar()
    confere(l1.estado == "ok" and l1.itens.meat.n == 3, "consultar de novo recupera")
    print("-- outros casos que invalidam")
    S.Abrir(g2, "eu"); S.J.x, S.J.z = 0, 11; S.Avancar(1)
    S.Abrir(g2, "outro"); S.Avancar(0.5); S.Fechar(g2, "eu"); S.Avancar(3)
    confere(l2.estado == "velha", "eu fechei mas o outro ficou com ela aberta: perde")
    g1.anim = "hit"; S.Avancar(0.2)
    confere(l1.estado == "velha", "martelada derruba os itens: perde")
    S.Fechar(g2, "outro"); S.Avancar(0.5); S.Consultar()
    S.J.x = 80; S.Avancar(0.3)
    confere(l1.estado == "velha" and l2.estado == "velha", "foi longe demais para ver a animação: perde")
end

print("== Preparar: pega tudo, cozinha, colhe")
do
    local S = Cozinha(20)
    local g1 = S.Geladeira("g1", 5, 0, { { "meat", 2 } })
    local g2 = S.Geladeira("g2", 0, 12, { { "ice", 9 } })
    S.Panela("p1", -8, 0)
    S.Consultar(); S.log = {}
    S.Adicionar("meatballs", "Almôndegas", ALMONDEGAS, "inventario")
    confere(S.Fim(), "terminou (" .. S.coz.status .. ")")
    confere(table.concat(S.log, " ") == "eu:abriu:g2 eu:abriu:g1 eu:abriu:p1 cozinhou:p1:ice,ice,ice,meat colheu:meatballs"
        or table.concat(S.log, " ") == "eu:abriu:g1 eu:abriu:g2 eu:abriu:p1 cozinhou:p1:ice,ice,ice,meat colheu:meatballs",
        "geladeiras primeiro, depois a panela, numa viagem: " .. table.concat(S.log, " "))
    confere(#S.coz.fila == 0, "pronto: saiu da fila")
    confere(S.Conta(S.J.slots, "meatballs") == 1 and S.Conta(g1.slots, "meat") == 1 and S.Conta(g2.slots, "ice") == 6, "prato no inventário; gastou 1 carne e 3 gelos")
    confere(S.Lugar(g1).itens.meat.n == 1 and S.Lugar(g2).itens.ice.n == 6, "a memória acompanhou o que saiu")
end

print("== Fila: várias panelas, falta de ingrediente passa para o próximo")
do
    local S = Cozinha(20)
    S.Geladeira("g1", 4, 0, { { "meat", 2 }, { "ice", 6 }, { "honey", 9 } })
    S.Panela("p1", -4, 0); S.Panela("p2", -4, 4)
    S.tempo_de_cozinhar = 40
    S.Consultar()
    local TAFFY = { { c = 1, it = { { "honey", 4 } } } }
    S.Adicionar("meatballs", "A", { ALMONDEGAS[1] }, "inventario")
    S.Adicionar("meatballs", "B", { ALMONDEGAS[1] }, "inventario")
    S.Adicionar("meatballs", "C", { ALMONDEGAS[1] }, "inventario")      -- não há carne para esta
    S.Adicionar("taffy", "D", TAFFY, "inventario")
    S.Ate(function() return #S.coz:Cozinhando() == 2 end, 60)
    confere(#S.coz:Cozinhando() == 2, "as duas panelas cozinham ao mesmo tempo")
    confere(S.Fim(400), "a fila termina")
    local e = {}
    for _, t in ipairs(S.todas) do e[t.nome] = t.estado end
    confere(e.A == "pronto" and e.B == "pronto" and e.C == "falhou" and e.D == "pronto", "A e B prontos, C sem ingrediente, D feito mesmo assim")
    confere(S.todas[3].motivo == "Faltou ingrediente.", "C diz o motivo: " .. tostring(S.todas[3].motivo))
end

print("== Alguém abre e fecha a geladeira durante a fila")
do
    local S = Cozinha(20)
    local g1 = S.Geladeira("g1", 4, 0, { { "meat", 2 }, { "ice", 6 } })
    S.Panela("p1", -4, 0)
    S.Consultar(); S.log = {}
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario")
    S.Adicionar("meatballs", "B", ALMONDEGAS, "inventario")
    S.Ate(function() return #S.coz:Cozinhando() == 1 end, 60)
    S.Avancar(2)
    S.Abrir(g1, "outro"); S.Avancar(1)
    g1.slots = { S.Item("meat", 1), S.Item("berries", 5) }              -- levou o gelo e deixou frutas
    S.Fechar(g1, "outro")
    confere(S.Fim(), "terminou")
    local c = S.Log("cozinhou")
    confere(c[2] == "cozinhou:p1:berries,berries,berries,meat", "reabriu sozinho e trocou o gelo pelas frutas: " .. tostring(c[2]))
    print("-- e se levarem a carne também")
    S.Consultar()
    S.Adicionar("meatballs", "C", ALMONDEGAS, "inventario")
    S.Abrir(g1, "outro"); g1.slots = {}; S.Avancar(1); S.Fechar(g1, "outro")
    S.Fim()
    confere(S.todas[#S.todas].estado == "falhou", "sem ingrediente: para este prato (" .. tostring(S.todas[#S.todas].motivo) .. ")")
end

print("== Pouco espaço: várias viagens; nenhum espaço: na mão")
for _, livres in ipairs({ 1, 0 }) do
    local S = Cozinha(20)
    local g1 = S.Geladeira("g1", 6, 0, { { "meat", 1 }, { "ice", 3 } })
    S.Panela("p1", -6, 0)
    for i = 1, 15 - livres do S.J.slots[i] = S.Item("rocks", 40) end
    S.Consultar(); S.log = {}
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario")
    S.Ate(function() return #S.coz:Cozinhando() == 1 or not S.coz:Trabalhando() end)
    local idas = #S.Log("eu:abriu:g1")
    confere(#S.coz:Cozinhando() == 1 and idas == (livres == 1 and 2 or 4),
        string.format("%d slot(s) livre(s): cozinhou com %d viagens (%s)", livres, idas, S.coz.status))
    confere(S.Conta(g1.slots, "ice") == 0 and S.Conta(S.J.slots, "rocks") == 40 * (15 - livres) and #S.J.chao == 0,
        "nada caiu no chão nem sumiu")
end
do
    local S = Cozinha(20)
    S.Geladeira("g1", 6, 0, { { "meat", 1 }, { "ice", 3 } }); S.Panela("p1", -6, 0)
    for i = 1, 15 do S.J.slots[i] = S.Item("rocks", 40) end
    S.Mochila(8)
    S.Consultar(); S.log = {}
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario")
    S.Fim()
    confere(#S.Log("eu:abriu:g1") == 1 and S.Conta(S.J.mochila.slots, "meatballs") == 1, "inventário cheio mas com mochila: usa a mochila, uma viagem")
end

print("== Destino do prato")
for _, destino in ipairs({ "mao", "chao" }) do
    local S = Cozinha(20)
    S.Geladeira("g1", 4, 0, { { "meat", 2 }, { "ice", 6 } }); S.Panela("p1", -4, 0)
    S.J.slots[1] = S.Item("meatballs", 2)                    -- já tinha 2 no bolso
    S.Consultar()
    S.Adicionar("meatballs", "A", ALMONDEGAS, destino)
    S.Adicionar("meatballs", "B", ALMONDEGAS, destino)
    S.Fim()
    if destino == "mao" then
        confere(S.J.cursor and S.J.cursor.prefab == "meatballs" and S.J.cursor.n == 4, "mão: no fim da fila a pilha vai para o cursor")
    else
        confere(#S.J.chao == 2 and S.Conta(S.J.slots, "meatballs") == 2, "chão: larga só os 2 novos, não os que já tinha")
    end
end

print("== Itens do personagem")
do
    local S = Cozinha(20)
    local g = S.Geladeira("g1", 4, 0, { { "ice", 3 } }); S.Panela("p1", -4, 0)
    S.J.slots[3] = S.Item("meat", 5)
    S.Consultar()
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario"); S.Fim()
    confere(S.Conta(S.J.slots, "meat") == 4 and S.Conta(S.J.slots, "meatballs") == 1, "usa a carne do bolso com o gelo da geladeira")
end

print("== Pausa quando o jogador assume, e continua de onde parou")
do
    local S = Cozinha(20)
    local g1 = S.Geladeira("g1", 6, 0, { { "meat", 1 }, { "ice", 3 } }); S.Panela("p1", -6, 0)
    S.Consultar()
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario")
    S.Ate(function() return S.Conta(S.J.slots, "ice") > 0 or S.Conta(S.J.slots, "meat") > 0 end, 30)
    S.controles[real.CONTROL_MOVE_LEFT] = true; S.Avancar(0.3); S.controles = {}; S.Avancar(0.5)
    confere(S.coz.pausado and not S.coz:Trabalhando() and S.todas[1].estado == "fila", "andou: pausa e o prato fica na fila (" .. S.coz.status .. ")")
    S.Avancar(5)
    confere(S.coz.pausado, "não volta sozinho")
    S.coz:Continuar(); S.Fim()
    confere(S.todas[1].estado == "pronto" and S.Conta(g1.slots, "ice") == 0, "Continuar termina com o que já estava no bolso")
    print("-- enquanto cozinha o jogador anda à vontade")
    g1.slots = { S.Item("meat", 1), S.Item("ice", 3) }
    S.Consultar()
    S.Adicionar("meatballs", "B", ALMONDEGAS, "inventario")
    S.Ate(function() return #S.coz:Cozinhando() == 1 end, 60)
    S.controles[real.CONTROL_MOVE_LEFT] = true; S.Avancar(12)
    confere(not S.coz.pausado and #S.Log("colheu") == 1, "andando: não pausa, e não toma o controle quando fica pronto")
    S.controles = {}; S.Fim()
    confere(#S.Log("colheu") == 2, "parou de andar: colhe")
    print("-- clique na interface não é assumir o controle")
    S.mouse_na_interface = true; S.controles[real.CONTROL_PRIMARY] = true
    confere(not S.coz:JogadorMexendo(), "clique no painel não pausa"); S.mouse_na_interface = nil
    confere(S.coz:JogadorMexendo(), "clique no mundo pausa")
end

print("== Pausa com item no cursor (sem espaço) retoma")
do
    local S = Cozinha(20)
    S.Geladeira("g1", 6, 0, { { "meat", 1 }, { "ice", 3 } }); S.Panela("p1", -6, 0)
    for i = 1, 15 do S.J.slots[i] = S.Item("rocks", 40) end
    S.Consultar()
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario")
    S.Ate(function() return S.J.cursor ~= nil end, 60)
    S.coz:Pausar(); S.Avancar(2)
    confere(S.J.cursor ~= nil and not S.coz:Trabalhando(), "pausou com o ingrediente na mão")
    S.coz:Continuar()
    S.Ate(function() return #S.coz:Cozinhando() == 1 or not S.coz:Trabalhando() end)
    confere(#S.coz:Cozinhando() == 1 and #S.J.chao == 0, "continuou e cozinhou sem derrubar nada")
end

print("== Tirar da fila devolve o que já estava na panela")
do
    local S = Cozinha(20)
    S.Geladeira("g1", 6, 0, { { "meat", 1 }, { "ice", 3 } })
    local p = S.Panela("p1", -6, 0)
    S.Consultar()
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario")
    S.Ate(function() return next(p.slots) ~= nil end, 60)
    S.coz:Remover(S.coz.fila[1].id); S.Fim()
    confere(#S.coz.fila == 0 and next(p.slots) == nil and S.Conta(S.J.slots, "ice") == 3 and S.Conta(S.J.slots, "meat") == 1, "panela vazia e os 4 ingredientes no inventário")
end

print("== Fogueira")
local CARNE = { "meat" }
do
    local S = Cozinha(20)
    local g1 = S.Geladeira("g1", 5, 0, { { "meat", 5 } })
    S.Fogueira("apagada", -2, 0, true); local f = S.Fogueira("acesa", -6, 0)
    S.Entidade("lava", "lava_pond", "fogo", 0, { cooker = true, lava = true }, 3, 3)
    S.area:Varrer()
    confere(#S.area.fogueiras == 2, "lista as 2 fogueiras (poço de lava não)")
    S.Consultar(); S.log = {}
    for _ = 1, 3 do S.coz:Assar("cookedmeat", "Carne assada", CARNE, "inventario") end
    confere(#S.coz.fila == 1 and S.todas[1].n == 3 and S.coz:QuantosNaFila("cookedmeat", true) == 3, "3 cliques = 1 linha com 3 unidades")
    S.Fim()
    confere(S.Conta(S.J.slots, "cookedmeat") == 3 and S.Conta(g1.slots, "meat") == 2 and #S.Log("eu:abriu:g1") == 1, "assou 3, buscando tudo de uma vez")
    confere(S.J.cursor == nil and S.Conta(S.J.slots, "meat") == 0 and S.todas[1].estado == "pronto", "nada sobrou na mão")
    S.coz:Assar("cookedmeat", "Carne assada", CARNE, "inventario")
    for _ = 1, 3 do S.coz:Assar("cookedmeat", "Carne assada", CARNE, "inventario") end
    S.Fim()
    local t = S.todas[#S.todas]
    confere(t.estado == "falhou" and t.feitos == 2 and t.motivo == "Faltou ingrediente.", "pediu 4 com 2 na geladeira: assa 2 e avisa")
    f.tags.fueldepleted = true
    g1.slots = { S.Item("meat", 1) }
    S.coz:Assar("cookedmeat", "Carne assada", CARNE, "inventario"); S.Fim()
    confere(S.todas[#S.todas].motivo == "A fogueira está apagada.", "sem combustível: avisa")
end
for _, destino in ipairs({ "mao", "chao" }) do
    for _, cheio in ipairs({ false, true }) do
        local S = Cozinha(20)
        S.Geladeira("g1", 5, 0, { { "meat", 5 } }); S.Fogueira("f", -5, 0)
        if cheio then for i = 1, 15 do S.J.slots[i] = S.Item("rocks", 40) end end
        S.Consultar()
        local n = (cheio and destino == "mao") and 1 or 2
        for _ = 1, n do S.coz:Assar("cookedmeat", "Carne assada", CARNE, destino) end
        S.Fim()
        local c = S.J.cursor
        local certo
        if destino == "mao" then certo = c ~= nil and c.prefab == "cookedmeat" and c.n == n
        else certo = #S.J.chao == n and c == nil end
        confere(certo and S.todas[1].estado == "pronto", "destino " .. destino .. (cheio and ", inventário cheio" or "") .. " (" .. S.coz.status .. ")")
    end
end
do
    local S = Cozinha(20)
    S.Geladeira("g1", 4, 0, { { "meat", 5 }, { "ice", 9 } }); S.Panela("p1", -4, 0); S.Fogueira("f", -4, 4)
    S.tempo_de_cozinhar = 30
    S.Consultar(); S.log = {}
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario")
    S.Adicionar("meatballs", "B", ALMONDEGAS, "inventario")
    S.coz:Assar("cookedmeat", "Carne assada", CARNE, "inventario")
    S.Fim()
    local ordem = {}
    for _, x in ipairs(S.log) do if x:find("^cozinhou") or x:find("^assou") then ordem[#ordem + 1] = x:match("^%a+") end end
    confere(table.concat(ordem, " ") == "cozinhou assou cozinhou", "assa enquanto a única panela está ocupada: " .. table.concat(ordem, " "))
end

print("== Panela de outra pessoa")
do
    local S = Cozinha(20)
    S.Geladeira("g1", 4, 0, { { "meat", 1 }, { "ice", 3 } })
    local p1, p2 = S.Panela("p1", 2, 0), S.Panela("p2", -9, 0)
    p1.slots[1] = S.Item("honey", 1)
    S.Consultar()
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario"); S.Fim()
    confere(#S.Log("cozinhou:p2") == 1 and p1.slots[1].prefab == "honey" and p1.slots[2] == nil, "tem mel de alguém na p1: deixa quieto e usa a p2")
end

print("== Panela com um prato pronto de antes")
for _, caso in ipairs({ "pronto", "cozinhando" }) do
    local S = Cozinha(20)
    S.Geladeira("g1", 4, 0, { { "meat", 1 }, { "ice", 3 } })
    local p = S.Panela("p1", -4, 0)
    p.produto = "taffy"
    if caso == "pronto" then p.tags.donecooking = true
    else p.cozinhando = true; S.Depois(25, function() p.cozinhando = nil; p.tags.donecooking = true end) end
    S.Consultar()
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario"); S.Fim()
    confere(S.todas[1].estado == "pronto" and S.Conta(S.J.slots, "taffy") == 1 and S.Conta(S.J.slots, "meatballs") == 1,
        caso .. ": colhe o que estava lá e usa a panela")
end
do
    local S = Cozinha(20)
    S.Geladeira("g1", 4, 0, { { "meat", 1 }, { "ice", 3 } })
    local p1 = S.Panela("p1", -4, 0); S.Panela("p2", -8, 0)
    p1.produto = "taffy"; p1.tags.donecooking = true
    S.Consultar(); S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario"); S.Fim()
    confere(#S.Log("cozinhou:p2") == 1 and p1.tags.donecooking, "havendo outra livre, não mexe no prato pronto")
end

print("== Colocar na fila sem começar")
do
    local S = Cozinha(20)
    S.Geladeira("g1", 4, 0, { { "meat", 3 }, { "ice", 9 } }); S.Panela("p1", -4, 0)
    S.Consultar()
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario"); S.Avancar(1)
    S.Adicionar("meatballs", "B", ALMONDEGAS, "inventario", ALMONDEGAS[1], true)
    S.Avancar(60)
    confere(S.todas[1].estado == "pronto" and S.todas[2].estado == "fila" and not S.coz:Trabalhando(), "faz o que já ia fazer e deixa o novo esperando")
    S.coz:Pausar(); S.coz:Iniciar(); S.Fim()
    confere(S.todas[2].estado == "pronto" and #S.coz.fila == 0, "Iniciar libera, mesmo pausado")
    local r = S.coz:Reservado()
    confere(next(r) == nil, "nada reservado no fim")
end

print("== Sem panela, montado, Warly")
do
    local S = Cozinha(20)
    S.Geladeira("g1", 4, 0, { { "meat", 1 }, { "ice", 3 } })
    S.Consultar()
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario"); S.Fim()
    confere(S.todas[1].motivo == "Nenhuma panela no círculo.", tostring(S.todas[1].motivo))
    S.Panela("p1", -4, 0)
    S.Adicionar("monstertartare", "T", ALMONDEGAS, "inventario"); S.Fim()
    confere(S.todas[2].motivo and S.todas[2].motivo:find("Warly") ~= nil, "prato do Warly sem o caldeirão: " .. tostring(S.todas[2].motivo))
    S.jogador.replica.rider = { IsRiding = function() return true end }
    S.Adicionar("meatballs", "B", ALMONDEGAS, "inventario"); S.Fim()
    confere(S.coz.pausado and S.coz.status:find("montaria") ~= nil, S.coz.status)
end

print("== Rede ruim (1 s de atraso)")
do
    local S = Cozinha(20)
    S.atraso = 1
    S.Geladeira("g1", 5, 0, { { "meat", 1 } }); S.Geladeira("g2", 0, 12, { { "ice", 3 } })
    S.Panela("p1", -8, 0)
    S.Consultar()
    S.Adicionar("meatballs", "A", ALMONDEGAS, "inventario")
    confere(S.Fim() and S.todas[1].estado == "pronto", "ainda termina (" .. S.coz.status .. " " .. tostring(S.todas[1].motivo) .. ")")
end

print(falhas == 0 and "TUDO OK" or (falhas .. " FALHA(S)"))
if falhas > 0 then error(falhas .. " teste(s) falharam", 0) end
