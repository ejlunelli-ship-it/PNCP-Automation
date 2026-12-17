# =============================================================================
# C1c_alternativos.R — estimadores alternativos do estudo de eventos por UASG
#
# 12. Imputação de Borusyak, Jaravel e Spiess (BJS): 100·ln P = α_g + γ_{produto,
#     trimestre}, estimado nos itens NÃO tratados (compras no modo de partida das
#     unidades sem evento + pré-janelas dos eventos); imputa as pós-janelas (só
#     com ≥ 3 itens não tratados na célula). Efeito por evento = média (y − ŷ);
#     agregação com sinal e pesos de precisão; EP CR1 por CNPJ. Variantes:
#     célula produto × mês; agregação por item. Pré-tendência pelos resíduos
#     (trimestre −2 contra −1 na pré-janela).
# 13. Perfil de evento por trimestre (base −1): W = 6 (ℓ = −2, 0, 1) com a
#     sensibilidade simplificada de magnitudes relativas (viés ≤ 1,5·M̄·m) e o M̄
#     de quebra; W = 12 (ℓ = −4…3) com o pacote HonestDiD (Δ^RM e Δ^SD) e
#     covariância por bootstrap de CNPJ.
# 14. PanelMatch: controles limpos refinados aos 5 vizinhos mais próximos
#     (distância euclidiana padronizada) em covariáveis da pré-janela; mesma
#     região se houver ≥ 5; sem e com as defasagens do desfecho (trimestres −2, −1).
# 15. DiD sintético (Arkhangelsky et al. 2021), implementação própria: por
#     evento, trimestres de evento, unidades com compra em todos os trimestres;
#     pesos de unidade e de tempo por Frank–Wolfe no simplex; W = 6 e 12.
# Nota: notas_metodologicas/C1_eventos_uasg.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R")
suppressPackageStartupMessages(library(HonestDiD))
abrir_log("C1c_alternativos")
E <- "C1_eventos_uasg"
b <- readRDS(file.path(DIR_TRAB, "c1_base.rds")); pp <- readRDS(file.path(DIR_TRAB, "c1_principal.rds"))
un <- b$un; cp <- b$cp; T <- b$T; T_out <- b$T_out
r0 <- pp$r0; evm <- pp$evm; AB <- pp$AB
O <- function(y) { z <- cp[!is.na(ti) & ti >= 1 & ti <= T]; matrizes_desfecho(z, y, un$ui, T) }
Oe <- O("e")
res <- list()

# ---------------------------------------------------------------------------
# 12. BJS
# ---------------------------------------------------------------------------
it <- readRDS(file.path(DIR_TRAB, "c1_itens.rds"))
it <- cp[, .(numero_controle_pncp, ui, ti)][it, on = "numero_controle_pncp"][!is.na(ti) & ti >= 1 & ti <= T_out]
it[, y := 100 * lnP]
com_evento <- unique(b$ev_abe$ui)
bjs <- function(celula = "trim_abe", por_item = FALSE) {
  out <- list()
  for (sg in c(1L, -1L)) {
    ev_s <- evm[s == sg]; ev_s[, ev_id := paste0("E", .I)]
    modo_partida <- if (sg == 1L) "A" else "AF"
    nt_est <- it[!(ui %in% com_evento) & modo == modo_partida][, g := paste0("U", ui)]
    pre <- rbindlist(lapply(seq_len(nrow(ev_s)), function(k) it[ui == ev_s$ui[k] & ti >= ev_s$ti[k] - 6 & ti <= ev_s$ti[k] - 1][, `:=`(g = ev_s$ev_id[k], qrel = (ti - ev_s$ti[k]) %/% 3)]))
    pos <- rbindlist(lapply(seq_len(nrow(ev_s)), function(k) it[ui == ev_s$ui[k] & ti >= ev_s$ti[k] & ti <= ev_s$ti[k] + 5][, `:=`(g = ev_s$ev_id[k], k = k)]))
    nt <- rbind(nt_est, pre, fill = TRUE)
    nt[, cel := paste(produto, get(celula))]; pos[, cel := paste(produto, get(celula))]
    ncel <- nt[, .N, by = cel]
    m <- feols(y ~ 1 | g + cel, nt, notes = FALSE, warn = FALSE)
    fe <- fixef(m)
    pos <- pos[cel %in% ncel[N >= 3, cel]]
    pos[, yhat := fe$g[g] + fe$cel[cel]]
    pos <- pos[is.finite(yhat)]
    pos[, tau_i := y - yhat]
    # pré-tendência pelos resíduos: trimestre −2 contra −1
    pre[, res := y - (fe$g[g] + fe$cel[paste(produto, get(celula))])]
    pt_ <- pre[is.finite(res), .(r_m2 = mean(res[qrel == -2]), r_m1 = mean(res[qrel == -1])), by = g]
    if (por_item) {
      out[[as.character(sg)]] <- pos[, .(k, tau = tau_i, s = sg, cnpj = ev_s$cnpj[k], h = 1)]
    } else {
      z <- pos[, .(did = mean(tau_i), n = .N), by = k]
      z <- cbind(z, ev_s[z$k, .(ui, ti, cnpj, s)])
      z[, h := r0$h[match(paste(ui, ti), paste(r0$ui, r0$ti))]]
      z <- pt_[, .(g, pre = r_m2 - r_m1)][, k := as.integer(sub("E", "", g))][z, on = "k"]
      out[[as.character(sg)]] <- z
    }
  }
  rbindlist(out, fill = TRUE)
}
bj <- bjs()
res$bjs <- agregar(bj[!is.na(h)], AB, rotulo = "12 BJS produto×trimestre (pesos de precisão)")
bjm <- bjs("ti")
res$bjs_mes <- agregar(bjm[!is.na(h)], AB, rotulo = "12 BJS produto×mês")
bji <- bjs(por_item = TRUE)
res$bjs_item <- agregar(bji[, .(did = tau, s, cnpj, h = 1)], c(1, 0), "iguais", B = 1999L, rotulo = "12 BJS ponderado por item")
res$bjs_pre <- agregar(bj[!is.na(pre) & !is.na(h), .(did = pre, s, cnpj, h)], AB, rotulo = "12 BJS pré-tendência pelos resíduos (−2 contra −1)")

# ---------------------------------------------------------------------------
# 13. Perfil de evento
# ---------------------------------------------------------------------------
perfil <- function(evs, W, ab, ls) {
  tabs <- lapply(ls, function(l) {
    z <- did_eventos(evs, Oe, b$modo_abe, un, b$prox_abe, W = W, cmin = 2L, rel_a = c(-3L, -1L), rel_b = c(3L * l, 3L * l + 2L))
    if (!nrow(z)) return(NULL)
    z[, `:=`(l = l, ev = paste(ui, ti))]
  })
  rbindlist(tabs)
}
agg_perfil <- function(pf, ab) pf[, .(theta = sum((1 / (ab[1] + ab[2] * h)) * s * did) / sum(1 / (ab[1] + ab[2] * h))), by = l][order(l)]
boot_perfil <- function(pf, ab, B = 999L) {
  set.seed(SEMENTE); cjs <- unique(pf$cnpj)
  reps <- replicate(B, { s_ <- sample(cjs, length(cjs), TRUE)
    z <- rbindlist(lapply(seq_along(s_), function(i) pf[cnpj == s_[i]]))
    agg_perfil(z, ab)$theta })
  reps
}
# W = 6
pf6 <- perfil(evm, 6L, AB, c(-2L, 0L, 1L))
th6 <- agg_perfil(pf6, AB)
bs6 <- boot_perfil(pf6, AB)
V6 <- cov(t(bs6))
theta <- mean(th6[l %in% 0:1, theta]); se_theta <- sqrt(sum(V6[2:3, 2:3]) / 4)
m_pt <- abs(th6[l == -2, theta]); m_ci <- m_pt + 1.96 * sqrt(V6[1, 1])
quebra <- function(m) if (m > 0) max(0, (abs(theta) - 1.96 * se_theta) / (1.5 * m)) else Inf
perfil6 <- data.table(l = th6$l, theta = th6$theta, ep = sqrt(diag(V6)))
salvar_csv(perfil6, E, "perfil_evento_W6")
salvar_csv(data.table(theta_0_1 = theta, ep = se_theta, m_pontual = m_pt, m_com_ic = m_ci,
                      Mbar_quebra_pontual = quebra(m_pt), Mbar_quebra_ic = quebra(m_ci)), E, "magnitudes_relativas_simplificado_W6")
# W = 12 com HonestDiD
pf12 <- perfil(pp$e12[pp$r12$k], 12L, pp$AB12, c(-4L, -3L, -2L, 0L, 1L, 2L, 3L))
th12 <- agg_perfil(pf12, pp$AB12)
bs12 <- boot_perfil(pf12, pp$AB12)
V12 <- cov(t(bs12))
salvar_csv(data.table(l = th12$l, theta = th12$theta, ep = sqrt(diag(V12))), E, "perfil_evento_W12")
hd <- tryCatch({
  bet <- th12$theta; npre <- 3L; npos <- 4L
  orig <- constructOriginalCS(betahat = bet, sigma = V12, numPrePeriods = npre, numPostPeriods = npos, l_vec = rep(1 / npos, npos))
  rm_ <- createSensitivityResults_relativeMagnitudes(betahat = bet, sigma = V12, numPrePeriods = npre, numPostPeriods = npos,
                                                     Mbarvec = c(0, 0.5, 1, 1.5, 2), l_vec = rep(1 / npos, npos))
  sd_ <- createSensitivityResults(betahat = bet, sigma = V12, numPrePeriods = npre, numPostPeriods = npos,
                                  Mvec = c(0, 0.5, 1, 2), l_vec = rep(1 / npos, npos))
  rbind(as.data.table(orig)[, restricao := "original"], as.data.table(rm_)[, restricao := "Delta^RM"],
        as.data.table(sd_)[, restricao := "Delta^SD"], fill = TRUE)
}, error = function(e) data.table(erro = conditionMessage(e)))
salvar_csv(hd, E, "honestdid_W12")

# ---------------------------------------------------------------------------
# 14. PanelMatch (refinamento por vizinhos mais próximos)
# ---------------------------------------------------------------------------
covs <- c("eR", "mix", "medico", "ln_itens", "comp_esp")
Oc <- lapply(setNames(covs, covs), O)
r_pm <- did_eventos(evm, Oe, b$modo_abe, un, b$prox_abe, guardar_controles = TRUE)
ctl <- attr(r_pm, "controles")
pm_did <- function(defas) rbindlist(lapply(seq_len(nrow(r_pm)), function(k) {
  t <- r_pm$ti[k]; u <- r_pm$ui[k]; cc <- ctl[[r_pm$k[k]]]
  if (length(cc) < 5) return(NULL)
  X <- sapply(covs, function(v) soma_jan(Oc[[v]]$CS, t - 6, t - 1) / soma_jan(Oc[[v]]$CC, t - 6, t - 1))
  X <- cbind(X, porte = log1p(soma_jan(b$modo_abe$CA, t - 6, t - 1) + soma_jan(b$modo_abe$CAF, t - 6, t - 1)))
  if (defas) X <- cbind(X, l2 = soma_jan(Oe$CS, t - 6, t - 4) / soma_jan(Oe$CC, t - 6, t - 4),
                         l1 = soma_jan(Oe$CS, t - 3, t - 1) / soma_jan(Oe$CC, t - 3, t - 1))
  X[!is.finite(X)] <- NA
  sdv <- apply(X[c(u, cc), , drop = FALSE], 2, sd, na.rm = TRUE); sdv[!is.finite(sdv) | sdv == 0] <- 1
  Z <- sweep(X, 2, sdv, "/"); Z[is.na(Z)] <- 0
  reg <- cc[un$regiao[cc] == un$regiao[u]]
  base_c <- if (length(reg) >= 5) reg else cc
  d2 <- colSums((t(Z[base_c, , drop = FALSE]) - Z[u, ])^2)
  viz <- base_c[order(d2)][1:min(5, length(base_c))]
  Ya <- soma_jan(Oe$CS, t - 6, t - 1) / soma_jan(Oe$CC, t - 6, t - 1)
  Yb <- soma_jan(Oe$CS, t, t + 5) / soma_jan(Oe$CC, t, t + 5)
  data.table(k = k, s = r_pm$s[k], cnpj = r_pm$cnpj[k], h = r_pm$h[k],
             did = (Yb[u] - Ya[u]) - mean(Yb[viz] - Ya[viz]))
}))
res$pm <- agregar(pm_did(FALSE), AB, rotulo = "14 PanelMatch 5 vizinhos, sem defasagens")
res$pm_l <- agregar(pm_did(TRUE), AB, rotulo = "14 PanelMatch 5 vizinhos, com defasagens −2 e −1")

# ---------------------------------------------------------------------------
# 15. DiD sintético (implementação própria)
# ---------------------------------------------------------------------------
fw_simplex <- function(A, bb, eta, iters = 5000L, tol = 1e-10) {
  # min_x ||A x − bb||² + eta ||x||², x no simplex (Frank–Wolfe com busca exata)
  n <- ncol(A); x <- rep(1 / n, n); Ax <- A %*% x
  for (it_ in seq_len(iters)) {
    g <- 2 * crossprod(A, Ax - bb) + 2 * eta * x
    i <- which.min(g); d <- -x; d[i] <- d[i] + 1
    Ad <- A[, i] - Ax
    den <- 2 * (sum(Ad^2) + eta * sum(d^2)); if (den <= 0) break
    st <- min(1, max(0, -sum(g * d) / den))
    if (st * sqrt(sum(d^2)) < tol) break
    x <- x + st * d; Ax <- Ax + st * Ad
  }
  as.vector(x)
}
sdid <- function(Y, tr, T0) {
  # Y: unidades × períodos; tr: índice da tratada (1 linha); T0: nº de períodos pré
  co <- setdiff(seq_len(nrow(Y)), tr); Tt <- ncol(Y); post <- (T0 + 1):Tt; pre <- 1:T0
  Yc <- Y[co, , drop = FALSE]
  sig <- sd(as.vector(diff(t(Yc[, pre, drop = FALSE])))); if (!is.finite(sig) || sig == 0) sig <- sd(as.vector(Yc))
  zeta <- (1 * length(post))^(1 / 4) * sig
  # pesos de unidade: com intercepto (centrar nas linhas de tempo pré)
  A <- t(Yc[, pre, drop = FALSE]); bb <- Y[tr, pre]
  A <- sweep(A, 2, colMeans(A)); bb <- bb - mean(bb)
  om <- fw_simplex(A, bb, zeta^2 * length(pre))
  # pesos de tempo: com intercepto (centrar nas unidades de controle)
  A2 <- Yc[, pre, drop = FALSE]; b2 <- rowMeans(Yc[, post, drop = FALSE])
  A2 <- sweep(A2, 2, colMeans(A2)); b2 <- b2 - mean(b2)
  la <- fw_simplex(A2, b2, (1e-6 * sig)^2 * length(co))
  (mean(Y[tr, post]) - sum(la * Y[tr, pre])) - sum(om * (rowMeans(Yc[, post, drop = FALSE]) - Yc[, pre, drop = FALSE] %*% la))
}
sdid_eventos <- function(evs, W, ab) {
  rr <- did_eventos(evs, Oe, b$modo_abe, un, b$prox_abe, W = W, guardar_controles = TRUE)
  cl <- attr(rr, "controles")
  nq <- W %/% 3L
  rbindlist(lapply(seq_len(nrow(rr)), function(k) {
    t <- rr$ti[k]; u <- rr$ui[k]; cc <- cl[[rr$k[k]]]
    qs <- c(seq(-nq, -1), seq(0, nq - 1))
    Y <- sapply(qs, function(q) soma_jan(Oe$CS, t + 3 * q, t + 3 * q + 2) / soma_jan(Oe$CC, t + 3 * q, t + 3 * q + 2))
    rows <- c(u, cc); Yk <- Y[rows, , drop = FALSE]
    ok <- apply(is.finite(Yk), 1, all)
    if (!ok[1] || sum(ok[-1]) < 5) return(NULL)
    Yk <- Yk[ok, , drop = FALSE]
    data.table(k = k, s = rr$s[k], cnpj = rr$cnpj[k], h = rr$h[k], did = sdid(Yk, 1L, nq), doadores = nrow(Yk) - 1L)
  }))
}
sd6 <- sdid_eventos(evm, 6L, AB)
res$sdid6 <- agregar(sd6, AB, rotulo = "15 DiD sintético, janela de 6 meses")
sd12 <- sdid_eventos(pp$e12[pp$r12$k], 12L, pp$AB12)
res$sdid12 <- agregar(sd12, pp$AB12, rotulo = "15 DiD sintético, janela de 12 meses")

salvar_csv(rbindlist(res, fill = TRUE), E, "estimadores_alternativos")
fechar_log()
