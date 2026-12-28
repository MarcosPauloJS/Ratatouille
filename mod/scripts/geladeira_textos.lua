-- Todos os textos que o jogador lê, num arquivo por idioma em scripts/ratatouille_idiomas/.
--
--   T("nada_na_fila")                        -> "Nada na fila"
--   T("coz_colhendo", { prato = "Bala" })    -> "Colhendo Bala..."       ({prato} no texto)
--   T("pratos", { n = 2 })                   -> "2 pratos"               ({ um = ..., outros = ... })
--
-- Um idioma novo não precisa ter tudo: o que faltar aparece em inglês (e, se faltar lá, em português).
-- Os nomes de itens e pratos não ficam aqui: vêm do próprio jogo, no idioma em que ele estiver.
local LISTA = require "ratatouille_idiomas/lista"

local Textos = { codigo = "pt" }
local idiomas = {}
local function Idioma(codigo)
    if idiomas[codigo] == nil then idiomas[codigo] = require("ratatouille_idiomas/" .. codigo) end
    return idiomas[codigo]
end

local function Existe(codigo)
    for _, c in ipairs(LISTA) do if c == codigo then return true end end
    return false
end

-- Automático: o idioma dos NOMES do jogo. É assim que se percebe também uma tradução instalada
-- como mod (caso do português no PC), que o jogo não informa em lugar nenhum.
local function Detectar()
    for _, c in ipairs(LISTA) do
        for item, nome in pairs(Idioma(c).reconhecer or {}) do
            if STRINGS.NAMES[item] == nome then return c end
        end
    end
    local do_jogo = LOC ~= nil and LOC.GetLocaleCode ~= nil and LOC.GetLocaleCode() or nil
    return do_jogo ~= nil and Existe(do_jogo) and do_jogo or "en"
end

-- codigo = "auto" ou um dos arquivos da pasta
function Textos.Usar(codigo)
    Textos.codigo = codigo ~= nil and codigo ~= "auto" and Existe(codigo) and codigo or Detectar()
end

function Textos.T(chave, v)
    local t = Idioma(Textos.codigo)[chave]
    if t == nil then t = Idioma("en")[chave] end
    if t == nil then t = Idioma("pt")[chave] end
    if t == nil then return "[" .. tostring(chave) .. "]" end        -- chave errada: aparece, não derruba
    if type(t) == "table" then t = v ~= nil and v.n == 1 and t.um or t.outros end
    if v == nil then return t end
    return (string.gsub(t, "{([%w_]+)}", function(k) return v[k] ~= nil and tostring(v[k]) or nil end))
end

return Textos
