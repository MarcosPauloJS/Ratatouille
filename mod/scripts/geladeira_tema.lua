-- O tema em uso: cores, imagens e letra do livro. Os temas são arquivos de dados em
-- scripts/ratatouille_temas/; o que um tema não disser vem do pergaminho.
local Tema = { nome = nil, atlas = nil, fonte = HEADERFONT, fonte_capa = CHATFONT }
local LETRA_DA_CAPA = "imfellitalic"            -- texto da capa, igual em todos os temas

local function Cor(texto)                       -- "#RRGGBB" ou "#RRGGBBAA" -> { r, g, b, a }
    local function Par(i) return tonumber(string.sub(texto, i, i + 1), 16) / 255 end
    return { Par(2), Par(4), Par(6), #texto > 7 and Par(8) or 1 }
end

-- Copia "novo" por cima de "base" (sem mexer nos arquivos), trocando textos de cor por cores
local function Juntar(base, novo)
    local r = {}
    for k, v in pairs(base) do r[k] = v end
    for k, v in pairs(novo) do
        if type(v) == "table" then r[k] = Juntar(type(r[k]) == "table" and r[k] or {}, v)
        elseif type(v) == "string" and string.sub(v, 1, 1) == "#" then r[k] = Cor(v)
        else r[k] = v end
    end
    return r
end

-- O pergaminho, se o tema não existe na lista
local function Existente(nome)
    for _, n in ipairs(require "ratatouille_temas/lista") do if n == nome then return n end end
    return "pergaminho"
end

function Tema.Usar(nome)
    nome = Existente(nome)
    local cores = Juntar({}, require "ratatouille_temas/pergaminho")
    if nome ~= "pergaminho" then cores = Juntar(cores, require("ratatouille_temas/" .. nome)) end
    Tema.nome, Tema.cor = nome, cores
    -- relativo, igual ao do Asset do modmain: o jogo resolve os dois do mesmo jeito
    Tema.atlas = "images/ratatouille_" .. nome .. ".xml"
    Tema.atlas_capa = "images/ratatouille_" .. nome .. "_capa.xml"      -- só a peça "capa", que é grande
end

-- Os arquivos do tema que o modmain precisa declarar
function Tema.Arquivos(com_letra)
    local lista = {
        { "ATLAS", Tema.atlas }, { "IMAGE", "images/ratatouille_" .. Tema.nome .. ".tex" },
        { "ATLAS", Tema.atlas_capa }, { "IMAGE", "images/ratatouille_" .. Tema.nome .. "_capa.tex" },
    }
    if com_letra then
        lista[5] = { "FONT", "fonts/ratatouille_" .. string.lower(Tema.cor.letra) .. ".zip" }
        lista[6] = { "FONT", "fonts/ratatouille_" .. LETRA_DA_CAPA .. ".zip" }
    end
    return lista
end

local function Carregar(letra)
    local apelido = "ratatouille_" .. letra
    local arquivo = softresolvefilepath("fonts/" .. apelido .. ".zip")
    if arquivo == nil then print("[Ratatouille] sem a letra " .. letra); return nil end
    TheSim:LoadFont(arquivo, apelido)
    TheSim:SetupFontFallbacks(apelido, DEFAULT_FALLBACK_TABLE)      -- alfabetos que a letra não tem
    return apelido
end

-- Letra dos títulos e a da capa. Se o arquivo não estiver lá, ou o jogador preferir, fica a do jogo.
function Tema.CarregarLetra()
    Tema.fonte = Carregar(string.lower(Tema.cor.letra)) or Tema.fonte
    Tema.fonte_capa = Carregar(LETRA_DA_CAPA) or Tema.fonte_capa
end

-- Tamanho de um título: cada letra tem a sua medida
function Tema.Titulo(tamanho)
    return Tema.fonte == HEADERFONT and tamanho * 0.86 or tamanho * Tema.cor.letra_escala * 1.25
end

Tema.Usar("pergaminho")
return Tema
