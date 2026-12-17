# =============================================================================
# D4_cesta_padronizada.R — cesta de produtos padronizados (CATMAT × unidade)
#
# PRINCÍPIO DE INDEPENDÊNCIA: a seleção usa só CATMAT, unidade, descrição,
# contagens de compras/UASGs/órgãos, recorrência e qualidade cadastral. Nenhuma
# coluna de preço, desconto, estimado ou modo de disputa é lida até a cesta ser
# congelada (hash). O diagnóstico por modo vem depois, conferindo o hash.
#
# Universo: itens de material com CATMAT válido, Compras.gov.br, Pregão
# Eletrônico, qualquer modo e situação (registro principal). Família = CATMAT ×
# unidade normalizada (grafia; sem converter grandezas).
# Triagem (cenário inicial = principal): compras ≥ 40; UASGs ≥ 15; trimestres ≥ 6;
# anos ≥ 2; UASG dominante ≤ 25%; HHI (compras por UASG) ≤ 0,12; qualidade
# cadastral ≥ 95% (unidade reconhecível e descrição presente).
# Classificação (adaptada; o banco só tem a descrição resumida do catálogo):
#   C: descrição presente < 50% ou unidade irreconhecível ou termo genérico
#      dominante; A: descrição dominante ≥ 90% dos itens, sem marca/
#      compatibilidade/genérico, qualidade ≥ 95% (a exigência de atributos
#      numéricos foi retirada: a descrição resumida é o nome do PDM); B: demais.
# Sensibilidade: grade fatorial de 1.440 combinações e cenários brando/rigoroso.
# Nota: notas_metodologicas/D4_cesta_padronizada.md
# =============================================================================
source("R/00_config.R"); suppressPackageStartupMessages(library(digest))
abrir_log("D4_cesta_padronizada")
E <- "D4_cesta_padronizada"

# leitura SEM colunas de preço ou de modo
it <- ler_trab("itens_base", c("id", "numero_controle_pncp", "material", "catmat", "unidade_norm", "uasg6", "cnpj",
                               "trim_pub", "ano_pub", "d_pub", "situacao_item", "homol", "codigo_pdm", "classe"))
proibidas <- c("P", "R", "valor_unitario_resultado", "valor_unitario_estimado", "modo", "modo_disputa", "desconto")
stopifnot(!any(proibidas %in% names(it)))
fun <- list(itens = nrow(it))
it <- it[material == TRUE]; fun$material <- nrow(it)
it <- it[!is.na(catmat)]; fun$catmat_valido <- nrow(it)
it <- it[!is.na(uasg6)]; fun$uasg_valida <- nrow(it)
it <- it[!is.na(d_pub)]; fun$data_valida <- nrow(it)
it <- it[!is.na(unidade_norm) & unidade_norm != ""]; fun$unidade_presente <- nrow(it)
ds <- ler_itens(c("id", "descricao_resumida"), desc = TRUE)
it <- ds[it, on = "id"]; rm(ds); gc(FALSE)
it[, familia := paste0(catmat, "|", unidade_norm)]

# qualidade cadastral e atributos da descrição
norm_txt <- function(x) gsub("\\s+", " ", trimws(chartr("ÁÀÂÃÉÊÍÓÔÕÚÇ", "AAAAEEIOOOUC", toupper(x))))
it[, desc_n := norm_txt(descricao_resumida)]
it[, desc_ok := !is.na(desc_n) & nchar(desc_n) >= 3]
UNID_OK <- "^(UNIDADE|CAIXA|PACOTE|PECA|FRASCO|AMPOLA|COMPRIMIDO|CAPSULA|ROLO|QUILOGRAMA|LITRO|METRO|GRAMA|MILILITRO|GALAO|FARDO|TUBO|BLOCO|RESMA|SACO|BALDE|BOMBONA|DUZIA|PAR|JOGO|KIT|ENVELOPE|BISNAGA|SERINGA|BOLSA|CONJUNTO|LATA|POTE|CARTELA|FOLHA|TONELADA|METRO QUADRADO|METRO CUBICO|FRASCO-AMPOLA|BARRA|CHAPA|PLACA|BOBINA|CARTUCHO|REFIL|GARRAFA|SACHE|ESTOJO|BLISTER|VIDRO|TABLETE|DRAGEA|ADESIVO|ENVELOPE)\\b"
it[, unid_ok := grepl(UNID_OK, unidade_norm)]
ATR <- "\\d+([.,]\\d+)?\\s?(MG|MCG|G|KG|ML|L|CM|MM|M|%|UI|W|V|POL|FOLHAS|FLS|UN|MEQ|GR)\\b"
GENERICO <- "\\b(DIVERSOS|VARIADOS|OUTROS|CONFORME|ESPECIFICACAO|GENERICO|MATERIAL DE CONSUMO)\\b"
MARCA <- "\\b(MARCA|MODELO|COMPATIVEL|REFERENCIA|REF\\.|ORIGINAL|SIMILAR)\\b"

# estatísticas por família (sem preço nem modo)
fam <- it[, .(compras = uniqueN(numero_controle_pncp), compras_homol = uniqueN(numero_controle_pncp[homol]),
              uasgs = uniqueN(uasg6), orgaos = uniqueN(cnpj), trimestres = uniqueN(trim_pub), anos = uniqueN(ano_pub),
              itens = .N, q_desc = mean(desc_ok), q_unid = mean(unid_ok)), by = familia]
# atenção: HHI e UASG dominante sobre COMPRAS por UASG
domc <- unique(it[, .(familia, uasg6, numero_controle_pncp)])[, .N, by = .(familia, uasg6)][
  , .(uasg_dominante = max(N) / sum(N), hhi = sum((N / sum(N))^2)), by = familia]
fam <- domc[fam, on = "familia"]
dv <- it[desc_ok == TRUE, .N, by = .(familia, desc_n)][order(familia, -N)][
  , .(desc_dominante = desc_n[1], parcela_dominante = N[1] / sum(N), variantes = .N), by = familia]
fam <- dv[fam, on = "familia"]
fam[, `:=`(n_atributos = vapply(regmatches(desc_dominante, gregexpr(ATR, desc_dominante)), length, integer(1)),
           generico = grepl(GENERICO, desc_dominante), marca = grepl(MARCA, desc_dominante))]
fam[is.na(desc_dominante), `:=`(n_atributos = 0L, generico = TRUE, marca = FALSE)]
# No banco, descricao_resumida é o nome do PDM (ex.: "FRUTA"), sem atributos numéricos: a exigência de
# ≥ 2 atributos deixaria a classe A vazia. Regra adaptada (decidida antes de ler qualquer preço, ver desvios):
# A = descrição dominante ≥ 90%, sem marca/compatibilidade/genérico e qualidade cadastral ≥ 95%.
fam[, classe_hom := fcase(q_desc < 0.5 | q_unid < 0.95 | generico, "C",
                          parcela_dominante >= 0.90 & !marca & q_desc >= 0.95, "A",
                          default = "B")]
passa <- function(f, c = 40, u = 15, t = 6, a = 2, d = 0.25, h = 0.12, q = 0.95, freq = "compras")
  f[get(freq) >= c & uasgs >= u & trimestres >= t & anos >= a & uasg_dominante <= d & hhi <= h & q_desc >= q & q_unid >= q, familia]
inicial <- passa(fam); brando <- passa(fam, 20, 10, 4, 2, 0.35, 0.20, 0.90); rigoroso <- passa(fam, 80, 30, 10, 3, 0.15, 0.06)
homol <- passa(fam, freq = "compras_homol")
fam[, `:=`(inicial = familia %in% inicial, brando = familia %in% brando, rigoroso = familia %in% rigoroso,
           inicial_homologados = familia %in% homol)]
cesta <- fam[inicial == TRUE & classe_hom %in% c("A", "B")]
cesta[, nivel := fifelse(classe_hom == "A" & rigoroso, "A_rigoroso", fifelse(classe_hom == "A", "A", "B"))]
setorder(cesta, -compras)
hash <- digest(cesta[, .(familia, classe_hom, nivel)], algo = "sha256")
salvar_csv(cesta, E, "cesta_candidata")
salvar_json(list(hash_sha256 = hash, familias = nrow(cesta), A = sum(cesta$classe_hom == "A"),
                 B = sum(cesta$classe_hom == "B"), A_rigoroso = sum(cesta$nivel == "A_rigoroso"),
                 congelada_em = format(Sys.time()), funil = fun,
                 familias_triagem = list(brando = length(brando), inicial = length(inicial), rigoroso = length(rigoroso),
                                         inicial_homologados = length(homol))), E, "congelamento_cesta")
saveRDS(list(cesta = cesta[, .(familia, classe_hom, nivel)], hash = hash), file.path(DIR_TRAB, "cesta.rds"))
salvar_csv(fam[, .N, by = .(classe_hom, inicial)], E, "classificacao_por_triagem")
salvar_csv(it[familia %in% cesta$familia, .N, by = .(familia, desc_n)][order(familia, -N)], E, "variantes_descricao_cesta")
cob <- it[, .(compras_total = uniqueN(numero_controle_pncp),
              compras_com_item_da_cesta = uniqueN(numero_controle_pncp[familia %in% cesta$familia]))]
salvar_csv(cob, E, "cobertura")

# grade fatorial de sensibilidade (1.440 combinações)
grade <- CJ(c = c(20, 30, 40, 60, 80), u = c(10, 15, 20, 30), t = c(4, 6, 8, 10), a = c(2, 3),
            d = c(.15, .25, .35), h = c(.06, .12, .20))
grade[, familias := mapply(function(c, u, t, a, d, h) length(passa(fam, c, u, t, a, d, h)), c, u, t, a, d, h)]
grade[, jaccard_inicial := mapply(function(c, u, t, a, d, h) { s <- passa(fam, c, u, t, a, d, h)
  length(intersect(s, inicial)) / length(union(s, inicial)) }, c, u, t, a, d, h)]
salvar_csv(grade, E, "sensibilidade_grade")
rm(it); gc(FALSE)

# ---------------------------------------------------------------------------
# Diagnóstico POSTERIOR ao congelamento (lê o modo; não altera a cesta)
# ---------------------------------------------------------------------------
ck <- readRDS(file.path(DIR_TRAB, "cesta.rds"))
stopifnot(identical(digest(ck$cesta, algo = "sha256"), digest(cesta[, .(familia, classe_hom, nivel)], algo = "sha256")))
im <- ler_trab("itens_base", c("numero_controle_pncp", "catmat", "unidade_norm", "material", "uasg6", "modo", "trim_abe"))
im <- im[material == TRUE & !is.na(catmat)][, familia := paste0(catmat, "|", unidade_norm)][familia %in% cesta$familia]
dg <- list(compras_por_modo = as.list(im[, uniqueN(numero_controle_pncp), by = modo][, setNames(V1, fcoalesce(modo, "outro"))]),
           uasgs_com_A_e_AF = im[modo %in% c("A", "AF"), uniqueN(modo), by = uasg6][V1 == 2, .N],
           familias_nos_dois_modos = im[modo %in% c("A", "AF"), uniqueN(modo), by = familia][V1 == 2, .N])
cel <- im[modo %in% c("A", "AF"), .(u = uniqueN(uasg6)), by = .(familia, trim_abe)]
dg$celulas_com_3_ou_mais_uasgs <- cel[u >= 4, .N]; dg$celulas <- nrow(cel)
salvar_json(dg, E, "diagnostico_pos_congelamento")
fechar_log()
