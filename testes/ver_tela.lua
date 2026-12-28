-- Cenas para ver a TELA do mod sem abrir o jogo (ver ver_tela.py). Devolve { nome = desenho }.
local dir, tema, idioma = ...
local real = _G
require("cooking")
local M = dofile(dir .. "/../testes/jogo_falso.lua")(dir, real)
local S, Tela = M.S, M.Tela
if idioma == "pt" then                                  -- nomes do jogo em português (os que aparecem)
    local N = real.STRINGS.NAMES
    for k, v in pairs({ CARROT = "Cenoura", MEAT = "Carne", BERRIES = "Frutas silvestres", ICE = "Gelo", MONSTERMEAT = "Carne de monstro",
        MEATBALLS = "Almôndegas", HONEY = "Mel", TWIGS = "Gravetos", EGGPLANT = "Berinjela", BUTTER = "Manteiga", HONEYHAM = "Presunto com mel",
        KABOBS = "Espetinho", COOKEDMEAT = "Carne assada", MEAT_DRIED = "Charque", FISHMEAT = "Peixe cru", DRAGONFRUIT = "Pitaia",
        DRAGONPIE = "Torta de pitaia", STUFFEDEGGPLANT = "Berinjela recheada", BONESTEW = "Ensopado de carne" }) do N[k] = v end
end
S.Geladeira("g1", 5, 0, { { "meat", 6 }, { "berries", 10 }, { "ice", 8 }, { "monstermeat", 2 }, { "eggplant", 4 }, { "honey", 12 }, { "butter", 1 } })
S.Geladeira("g2", 0, 9, { { "meat", 1 }, { "carrot", 23 }, { "dragonfruit", 3 }, { "twigs", 5 }, { "fishmeat", 2 }, { "red_cap", 7 }, { "bird_egg", 6 }, { "goatmilk", 2 }, { "corn", 3 } })
S.Geladeira("g3", 9, 9, {})
S.Panela("p1", -5, 0)
S.Fogueira("f", -5, 5)
S.Varal("v", 5, -5, { "fish" })
for i, it in ipairs({ { "twigs", 10 }, { "seeds", 5 }, { "meat", 2 }, { "batwing", 1 }, { "onion", 2 } }) do S.J.slots[i] = S.Item(it[1], it[2]) end
M.Ligar({ tema = tema, idioma = idioma })
local cenas, ordem = {}, {}
local function Foto(nome)
    local t = {}
    for i, d in ipairs(Tela.Desenho()) do d.inst = nil; t[i] = d end
    cenas[nome] = t
    ordem[#ordem + 1] = nome
end
M.teclas[108]()
M.Dados().ao_apertar_botao("consultar")
S.Avancar(30)
Foto("1_ingredientes")
M.Aba(2); S.Avancar(2)
Foto("2_cozinha_vazia")
local function Abrir(prefab) for _, e in ipairs(M.Dados().abas[2].itens) do if e.prefab == prefab then M.Dados().ao_abrir(e); return end end error(prefab) end
Abrir("meatballs"); M.Dados().ao_apertar_botao("automatico"); M.Dados().ao_apertar_botao("colocar")
Abrir("cookedmeat"); if #M.Dados().ficha.postos == 1 then M.Dados().ao_apertar_botao("colocar") end
Abrir("meatballs"); M.Dados().ao_apertar_botao("automatico")
Foto("3_cozinha_receita")
M.Dados().ao_abrir_versoes(); Foto("4_cozinha_versoes")
M.Dados().ao_abrir_versoes(); Abrir("cookedmeat"); Foto("5_cozinha_assar")
Abrir("meatballs"); M.Dados().ao_apertar_botao("automatico"); M.Dados().ao_apertar_botao("preparar"); S.Avancar(9)
M.Aba(3)
for _, e in ipairs(M.Dados().abas[3].itens) do if e.prefab == "dragonpie" then M.Livro().pagina.escolhida = e end end
M.Livro().pagina:Atualizar(); Foto("6_grimorio")
M.Aba(4); Foto("7_legenda")
M.Livro().pagina.aberto = 3; M.Livro().pagina:Atualizar(); Foto("8_legenda_aberta")
M.Aba(5); Foto("90_capa")
M.painel:Fechar(); Foto("9_fechado")
return cenas
