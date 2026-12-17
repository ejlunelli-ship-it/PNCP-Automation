# =============================================================================
# P4_cesta_auditoria.R — homogeneidade da cesta D4 (parecer, item 4: "selecionar
# sem conhecer o preço não demonstra homogeneidade técnica").
#
#  1. Diagnóstico da regra da v1: no banco, a descrição resumida é o nome do PDM,
#     constante dentro de cada CATMAT; o critério "descrição dominante ≥ 90%"
#     é então quase automático (mostra-se a distribuição da parcela dominante).
#  2. Auditoria pela DESCRIÇÃO DETALHADA do item no PDF (X2), sem ler preço nem
#     modo: por família (CATMAT × unidade) com ≥ 10 itens descritos,
#       - assinatura técnica do item = conjunto ordenado de especificações
#         numéricas com unidade (ex.: 500MG, 1L, 30CM) extraídas do texto;
#       - parcela da assinatura modal; nº de assinaturas distintas;
#       - similaridade de Jaccard média dos tokens entre pares de itens (até 200
#         pares sorteados).
#     Regra fixada antes de qualquer estimação: família "homogênea pela descrição
#     detalhada" se parcela modal ≥ 0,8 e Jaccard médio ≥ 0,5 (sensibilidades
#     0,6/0,4 e 0,9/0,6).
#  3. Sensibilidade da associação A5 (100·ln P ~ AF + ln q | UASG + produto ×
#     trimestre), na amostra com descrição detalhada: produto = família (v1) ×
#     produto = família × assinatura técnica; e só famílias homogêneas.
#     (Usa preço; é diagnóstico de robustez, não seleção.)
#  4. Amostra para auditoria EXTERNA cega: 150 famílias estratificadas pela
#     parcela modal, 5 itens cada, com as duas descrições, unidade, quantidade e
#     link do edital no PNCP; sem preço e sem modo. Colunas em branco para o
#     revisor.
# A cesta passa a ser chamada "cesta frequente de catálogo"; a expressão
# "tecnicamente homogênea" deixa de ser usada sem a auditoria do item 4.
# Nota: notas_metodologicas/P4_cesta_auditoria.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R")
abrir_log("P4_cesta_auditoria")
E <- "P4_cesta_auditoria"
ck <- ler_rds("cesta")
cesta <- ck$cesta

# ---------------------------------------------------------------------------
# 1. regra da v1
# ---------------------------------------------------------------------------
it <- ler_trab("itens_base", c("id", "numero_controle_pncp", "numero_item", "produto", "material"))[material == TRUE & !is.na(produto)]
ds <- ler_itens(c("id", "descricao_resumida"), desc = TRUE)
it <- ds[it, on = "id"]; rm(ds); gc(FALSE)
it <- it[produto %in% cesta$familia]
norm_txt <- function(x) { x <- toupper(iconv(x, "UTF-8", "ASCII//TRANSLIT")); x <- gsub("[^A-Z0-9,.%/ ]", " ", x); gsub("\\s+", " ", trimws(x)) }
dom <- it[!is.na(descricao_resumida), .N, by = .(produto, d = norm_txt(descricao_resumida))][order(produto, -N)][
  , .(parcela_dominante_resumida = N[1] / sum(N), variantes_resumida = .N), by = produto]
salvar_csv(dom[, .(familias = .N, pct_parcela_ge_90 = 100 * mean(parcela_dominante_resumida >= .9),
                   pct_uma_unica_descricao = 100 * mean(variantes_resumida == 1),
                   mediana_parcela = median(parcela_dominante_resumida))], E, "1_regra_v1_descricao_resumida")

# ---------------------------------------------------------------------------
# 2. descrição detalhada do PDF
# ---------------------------------------------------------------------------
pa <- ler_trab("parser", c("parser_rowid", "numero_controle_pncp", "numero_item", "status_integracao"))[status_integracao == "associado"]
dp <- ler_trab("descricoes_pdf")
pa <- dp[pa, on = "parser_rowid"][!is.na(descricao_item) & nchar(descricao_item) >= 5]
pa <- unique(pa, by = c("numero_controle_pncp", "numero_item"))
rm(dp); gc(FALSE)
it <- pa[, .(numero_controle_pncp, numero_item, desc_pdf = descricao_item)][it, on = .(numero_controle_pncp, numero_item)]
rm(pa); gc(FALSE)
UNID <- "(MG|MCG|G|KG|ML|L|LT|LITROS?|CM|MM|M|M2|M3|UI|%|W|V|MAH|GB|TB|POL|FOLHAS?|FLS|UN|UNID|UNIDADES?|CAPS|COMP)"
assin <- function(x) {
  x <- norm_txt(x)
  m <- regmatches(x, gregexpr(paste0("[0-9]+([.,][0-9]+)?\\s?", UNID, "\\b"), x))
  vapply(m, function(v) if (!length(v)) "" else paste(sort(unique(gsub("\\s", "", gsub(",", ".", v)))), collapse = ";"), "")
}
tok <- function(x) lapply(strsplit(norm_txt(x), " "), function(v) unique(v[nchar(v) >= 2]))
itd <- it[!is.na(desc_pdf)]
itd[, assinatura := assin(desc_pdf)]
set.seed(SEMENTE)
fam <- itd[, {
  tab <- sort(table(assinatura), decreasing = TRUE)
  tk <- tok(if (.N > 60) desc_pdf[sample.int(.N, 60)] else desc_pdf)
  np <- length(tk)
  jac <- if (np >= 2) { pr <- t(combn(np, 2)); if (nrow(pr) > 200) pr <- pr[sample.int(nrow(pr), 200), , drop = FALSE]
    mean(apply(pr, 1, function(ij) { a <- tk[[ij[1]]]; b <- tk[[ij[2]]]; if (!length(union(a, b))) NA_real_ else length(intersect(a, b)) / length(union(a, b)) }), na.rm = TRUE) } else NA_real_
  .(itens_descritos = .N, assinatura_modal = names(tab)[1], parcela_modal = as.numeric(tab[1]) / .N,
    assinaturas = length(tab), jaccard_medio = jac)
}, by = produto][itens_descritos >= 10]
fam <- cesta[fam, on = c(familia = "produto")]
regra <- function(pm, jm) fam$parcela_modal >= pm & fam$jaccard_medio >= jm
fam[, `:=`(homog_base = regra(.8, .5), homog_branda = regra(.6, .4), homog_rigorosa = regra(.9, .6))]
salvar_csv(fam, E, "2_familias_descricao_detalhada")
salvar_csv(fam[, .(familias = .N, itens_descritos = sum(itens_descritos), parcela_modal_mediana = median(parcela_modal),
                   jaccard_mediano = median(jaccard_medio, na.rm = TRUE),
                   pct_homog_base = 100 * mean(homog_base, na.rm = TRUE), pct_homog_branda = 100 * mean(homog_branda, na.rm = TRUE),
                   pct_homog_rigorosa = 100 * mean(homog_rigorosa, na.rm = TRUE)), by = .(classe_hom, nivel)], E, "2_resumo_por_classe")
salvar_csv(data.table(familias_na_cesta = nrow(cesta), familias_com_10_itens_descritos = nrow(fam),
                      itens_cesta = nrow(it), itens_com_descricao_pdf = nrow(itd)), E, "2_cobertura")

# ---------------------------------------------------------------------------
# 3. sensibilidade da associação (usa preço; diagnóstico)
# ---------------------------------------------------------------------------
pr <- ler_trab("preco", c("numero_controle_pncp", "numero_item", "produto", "uasg6", "cnpj", "modo", "lnP", "lnq", "trim_abe"))[modo %in% c("A", "AF") & produto %in% cesta$familia]
cob <- itd[, .(numero_controle_pncp, numero_item, assinatura)][pr, on = .(numero_controle_pncp, numero_item)]
salvar_csv(cob[, .(itens = .N, pct_com_descricao_pdf = 100 * mean(!is.na(assinatura))), by = modo], E, "3_cobertura_por_modo")
d <- cob[!is.na(assinatura)][, `:=`(AF = as.integer(modo == "AF"), y = 100 * lnP, prod_sig = paste(produto, assinatura, sep = "#"))]
d <- fam[, .(familia, homog_base, homog_rigorosa)][d, on = c(familia = "produto")]
estA <- function(f, dd, rot) { m <- feols(as.formula(f), dd, cluster = ~cnpj, fixef.rm = "singletons", notes = FALSE, warn = FALSE)
  coef_tab(m, "AF", rot)[, G := uniqueN(dd$cnpj[obs(m)])] }
sens <- rbind(
  estA("y ~ AF + lnq | uasg6 + familia^trim_abe", d, "produto = família (v1), itens com descrição PDF"),
  estA("y ~ AF + lnq | uasg6 + prod_sig^trim_abe", d, "produto = família × assinatura técnica"),
  estA("y ~ AF + lnq | uasg6 + familia^trim_abe", d[homog_base == TRUE], "só famílias homogêneas (regra base)"),
  estA("y ~ AF + lnq | uasg6 + familia^trim_abe", d[homog_rigorosa == TRUE], "só famílias homogêneas (regra rigorosa)"),
  estA("y ~ AF + lnq | uasg6^familia + familia^trim_abe", d, "UASG×família (dentro do comprador)"),
  estA("y ~ AF + lnq | uasg6^prod_sig + prod_sig^trim_abe", d, "UASG×família×assinatura"))
salvar_csv(sens, E, "3_sensibilidade_associacao")

# ---------------------------------------------------------------------------
# 4. amostra para auditoria externa cega
# ---------------------------------------------------------------------------
link <- function(ncp) { p <- regmatches(ncp, regexec("^([0-9]{14})-[0-9]+-0*([0-9]+)/([0-9]{4})$", ncp))
  vapply(p, function(z) if (length(z) == 4) sprintf("https://pncp.gov.br/app/editais/%s/%s/%s", z[2], z[4], z[3]) else NA_character_, "") }
# tercis pela posição (muitas famílias empatam em parcela_modal = 1, o que deixa os quantis repetidos);
# empates desfeitos em ordem aleatória com semente fixa
set.seed(SEMENTE + 3L)
fam[, estrato := factor(c("baixa", "média", "alta")[pmin(3L, 1L + ((frank(parcela_modal, ties.method = "random") - 1L) * 3L) %/% .N)],
                        levels = c("baixa", "média", "alta"))]
set.seed(SEMENTE + 4L)
am_f <- fam[, .SD[sample.int(.N, min(.N, 50L))], by = estrato]
am <- itd[produto %in% am_f$familia][, .SD[sample.int(.N, min(.N, 5L))], by = produto]
un_med <- ler_trab("itens_base", c("numero_controle_pncp", "numero_item", "unidade_medida", "quantidade"))
am <- un_med[am, on = .(numero_controle_pncp, numero_item)]
am <- am_f[, .(familia, estrato, classe_hom, parcela_modal, assinatura_modal)][am, on = c(familia = "produto")]
am <- am[, .(familia, estrato_parcela_modal = estrato, classe_hom_v1 = classe_hom, numero_controle_pncp, numero_item,
             link_edital_pncp = link(numero_controle_pncp), descricao_catalogo = descricao_resumida, descricao_pdf = desc_pdf,
             unidade_medida, quantidade, assinatura_extraida = assinatura,
             revisor_mesmo_produto_tecnico_SN = "", revisor_embalagem_unidade_compativel_SN = "", revisor_observacao = "")]
setorder(am, estrato_parcela_modal, familia)
salvar_csv(am, E, "4_amostra_auditoria_externa_cega")
fechar_log()
