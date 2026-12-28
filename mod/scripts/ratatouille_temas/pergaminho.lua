-- Tema original. É também a base: o que um tema não disser vem daqui.
-- Cores em "#RRGGBB" ou "#RRGGBBAA". As imagens são desenhadas com estas cores por
-- ferramentas/gerar_tema.py; mudou uma cor do livro, rode o gerador de novo.
return {
    nome = { pt = "Pergaminho", en = "Parchment" },

    -- Letra dos títulos (arquivo de ferramentas/arte/fontes) e o tamanho dela em relação ao normal
    letra = "GrenzeGotisch",
    letra_escala = 1,
    -- Enfeites: "manchas" ou "luas" nas páginas, "losango" ou "coracao" nas divisórias e
    -- cantoneiras, "quadrados" ou "estrela" no círculo da panela
    enfeite = "manchas",
    divisoria = "losango",
    circulo = "quadrados",
    redondo = false,                    -- botões e espaços de cantos redondos
    icone_legenda = "pentagrama",       -- ícone da aba Legenda

    -- Capa
    couro = { "#5E2420", "#3A1413", "#551F1C" }, couro_borda = "#1A0807", costura = "#C9A050",
    metal = { "#E6C675", "#9A7230" }, metal_borda = "#3A260C", pino = { "#6E4E1C", "#F0D891" },
    -- Fita marca-página que fecha o livro: { em cima, meio, ponta }
    fita = { "#6E1713", "#A0352B", "#8C1D18" }, fita_borda = "#36110E", fita_costura = "#E6C67599", fita_texto = "#F3E3BD",
    -- Páginas
    folhas = { "#A07C48", "#C4A06A", "#D8BC88" }, folhas_borda = "#6B4A26",
    pagina = { "#D9BC85", "#EFDDB7", "#EBD7AE", "#B8925A" }, pagina_borda = "#7A5630",
    pagina_sombra = "#9A6A3266", dobra = "#3A200E88",
    mancha = "#A8733A29", marca = "#8A5A2A21", moldura = "#5B3D26",
    -- Abas: { fechada, borda, aberta }
    abas = {
        ingredientes = { "#2F4A3A", "#16251C", "#3F6E54" },
        cozinha      = { "#6B2A24", "#36110E", "#A0352B" },
        grimorio     = { "#27405E", "#111E2E", "#356092" },
        legenda      = { "#6B4A17", "#35230A", "#95691F" },
        capa         = { "#4A2C4E", "#231226", "#6E4473" },
    },
    -- Livro fechado: a capa inteira (aba Capa) e a miniatura dela (o botão que abre o livro)
    capa = {
        desenho = "emblema",            -- "emblema" (círculos e losango) ou "laco" (círculo fino, laço e estrelas)
        fundo = { { "#1E0A09", 0 }, { "#5E2420", 0.1 }, { "#4A1B18", 0.16 }, { "#5A221E", 1 } },
        fundo_em_pe = false,            -- true: as cores do fundo vão de cima para baixo
        lombada = false,                -- ou uma cor "#RRGGBB", para sombrear a lombada
        borda = "#1A0807", linha = "#C9A050", costura_forca = 0.6,
        metal = { "#E6C675", "#9A7230" },
        titulo = "#C9A050", titulo_letra = "Grenze Gotisch", titulo_tamanho = 74, titulo_base = 166,
        pedido = "#EBD7AE", pedido_y = 616,     -- "Favorite na Steam...": cor e altura (meio da linha)
        disco = { "#2A0F0E", "#2A0F0E" }, brasa = false, -- fundo da panela e a cor do brilho atrás dela
        panela = "#C9A050", categorias = "#C9A050",
        laco = { "#B96F8E", "#6B3A55", "#DDA9BE" },
    },
    aba_texto = "#F5E8CB", aba_texto_aberta = "#FFF6DF", aba_filete = "#E6C675AA",

    -- Tinta
    tinta = "#2A1910", suave = "#5B3D26", rubrica = "#8C1D18",
    vida = "#8C1D18", fome = "#6B3A00", sani = "#1F3F7A",
    linha = "#5B3D26", apagado = "#A07C48",
    selecao = "#8C1D1822", selecao_borda = "#8C1D18",
    -- Espaços e botões
    claro = "#F5E8CB", claro_borda = "#5B3D26",
    primario = "#7A1A16", primario_borda = "#C9A050", primario_texto = "#F5E8CB",
    dourado = { "#E6C675", "#C9A050" }, dourado_texto = "#2A1910",
    escuro = "#2A0F0E", escuro_borda = "#C9A050",
    -- Fila (em cima do couro)
    fila = "#1D0A09CC", fila_borda = "#6E4E1C", fila_texto = "#F5E8CB", fila_suave = "#CDB694",
    -- Sinais da fila: { cor, tinta do símbolo }
    sinais = {
        espera     = { "#8FC7F2", "#12293B" },
        fila       = { "#CDB694", "#2A1910" },
        preparando = { "#EBC85C", "#352015" },
        cozinhando = { "#E8792B", "#2A1005" },
        falhou     = { "#D9382B", "#FFFFFF" },
        pausado    = { "#FFC27A", "#2A1005" },
    },
    falhou_texto = "#FF9A86",           -- "Omelete: faltou ovo", em cima da fila
    -- Selos de cera: { cera, desenho }
    selos = {
        carne = { "#8E1F18", "#FBEBCB" }, legume = { "#A8541A", "#FBEBCB" }, fruta = { "#7E2A5C", "#FBEBCB" },
        peixe = { "#285C86", "#FBEBCB" }, adocante = { "#7E5A10", "#FBEBCB" }, especifico = { "#2B2422", "#F5E8CB" },
    },
    selo_papel = "#FBF1DC", selo_papel_tinta = "#2A1910", selo_contorno = "#1E0A07",
}
