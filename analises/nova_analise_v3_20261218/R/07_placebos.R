# =============================================================================
# 07_placebos.R — M6: auditoria do P2/P2b. Placebos D1 e D2 (algoritmo do P2,
# ver R/00_placebos.R) com 1.000 réplicas por desenho e especificação, em lotes
# de 100 com checkpoint; bootstrap de escores interno com B = 199 (protocolo).
# Em cada réplica, além de CR1 por CNPJ e escores, o EP de cluster DUPLO
# CNPJ × (produto × trimestre) — para medir a dependência cruzada residual.
# Leitura: DIAGNÓSTICO de tamanho nos mundos simulados; não é p de aleatorização
# formal (não há mecanismo de atribuição conhecido).
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_amostras.R")
suppressPackageStartupMessages(library(ggplot2))
abrir_log("07_placebos")
E <- "07_placebos"
R_TOT <- as.integer(Sys.getenv("V3_R_PLAC", "1000")); LOTE <- 100L; B_WCR <- 199L

pr <- ler_trab("preco")
dA2 <- amostra_painel("prioritarias", pr = pr); dA2[, ben := factor(beneficio)]
ck <- ler_rds("cesta")
dA5 <- pr[modo %in% c("A", "AF")]
dA5 <- ck$cesta[dA5, on = c(familia = "produto"), nomatch = 0][!is.na(e)]
dA5[, `:=`(produto = familia, AF = as.integer(modo == "AF"))]
rm(pr); gc(FALSE)
specs <- list(
  A2 = list(d = dA2, y = "lnP100", ctrl = c("FA", "lnq", "srp"), fe = c("cnpj^produto", "produto^mes_abe", "ben", "uf"),
            f = "lnP100 ~ AF + FA + lnq + srp + ben + uf | cnpj^produto + produto^mes_abe"),
  A5 = list(d = dA5, y = "e", ctrl = "lnq", fe = c("uasg6", "produto^trim_abe"), f = "e ~ AF + lnq | uasg6 + produto^trim_abe"))
rm(dA2, dA5); gc(FALSE)

# EP de cluster duplo a partir dos dados residualizados (escores u·x)
ep_duplo <- function(rr, cel) {
  b <- sum(rr$w * rr$x * rr$y) / sum(rr$w * rr$x^2); u <- rr$y - b * rr$x; s <- rr$w * rr$x * u; Sxx <- sum(rr$w * rr$x^2)
  v <- function(g) { G <- uniqueN(g); G / (G - 1) * sum(rowsum(s, g)^2) }
  V <- v(rr$cl) + v(cel) - v(paste(rr$cl, cel))
  list(b = b, se = if (V > 0) sqrt(V) / Sxx else NA_real_, G = min(uniqueN(rr$cl), uniqueN(cel)))
}

ep_duplo_int <- function(rr, gcl, gcel, gint) {
  b <- sum(rr$w * rr$x * rr$y) / sum(rr$w * rr$x^2); u <- rr$y - b * rr$x; s <- rr$w * rr$x * u; Sxx <- sum(rr$w * rr$x^2)
  v <- function(g) { G <- max(g); G / (G - 1) * sum(rowsum(s, g)^2) }
  V <- v(gcl) + v(gcel) - v(gint)
  list(b = b, se = if (V > 0) sqrt(V) / Sxx else NA_real_, G = min(max(gcl), max(gcel)))
}

# 0. dados observados: CR1, cluster duplo, dependência residual em produto × trimestre ------------
obs <- list()
for (nm in names(specs)) {
  sp <- specs[[nm]]
  m <- feols(as.formula(sp$f), sp$d, cluster = ~cnpj, fixef.rm = "singletons", notes = FALSE, warn = FALSE)
  d <- sp$d[obs(m)]
  d[, cel_pt := paste(produto, trim_abe)]
  m2 <- feols(as.formula(sp$f), d, cluster = ~cnpj + cel_pt, notes = FALSE, warn = FALSE)
  rr <- residualizar(d, sp$y, "AF", sp$fe, sp$ctrl, NULL, "cnpj")
  # correlação intraclasse dos resíduos entre CNPJs diferentes da mesma célula produto × trimestre
  res <- data.table(cel = d$cel_pt, cnpj = d$cnpj, u = resid(m))
  cm <- res[, .(m = mean(u), n = .N, nc = uniqueN(cnpj)), by = .(cel, cnpj)]
  cc <- cm[, if (.N >= 2) { mm <- m; .(par = sum(outer(mm, mm)[upper.tri(diag(.N))]), np = .N * (.N - 1) / 2) }, by = cel]
  obs[[nm]] <- data.table(espec = nm, beta = coef(m)["AF"], ep_cr1_cnpj = se(m)["AF"], p_cr1_cnpj = pvalue(m)["AF"],
                          ep_duplo_cnpj_produto_trim = se(m2)["AF"], p_duplo = pvalue(m2)["AF"],
                          razao_ep = se(m2)["AF"] / se(m)["AF"], N = nobs(m),
                          celulas_produto_trim = uniqueN(d$cel_pt),
                          cov_media_residuos_entre_cnpjs_mesma_celula = sum(cc$par) / sum(cc$np), var_residuos = var(res$u))
  specs[[nm]]$d <- d
}
obs <- rbindlist(obs)
salvar_csv(obs, E, "0_observado_cluster_duplo")

# 1. placebos em lotes -----------------------------------------------------------------------
placebo_v3 <- function(sp, desenho, de, ate, semente) {
  d <- copy(sp$d)
  # identificadores inteiros calculados UMA vez (antes: texto recriado a cada réplica). Mesma partição → mesmo resultado.
  g_cl <- as.integer(factor(d$cnpj)); g_cel <- as.integer(factor(d$cel_pt)); g_int <- as.integer(factor(paste(d$cnpj, d$cel_pt)))
  fe_int <- vapply(sp$fe, function(tt) { nm <- paste0("fe_", gsub("\\^", "_", tt)); partes <- strsplit(tt, "\\^")[[1]]
    set(d, j = nm, value = if (length(partes) == 1) as.integer(factor(d[[partes]])) else as.integer(factor(do.call(paste, c(lapply(partes, function(p) d[[p]]), sep = "|")))))
    nm }, "")
  compras <- unique(d[, .(numero_controle_pncp, cnpj, mes_abe, AF)])
  sh <- compras[, .(p = mean(AF), n = .N, m_min = min(mes_abe), m_max = max(mes_abe)), by = cnpj]
  set.seed(semente)
  out <- list()
  for (r in seq_len(ate)) {
    if (desenho == "D1") { sh[, pf := sample(p)]; cpf <- sh[compras, on = "cnpj"][, AFp := as.integer(runif(.N) < pf)] }
    else { sh[, adota := runif(.N) < 0.3]
      sh[, m_ad := fifelse(adota & m_max > m_min, m_min + 1L + floor(runif(.N) * (m_max - m_min)), NA_real_)]
      cpf <- sh[compras, on = "cnpj"][, AFp := as.integer(!is.na(m_ad) & mes_abe >= m_ad)] }
    if (r < de) next
    d[cpf, on = "numero_controle_pncp", AFp := i.AFp]
    if (uniqueN(d$AFp) < 2) next
    rr <- residualizar(d, sp$y, "AFp", unname(fe_int), setdiff(sp$ctrl, "FA"), NULL, "cnpj")
    rr$cl <- g_cl
    if (sum(rr$x^2) < 1e-8) next
    w <- wcr(rr, B = B_WCR, ic = FALSE, semente = semente + r)
    dp <- ep_duplo_int(rr, g_cl, g_cel, g_int)
    out[[length(out) + 1]] <- data.table(r = r, beta = w$beta, ep = w$ep_cr1, G = w$G, p_cr1 = 2 * pt(-abs(w$beta / w$ep_cr1), w$G - 1),
      p_escores = w$p_wcr, g_efetivo = w$g_efetivo, ep_duplo = dp$se, p_duplo = 2 * pt(-abs(dp$b / dp$se), dp$G - 1))
  }
  rbindlist(out)
}
reps <- list()
for (nm in names(specs)) for (ds in c("D1", "D2")) {
  sem <- SEMENTE + if (ds == "D1") 11L else 22L
  for (de in seq(1L, R_TOT, by = LOTE)) {
    ate <- min(R_TOT, de + LOTE - 1L)
    z <- checkpoint(sprintf("placebo_%s_%s_%04d", nm, ds, de), placebo_v3(specs[[nm]], ds, de, ate, sem))
    reps[[length(reps) + 1]] <- z[, `:=`(espec = nm, desenho = ds)]
    msg(nm, " ", ds, ": réplicas até ", ate)
  }
}
reps <- rbindlist(reps)
salvar_csv(reps, E, "1_placebos_replicas")

# 2. tamanho (diagnóstico) e calibração com incerteza de Monte Carlo ----------------------------
taxa <- function(p) { n <- sum(!is.na(p)); r <- mean(p < .05, na.rm = TRUE); c(n, r, sqrt(r * (1 - r) / n)) }
tam <- reps[, {
  a <- taxa(p_cr1); bb <- taxa(p_escores); cc <- taxa(p_duplo)
  .(replicas = a[1], rej_cr1 = a[2], ep_mc_cr1 = a[3], rej_escores = bb[2], ep_mc_escores = bb[3], rej_duplo = cc[2], ep_mc_duplo = cc[3],
    sd_beta = sd(beta), ep_medio = mean(ep), razao_sd_beta_ep = sd(beta) / mean(ep), ep_duplo_medio = mean(ep_duplo, na.rm = TRUE),
    g_mediano = median(g_efetivo))
}, by = .(espec, desenho)]
salvar_csv(tam, E, "2_tamanho_por_metodo")
cal <- rbindlist(lapply(seq_len(nrow(obs)), function(j) {
  o <- obs[j]; t_obs <- abs(o$beta / o$ep_cr1_cnpj)
  reps[espec == o$espec, {
    R <- .N; kt <- sum(abs(beta / ep) >= t_obs); kb <- sum(abs(beta) >= abs(o$beta))
    pt_ <- (kt + 1) / (R + 1); pb <- (kb + 1) / (R + 1)
    .(beta_obs = o$beta, t_obs = t_obs, replicas = R, excedencias_t = kt, p_t = pt_, ep_mc_p_t = sqrt(pt_ * (1 - pt_) / R),
      excedencias_beta = kb, p_beta = pb, ep_mc_p_beta = sqrt(pb * (1 - pb) / R), q95_abs_t = quantile(abs(beta / ep), .95),
      q95_abs_beta = quantile(abs(beta), .95))
  }, by = desenho][, espec := o$espec]
}))
cal[, leitura := "diagnóstico: posição da estatística observada na distribuição dos mundos placebo; não é teste de aleatorização com tamanho demonstrado"]
salvar_csv(cal, E, "3_calibracao_estatistica_observada")
g <- ggplot(reps, aes(beta / ep)) + geom_histogram(bins = 60) + facet_grid(desenho ~ espec, scales = "free_y") +
  geom_vline(data = obs[, .(espec, t = beta / ep_cr1_cnpj)], aes(xintercept = t), colour = "red") +
  geom_vline(xintercept = c(-1.96, 1.96), linetype = 2) + labs(x = "t (CR1 por CNPJ) nas réplicas placebo", y = "réplicas",
  title = "Placebos nos dados reais: distribuição do t", subtitle = "vermelho: t observado; tracejado: ±1,96") + theme_minimal(11)
salvar_fig(g, "m6_placebos_t", 9, 6)
fechar_log()
