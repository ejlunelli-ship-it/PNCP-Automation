# =============================================================================
# 00_fatores.R — motor comum de A6 (orçamento sigiloso) e A7 (nº de licitantes)
#
# Amostras (Compras.gov.br, registro principal, material, produto válido, UASG,
# CNPJ, modo A/AF/FA e ano de publicação conhecidos):
#   preço: homologado, Menor preço, P > 0, fora de grupo;
#   processo: itens decididos (homologado, fracassado, deserto).
# Desfechos de preço (log-pontos):
#   D1 = 100·ln(R/P) (desconto; R > 0) — também 100·(1 − P/R) em %;
#   D2 = 100·ln(P/M), M = mediana leave-one-CNPJ-out do produto × ano
#        (≥ 5 itens doadores de ≥ 2 outros CNPJs);
#   D3 = 100·ln(P/G), G = média geométrica leave-one-CNPJ-out, mesmas regras;
#   D4 = 100·ln(P/M0), M0 = mediana leave-out só dos doadores não sigilosos;
#   D5 = 100·1[P > R] (sobrepreço);
#   V1 = 100·ln(R/M) (placebo: o estimado é fixado antes da disputa).
# Desfechos de processo (p.p.): P1 deserto, P2 fracassado, P3 homologado.
# Escada: M1 produto×ano; M2 M1 + UF×mês + controles; M3 M2 + UASG;
#   M4 UASG×produto + mês + controles; M5 compra + produto×ano + controles.
# =============================================================================

# r-ésimo menor valor do complemento de `excl` em `full` (ambos ordenados) por busca binária
kth_comp <- function(full, excl, r) {
  lo <- 1L; hi <- length(full)
  while (lo < hi) { mid <- (lo + hi) %/% 2L
    # g = nº de valores do complemento ≤ full[mid]; monótona em mid mesmo com empates
    if (findInterval(full[mid], full) - findInterval(full[mid], excl) >= r) hi <- mid else lo <- mid + 1L }
  full[lo]
}
# mediana de cada CNPJ do grupo calculada SEM os itens desse CNPJ
mediana_sem <- function(v, cj, min_itens = 5L, min_cnpj = 2L) {
  o <- order(v); v <- v[o]; cj <- cj[o]
  ucj <- unique(cj); res <- setNames(rep(NA_real_, length(ucj)), ucj)
  n <- length(v); ncj <- length(ucj)
  if (ncj - 1L < min_cnpj) return(res)
  sp <- split(v, cj)
  for (k in names(sp)) {
    ex <- sp[[k]]; m <- n - length(ex)
    if (m < min_itens) next
    a <- kth_comp(v, ex, (m + 1L) %/% 2L); b <- kth_comp(v, ex, m %/% 2L + 1L)
    res[k] <- (a + b) / 2
  }
  res
}
refs_leave_cnpj <- function(d, grupo = c("produto", "ano_pub")) {
  d[, g := do.call(paste, c(.SD, sep = "#")), .SDcols = grupo]
  M <- d[, { m <- mediana_sem(P, cnpj); .(cnpj = names(m), M = unname(m)) }, by = g]
  M0 <- d[sigilo == 0, { m <- mediana_sem(P, cnpj); .(cnpj = names(m), M0 = unname(m)) }, by = g]
  nc <- unique(d[, .(g, cnpj)])[, .(NC = .N), by = g]
  Gm <- nc[d[, .(S = sum(log(P)), N = .N), by = g], on = "g"][
    d[, .(Sc = sum(log(P)), Nc = .N), by = .(g, cnpj)], on = "g"][
    , .(g, cnpj, G = fifelse(N - Nc >= 5 & NC - 1 >= 2, exp((S - Sc) / (N - Nc)), NA_real_))]
  d <- M[d, on = .(g, cnpj)]; d <- M0[d, on = .(g, cnpj)]; d <- Gm[d, on = .(g, cnpj)]
  d[, g := NULL]
  d
}

carregar_fator <- function() {
  it <- ler_trab("itens_base", c("numero_controle_pncp", "numero_item", "modo", "uasg6", "cnpj", "uf", "esfera_c", "mes_pub",
                                 "ano_pub", "material", "produto", "catmat", "classe", "menor_preco", "grupo", "homol",
                                 "fracassado", "deserto", "decidido", "P", "R", "sigilo", "srp", "beneficio", "quantidade",
                                 "lnq", "n_lic"))
  ag <- ler_trab("compras_agregados", c("numero_controle_pncp", "valor_estimado_itens"))
  it <- ag[it, on = "numero_controle_pncp"]
  it <- it[material & !is.na(produto) & !is.na(uasg6) & !is.na(cnpj) & modo %in% c("A", "AF", "FA") &
           !is.na(ano_pub) & !is.na(sigilo) & !is.na(srp) & !is.na(lnq)]
  it[, `:=`(ln_vtot = fifelse(valor_estimado_itens > 0, log(valor_estimado_itens), NA_real_),
            ben = factor(beneficio), modo = factor(modo, levels = c("A", "AF", "FA")),
            ln_lic = fifelse(!is.na(n_lic) & n_lic > 0, log(n_lic), NA_real_))]
  it
}

preparar_preco <- function(it) {
  pr <- it[homol & menor_preco & !grupo & !is.na(P)]
  pr <- refs_leave_cnpj(pr)
  pr[, `:=`(D1 = fifelse(!is.na(R), 100 * log(R / P), NA_real_), D1pct = fifelse(!is.na(R), 100 * (1 - P / R), NA_real_),
            D2 = 100 * log(P / M), D3 = 100 * log(P / G), D4 = 100 * log(P / M0),
            D5 = fifelse(!is.na(R), 100 * (P > R), NA_real_), V1 = fifelse(!is.na(R), 100 * log(R / M), NA_real_))]
  # corte de erro de unidade (fator > 10) nos desfechos em log
  for (v in c("D1", "D2", "D3", "D4", "V1")) set(pr, which(abs(pr[[v]]) > 100 * log(10)), v, NA_real_)
  pr
}

# escada de efeitos fixos para o tratamento `tr` (nome da coluna)
escada <- function(d, y, tr, ctrl, rot = y, B = 0L, com_vtot = TRUE) {
  cc <- paste(c(tr, ctrl, if (com_vtot) "ln_vtot"), collapse = " + ")
  fs <- list(M1 = paste(y, "~", tr, "| produto^ano_pub"),
             M2 = paste(y, "~", cc, "| produto^ano_pub + uf^mes_pub"),
             M3 = paste(y, "~", cc, "| produto^ano_pub + uf^mes_pub + uasg6"),
             M4 = paste(y, "~", cc, "| uasg6^produto + mes_pub"),
             M5 = paste(y, "~", cc, "| numero_controle_pncp + produto^ano_pub"))
  fe_res <- list(M3 = c("produto^ano_pub", "uf^mes_pub", "uasg6", "ben", "modo"),
                 M4 = c("uasg6^produto", "mes_pub", "ben", "modo"))
  rbindlist(lapply(names(fs), function(mn) {
    dd <- d[!is.na(get(y)) & !is.na(get(tr))]
    if (com_vtot) dd <- dd[!is.na(ln_vtot)]
    m <- tryCatch(feols(as.formula(fs[[mn]]), dd, cluster = ~cnpj, fixef.rm = "singletons", notes = FALSE, warn = FALSE),
                  error = function(e) NULL)
    if (is.null(m)) return(data.table(modelo = mn, desfecho = y))
    r <- coef_tab(m, tr, mn)[, desfecho := rot]
    m2 <- tryCatch(summary(m, cluster = ~cnpj + produto), error = function(e) NULL)
    if (!is.null(m2)) r[, `:=`(ep_2vias = se(m2)[tr], p_2vias = pvalue(m2)[tr])]
    if (B > 0 && mn %in% names(fe_res)) {
      ctrl_num <- intersect(c(ctrl, if (com_vtot) "ln_vtot"), names(dd))
      ctrl_num <- ctrl_num[vapply(ctrl_num, function(v) is.numeric(dd[[v]]), logical(1))]
      rr <- residualizar(dd[obs(m)], y, tr, fe_res[[mn]], ctrl_num, NULL, "cnpj")
      w <- wcr(rr, B = B)
      r[, `:=`(p_wcr = w$p_wcr, ic_wcr_inf = w$ic_wcr_inf, ic_wcr_sup = w$ic_wcr_sup, g_efetivo = w$g_efetivo, G = w$G)]
    }
    r[, r2 := r2(m, "r2")]
    r
  }), fill = TRUE)
}

# diferenças brutas: Welch, Mann–Whitney, KS e quantis (IC por bootstrap de CNPJ)
brutas <- function(d, y, trb, B = 499L) {
  x <- d[!is.na(get(y)) & !is.na(get(trb))]
  a <- x[get(trb) == 1, get(y)]; c0 <- x[get(trb) == 0, get(y)]
  w <- t.test(a, c0); mw <- suppressWarnings(wilcox.test(a, c0)); ks <- suppressWarnings(ks.test(a, c0))
  qs <- c(.1, .25, .5, .75, .9)
  dq <- quantile(a, qs, names = FALSE) - quantile(c0, qs, names = FALSE)
  f <- function(z) { a_ <- z[get(trb) == 1, get(y)]; c_ <- z[get(trb) == 0, get(y)]
    c(mean(a_) - mean(c_), quantile(a_, qs, names = FALSE) - quantile(c_, qs, names = FALSE)) }
  sub <- if (nrow(x) > 1e6) x[sample.int(.N, 1e6)] else x
  reps <- boot_cluster(sub[, c(y, trb, "cnpj"), with = FALSE], "cnpj", f, B = B)
  data.table(desfecho = y, estatistica = c("média (Welch)", paste0("q", qs * 100)),
             diferenca = c(mean(a) - mean(c0), dq),
             ic_boot_inf = apply(reps, 2, quantile, .025, na.rm = TRUE), ic_boot_sup = apply(reps, 2, quantile, .975, na.rm = TRUE),
             p_welch = c(w$p.value, rep(NA, 5)), p_mann_whitney = c(mw$p.value, rep(NA, 5)),
             p_ks = c(ks$p.value, rep(NA, 5)), n_trat = length(a), n_ctrl = length(c0))
}

# CEM: estratos produto × ano × UF × modo × quintil de quantidade; pesos ATT
cem <- function(d, y, trb) {
  x <- d[!is.na(get(y)) & !is.na(get(trb))]
  x[, qq := cut(frank(quantidade) / .N, c(0, .2, .4, .6, .8, 1), labels = FALSE, include.lowest = TRUE), by = produto]
  x[, est := paste(produto, ano_pub, uf, modo, qq)]
  x[, `:=`(n1 = sum(get(trb) == 1), n0 = sum(get(trb) == 0)), by = est]
  x <- x[n1 > 0 & n0 > 0]
  x[, w := fifelse(get(trb) == 1, 1, n1 / n0)]
  m <- feols(as.formula(paste(y, "~", trb, "| est")), x, weights = ~w, cluster = ~cnpj, notes = FALSE, warn = FALSE)
  coef_tab(m, trb, "CEM")[, `:=`(desfecho = y, estratos = uniqueN(x$est), tratados_pareados = x[get(trb) == 1, .N])]
}

# IPW e AIPW (ATE), escore logístico com UF, ano, modo, esfera, classe, benefício, SRP, ln q
ipw_aipw <- function(d, y, trb) {
  x <- d[!is.na(get(y)) & !is.na(get(trb)) & !is.na(classe)]
  ps <- feglm(as.formula(paste(trb, "~ srp + lnq | uf + ano_pub + modo + esfera_c + classe + ben")), x, family = binomial(),
              notes = FALSE, warn = FALSE)
  x <- x[obs(ps)][, p := fitted(ps)]
  x <- x[p >= 0.02 & p <= 0.98]
  x[, w := fifelse(get(trb) == 1, 1 / p, 1 / (1 - p))]
  mi <- feols(as.formula(paste(y, "~", trb)), x, weights = ~w, cluster = ~cnpj)
  r1 <- coef_tab(mi, trb, "IPW (ATE, aparo [0,02; 0,98])")
  f <- paste(y, "~ srp + lnq | uf + ano_pub + modo + esfera_c + classe + ben")
  m1 <- feols(as.formula(f), x[get(trb) == 1], notes = FALSE, warn = FALSE)
  m0 <- feols(as.formula(f), x[get(trb) == 0], notes = FALSE, warn = FALSE)
  mu1 <- predict(m1, newdata = x); mu0 <- predict(m0, newdata = x)
  ok <- is.finite(mu1) & is.finite(mu0)
  z <- x[ok]; mu1 <- mu1[ok]; mu0 <- mu0[ok]; tt <- z[[trb]]; yy <- z[[y]]
  psi <- mu1 - mu0 + tt * (yy - mu1) / z$p - (1 - tt) * (yy - mu0) / (1 - z$p)
  tau <- mean(psi); sc <- rowsum(psi - tau, z$cnpj) / length(psi); G <- nrow(sc)
  se <- sqrt(G / (G - 1) * sum(sc^2))
  r2 <- data.table(modelo = "AIPW (ATE, duplamente robusto)", termo = trb, beta = tau, ep = se,
                   p = 2 * pt(-abs(tau / se), G - 1), ic_inf = tau - qt(.975, G - 1) * se, ic_sup = tau + qt(.975, G - 1) * se, n = nrow(z))
  rbind(r1, r2, fill = TRUE)[, desfecho := y]
}

# Oster (2019): β curto (M1) e longo (M3) na MESMA amostra
oster <- function(d, y, tr, ctrl) {
  x <- d[!is.na(get(y)) & !is.na(get(tr)) & !is.na(ln_vtot)]
  ml <- feols(as.formula(paste(y, "~", paste(c(tr, ctrl, "ln_vtot"), collapse = "+"), "| produto^ano_pub + uf^mes_pub + uasg6")),
              x, fixef.rm = "singletons", notes = FALSE, warn = FALSE)
  x <- x[obs(ml)]
  ms <- feols(as.formula(paste(y, "~", tr, "| produto^ano_pub")), x, notes = FALSE, warn = FALSE)
  b0 <- coef(ms)[tr]; R0 <- r2(ms, "r2"); bt <- coef(ml)[tr]; Rt <- r2(ml, "r2"); Rmax <- min(1, 1.3 * Rt)
  beta_d1 <- bt - (b0 - bt) * (Rmax - Rt) / (Rt - R0)
  delta_star <- bt * (Rt - R0) / ((b0 - bt) * (Rmax - Rt))
  data.table(desfecho = y, beta_curto = b0, r2_curto = R0, beta_longo = bt, r2_longo = Rt, r2_max = Rmax,
             beta_delta1 = beta_d1, delta_estrela = delta_star, n = nrow(x))
}
