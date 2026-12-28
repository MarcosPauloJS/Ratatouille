-- O mod inteiro fora do jogo: modmain + painel + livro + área + cozinheiro, no mundo do simulador.lua
-- e na tela do motor.lua. Quem usa monta o mundo primeiro e chama M.Ligar(opções).
-- opções = o que o jogador escolheu em "Configurar" (o que faltar fica no padrão).
return function(dir, real)
    local S = dofile(dir .. "/../testes/simulador.lua")(dir, real)
    local Tela = dofile(dir .. "/../testes/motor.lua")(dir, real, S)
    local M = { S = S, Tela = Tela, teclas = {}, postinits = {}, chat = {}, frames = {}, relogio = os.clock }
    M.cfg = { key = "KEY_L", key_receitas = "KEY_K", alcance = 20, include_saltbox = true, display = "janela",
              tema = "pergaminho", idioma = "pt", letra = "tema" }

    function M.Ligar(opcoes)
        for k, v in pairs(opcoes or {}) do assert(M.cfg[k] ~= nil, k); M.cfg[k] = v end
        S.extra.TheInput.AddKeyUpHandler = function(_, k, f) M.teclas[k] = f end
        local G = setmetatable({
            KEY_L = 108, KEY_K = 107, TheInput = S.extra.TheInput, TheFrontEnd = Tela.frente, ThePlayer = S.jogador,
            ChatHistory = { SendCommandResponse = function(_, s) M.chat[#M.chat + 1] = s end },
            StartThread = function(fn)
                local co = coroutine.create(fn)
                while coroutine.status(co) ~= "dead" do
                    local t0 = M.relogio()
                    local ok, erro = coroutine.resume(co)
                    if not ok then error(debug.traceback(co, erro)) end
                    M.frames[#M.frames + 1] = M.relogio() - t0
                end
            end,
            Yield = coroutine.yield,
            Asset = function(tipo, arq) return { tipo = tipo, arq = arq } end,
        }, { __index = function(_, k)
            -- GLOBAL estrito como no DST: ler global inexistente é erro
            local v = rawget(real, k)
            if v == nil then error("GLOBAL." .. tostring(k) .. " não existe (variable is not declared)", 2) end
            return v
        end })
        M.G = G
        local controls = { owner = S.jogador, right_root = Tela.direita, bottomright_root = Tela.canto }
        S.jogador.HUD = { controls = controls, HasInputFocus = function() return false end }
        local env = setmetatable({
            GLOBAL = G, MODROOT = "../mods/Ratatouille/", require = S.Require,
            GetModConfigData = function(k) local v = M.cfg[k]; assert(v ~= nil, "opção que não existe: " .. k); return v end,
            AddClassPostConstruct = function(caminho, fn) assert(caminho == "widgets/controls"); fn(controls) end,
            AddComponentPostInit = function(nome, fn) M.postinits[nome] = fn end,
            -- igual ao env de mods.lua: só isso do Lua padrão
            pairs = pairs, ipairs = ipairs, print = print, math = math, table = table, type = type,
            string = string, tostring = tostring, Class = function() end,
        }, { __index = function(_, k) error("global inexistente no modmain: " .. tostring(k), 2) end })
        local main = assert(loadfile(dir .. "/modmain.lua")); setfenv(main, env); main()
        M.assets = rawget(env, "Assets")
        M.painel = controls.geladeira_painel
        return M
    end
    function M.Livro() return M.painel.conteudo end
    function M.Dados() return M.painel.conteudo.dados end
    function M.Aba(i) M.Livro():MostrarAba(i) end
    return M
end
