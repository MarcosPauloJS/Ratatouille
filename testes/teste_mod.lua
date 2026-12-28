-- Teste do mod Ratatouille fora do jogo, na TELA (motor.lua): modmain, livro, área e cozinheiro de
-- verdade, com os scripts e os widgets do jogo, num mundo simulado (simulador.lua).
-- uso: python testes/rodar.py   (ver rodar.py)
local dir = ...
local real = _G
require("cooking")
-- se o cooking.lua do jogo não carregou, o teste não vale nada: para aqui
assert(rawget(real, "GetCandidateRecipes") ~= nil, "cooking.lua do jogo não carregou (scripts do jogo ausentes?)")

local falhas = 0
local function confere(cond, msg)
    print((cond and "  ok   " or "  FALHA ") .. msg)
    if not cond then falhas = falhas + 1 end
end

local M = dofile(dir .. "/../testes/jogo_falso.lua")(dir, real)
local S, Tela = M.S, M.Tela
local g1 = S.Geladeira("g1", 5, 0, { { "meat", 6 }, { "berries", 10 }, { "ice", 8 }, { "monstermeat", 2 } })
local g2 = S.Geladeira("g2", 0, 9, { { "meat", 1 }, { "carrot", 3 } })
local p1 = S.Panela("p1", -5, 0)
S.Geladeira("longe", 30, 0, { { "butter", 5 } })
S.Entidade("chester", "chester", "chest", 9, { fridge = true, chester = true }, 1, 1).slots[1] = S.Item("potato", 4)
S.Entidade("bolsa", "icepack", "chest", 6, { fridge = true }, 1, 2).slots[1] = S.Item("potato", 4)
local player = S.jogador
for i, it in ipairs({ { "rocks", 20 }, { "flint", 9 }, { "nitre", 2 }, { "gears", 1 }, { "cutgrass", 12 }, { "axe", 1 },
                      { "twigs", 10 }, { "seeds", 5 }, { "meat", 2 }, { "batwing", 1 } }) do
    S.J.slots[i] = S.Item(it[1], it[2])
end
local mochila = S.Mochila(8)
mochila.slots[1], mochila.slots[2], mochila.slots[3] = S.Item("honey", 3), S.Item("goldnugget", 4), S.Item("log", 7)
M.Ligar()

local dados, livro, aba = M.Dados, M.Livro, M.Aba
local function ficha() return dados().ficha end
local function pedir(i) M.painel.opcoes.pedir(i) end
local function itens_da_janela()
    local t = {}
    for _, g in ipairs(dados().abas[1].grupos) do
        for _, e in ipairs(g.itens) do t[e.prefab] = (t[e.prefab] or 0) + e.n end
    end
    return t
end
local function linha(i, prefab)
    for _, e in ipairs(dados().abas[i].itens) do if e.prefab == prefab then return e end end
end
local function grupo(nome) for _, g in ipairs(dados().abas[1].grupos) do if g.nome == nome then return g end end end
-- situação do prato na fila, somando os grupos: "2 fila, 1 preparando"
local function fila(prefab)
    local n, estados, id = 0, {}, nil
    for _, e in ipairs(dados().fila.itens) do
        if e.prefab == prefab then n = n + e.n; estados[#estados + 1] = e.n .. " " .. e.estado; id = e.id or id end
    end
    if n > 0 then return { n = n, texto = table.concat(estados, ", "), id = id } end
end
local function lateral() local p = {} for _, f in ipairs(dados().fila.itens) do p[#p + 1] = f.prefab .. f.n end return table.concat(p, " ") end
local function apertar(id) dados().ao_apertar_botao(id) end
local function abrir(prefab) dados().ao_abrir(linha(2, prefab)) end
local function ing(p) for _, l in ipairs(ficha().linhas) do for _, e in ipairs(l.ingredientes) do if e.prefab == p then return e end end end end
local function por(p) ing(p).ao_apertar() end
local function esvaziar() while #ficha().postos > 0 do dados().ao_tirar(1) end end
local t

print("== modinfo")
do
    local function Info(codigo)
        local info = setmetatable({}, { __index = function(_, k)
            if k == "locale" then return codigo elseif k == "folder_name" then return nil end
            error("modinfo usou " .. k)                     -- o ambiente do jogo é vazio
        end })
        local f = assert(loadfile(dir .. "/modinfo.lua")); setfenv(f, info); f()
        return info
    end
    local info = Info(nil)
    confere(rawget(info, "client_only_mod") == true and rawget(info, "all_clients_require_mod") == false, "mod só do cliente")
    local opcoes = {}
    for _, o in ipairs(rawget(info, "configuration_options")) do opcoes[o.name] = o end
    for k in pairs(M.cfg) do confere(opcoes[k] ~= nil, "opção " .. k .. " existe (padrão " .. tostring(opcoes[k] and opcoes[k].default) .. ")") end
    local function Datas(nome, pular) local d = {} for i, o in ipairs(opcoes[nome].options) do if i > pular then d[#d + 1] = o.data end end return table.concat(d, ",") end
    confere(Datas("tema", 0) == table.concat(S.Require("ratatouille_temas/lista"), ","), "opção Tema igual à lista de temas: " .. Datas("tema", 0))
    confere(Datas("idioma", 1) == table.concat(S.Require("ratatouille_idiomas/lista"), ","), "opção Idioma igual à lista de idiomas: " .. Datas("idioma", 1))
    confere(opcoes.tema.label == "Tema / Theme", "jogo em inglês: a tela mostra os dois idiomas")
    local function Rotulo(c) return rawget(Info(c), "configuration_options")[1].label end
    confere(Rotulo("pt") == "Tema" and Rotulo("xx") == "Theme", "português só em português; idioma sem tradução em inglês")
end

print("== Arquivos do tema")
do
    local a = {}
    for _, x in ipairs(M.assets) do a[#a + 1] = x.arq end
    a = table.concat(a, " ")
    confere(a:find("images/ratatouille_pergaminho.xml", 1, true) and a:find("images/ratatouille_pergaminho.tex", 1, true)
        and a:find("fonts/ratatouille_grenzegotisch.zip", 1, true) and not a:find("escuro"), "declara só os do tema escolhido, e a letra dele")
    confere(Tela.letra ~= nil, "carrega a letra do tema: " .. tostring(Tela.letra))
end

print("== Antes de consultar")
M.teclas[108]()                                             -- L abre em Ingredientes
confere(M.painel:EstaAberto() and livro().aba_indice == 1, "L abre na aba Ingredientes")
confere(Tela.Achar("Ingredientes") and Tela.Achar("Cozinha") and Tela.Achar("Grimório") and Tela.Achar("Legenda") and Tela.Achar("Capa"), "as 5 abas estão na tela")
confere(grupo("Geladeira 1").info == "ainda não consultada", "geladeira não consultada aparece com o aviso")
t = itens_da_janela()
for _, p in ipairs({ "rocks", "flint", "nitre", "gears", "cutgrass", "axe", "goldnugget", "log" }) do
    confere(t[p] == nil, p .. " ficou de fora")
end
confere(t.twigs == 10 and t.seeds == 5 and t.meat == 2 and t.batwing == 1 and t.honey == 3, "só o do personagem e da mochila (gravetos, sementes, carne, asa, mel)")
confere(t.ice == nil, "geladeira não consultada não aparece")
S.Avancar(1)
confere(S.circulos == 1 and g1.cor > 0, "livro aberto: círculo no chão e geladeiras coloridas")

print("== Consultar")
Tela.Clicar(Tela.Achar("Consultar"))
confere(Tela.Achar("Consultando...") ~= nil, "o botão mostra que está consultando")
S.Ate(function() return Tela.Achar("Consultando...") == nil end, 60); S.Avancar(1.5)
t = itens_da_janela()
confere(t.ice == 8 and t.berries == 10 and t.carrot == 3, "a página se atualiza sozinha com as geladeiras")
confere(t.meat == 9, "carne soma 6 + 1 das geladeiras com 2 das mãos (" .. tostring(t.meat) .. ")")
confere(t.potato == nil and t.butter == nil, "Chester, Bolsa Térmica e a geladeira fora do círculo não contam")
confere(Tela.Achar("2 de 2 geladeiras consultadas") ~= nil, "resumo: 2 de 2 geladeiras consultadas")
local nomes, de = {}, {}
for i, g in ipairs(dados().abas[1].grupos) do
    nomes[i], de[g.nome] = g.nome, {}
    for _, e in ipairs(g.itens) do table.insert(de[g.nome], e.prefab .. e.n) end
end
confere(table.concat(nomes, " | ") == "Geladeira 1 | Geladeira 2 | Com você", "agrupado: " .. table.concat(nomes, " | "))
confere(table.concat(de["Geladeira 1"], " ") == "berries10 ice8 meat6 monstermeat2" and table.concat(de["Geladeira 2"], " ") == "carrot3 meat1",
    "cada geladeira com o que é dela, do maior para o menor")
S.J.cursor = S.Item("ice", 4); S.Avancar(1)
confere(itens_da_janela().ice == 12, "pegou um item: a página se atualiza sozinha (gelo 8 + 4 no cursor)")
S.J.cursor = nil; S.Avancar(1)
do
    local v = dados().verbete("meat")
    confere(v.vida == "+1" and v.fome == "25" and v.sani == "-10" and v.selo == "carne", "verbete da carne: +1 / 25 / -10, selo Carne")
    confere(v.onde == "9 no total: 6 em Geladeira 1, 1 em Geladeira 2 e 2 com você.", v.onde)
end

print("== Destaque no mundo")
S.Avancar(0.2)
dados().ao_destacar({ "carrot" }); S.Avancar(0.2)
confere(g2.cor > g1.cor * 3, "mouse na cenoura: só a geladeira 2 brilha forte")
dados().ao_destacar(nil); S.Avancar(0.2)
confere(g1.cor > 0 and math.abs(g1.cor - g2.cor) < 0.4, "mouse saiu: as duas voltam à cor normal")

print("== Aba Cozinha")
local antes = dados()
aba(2); S.Avancar(1.5)
confere(dados() ~= antes and livro().calculando == nil, "ao entrar na Cozinha depois da consulta, recalcula sozinha")
do
    local g = {}
    for _, e in ipairs(dados().abas[2].itens) do g[e.grupo] = (g[e.grupo] or 0) + 1 end
    confere((g.panela or 0) > 0 and (g.fogueira or 0) > 0, string.format("junta panela (%d) e fogueira (%d)", g.panela or 0, g.fogueira or 0))
    local assada = linha(2, "cookedmeat")
    confere(assada and assada.icones[1].prefab == "meat" and assada.icones[1].n == 0 and assada.qtd == "dá para 9", "carne -> carne assada: " .. assada.qtd)
    local alvo = linha(2, "meatballs")
    local soma, selos = 0, false
    for _, ic in ipairs(alvo.icones) do soma = soma + ic.n; selos = selos or ic.selo ~= nil end
    confere(soma == 4 and selos and alvo.icones == linha(3, "meatballs").icones, "a linha mostra os 4 ingredientes em selos, os mesmos do Grimório")
    confere(#alvo.destacar > 0 and itens_da_janela()[alvo.destacar[1]] ~= nil, "o destaque aponta para itens que você tem")
    local itens_panela = 0
    for _, n in pairs(itens_da_janela()) do itens_panela = itens_panela + n end
    for _, e in ipairs(dados().abas[2].itens) do if e.grupo == "panela" then assert(e.n > 0 and e.n * 4 <= itens_panela, e.prefab) end end
    local presunto = linha(2, "honeyham")
    confere(presunto == nil or presunto.n <= 3, "presunto com mel: no máximo 3 panelas (3 méis)")
end

print("== Aba Grimório: panela + fogueira + varal")
do
    local todas = dados().abas[3]
    local n, repetido, dup = {}, {}, nil
    for _, e in ipairs(todas.itens) do
        n[e.grupo] = (n[e.grupo] or 0) + 1
        local k = e.grupo .. "|" .. e.prefab
        if repetido[k] then dup = k end
        repetido[k] = true
    end
    confere(dup == nil, "cada produto aparece uma vez por método (repetido: " .. tostring(dup) .. ")")
    confere(n.panela == 69 and n.warly == 11 and n.fogueira == 47 and n.varal == 15,
        string.format("panela=%d warly=%d fogueira=%d varal=%d", n.panela, n.warly or 0, n.fogueira, n.varal))
    local sementes, tromba = linha(3, "seeds_cooked"), linha(3, "trunk_cooked")
    confere(#sementes.icones == 4 and sementes.mais:find("^%+%d+$"), "Sementes tostadas: 4 ícones e \"" .. sementes.mais .. "\"")
    confere(#tromba.icones >= 2, "Bife de tromba junta as trombas (" .. #tromba.icones .. " ícones)")
    local function rotulos(p) local r = {} for i, ic in ipairs(linha(3, p).icones) do r[i] = ic.selo or ic.prefab end return table.concat(r, ",") end
    confere(rotulos("kabobs") == "carne,legume,twigs" and linha(3, "kabobs").icones[2].n == 2, "Espetinho: cebola + berinjela = 2x Legume, graveto não (" .. rotulos("kabobs") .. ")")
    confere(rotulos("mandrakesoup") == "carne,mandrake", "Sopa de mandrágora: mandrágora continua específica")
    confere(rotulos("talleggs") == "carne,legume,tallbirdegg", "Ovos de passaralto: ovo de passaralto específico")
    confere(rotulos("frogglebunwich") == "froglegs,meio_legume,legume", "Sanduíche de sapo: Meio legume separado de Legume")
    confere(linha(3, "meat_dried").onde:find("^Varal %(%d+ dias?%)$"), "charque: " .. linha(3, "meat_dried").onde)
end

print("== Aba Legenda")
do
    local s = dados().abas[4].selos
    local esp, tem = s[10], {}
    for _, f in ipairs(esp.itens) do tem[f.prefab] = true end
    confere(#s == 10 and s[3].selo == "legume" and #s[3].itens == 13, "9 categorias + item específico; Legume com 13 itens")
    confere(tem.mandrake and tem.tallbirdegg and tem.ice and tem.twigs and not tem.carrot,
        "Item específico: mandrágora, ovo de passaralto, gelo, graveto (e sem cenoura): " .. #esp.itens .. " itens")
    confere(s[4].explica:find("metade") and not s[3].explica:find("metade"), "explica o que vale metade: " .. s[4].explica)
end

print("== Warly")
do
    local function off() return dados().estado.grupos_off.warly end
    pedir(2)
    confere(off() == true and linha(2, "monstertartare") == nil, "não é Warly: filtro desligado, e tartar de monstro (exclusivo) não aparece")
    player.prefab = "warly"; pedir(2)
    confere(off() == nil and linha(2, "monstertartare") ~= nil, "é Warly: filtro ligado, e o tartar aparece")
    confere(linha(3, "monstertartare").onde == "Caldeirão Portátil do Warly", "o Grimório diz onde: " .. linha(3, "monstertartare").onde)
    player.prefab = "wilson"; pedir(2)
    confere(off() == true, "trocou de personagem: volta desligado")
end

print("== Teclas")
M.painel:Fechar()
M.teclas[107](); confere(M.painel:EstaAberto() and livro().aba_indice == 2, "K abre na Cozinha")
M.teclas[108](); confere(M.painel:EstaAberto() and livro().aba_indice == 1, "L com o livro aberto troca para Ingredientes")
M.teclas[108](); confere(not M.painel:EstaAberto(), "L de novo fecha")
Tela.tela = "MapScreen"; M.teclas[108](); confere(not M.painel:EstaAberto(), "com o mapa aberto, L não faz nada")
Tela.tela = nil
Tela.frente.forceProcessText = true; M.teclas[108](); confere(not M.painel:EstaAberto(), "digitando (busca/chat), L não faz nada")
Tela.frente.forceProcessText = false

print("== Rodinha do mouse sobre o livro")
do
    M.G.GetStaticTime = function() return 500 end
    local zooms, pc = 0, { lastzoomtime = 1 }
    function pc:DoCameraControl()       -- imita o jogo: só dá zoom se passou 0,1 s do último
        if 500 - self.lastzoomtime > 0.1 then zooms = zooms + 1; self.lastzoomtime = 500 end
    end
    M.postinits.playercontroller(pc)
    M.teclas[107]()
    Tela.Mouse(Tela.Meio(Tela.Achar("Cozinha")))
    pc.lastzoomtime = 1; pc:DoCameraControl()
    confere(zooms == 0, "mouse em cima do livro aberto: a câmera NÃO dá zoom")
    Tela.Mouse(5, 5)
    pc.lastzoomtime = 1; pc:DoCameraControl()
    confere(zooms == 1, "mouse fora do livro: zoom normal")
end

print("== A página da receita")
pedir(2)
do
    abrir("meatballs")
    confere(ficha().nome == linha(2, "meatballs").nome and ficha().espacos == 4 and #ficha().postos == 0, "escolher uma receita mostra 4 espaços vazios")
    confere(ficha().colocar == "Faltam 4" and ing("berries") and ing("meat") and Tela.Achar("Faltam 4"), "mostra o que dá para pôr")
    confere(ficha().receita == linha(2, "meatballs").icones and ficha().vezes == nil, "mostra a receita com os selos; sem escolha não promete quantidade")
    local secoes, onde = {}, {}
    for _, l in ipairs(ficha().linhas) do
        if l.nome ~= "" then secoes[#secoes + 1] = l.nome end
        for _, e in ipairs(l.ingredientes) do onde[e.prefab] = secoes[#secoes] end
        assert(#l.ingredientes <= 5)
    end
    confere(onde.meat == "Carne" and onde.monstermeat == "Carne" and onde.berries == "Meia fruta" and onde.ice == "Item específico",
        "separado pelas categorias da Legenda: " .. table.concat(secoes, ", "))
    apertar("preparar"); apertar("colocar")
    confere(fila("meatballs") == nil, "Preparar incompleto não faz nada")
    local tinha = ing("monstermeat").qtd
    por("monstermeat")
    confere(ficha().postos[1] == "monstermeat" and ing("monstermeat").qtd == tinha - 1, "o ingrediente vai para o 1º espaço e desconta do estoque")
    dados().ao_tirar(3); confere(#ficha().postos == 1, "clicar num espaço vazio não faz nada")
    dados().ao_tirar(1)
    confere(#ficha().postos == 0 and ing("monstermeat").qtd == tinha, "clicar no espaço devolve")
    por("meat"); por("berries"); por("berries")
    confere(ficha().colocar == "Falta 1", "conta o que falta")
    pedir(2)
    confere(ficha().colocar == "Falta 1" and table.concat(ficha().postos, ",") == "meat,berries,berries", "dados novos no meio: a escolha continua")
    aba(3); aba(2); abrir("meatballs")
    confere(#ficha().postos == 3, "trocar de aba e clicar na mesma receita também não perde a escolha")
    por("berries")
    confere(ficha().colocar == "Colocar na fila" and ing("ice").ao_apertar == nil and ing("ice").aviso and ficha().chance == "Garantida", "com 4 o resto fica apagado, no mesmo lugar; Garantida")
    local cabe = math.min(1 + ing("meat").qtd, math.floor((3 + ing("berries").qtd) / 3))
    confere(ficha().completa and ficha().vezes == cabe, "dá para fazer " .. cabe .. " com esta seleção")
    S.log = {}
    Tela.Clicar(Tela.Achar("Preparar", true))
    confere(ficha() ~= nil and fila("meatballs").n == 1, "Preparar põe na fila, começa e a página continua aberta")
    S.Ate(function() return fila("meatballs") == nil and #S.log > 5 end, 60)
    confere(table.concat(S.log, " "):find("cozinhou:p1:berries,berries,berries,meat", 1, true) ~= nil, "cozinhou exatamente o escolhido")
    apertar("limpar"); S.Avancar(1.5)
end

print("== Versões da receita")
pedir(2)
do
    abrir("meatballs"); esvaziar()
    dados().ao_abrir_versoes()
    local vs = ficha().linhas
    confere(ficha().versoes and #vs > 1 and vs[1].vezes:find("^x%d") and ficha().n_versoes >= #vs, "abre a lista: " .. #vs .. " versões, de " .. ficha().n_versoes)
    local em_ordem, vistas, repetida, soma_ok = true, {}, false, true
    for i, v in ipairs(vs) do
        if i > 1 and v.chance > vs[i - 1].chance + 0.001 then em_ordem = false end
        local k, n = {}, 0
        for _, ic in ipairs(v.icones) do k[#k + 1] = (ic.selo or ic.prefab) .. ic.n; n = n + ic.n end
        table.sort(k); k = table.concat(k, " ")
        repetida, vistas[k], soma_ok = repetida or vistas[k] ~= nil, true, soma_ok and n == 4 and #v.usar == 4
    end
    confere(#vs <= 10, "no máximo as 10 melhores: " .. #vs)
    confere(em_ordem and vs[1].chance > 0.999 and not repetida and soma_ok, "da mais garantida para a menos, sem repetir, com 4 ingredientes cada")
    local onde = 0
    for _, e in ipairs(dados().abas[2].itens) do
        if e.grupo == "panela" then
            dados().ao_abrir(e); if not ficha().versoes then dados().ao_abrir_versoes() end
            for i, v in ipairs(ficha().linhas) do
                if v.principal then onde = onde + 1; assert(i == 1 or ficha().linhas[i - 1].chance > v.chance, e.nome) end
            end
        end
    end
    confere(onde > 0, "a principal vem antes das de mesma chance (" .. onde .. " pratos)")
    abrir("meatballs"); if not ficha().versoes then dados().ao_abrir_versoes() end
    pedir(2)
    confere(ficha().versoes and #ficha().linhas == #vs, "dados novos: a lista continua aberta")
    local alvo = ficha().linhas[#vs]
    alvo.ao_apertar()
    confere(table.concat(ficha().postos, ",") == table.concat(alvo.usar, ",") and not ficha().versoes and "x" .. ficha().vezes == alvo.vezes, "clicar preenche os espaços e volta aos ingredientes (" .. alvo.nomes .. ")")
    dados().ao_abrir_versoes()
    local atuais = 0
    for _, v in ipairs(ficha().linhas) do if v.atual then atuais = atuais + 1; assert(v.marca:find("na panela agora")) end end
    confere(atuais == 1, "a versão escolhida aparece marcada")
    dados().ao_abrir_versoes()
    confere(not ficha().versoes and #ficha().postos == 4, "abrir e fechar não mexe na escolha")
    -- em todos os pratos: toda versão preenche exatamente o que mostra
    local ruins, total = 0, 0
    for _, e in ipairs(dados().abas[2].itens) do
        if e.grupo == "panela" then
            dados().ao_abrir(e); if not ficha().versoes then dados().ao_abrir_versoes() end
            for i = 1, math.min(#ficha().linhas, 12) do
                total = total + 1
                ficha().linhas[i].ao_apertar()
                if #ficha().postos ~= 4 or ficha().colocar ~= "Colocar na fila" then ruins = ruins + 1 end
                dados().ao_abrir_versoes()
            end
            dados().ao_abrir_versoes()
        end
    end
    confere(ruins == 0 and total > 10, total .. " versões de todos os pratos preenchem a panela")
end

print("== As combinações compactas são as mesmas do jogo")
do
    local C = S.Require("geladeira_combinacoes")
    -- nenhuma soma de 4 pesos se repete, senão duas misturas diferentes seriam confundidas
    local vistas, repetidas, W = {}, 0, C.PESO
    for a = 1, #W do for b = a, #W do for c = b, #W do for d = c, #W do
        local soma = W[a] + W[b] + W[c] + W[d]
        if vistas[soma] then repetidas = repetidas + 1 end
        vistas[soma] = true
    end end end end
    confere(repetidas == 0, "cada mistura de 4 entre " .. #W .. " tipos tem a sua soma")

    local cooking = require("cooking")
    local todos = {}
    for p in pairs(cooking.ingredients) do if real.STRINGS.NAMES[p:upper()] then todos[#todos + 1] = p end end
    table.sort(todos)
    local semente = 7
    local function Sorteio(n) semente = semente * 48271 % 2147483647; return semente % n + 1 end
    local erros, misturas, compactas, pratos = 0, 0, 0, 0
    for rodada = 1, 12 do
        local estoque, tipos = {}, {}
        for _ = 1, 9 do
            local p = todos[Sorteio(#todos)]
            if estoque[p] == nil then estoque[p] = Sorteio(5); tipos[#tipos + 1] = p end
        end
        table.sort(tipos)
        local cozinha = rodada % 3 == 0 and "portablecookpot" or "cookpot"
        local categoria = function(p) return cooking.ingredients[p].tags.meat and "carne" or "resto" end
        local r = C.Testar(tipos, cozinha, function(p) return p end, categoria, function() end)
        for _ in pairs(r) do pratos = pratos + 1 end
        for _, t in pairs(r) do compactas = compactas + #t.combos end
        -- força bruta: cada mistura, com a chance de cada prato pelo jogo
        local n = #tipos
        for a = 1, n do for b = a, n do for c = b, n do for d = c, n do
            local postos, names, tags = {}, {}, {}
            for _, i in ipairs({ a, b, c, d }) do
                local p = tipos[i]
                postos[p] = (postos[p] or 0) + 1; names[p] = postos[p]
                for tag, v in pairs(cooking.ingredients[p].tags) do tags[tag] = (tags[tag] or 0) + v end
            end
            misturas = misturas + 1
            local chance, total = {}, 0
            local g = real.GetCandidateRecipes(cozinha, { names = names, tags = tags })
            for _, x in ipairs(g) do total = total + (x.weight or 1) end
            for _, x in ipairs(g) do if x.name ~= "wetgoop" then chance[x.name] = (x.weight or 1) / total end end
            local cabe = true
            for p, k in pairs(postos) do cabe = cabe and k <= estoque[p] end
            for nome, t in pairs(r) do
                local achadas = C.Filtrar(t.combos, setmetatable({}, { __index = function() return 9 end }), postos)
                if #W ~= 24 or #achadas ~= (chance[nome] and 1 or 0) or achadas[1] and math.abs(achadas[1].c - chance[nome]) > 1e-9 then erros = erros + 1 end
                if #C.Filtrar(t.combos, estoque, postos) ~= (chance[nome] and cabe and 1 or 0) then erros = erros + 1 end
                chance[nome] = nil
            end
            if next(chance) then erros = erros + 1 end                 -- prato que o jogo faz e nós não
        end end end end
        -- montar sempre dá 4 itens que cabem no estoque e servem para a combinação
        for _, t in pairs(r) do
            for _, c in ipairs(C.Filtrar(t.combos, estoque)) do
                for _, render in ipairs({ false, true }) do
                    local mistura, vezes = C.Montar(c, estoque, nil, render)
                    local soma, conta = 0, {}
                    for _, par in ipairs(mistura) do
                        soma, conta[par[1]] = soma + par[2], par[2]
                        if par[2] * vezes > estoque[par[1]] then erros = erros + 1 end
                    end
                    if soma ~= 4 or vezes < 1 or #C.Filtrar({ c }, estoque, conta) ~= 1 then erros = erros + 1 end
                end
            end
        end
    end
    confere(erros == 0 and misturas > 3000 and pratos > 30, misturas .. " misturas em 12 estoques, " .. pratos .. " pratos: todas iguais às do jogo (" .. compactas .. " combinações guardadas)")
end

print("== Quantas panelas o estoque rende")
do
    local C = S.Require("geladeira_combinacoes")
    local a, b, c = { "a" }, { "b" }, { "c1", "c2" }
    local function Quantas(combos, estoque) return (C.Quantas(combos, estoque, function() end)) end
    -- o raro (a) pode entrar 1 ou 2 vezes: com 8 dele, o certo é 8 panelas, não 4
    local combos = { { c = 1, cl = { { itens = a, n = 2 }, { itens = b, n = 2 } } }, { c = 1, cl = { { itens = a, n = 1 }, { itens = c, n = 3 } } } }
    local n = Quantas(combos, { a = 8, b = 2, c1 = 12, c2 = 12 })
    confere(n == 8, "não desperdiça o ingrediente raro: " .. n .. " panelas")
    confere(Quantas(combos, { a = 1, b = 9, c1 = 2 }) == 0, "não promete o que não dá")
end

print("== Só recalcula o que mudou")
do
    local original, testes = real.GetCandidateRecipes, 0
    real.GetCandidateRecipes = function(...) testes = testes + 1; return original(...) end
    pedir(2)
    local antes = dados().abas[2]
    M.painel:Fechar(); S.Avancar(1); M.teclas[107](); S.Avancar(1)
    confere(testes == 0 and dados().abas[2] == antes, "abrir de novo com o mesmo estoque não calcula nada")
    local twigs = nil
    for _, i in pairs(S.J.slots) do if i.prefab == "twigs" then twigs = i end end
    local n = twigs.n
    twigs.n = n - 1; pedir(2)
    confere(testes == 0 and dados().abas[2] ~= antes, "mudou só a quantidade: refaz as contas sem testar as misturas de novo")
    twigs.n = n
    S.J.slots[15] = S.Item("potato", 1); pedir(2)
    confere(testes > 0, "um tipo novo: testa de novo (" .. testes .. ")")
    S.J.slots[15] = nil; pedir(2)
    real.GetCandidateRecipes = original
end

print("== Colocar na fila")
pedir(2)
do
    abrir("meatballs"); esvaziar()
    apertar("automatico")
    confere(#ficha().postos == 4 and lateral() == "", "Automático preenche os 4 espaços e não começa nada (" .. table.concat(ficha().postos, ",") .. ")")
    local p = ficha().postos[1]
    local tinha, usa = ing(p).qtd, 0
    for _, x in ipairs(ficha().postos) do if x == p then usa = usa + 1 end end
    S.log = {}
    apertar("colocar"); S.Avancar(8)
    confere(#S.log == 0 and fila("meatballs").texto == "1 espera", "Colocar na fila: ninguém se mexe")
    confere(dados().fila.mensagem == "1 prato esperando você" and dados().fila.principal.texto == "Começar", "a fila avisa que falta começar")
    confere(ficha().detalhe:find("^Na fila: 1%."), ficha().detalhe)
    confere(ing(p).qtd <= tinha - usa or ficha().postos[1] ~= p, "o que está na fila fica reservado")
    apertar("colocar"); confere(lateral() == "meatballs2", "clicar de novo: mais um")
    dados().ao_tirar_da_fila(dados().fila.itens[1].id)
    confere(lateral() == "meatballs1" and not ficha().detalhe:find("Na fila"), "clicar no prato da fila tira um")
    apertar("colocar"); aba(1); S.Avancar(3)
    confere(#S.log == 0 and Tela.Achar("2 pratos esperando você") and Tela.Achar("Começar"), "em outra aba a fila continua à vista, com o botão Começar")
    M.painel:Fechar(); S.Avancar(1)
    local b = M.painel.gatilho.balao
    confere(b.shown and b.n:GetString() == "2", "com o livro fechado, o balão do gatilho mostra 2")
    M.teclas[107]()
    confere(lateral() == "meatballs2" and ficha() ~= nil, "abriu de novo: fila e receita continuam")
    apertar("preparar")
    confere(lateral() == "meatballs2", "Preparar só começa: não põe mais um")
    S.Ate(function() return lateral() == "" end, 200)
    local n = 0
    for _, l in ipairs(S.log) do if l:find("^cozinhou") then n = n + 1 end end
    confere(n == 2, "cozinhou os 2 e a fila esvaziou")
    confere(not M.painel.gatilho.balao.shown or M.painel:EstaAberto(), "sem fila, sem balão")
end

print("== Esgotar o estoque")
pedir(2)
do
    abrir("meatballs"); esvaziar(); apertar("automatico")
    local postas = 0
    while #ficha().postos == 4 and postas < 30 do apertar("colocar"); postas = postas + 1
        if ficha().detalhe == "A fila está cheia." then break end end
    local coz                                     -- o cozinheiro é local do modmain: pega pela consulta
    for i = 1, 60 do local nome, v = debug.getupvalue(dados().consultando, i); if nome == "cozinheiro" then coz = v end end
    local estoque, falta = itens_da_janela(), 0
    for p, q in pairs(coz:Reservado()) do if (estoque[p] or 0) < q then falta = falta + 1 end end
    confere(postas >= 1 and falta == 0, postas .. " na fila sem prometer ingrediente que não existe (" .. ficha().detalhe .. ")")
    S.log = {}
    Tela.Clicar(Tela.Achar("Começar")); S.Avancar(4)
    confere(#S.log > 0 and dados().fila.pausar, "Começar da fila começa, e aparece o botão de pausar")
    apertar("pausar"); S.Avancar(1)
    confere(dados().fila.estado == "pausado" and dados().fila.principal.texto == "Continuar", "pausar: " .. dados().fila.mensagem)
    apertar("continuar"); S.Avancar(1)
    confere(dados().fila.pausar, "continuar")
    apertar("limpar"); S.Avancar(60)
    pedir(2)
    -- qualquer sequência de escolhas termina num prato possível
    local becos = 0
    for _, e in ipairs(dados().abas[2].itens) do
        if e.grupo == "panela" then
            dados().ao_abrir(e)
            for semente = 1, 5 do
                esvaziar()
                for k = 1, 4 do
                    local ops = {}
                    for _, l in ipairs(ficha().linhas) do for _, o in ipairs(l.ingredientes) do if o.ao_apertar then ops[#ops + 1] = o end end end
                    if #ops == 0 then becos = becos + 1; break end
                    ops[(semente * 7 + k * 3) % #ops + 1].ao_apertar()
                end
                if ficha().colocar ~= "Colocar na fila" then becos = becos + 1 end
            end
        end
    end
    confere(becos == 0, "nenhuma sequência de escolhas fica sem saída (" .. becos .. ")")
end

print("== Do clique ao prato")
pedir(2)
do
    confere(dados().fila.destino == "Inventário", "destino começa em Inventário")
    apertar("destino"); confere(dados().fila.destino == "Mão" and Tela.Achar("Mão"), "clicar troca para Mão")
    apertar("destino"); apertar("destino")
    local function almondegas() local n = 0 for _, i in pairs(S.J.slots) do if i.prefab == "meatballs" then n = n + i.n end end return n end
    local havia = almondegas()
    abrir("meatballs"); esvaziar()
    for _ = 1, 2 do apertar("automatico"); apertar("preparar") end
    S.Avancar(1)
    confere(fila("meatballs").texto == "1 preparando, 1 fila", "um sendo feito e outro na fila: " .. fila("meatballs").texto)
    S.Ate(function() return fila("meatballs").texto:find("cozinhando") end, 60); S.Avancar(1)
    apertar("automatico"); apertar("preparar"); S.Avancar(0.6)
    confere(fila("meatballs").n == 3, "mais um: " .. fila("meatballs").texto)
    dados().ao_tirar_da_fila(fila("meatballs").id); S.Avancar(0.6)
    confere(fila("meatballs").n == 2, "tirar remove um só: " .. fila("meatballs").texto)
    S.Ate(function() return almondegas() == havia + 2 end, 200); S.Avancar(3)
    aba(1); S.Avancar(1)
    confere(itens_da_janela().meatballs == havia + 2, "mais 2 almôndegas prontas, e Ingredientes já mostra")
    confere(fila("meatballs") == nil, "prontos saem da fila sozinhos")
end

print("== Assar; não deu certo; tentar de novo")
do
    aba(2); S.Avancar(1.5)
    abrir("cookedmeat")
    confere(ficha().espacos == 1 and ficha().postos[1] == "meat" and ficha().preparar == "Assar", "um cru só: já vem no espaço; botão Assar")
    apertar("preparar"); S.Avancar(5)
    local f = dados().fila
    confere(f.estado == "falhou" and f.mensagem:find("Nenhuma fogueira no círculo", 1, true), f.mensagem)
    confere(f.principal.texto == "Tentar de novo" and Tela.Achar("Tentar de novo"), "aparece o botão Tentar de novo")
    local fogo = S.Fogueira("f", -5, 5); S.Avancar(1)
    confere(fogo.cor > 0, "a fogueira ganha uma cor no mundo")
    Tela.Clicar(Tela.Achar("Tentar de novo")); S.Avancar(30)
    aba(1); S.Avancar(1)
    confere(itens_da_janela().cookedmeat == 1 and lateral() == "", "tentou de novo e assou 1")
end

print("== Secar no varal")
do
    S.J.slots[13] = S.Item("meat", 2)
    pedir(2); aba(2)
    confere(linha(2, "meat_dried").qtd == "sem gancho", "sem varal: " .. linha(2, "meat_dried").qtd)
    abrir("meat_dried")
    confere(#ficha().postos == 0 and ficha().detalhe == "Nenhum varal no círculo." and ficha().preparar == "Secar", "sem varal não deixa pôr")
    local v = S.Varal("v", 5, -5, { "fish" }); S.Avancar(1)
    apertar("consultar"); S.Avancar(40)
    confere(v.cor > 0, "o varal ganha uma cor no mundo")
    pedir(2); apertar("automatico")
    confere(ficha().postos[1] == "meat" and ficha().vezes == 2 and ficha().detalhe == "2 ganchos livres.", "2 ganchos: x" .. tostring(ficha().vezes) .. ", " .. ficha().detalhe)
    apertar("colocar"); apertar("colocar"); apertar("colocar")
    confere(dados().fila.itens[1].n == 2, "3 cliques: só 2 entram na fila")
    confere(ficha().detalhe == "Na fila: 2. Não há gancho livre no varal.", ficha().detalhe)
    apertar("preparar"); S.Avancar(40)
    confere(v.slots[2].prefab == "meat" and v.slots[3].prefab == "meat" and fila("meat_dried") == nil, "pendurou 2 e saiu da fila")
    S.J.slots[13] = nil
    apertar("limpar"); S.Avancar(1)
end

print("== Assar com mais de um cru possível")
do
    S.J.slots[11], S.J.slots[12] = S.Item("carrot_seeds", 2), S.Item("pumpkin_seeds", 2)
    pedir(2)
    abrir("seeds_cooked")
    confere(ing("carrot_seeds") and ing("pumpkin_seeds") and ing("seeds"), "mostra as sementes que você tem")
    por("pumpkin_seeds"); apertar("colocar"); apertar("colocar"); apertar("colocar")
    confere(dados().fila.itens[1].n == 2 and #ficha().postos == 0, "só as 2 que você tem: " .. ficha().detalhe)
    apertar("preparar"); S.Avancar(40)
    aba(1); S.Avancar(1)
    confere(S.J.slots[11] and S.J.slots[11].n == 2 and itens_da_janela().pumpkin_seeds == nil, "assou só as 2 escolhidas")
    apertar("limpar"); S.Avancar(1)
end

print("== Do Grimório para a Cozinha")
do
    local tem, pode = dados().quanto_tem(linha(3, "mandrakesoup"))
    confere(not pode and tem == "ingredientes insuficientes", "sem mandrágora: " .. tem)
    aba(3)
    livro().pagina.escolhida = linha(3, "bonestew"); livro().pagina:Atualizar()
    confere(select(2, dados().quanto_tem(linha(3, "bonestew"))), "ensopado dá para fazer")
    dados().estado.grupos_off.panela = true
    Tela.Clicar(Tela.Achar("Preparar esta"))
    confere(livro().aba_indice == 2 and ficha().prefab == "bonestew" and not dados().estado.grupos_off.panela, "Preparar esta abre a receita na Cozinha")
    local marcada = false
    for _, w in ipairs(livro().pagina.linhas) do marcada = marcada or w.shown and w.fundo.shown and w.e.prefab == "bonestew" end
    confere(marcada, "e a lista está na folha dela, marcada")
end

print("== Outra pessoa abre a geladeira")
S.Abrir(g1, "outro"); S.Avancar(1.5)
aba(1); S.Avancar(1)
confere(itens_da_janela().berries == nil, "a página perde os ingredientes dela sozinha")
confere(grupo("Geladeira 1").info == "mudou: consulte de novo", grupo("Geladeira 1").info)

print("== Fechar o livro")
M.painel:Fechar(); S.Avancar(1)
confere(S.circulos == 0 and g1.cor == 0 and p1.cor == 0, "sem círculo e sem cores")
confere(#Tela.Textos() == 0, "nada escrito fica na tela: " .. table.concat(Tela.Textos(), " | "))

print(falhas == 0 and "TUDO OK" or (falhas .. " FALHA(S)"))
if falhas > 0 then error(falhas .. " teste(s) falharam", 0) end
