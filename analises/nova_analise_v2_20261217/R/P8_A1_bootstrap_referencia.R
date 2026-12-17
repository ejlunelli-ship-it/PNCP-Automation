# =============================================================================
# P8_A1_bootstrap_referencia.R — A1, desfecho C (P/M), com a referência M
# RECALCULADA em cada réplica do bootstrap (parecer, item 4: na v1 a mediana de
# referência ficava fixa e a inferência era condicional a ela).
#
# M = mediana, no produto × mês × UF, das medianas por compra (pm) de OUTROS
# CNPJs (≥ 5 compras de ≥ 2 CNPJs). Na réplica, os CNPJs sorteados entram com a
# sua multiplicidade m: M passa a ser a mediana do vetor em que cada pm aparece
# m vezes (mesma definição da função median() do R, que faz a média dos dois
# valores centrais quando o total é par), e a regra mínima conta compras e
# CNPJs distintos sorteados. C = P/M é recalculado; o Δ padronizado usa os
# estratos com os dois modos na réplica, com os itens ponderados por m.
# Compara: IC do bootstrap com M fixo (como na v1) e com M recalculado, na
# especificação mensal principal (classes prioritárias). B = 999.
# Nota: notas_metodologicas/P8_A1_bootstrap_referencia.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_amostras.R"); source("R/00_fatores.R")
abrir_log("P8_A1_bootstrap_referencia")
E <- "P8_A1_bootstrap_referencia"
B <- as.integer(Sys.getenv("P8_B", "999"))
d <- amostra_painel("prioritarias", c("A", "AF"))[!is.na(uf)]
d[, cel := paste(produto, mes_abe, uf, sep = "#")]
pc <- d[, .(pm = median(P)), by = .(cel, cnpj, numero_controle_pncp)]
# pares (célula, CNPJ alvo, compra doadora de outro CNPJ), ordenados por pm
alvos <- unique(d[, .(cel, cnpj_alvo = cnpj)])
pares <- pc[alvos, on = "cel", allow.cartesian = TRUE][cnpj != cnpj_alvo]
setorder(pares, cel, cnpj_alvo, pm)
msg("pares alvo × doador: ", nrow(pares))

mediana_ponderada <- function(pr_, m) {
  # pr_: pares ordenados; m: multiplicidade por CNPJ doador (vetor nomeado)
  z <- pr_[, .(cel, cnpj_alvo, cnpj, pm, w = m[cnpj])][w > 0]
  z[, `:=`(W = sum(w), nc = uniqueN(cnpj)), by = .(cel, cnpj_alvo)]
  z <- z[W >= 5 & nc >= 2]
  z[, cw := cumsum(w), by = .(cel, cnpj_alvo)]
  # posições centrais do vetor replicado: k1 = ceiling(W/2), k2 = floor(W/2) + 1
  z[, .(M = (pm[which(cw >= ceiling(W[1] / 2))[1]] + pm[which(cw >= floor(W[1] / 2) + 1)[1]]) / 2),
    by = .(cel, cnpj_alvo)]
}
delta_C <- function(Mref, mult = NULL) {
  x <- Mref[d, on = .(cel, cnpj_alvo = cnpj), nomatch = 0]
  x[, C := P / M]
  x[, w := if (is.null(mult)) 1 else mult[cnpj_alvo]]
  x <- x[w > 0]
  s <- x[, .(m = sum(w * C) / sum(w)), by = .(cel, AF)]
  ok <- s[, .N, by = cel][N == 2, cel]
  s <- s[cel %in% ok]
  s[AF == 1, mean(m)] - s[AF == 0, mean(m)]
}
cj <- unique(d$cnpj); um <- setNames(rep(1L, length(cj)), cj)
M0 <- mediana_ponderada(pares, um)
# conferência com a mediana exata da v1 (mediana_sem)
chk <- pc[, { m <- mediana_sem(pm, cnpj, min_itens = 5L, min_cnpj = 2L); .(cnpj_alvo = names(m), Mv1 = unname(m)) }, by = cel]
cmp <- M0[chk, on = .(cel, cnpj_alvo), nomatch = 0]
msg(sprintf("conferência da mediana ponderada com a da v1: %d células-alvo, diferença máxima %.2e", nrow(cmp), max(abs(cmp$M - cmp$Mv1))))
est <- delta_C(M0)
set.seed(SEMENTE)
reps <- matrix(NA_real_, B, 2, dimnames = list(NULL, c("M_fixo", "M_recalculado")))
for (bb in seq_len(B)) {
  mm <- tabulate(sample.int(length(cj), length(cj), TRUE), length(cj)); names(mm) <- cj
  reps[bb, 1] <- delta_C(M0, mm)
  reps[bb, 2] <- delta_C(mediana_ponderada(pares, mm), mm)
  if (bb %% 100 == 0) msg("réplica ", bb)
}
out <- rbindlist(lapply(colnames(reps), function(k) { z <- reps[, k]; z <- z[is.finite(z)]
  data.table(bootstrap = k, delta = est, ep = sd(z), ic_perc_inf = quantile(z, .025), ic_perc_sup = quantile(z, .975),
             ic_basico_inf = 2 * est - quantile(z, .975), ic_basico_sup = 2 * est - quantile(z, .025),
             p_centrado = (sum(abs(z - est) >= abs(est)) + 1) / (length(z) + 1), B = length(z)) }))
out[, `:=`(celulas_conferidas = nrow(cmp), dif_max_mediana_v1 = max(abs(cmp$M - cmp$Mv1)))]
salvar_csv(out, E, "A1_C_bootstrap_M_fixo_vs_recalculado")
fechar_log()
