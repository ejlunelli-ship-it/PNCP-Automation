# =============================================================================
# 05_selecao.R — M4: seleção no resultado homologado e na mensuração.
#  1. Funil por modo e, nas janelas do C1, por evento (tratada pré/pós e controles)
#  2. Efeito da troca sobre a observabilidade (mesmo desenho C1: eventos,
#     controles e pesos da V2), com itens não homologados mantidos no desfecho
#  3. Motivos da ausência de índice; covariáveis pré-tratamento das compras com
#     e sem índice. Itens fracassados NÃO recebem preço zero.
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R"); source("R/00_c1_dependencia.R")
source("R/00_indices.R")
abrir_log("05_selecao")
E <- "05_selecao"
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal"); xc <- readRDS(file.path(DIR_TRAB, "x_c1.rds")); x0 <- xc$x0
un <- b$un; cp <- b$cp; T <- b$T; AB <- pp$AB; evm <- pp$evm

it <- ler_trab("itens_base", c("numero_controle_pncp", "numero_item", "modo", "material", "catmat", "produto", "unidade_norm", "menor_preco",
                               "decidido", "homol", "fracassado", "deserto", "P", "grupo", "quantidade", "sigilo", "srp", "medico"))
it <- it[modo %in% c("A", "AF")]
pe <- ler_trab("preco", c("numero_controle_pncp", "numero_item", "e", "e_bruto"))[, na_base := TRUE]
it <- pe[it, on = .(numero_controle_pncp, numero_item)]; rm(pe); gc(FALSE)
it[, motivo := fcase(
  !material %in% TRUE, "serviço",
  is.na(catmat), "material sem CATMAT",
  is.na(produto), "sem unidade de fornecimento",
  !menor_preco %in% TRUE, "critério diferente de menor preço",
  !decidido %in% TRUE, "não decidido (em andamento/outro)",
  fracassado %in% TRUE, "fracassado",
  deserto %in% TRUE, "deserto",
  !homol %in% TRUE, "outra situação",
  is.na(P), "homologado sem P > 0",
  grupo %in% TRUE, "em lote",
  !na_base %in% TRUE, "fora da base de preço (UASG/CNPJ/data/modo)",
  is.na(e_bruto), "referência insuficiente (< 5 itens ou < 3 UASGs)",
  is.na(e) & abs(e_bruto) > CORTE, "índice extremo (|e| > 100 ln 10)",
  default = "com índice")]
# desfechos de observabilidade por compra (% dos itens)
oc <- it[, .(n_itens = .N, pct_decidido = 100 * mean(decidido %in% TRUE), pct_homologado = 100 * mean(homol %in% TRUE),
             pct_P_positivo = 100 * mean(!is.na(P)), pct_produto = 100 * mean(material %in% TRUE & !is.na(produto)),
             pct_com_indice = 100 * mean(!is.na(e)), pct_fracassado = 100 * mean(fracassado %in% TRUE), pct_deserto = 100 * mean(deserto %in% TRUE),
             compra_com_indice = 100 * as.numeric(any(!is.na(e))), lnq_medio = mean(log(quantidade[quantidade > 0])),
             sigilo = 100 * mean(sigilo %in% 1L), srp = 100 * srp[1], medico = 100 * mean(medico %in% TRUE)), by = numero_controle_pncp]
oc <- cp[, .(numero_controle_pncp, ui, ti, modo, e)][oc, on = "numero_controle_pncp", nomatch = 0]
oc[is.na(ti) | ti < 1 | ti > b$T_out, c("pct_decidido", "pct_homologado", "pct_P_positivo", "pct_produto", "pct_com_indice", "pct_fracassado", "pct_deserto", "compra_com_indice") := NA]

# 1. funil por modo -------------------------------------------------------------------
salvar_csv(it[, .N, by = .(modo, motivo)][, pct := 100 * N / sum(N), by = modo][order(modo, -N)], E, "1_motivos_ausencia_indice_por_modo")
# nas janelas do C1: tratadas (pré/pós) e controles
pz <- pares_de(x0)
cw <- oc[!is.na(ti), .(numero_controle_pncp, ui, ti)]
jw <- pz[cw, on = c(u = "ui"), allow.cartesian = TRUE, nomatch = 0][ti >= t - 6 & ti <= t + 5]
jw[, meia := fifelse(ti < t, "pré", "pós")]
jw <- x0$r[, .(i, s)][jw, on = "i"]
ji <- unique(jw[, .(numero_controle_pncp, papel, meia, sentido = fifelse(s == 1L, "A→AF", "AF→A"))])
fun <- it[, .(numero_controle_pncp, motivo)][ji, on = "numero_controle_pncp", allow.cartesian = TRUE, nomatch = 0]
salvar_csv(fun[, .N, by = .(sentido, papel, meia, motivo)][, pct := 100 * N / sum(N), by = .(sentido, papel, meia)][order(sentido, papel, meia, -N)],
           E, "1_funil_janelas_C1")

# 2. efeito da troca sobre a observabilidade ---------------------------------------------
Oe <- matrizes_desfecho(cp[!is.na(ti) & ti >= 1 & ti <= T], "e", un$ui, T)
ys <- c("pct_decidido", "pct_homologado", "pct_P_positivo", "pct_produto", "pct_com_indice", "pct_fracassado", "pct_deserto", "compra_com_indice")
obs <- rbindlist(lapply(ys, function(y) {
  Oy <- matrizes_desfecho(oc[!is.na(ti) & ti >= 1 & ti <= T], y, un$ui, T)
  x <- contrastes(evm, Oy, b, ab = AB, O_am = Oe)
  resumo_x(x, AB, y, B = 4999L)[, desfecho := y]
}), fill = TRUE)
obs[, p_if_holm := holm(p_if)][, p_boot_holm := holm(p_boot)]
salvar_csv(obs, E, "2_efeito_troca_observabilidade")
# a mesma pergunta só com a tratada: pré × pós por sentido (descritivo)
tp <- jw[papel == "tratada", .(numero_controle_pncp, i, meia, sentido = fifelse(s == 1L, "A→AF", "AF→A"))]
tp <- oc[tp, on = "numero_controle_pncp"]
salvar_csv(tp[, lapply(.SD, mean, na.rm = TRUE), by = .(sentido, meia), .SDcols = ys][order(sentido, meia)], E, "2_tratadas_pre_pos_descritivo")

# 3. covariáveis pré-tratamento das compras com e sem índice ------------------------------
salvar_csv(oc[!is.na(ti) & ti <= b$T_out, .(compras = .N, n_itens_medio = mean(n_itens), lnq_medio = mean(lnq_medio[is.finite(lnq_medio)]),
                                            pct_sigilo = mean(sigilo), pct_srp = mean(srp, na.rm = TRUE), pct_medico = mean(medico)),
              by = .(modo, tem_indice = !is.na(e))][order(modo, tem_indice)], E, "3_compras_com_sem_indice")
salvar_json(list(
  ipw_aipw = "não executado para o C1: a observabilidade (homologação, P > 0) pode ser afetada pelo modo, ou seja, é pós-tratamento; não há variável que afete a observabilidade e não o preço (exclusão) nem sobreposição verificável no nível da compra para justificar IPW/AIPW como correção causal.",
  limites_lee = "não executados: o desenho é um DiD empilhado com controles reutilizados; o aparo de Lee pressupõe um único contraste tratado × controle com seleção monotônica no nível do indivíduo. Não há regra de aparo válida para Δ_tratada − média(Δ_controles) com populações selecionadas diferentes em quatro células (tratada/controle × pré/pós). Reporta-se o efeito sobre a observabilidade (item 2), que mostra o tamanho da seleção.",
  economia = "itens fracassados/desertos não têm preço; nenhum preço zero é imputado e nenhuma economia fiscal é inferida de preços condicionais à homologação."),
  E, "3_decisoes_selecao")
fechar_log()
