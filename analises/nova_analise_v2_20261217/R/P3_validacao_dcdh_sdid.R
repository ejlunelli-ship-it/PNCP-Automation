# =============================================================================
# P3_validacao_dcdh_sdid.R — validação das implementações próprias da 1ª versão
# (parecer, itens 4 e 5): dCDH (C2) e DiD sintético (C1c). As funções testadas
# são cópias literais das da v1 (R/00_dcdh_v1.R e R/00_sdid_v1.R).
#
# dCDH
#  1. Comparação com implementação INDEPENDENTE: em painéis simulados com adoção
#     absorvente escalonada, grupo nunca tratado e pesos iguais, o DID_ℓ de dCDH
#     com controles "ainda não trocaram" coincide algebricamente com o ATT
#     dinâmico de Callaway–Sant'Anna (pacote `did`, controles not-yet-treated,
#     período-base universal g − 1, agregação dinâmica e = ℓ − 1). Diferença
#     máxima em 50 painéis.
#  2. Tratamento REVERSÍVEL com efeito conhecido: viés (estimativa − estimando
#     calculado no mesmo painel sem ruído) e cobertura do IC percentil do
#     bootstrap de clusters (B = 199) em 200 painéis; placebo com tendências
#     paralelas válidas (deve centrar em 0) e com tendência diferencial dos
#     trocadores (deve acusar).
# DiD sintético
#  3. Solver: Frank–Wolfe (v1, com o padrão de 5.000 iterações e com 20.000) ×
#     programação quadrática exata (quadprog) no mesmo problema penalizado no
#     simplex: diferença de objetivo e de pesos.
#  4. Monte Carlo com modelo de fatores (efeito verdadeiro 0; tratada com
#     carga fatorial atípica): viés e REQM do DiD sintético × DiD simples, com
#     2+2 trimestres (como em W = 6) e 4+4 (W = 12).
# Nota: notas_metodologicas/P3_validacao_dcdh_sdid.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_dcdh_v1.R"); source("R/00_sdid_v1.R"); source("R/00_sdid_v2.R")
suppressPackageStartupMessages({ library(did); library(quadprog) })
abrir_log("P3_validacao_dcdh_sdid")
E <- "P3_validacao_dcdh_sdid"
set.seed(SEMENTE)

painel_pn <- function(Ymat, Dmat) {
  G <- nrow(Ymat); Tn <- ncol(Ymat)
  data.table(g = rep(seq_len(G), Tn), t = rep(seq_len(Tn), each = G), Y = as.vector(Ymat), D = as.vector(Dmat),
             n_itens = 1, cnpj = paste0("C", rep(seq_len(G), Tn)))
}

# ---------------------------------------------------------------------------
# 1. dCDH × Callaway–Sant'Anna (absorvente)
# ---------------------------------------------------------------------------
L <- 3L
comp <- rbindlist(lapply(1:50, function(s) {
  G <- 300L; Tn <- 10L
  Fg <- sample(c(4:8, Inf), G, TRUE, prob = c(rep(.12, 5), .4))
  al <- rnorm(G); la <- cumsum(rnorm(Tn, .2, .5))
  D <- outer(Fg, seq_len(Tn), function(f, t) as.integer(t >= f))
  ef <- outer(Fg, seq_len(Tn), function(f, t) ifelse(t >= f, 1 + 0.5 * (t - f) + 0.1 * (f - 6), 0))
  Y <- al + matrix(la, G, Tn, byrow = TRUE) + ef + matrix(rnorm(G * Tn, 0, 1), G, Tn)
  pn <- painel_pn(Y, D)
  P <- prep(pn); e <- est_dcdh(P, L, "todos")
  pn[, G_cs := fifelse(is.finite(Fg[g]), Fg[g], 0)]
  a <- att_gt(yname = "Y", tname = "t", idname = "g", gname = "G_cs", data = as.data.frame(pn),
              control_group = "notyettreated", base_period = "universal", bstrap = FALSE, cband = FALSE,
              est_method = "reg", print_details = FALSE)
  ag <- aggte(a, type = "dynamic", min_e = 0, max_e = L - 1, bstrap = FALSE, cband = FALSE)
  data.table(painel = s, l = seq_len(L), dcdh = e$est[(L + 1):(2 * L)], cs = ag$att.egt[match(0:(L - 1), ag$egt)])
}))
comp[, dif := dcdh - cs]
salvar_csv(comp, E, "1_dcdh_vs_callaway_santanna")
salvar_json(list(paineis = 50, max_abs_dif = max(abs(comp$dif)), media_abs_dif = mean(abs(comp$dif))), E, "1_resumo")
msg(sprintf("dCDH × CS: diferença absoluta máxima %.2e", max(abs(comp$dif))))

# ---------------------------------------------------------------------------
# 2. Tratamento reversível: viés e cobertura
# ---------------------------------------------------------------------------
boot_m <- function(P, L, B = 199L) {
  cj <- unique(P$cl); k <- match(P$cl, cj)
  t(vapply(seq_len(B), function(b) { m <- tabulate(sample.int(length(cj), length(cj), TRUE), length(cj))[k]
    est_dcdh(P, L, "todos", m)$est }, numeric(2 * L + 1)))
}
sim_rev <- function(tendencia = 0, tau = 3, G = 300L, Tn = 10L, L = 2L) {
  D1 <- as.integer(runif(G) < .4)
  Fg <- ifelse(runif(G) < .5, sample(3:8, G, TRUE), Inf)
  D <- matrix(D1, G, Tn)
  for (g in which(is.finite(Fg))) { d <- D1[g]; for (t in Fg[g]:Tn) { if (t == Fg[g]) d <- 1L - D1[g] else if (runif(1) < .2) d <- 1L - d; D[g, t] <- d } }
  al <- rnorm(G); la <- cumsum(rnorm(Tn, .2, .5))
  tr <- outer(is.finite(Fg) * tendencia, seq_len(Tn))           # tendência diferencial dos trocadores
  base <- al + matrix(la, G, Tn, byrow = TRUE) + tr + tau * D
  Y <- base + matrix(rnorm(G * Tn, 0, 1), G, Tn)
  P <- prep(painel_pn(Y, D)); P0 <- prep(painel_pn(base - tr, D))   # estimando: sem ruído e sem tendência
  e <- est_dcdh(P, L, "todos"); e0 <- est_dcdh(P0, L, "todos")
  bs <- boot_m(P, L)
  lo <- apply(bs, 2, quantile, .025, na.rm = TRUE); hi <- apply(bs, 2, quantile, .975, na.rm = TRUE)
  data.table(termo = c(paste0("placebo ", 1:L), paste0("efeito ", 1:L), "agregado"),
             est = e$est, estimando = c(rep(0, L), e0$est[(L + 1):(2 * L + 1)]), cobre = lo <= c(rep(0, L), e0$est[(L + 1):(2 * L + 1)]) &
               hi >= c(rep(0, L), e0$est[(L + 1):(2 * L + 1)]))
}
R_REV <- as.integer(Sys.getenv("P3_R", "200"))
rev <- rbindlist(lapply(c(0, 0.4), function(tend) rbindlist(lapply(seq_len(R_REV), function(r) sim_rev(tend)[, `:=`(r = r, tendencia = tend)]))))
salvar_csv(rev, E, "2_reversivel_replicas")
salvar_csv(rev[, .(replicas = .N, media_est = mean(est), media_estimando = mean(estimando), vies = mean(est - estimando),
                   dp = sd(est), cobertura_ic95 = mean(cobre)), by = .(tendencia, termo)], E, "2_reversivel_resumo")

# ---------------------------------------------------------------------------
# 3. Solver do DiD sintético
# ---------------------------------------------------------------------------
solv <- rbindlist(lapply(1:100, function(s) {
  n <- sample(10:80, 1); m <- sample(2:8, 1)
  A <- matrix(rnorm(m * n), m, n); bb <- rnorm(m); eta <- runif(1, 1e-4, 2)
  x_fw <- fw_simplex(A, bb, eta, iters = 20000L, tol = 1e-12)
  x_v1 <- fw_simplex(A, bb, eta)                                   # padrão da v1: 5.000 iterações, tol 1e-10
  Dm <- 2 * (crossprod(A) + eta * diag(n)); dv <- 2 * crossprod(A, bb)
  qp <- solve.QP(Dm, dv, cbind(rep(1, n), diag(n)), c(1, rep(0, n)), meq = 1)
  obj <- function(x) sum((A %*% x - bb)^2) + eta * sum(x^2)
  data.table(problema = s, n = n, m = m, eta = eta, obj_fw = obj(x_fw), obj_qp = obj(qp$solution),
             dif_rel_obj = (obj(x_fw) - obj(qp$solution)) / obj(qp$solution), max_dif_peso = max(abs(x_fw - qp$solution)),
             dif_rel_obj_v1 = (obj(x_v1) - obj(qp$solution)) / obj(qp$solution), max_dif_peso_v1 = max(abs(x_v1 - qp$solution)))
}))
salvar_csv(solv, E, "3_solver_fw_vs_quadprog")

# ---------------------------------------------------------------------------
# 4. Monte Carlo com fatores
# ---------------------------------------------------------------------------
mc <- rbindlist(lapply(list(c(2L, 2L), c(4L, 4L)), function(tt) rbindlist(lapply(1:500, function(r) {
  T0 <- tt[1]; T1 <- tt[2]; Tn <- T0 + T1; N <- 40L
  f <- cumsum(rnorm(Tn)); lam <- c(2.5, rnorm(N, 0, 1))          # tratada com carga atípica
  Y <- outer(rnorm(N + 1), rep(1, Tn)) + matrix(cumsum(rnorm(Tn, 0, .3)), N + 1, Tn, byrow = TRUE) + outer(lam, f) +
    matrix(rnorm((N + 1) * Tn, 0, .5), N + 1, Tn)
  did_s <- (mean(Y[1, (T0 + 1):Tn]) - mean(Y[1, 1:T0])) - mean(rowMeans(Y[-1, (T0 + 1):Tn, drop = FALSE]) - rowMeans(Y[-1, 1:T0, drop = FALSE]))
  data.table(T0 = T0, T1 = T1, r = r, sdid = sdid(Y, 1L, T0), sdid_exato = sdid_qp(Y, 1L, T0), did = did_s)
}))))
salvar_csv(mc[, .(replicas = .N, vies_sdid = mean(sdid), reqm_sdid = sqrt(mean(sdid^2)), vies_sdid_exato = mean(sdid_exato),
                 reqm_sdid_exato = sqrt(mean(sdid_exato^2)), max_dif_v1_exato = max(abs(sdid - sdid_exato)), vies_did = mean(did), reqm_did = sqrt(mean(did^2))),
              by = .(T0, T1)], E, "4_montecarlo_fatores")
fechar_log()
