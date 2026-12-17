# =============================================================================
# P7_heterogeneidade_formal.R — testes FORMAIS de diferença entre subgrupos no
# A6 (sigilo) e no A7 (nº de licitantes) (parecer, item 4: "estimar modelos
# separados por subgrupo não equivale a testar diferenças").
#
# A v1 estimou o M3 separadamente em cada subgrupo (a versão com interações não
# cabia em 8 GB). Aqui os modelos continuam separados, mas a covariância ENTRE
# os coeficientes dos subgrupos é obtida pelos escores por cluster (CNPJ):
#   β_j = Σ_i x̃_ij ỹ_ij / Σ x̃²_ij (FWL no subgrupo j);
#   s_jc = Σ_{i∈c, i∈j} x̃_ij ê_ij / Σ x̃²_ij;  V_jk = G/(G−1) Σ_c s_jc s_kc,
# com G = nº de CNPJs da união. Como o mesmo CNPJ aparece em vários subgrupos,
# os β_j são correlacionados, e V captura isso. Testes: Wald de igualdade de
# todos os β_j (χ² com J−1 g.l. e F com (J−1, G−1)) e diferença de cada
# subgrupo para o primeiro nível, com Holm dentro de cada grupo.
# Especificação M3 da v1: y ~ tratamento + ln q + SRP + ln valor da compra
# (+ sigilo no A7) | produto×ano + UF×mês + UASG + modo + benefício; sem o ln do
# valor da compra em D1 e V1, que dependem do estimado.
# Nota: notas_metodologicas/P7_heterogeneidade_formal.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_fatores.R")
abrir_log("P7_heterogeneidade_formal")
E <- "P7_heterogeneidade_formal"
it <- carregar_fator()
pr <- preparar_preco(it); rm(it); gc(FALSE)
pr[, terc_q := cut(frank(quantidade) / .N, c(0, 1/3, 2/3, 1), labels = FALSE, include.lowest = TRUE), by = produto]
FE <- c("produto^ano_pub", "uf^mes_pub", "uasg6", "modo", "ben")

hetero <- function(d, y, tr, ctrl, h) {
  # ln do valor estimado da compra só nos desfechos que não dependem do estimado
  # (regra da escada da v1; o bloco I da v1 o incluía também em D1 — corrigido)
  if (y %in% c("D1", "V1")) ctrl <- setdiff(ctrl, "ln_vtot")
  x <- d[!is.na(get(y)) & !is.na(get(tr))]
  if ("ln_vtot" %in% ctrl) x <- x[!is.na(ln_vtot)]
  niv <- sort(unique(x[[h]]))
  est <- list(); esc <- list()
  for (lv in niv) {
    xx <- x[get(h) == lv]
    if (nrow(xx) < 1000) next
    r <- tryCatch(residualizar(xx, y, tr, FE, ctrl, NULL, "cnpj"), error = function(e) NULL)
    if (is.null(r) || sum(r$x^2) < 1e-10) next
    Sxx <- sum(r$x^2); bj <- sum(r$x * r$y) / Sxx
    sc <- rowsum(r$x * (r$y - bj * r$x), r$cl) / Sxx
    est[[as.character(lv)]] <- data.table(nivel = as.character(lv), beta = bj, n = nrow(xx), G_sub = nrow(sc))
    esc[[as.character(lv)]] <- data.table(cnpj = rownames(sc), s = sc[, 1], nivel = as.character(lv))
  }
  est <- rbindlist(est); J <- nrow(est)
  if (J < 2) return(NULL)
  S <- dcast(rbindlist(esc), cnpj ~ nivel, value.var = "s", fill = 0)
  M <- as.matrix(S[, est$nivel, with = FALSE]); G <- nrow(M)
  V <- G / (G - 1) * crossprod(M)
  est[, ep := sqrt(diag(V))]
  Rm <- cbind(-1, diag(J - 1))
  dif <- as.vector(Rm %*% est$beta); Vd <- Rm %*% V %*% t(Rm)
  W <- as.numeric(t(dif) %*% solve(Vd, dif))
  est[, `:=`(dif_para_primeiro = c(NA, dif), ep_dif = c(NA, sqrt(diag(Vd))))]
  est[, p_dif := 2 * pt(-abs(dif_para_primeiro / ep_dif), G - 1)]
  est[!is.na(p_dif), p_dif_holm := holm(p_dif)]
  est[, `:=`(desfecho = y, tratamento = tr, grupo = h, G_uniao = G, wald_chi2 = W, gl = J - 1,
             p_wald_chi2 = pchisq(W, J - 1, lower.tail = FALSE),
             p_wald_F = pf(W / (J - 1), J - 1, G - 1, lower.tail = FALSE),
             cor_media_entre_subgrupos = { C <- cov2cor(V); mean(C[upper.tri(C)]) })]
  est
}
res <- list()
for (h in c("modo", "esfera_c", "terc_q", "ano_pub")) for (y in c("D1", "D2")) {
  msg("A6 sigilo: ", y, " por ", h)
  res[[length(res) + 1]] <- hetero(pr, y, "sigilo", c("lnq", "srp", "ln_vtot"), h)
}
pl <- pr[!is.na(ln_lic)]
for (h in c("modo", "esfera_c", "terc_q", "ano_pub")) for (y in c("D1", "D2", "V1")) {
  msg("A7 licitantes: ", y, " por ", h)
  res[[length(res) + 1]] <- hetero(pl, y, "ln_lic", c("sigilo", "lnq", "srp", "ln_vtot"), h)
}
salvar_csv(rbindlist(res, fill = TRUE), E, "heterogeneidade_testes_formais")
fechar_log()
