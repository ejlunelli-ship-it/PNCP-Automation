# =============================================================================
# 02_fluxo_auditoria.R — M1.2, M1.3 e M4.1: fluxo dos dados do universo do
# Compras.gov.br até C1, A2, A5 e P4, por modo e por ano; auditoria de chaves,
# valores, unidades, lotes, quantidades e extremos; censura do CATMAT; C1 com e
# sem a exclusão |e| > 100·ln 10 e quem move a diferença.
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R"); source("R/00_c1_dependencia.R")
source("R/00_amostras.R"); source("R/00_indices.R")
abrir_log("02_fluxo_auditoria")
E <- "02_fluxo_auditoria"
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal"); xc <- readRDS(file.path(DIR_TRAB, "x_c1.rds")); x0 <- xc$x0
un <- b$un; cp <- b$cp; T <- b$T; AB <- pp$AB

# ---------------------------------------------------------------------------
# 1. Funil do universo de itens até a amostra de preço, por modo e ano
# ---------------------------------------------------------------------------
it <- ler_trab("itens_base", c("numero_controle_pncp", "numero_item", "modo", "uasg6", "cnpj", "ano_abe", "mes_abe", "material",
                               "catmat", "produto", "menor_preco", "decidido", "homol", "fracassado", "deserto", "P", "grupo",
                               "quantidade", "situacao_item", "unidade_norm", "cod_item_catalogo"))
it[, modo := fcoalesce(modo, "outro")]
pr_ids <- ler_trab("preco", c("numero_controle_pncp", "numero_item", "e", "e_bruto"))[, na_base := TRUE]
it <- pr_ids[it, on = .(numero_controle_pncp, numero_item)]
it[, em_preco := na_base %in% TRUE]   # presente em preco.fst (amostra de preço da V1)
# amostras C1 (compras usadas em qualquer meia janela, tratadas ou controles), A2, A5, P4
pares <- pares_de(x0)
cpw <- cp[!is.na(e) & !is.na(ti), .(numero_controle_pncp, ui, ti)]
setkey(cpw, ui)
c1_compras <- unique(pares[, .(u, t)])[cpw, on = c(u = "ui"), allow.cartesian = TRUE, nomatch = 0][ti >= t - 6 & ti <= t + 5, unique(numero_controle_pncp)]
it[, em_C1 := numero_controle_pncp %in% c1_compras & !is.na(e)]
pr <- ler_trab("preco")
dA2 <- amostra_painel("prioritarias", pr = pr)
it[dA2, on = .(numero_controle_pncp, numero_item), em_A2 := TRUE]
ck <- ler_rds("cesta")
a5 <- pr[modo %in% c("A", "AF") & !is.na(e) & produto %in% ck$cesta$familia, .(numero_controle_pncp, numero_item)]
it[a5, on = .(numero_controle_pncp, numero_item), em_A5 := TRUE]
rm(dA2, a5, pr); gc(FALSE)
p4 <- ler_trab("p4_itens", c("numero_controle_pncp", "numero_item", "assinatura"))
it[p4[!is.na(assinatura)], on = .(numero_controle_pncp, numero_item), com_desc_pdf := TRUE]
rm(p4); gc(FALSE)
for (v in c("em_A2", "em_A5", "com_desc_pdf")) set(it, which(is.na(it[[v]])), v, FALSE)
etapas <- quote(list(
  itens = .N, compras = uniqueN(numero_controle_pncp), uasgs = uniqueN(uasg6), cnpjs = uniqueN(cnpj),
  material = sum(material, na.rm = TRUE),
  com_catmat = sum(material & !is.na(catmat), na.rm = TRUE),
  com_produto = sum(material & !is.na(produto), na.rm = TRUE),
  menor_preco = sum(material & !is.na(produto) & menor_preco, na.rm = TRUE),
  decididos = sum(material & !is.na(produto) & menor_preco & decidido, na.rm = TRUE),
  homologados = sum(material & !is.na(produto) & menor_preco & homol, na.rm = TRUE),
  com_P_positivo = sum(material & !is.na(produto) & menor_preco & homol & !is.na(P), na.rm = TRUE),
  fora_de_lote = sum(material & !is.na(produto) & menor_preco & homol & !is.na(P) & !grupo, na.rm = TRUE),
  base_preco = sum(em_preco), com_referencia = sum(!is.na(e_bruto)), com_indice_e = sum(!is.na(e)),
  produtos_com_indice = uniqueN(produto[!is.na(e)]),
  na_amostra_C1 = sum(em_C1), na_amostra_A2 = sum(em_A2), na_amostra_A5 = sum(em_A5),
  A5_com_descricao_pdf = sum(em_A5 & com_desc_pdf)))
fl <- it[, eval(etapas), by = .(modo, ano = ano_abe)][order(modo, ano)]
fl_tot <- it[, eval(etapas), by = .(modo)][, ano := NA_integer_]
fluxo <- rbind(fl, fl_tot)
salvar_csv(fluxo, E, "1_fluxo_por_modo_ano")
# taxas com IC (Wilson) para as etapas de seleção, por modo
wilson <- function(x, n) { p <- x / n; z <- 1.96; d <- 1 + z^2 / n
  c <- (p + z^2 / (2 * n)) / d; h <- z * sqrt(p * (1 - p) / n + z^2 / (4 * n^2)) / d; list(p = 100 * p, inf = 100 * (c - h), sup = 100 * (c + h)) }
tx <- fl_tot[modo %in% c("A", "AF", "FA"), {
  pa <- list(c("decididos", "menor_preco"), c("homologados", "decididos"), c("com_P_positivo", "homologados"),
             c("base_preco", "fora_de_lote"), c("com_referencia", "base_preco"), c("com_indice_e", "com_referencia"), c("A5_com_descricao_pdf", "na_amostra_A5"))
  rbindlist(lapply(pa, function(z) { w <- wilson(get(z[1]), get(z[2])); data.table(taxa = paste(z[1], "/", z[2]), pct = w$p, ic_inf = w$inf, ic_sup = w$sup, n = get(z[2])) }))
}, by = modo]
salvar_csv(tx, E, "1_taxas_de_selecao_por_modo")
# subtotais fecham? (cada etapa ≤ a anterior)
ord <- c("material", "com_catmat", "com_produto", "menor_preco", "decididos", "homologados", "com_P_positivo", "fora_de_lote", "base_preco", "com_referencia", "com_indice_e")
fecha <- fluxo[, .(modo, ano, monotonico = apply(as.matrix(.SD), 1, function(v) all(diff(v) <= 0))), .SDcols = ord]
salvar_csv(fecha, E, "1_conferencia_fluxo_monotonico")

# ---------------------------------------------------------------------------
# 2. Censura do CATMAT e cobertura por mês
# ---------------------------------------------------------------------------
salvar_csv(it[material == TRUE, .(itens_material = .N, pct_com_catmat = 100 * mean(!is.na(catmat)), pct_com_indice = 100 * mean(!is.na(e))),
              by = .(mes = mes_txt(mes_abe))][order(mes)], E, "2_catmat_por_mes")

# ---------------------------------------------------------------------------
# 3. Auditoria de valores, unidades, lotes e extremos
# ---------------------------------------------------------------------------
aud <- it[, .(itens = .N,
              homol_sem_P = sum(homol & is.na(P), na.rm = TRUE),
              quantidade_nao_positiva = sum(!is.na(quantidade) & quantidade <= 0),
              quantidade_ausente = sum(is.na(quantidade)),
              em_lote = sum(grupo, na.rm = TRUE),
              material_sem_unidade = sum(material & !is.na(catmat) & (is.na(unidade_norm) | unidade_norm == ""), na.rm = TRUE),
              duplicatas_chave = .N - uniqueN(paste(numero_controle_pncp, numero_item))), by = modo]
salvar_csv(aud, E, "3_auditoria_valores")
salvar_csv(it[em_preco == TRUE, .(itens = .N, produtos = uniqueN(produto)), by = unidade_norm][order(-itens)][1:60], E, "3_unidades_base_preco")
pr <- ler_trab("preco", c("numero_controle_pncp", "numero_item", "produto", "uasg6", "cnpj", "modo", "e", "e_bruto", "lnP", "ano_abe", "classe"))
pr[, extremo := !is.na(e_bruto) & abs(e_bruto) > CORTE]
salvar_csv(pr[, .(itens = .N, com_e_bruto = sum(!is.na(e_bruto)), extremos = sum(extremo), pct_extremos = 100 * mean(extremo[!is.na(e_bruto)]),
                  p001 = quantile(e_bruto, .001, na.rm = TRUE), p01 = quantile(e_bruto, .01, na.rm = TRUE),
                  p99 = quantile(e_bruto, .99, na.rm = TRUE), p999 = quantile(e_bruto, .999, na.rm = TRUE)),
              by = .(modo, ano_abe)][order(modo, ano_abe)], E, "3_extremos_por_modo_ano")

# ---------------------------------------------------------------------------
# 4. C1 com e sem a exclusão de extremos; quem move a diferença
# ---------------------------------------------------------------------------
cpb <- pr[modo %in% c("A", "AF"), .(e_bruto = mean(e_bruto, na.rm = TRUE), e_v2 = if (all(is.na(e))) NA_real_ else mean(e, na.rm = TRUE)),
          by = numero_controle_pncp][is.nan(e_bruto), e_bruto := NA_real_]
cpx <- cpb[cp[, .(numero_controle_pncp, ui, ti)], on = "numero_controle_pncp"]
cpx[is.na(ti) | ti < 1 | ti > b$T_out, c("e_bruto", "e_v2") := NA]
Ov2 <- matrizes_desfecho(cpx[!is.na(ti) & ti >= 1 & ti <= T], "e_v2", un$ui, T)
Obr <- matrizes_desfecho(cpx[!is.na(ti) & ti >= 1 & ti <= T], "e_bruto", un$ui, T)
evm <- pp$evm
x_v2 <- contrastes(evm, Ov2, b, ab = AB, rotulo = "e V2 (|e| ≤ 100 ln 10)")
x_br_v2am <- contrastes(evm, Obr, b, ab = AB, O_am = Ov2, rotulo = "e sem corte, amostra de eventos/controles da V2")
x_br <- contrastes(evm, Obr, b, ab = AB, rotulo = "e sem corte, amostra própria")
stopifnot(abs(tau_de(x_v2) - tau_de(x0)) < 1e-9)
ext <- rbind(resumo_x(x_v2, AB, x_v2$rotulo), resumo_x(x_br_v2am, AB, x_br_v2am$rotulo), resumo_x(x_br, AB, x_br$rotulo))
salvar_csv(ext, E, "4_C1_com_sem_corte_extremos")
# itens extremos nas janelas do C1: quantos e de quais produtos/órgãos
pz <- pares_de(x0)
cpj <- cp[!is.na(ti), .(numero_controle_pncp, ui, ti)]
jw <- pz[cpj, on = c(u = "ui"), allow.cartesian = TRUE, nomatch = 0][ti >= t - 6 & ti <= t + 5]
jw[, meia := fifelse(ti < t, "pre", "pos")]
ie <- pr[extremo == TRUE, .(numero_controle_pncp, numero_item, produto, cnpj, e_bruto)][jw, on = "numero_controle_pncp", allow.cartesian = TRUE, nomatch = 0]
salvar_csv(data.table(itens_extremos_nas_janelas_C1 = uniqueN(ie[, paste(numero_controle_pncp, numero_item)]),
                      compras_afetadas = uniqueN(ie$numero_controle_pncp), eventos_afetados = uniqueN(ie$i),
                      eventos_com_tratada_afetada = uniqueN(ie[papel == "tratada", i])), E, "4_extremos_nas_janelas_C1")
salvar_csv(unique(ie, by = c("numero_controle_pncp", "numero_item"))[, .(itens = .N, e_bruto_mediano = median(e_bruto)), by = produto][order(-itens)][1:30],
           E, "4_extremos_C1_por_produto")
salvar_csv(unique(ie, by = c("numero_controle_pncp", "numero_item"))[, .(itens = .N), by = cnpj][order(-itens)][1:30],
           E, "4_extremos_C1_por_cnpj")
# contribuição por evento da diferença (sem corte − com corte), mesma amostra de eventos
dd <- merge(x_v2$r[, .(i, k, did_v2 = did, w, s, cnpj)], x_br_v2am$r[, .(k, did_br = did)], by = "k")
dd[, contrib := (w / sum(w)) * s * (did_br - did_v2)]
salvar_csv(dd[order(-abs(contrib))][1:20, .(k, cnpj, s, did_v2, did_br, contrib)], E, "4_eventos_que_movem_a_diferenca")
fechar_log()
