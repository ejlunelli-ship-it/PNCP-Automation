# =============================================================================
# P1_C1_diagnosticos.R — 2ª versão do estudo de eventos por UASG (C1), em
# resposta ao parecer externo (itens 2, 3 e 4).
#
# Muda a LEITURA e a INFERÊNCIA; não muda eventos, controles, pesos nem o
# estimador pontual da 1ª versão (os objetos vêm de trabalho/c1_*.rds da v1).
#
#  A. τ_AF, τ_in e τ_out com cinco inferências lado a lado, sem escolher o maior
#     p: CR1 por CNPJ da tratada; bootstrap de escores (v1); variância pela
#     função de influência com clusters = CNPJ de tratadas E controles;
#     bootstrap conjunto de CNPJs que recalcula os contrastes; aleatorização;
#     e CR1/IF por UASG.
#  B. Matriz de reutilização de controles (evento × controle) e resumos.
#  C. Falsificações como DIAGNÓSTICOS: estimativa, IC (CR1, escores, conjunto),
#     efeito mínimo detectável (80%, 5%), equivalência (TOST) com margem de ±5 lp
#     e a menor margem de equivalência rejeitável a 5%. Sem regra "passa/falha".
#     F2 vira assimetria adoção × abandono (estimando de interesse, não teste de
#     validade).
#  D. Roth (2022): poder do teste de pré-tendência (F1) contra tendências lineares
#     e viés de τ condicional a "não rejeitar", com a covariância conjunta de
#     (F1, τ) do bootstrap conjunto.
#  E. Rambachan–Roth (HonestDiD) também na janela principal W = 6 (perfil
#     ℓ = −2, 0, 1; base −1), além de W = 12, com covariância do bootstrap
#     conjunto. Δ^RM (M̄) e Δ^SD (M).
#  F. BJS com inferência que inclui a incerteza da imputação: bootstrap de CNPJs
#     que reestima o modelo de imputação em cada réplica (pesos = multiplicidade).
#  G. Wald: só reescala; reportado com o primeiro estágio e a hipótese exigida.
#  H. Calibração da inferência com eventos fictícios: conjuntos de pseudo-eventos
#     (unidades que NÃO trocaram, nas datas e sentidos dos eventos reais) com os
#     mesmos controles; taxa de rejeição a 5% de cada método (efeito verdadeiro 0).
#  I. DiD sintético da v1 refeito com solver exato (quadprog), ao lado do
#     Frank–Wolfe da v1 (que pode parar antes do ótimo; ver P3).
# Nota: notas_metodologicas/P1_C1_diagnosticos.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R"); source("R/00_c1_dependencia.R")
source("R/00_sdid_v1.R"); source("R/00_sdid_v2.R")
suppressPackageStartupMessages(library(HonestDiD))
abrir_log("P1_C1_diagnosticos")
E <- "P1_C1_diagnosticos"
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal")
un <- b$un; cp <- b$cp; T <- b$T
AB <- pp$AB; evm <- pp$evm
O <- function(y) { z <- cp[!is.na(ti) & ti >= 1 & ti <= T]; matrizes_desfecho(z, y, un$ui, T) }
Oe <- O("e")
BOOT <- as.integer(Sys.getenv("P1_B", "4999"))

# ---------------------------------------------------------------------------
# A. Estimativas principais com várias inferências
# ---------------------------------------------------------------------------
x0 <- contrastes(evm, Oe, b, ab = AB, rotulo = "τ_AF principal")
stopifnot(nrow(x0$r) == nrow(pp$r0), abs(tau_de(x0) - sum((1 / (AB[1] + AB[2] * pp$r0$h)) * pp$r0$s * pp$r0$did) / sum(1 / (AB[1] + AB[2] * pp$r0$h))) < 1e-10)
sub_x <- function(x, keep) { r <- x$r[keep]; mp <- setNames(seq_len(nrow(r)), r$i); cl <- x$cl[i %in% r$i][, i := mp[as.character(i)]]
  r[, i := .I]; list(r = r, cl = cl, rotulo = x$rotulo) }
xin <- sub_x(x0, x0$r$s == 1L); xin$rotulo <- "τ_in (A→AF), efeito do AF"
xout <- sub_x(x0, x0$r$s == -1L); xout$rotulo <- "τ_out (AF→A), efeito do AF (sinal invertido)"
inferencias <- function(x, B = BOOT, D = 5000L) {
  r <- x$r
  a <- agregar(r[, .(did, s, cnpj, h)], AB, "precisao", B = 9999L, rotulo = x$rotulo)
  iff <- variancia_if(x, "cnpj"); ifu <- variancia_if(x, "uasg")
  # CR1 por UASG da tratada
  w <- r$w; y <- r$s * r$did; tau <- sum(w * y) / sum(w); gu <- r$uasg_t; Gu <- uniqueN(gu)
  se_u <- sqrt(Gu / (Gu - 1) * sum(rowsum(w * (y - tau), gu)^2)) / sum(w)
  bc <- boot_conjunto(list(x), B = B)
  rb <- resumo_boot(tau, bc[, 1], x$rotulo)
  cbind(a[, .(rotulo, tau, eventos, cnpjs, g_efetivo, ep_cr1 = ep, p_cr1 = p, ic_cr1_inf = ic_inf, ic_cr1_sup = ic_sup,
              p_escores = p_wcr, ic_escores_inf = ic_wcr_inf, ic_escores_sup = ic_wcr_sup)],
        iff[, .(ep_if_cnpj = ep_if, G_uniao = G_if, p_if_cnpj = p_if, ic_if_inf, ic_if_sup, razao_ep_if_cr1 = razao_ep)],
        rb[, .(ep_boot_conj, p_boot_conj, ic_boot_conj_inf = ic_perc_inf, ic_boot_conj_sup = ic_perc_sup)],
        data.table(ep_cr1_uasg = se_u, G_uasg = Gu, p_cr1_uasg = 2 * pt(-abs(tau / se_u), Gu - 1),
                   ep_if_uasg = ifu$ep_if, p_if_uasg = ifu$p_if))
}
tabA <- rbindlist(lapply(list(x0, xin, xout), inferencias))
ri <- aleatorizacao(pp$r0, pp$plc0, AB, tabA$tau[1], D = 5000L, semente = SEMENTE)
tabA[1, p_aleatorizacao := ri$p]
salvar_csv(tabA, E, "A_estimativas_inferencias")
msg(sprintf("τ_AF = %.2f; EP CR1 %.2f; EP IF (tratadas+controles) %.2f; EP boot conjunto %.2f",
            tabA$tau[1], tabA$ep_cr1[1], tabA$ep_if_cnpj[1], tabA$ep_boot_conj[1]))

# ---------------------------------------------------------------------------
# B. Reutilização de controles
# ---------------------------------------------------------------------------
ru <- reutilizacao(x0, b$M0)
salvar_csv(ru$long, E, "B_matriz_reutilizacao_evento_controle")
salvar_csv(ru$por_cnpj, E, "B_reutilizacao_por_cnpj_controle")
salvar_csv(ru$resumo, E, "B_reutilizacao_resumo")

# ---------------------------------------------------------------------------
# C. Falsificações como diagnósticos
# ---------------------------------------------------------------------------
xF1 <- contrastes(evm, Oe, b, ab = AB, rel_a = c(-3L, -1L), rel_b = c(-6L, -4L), rotulo = "F1 pré-tendência (trim. −2 contra −1)")
xF3 <- contrastes(evm, O("eR"), b, ab = AB, O_am = Oe, rotulo = "F3 índice do estimado eR")
evf <- eventos_ficticios(copy(evm), b$modo_abe)   # mesma regra da v1 (unidade estável em [m−18, m−7])
xF4 <- contrastes(evf, Oe, b, ab = AB, rotulo = "F4 placebo no tempo (−12 meses)")
MARGEM <- 5
diag_fals <- function(x) {
  inf <- inferencias(x, B = BOOT)
  se <- inf$ep_boot_conj; est <- inf$tau; z <- qnorm(.975) + qnorm(.80)
  inf[, `:=`(mde_80 = z * pmax(ep_cr1, ep_if_cnpj, ep_boot_conj),
             p_tost_5lp = max(pnorm((est - MARGEM) / se), 1 - pnorm((est + MARGEM) / se)),
             menor_margem_equivalencia = abs(est) + qnorm(.95) * se)]
  inf
}
tabC <- rbindlist(lapply(list(xF1, xF3, xF4), diag_fals), fill = TRUE)
# F2 → assimetria: τ_in − τ_out(efeito do AF) com o bootstrap conjunto
bc_io <- boot_conjunto(list(xin, xout), B = BOOT)
asim <- tau_de(xin) - tau_de(xout)
d_io <- bc_io[, 1] - bc_io[, 2]; d_io <- d_io[is.finite(d_io)]
tabC <- rbind(tabC, data.table(rotulo = "Assimetria: efeito na adoção − efeito no abandono (ex-F2)", tau = asim,
                               ep_boot_conj = sd(d_io), ic_boot_conj_inf = quantile(d_io, .025), ic_boot_conj_sup = quantile(d_io, .975),
                               p_boot_conj = (sum(abs(d_io - asim) >= abs(asim)) + 1) / (length(d_io) + 1)), fill = TRUE)
salvar_csv(tabC, E, "C_falsificacoes_diagnosticos")

# desfechos placebo (mesmos eventos e controles), com IF e Holm
plac <- rbindlist(lapply(c("ln_itens", "srp", "exclusiva", "sigilo", "eq", "mix", "medico"), function(y) {
  x <- contrastes(evm, O(y), b, ab = AB, O_am = Oe, rotulo = y)
  cbind(data.table(desfecho = y, tau = tau_de(x), eventos = nrow(x$r)), variancia_if(x)[, .(ep_if, p_if)])
}))
plac[, p_if_holm := holm(p_if)]
salvar_csv(plac, E, "C_desfechos_placebo")

# ---------------------------------------------------------------------------
# D. Roth (2022): poder do pré-teste e viés condicional
# ---------------------------------------------------------------------------
bc_r <- boot_conjunto(list(xF1, x0), B = BOOT)
okb <- stats::complete.cases(bc_r)
Vr <- cov(bc_r[okb, ]); sf <- sqrt(Vr[1, 1]); cft <- Vr[1, 2]
f1 <- tau_de(xF1); t0 <- tau_de(x0)
poder_pre <- function(g) { mu <- -g; pnorm(-1.96 - mu / sf) + 1 - pnorm(1.96 - mu / sf) }
vies_cond <- function(g) { mu <- -g; a <- (-1.96 * sf - mu) / sf; bb <- (1.96 * sf - mu) / sf
  e_pass <- mu + sf * (dnorm(a) - dnorm(bb)) / (pnorm(bb) - pnorm(a))
  2 * g + (cft / sf^2) * (e_pass - mu) }
gam <- function(pw) uniroot(function(g) poder_pre(g) - pw, c(1e-6, 50 * sf))$root
g50 <- gam(.5); g80 <- gam(.8)
grade <- data.table(gamma_por_trimestre = sort(unique(c(seq(0, 4 * sf, length.out = 21), g50, g80))))
grade[, `:=`(vies_incondicional_tau = 2 * gamma_por_trimestre, poder_F1 = poder_pre(gamma_por_trimestre),
             vies_condicional_a_nao_rejeitar = vapply(gamma_por_trimestre, vies_cond, 0))]
salvar_csv(grade, E, "D_roth2022_poder_vies")
salvar_json(list(F1 = f1, ep_F1 = sf, tau = t0, ep_tau = sqrt(Vr[2, 2]), cov_F1_tau = cft,
                 gamma_poder_50 = g50, gamma_poder_80 = g80, vies_tau_gamma50 = 2 * g50, vies_tau_gamma80 = 2 * g80,
                 vies_cond_gamma50 = vies_cond(g50), vies_cond_gamma80 = vies_cond(g80),
                 hipotese = "tendência linear relativa δ_ℓ = γ(ℓ+1), ℓ em trimestres, base ℓ = −1; E[F1] = −γ; viés de τ (meias janelas de 6 meses) = 2γ"),
          E, "D_roth2022_resumo")

# ---------------------------------------------------------------------------
# E. HonestDiD em W = 6 e W = 12 (covariância do bootstrap conjunto)
# ---------------------------------------------------------------------------
perfil_x <- function(evs, W, ab, ls) lapply(ls, function(l) contrastes(evs, Oe, b, W = W, ab = ab, rel_a = c(-3L, -1L),
                                                                      rel_b = c(3L * l, 3L * l + 2L), rotulo = paste0("ℓ=", l)))
honest <- function(xs, ls, npre, rotulo) {
  bet <- vapply(xs, tau_de, 0)
  bs <- boot_conjunto(xs, B = BOOT); bs <- bs[stats::complete.cases(bs), , drop = FALSE]
  V <- cov(bs); npos <- length(ls) - npre
  lv <- rep(1 / npos, npos)
  perf <- data.table(janela = rotulo, l = ls, theta = bet, ep = sqrt(diag(V)), eventos = vapply(xs, function(x) nrow(x$r), 0L))
  hd <- list(as.data.table(constructOriginalCS(betahat = bet, sigma = V, numPrePeriods = npre, numPostPeriods = npos, l_vec = lv))[, restricao := "original"])
  hd[[2]] <- tryCatch(as.data.table(createSensitivityResults_relativeMagnitudes(betahat = bet, sigma = V, numPrePeriods = npre,
              numPostPeriods = npos, Mbarvec = c(0, 0.25, 0.5, 1, 1.5, 2), l_vec = lv))[, restricao := "Delta^RM"],
              error = function(e) data.table(restricao = "Delta^RM", erro = conditionMessage(e)))
  hd[[3]] <- tryCatch(as.data.table(createSensitivityResults(betahat = bet, sigma = V, numPrePeriods = npre, numPostPeriods = npos,
              Mvec = c(0, 1, 2, 4, 8), l_vec = lv))[, restricao := "Delta^SD"],
              error = function(e) data.table(restricao = "Delta^SD", erro = conditionMessage(e)))
  list(perfil = perf, honest = rbindlist(hd, fill = TRUE)[, janela := rotulo])
}
h6 <- honest(perfil_x(evm, 6L, AB, c(-2L, 0L, 1L)), c(-2L, 0L, 1L), 1L, "W=6")
e12 <- pp$e12[pp$r12$k]
h12 <- honest(perfil_x(e12, 12L, pp$AB12, c(-4L, -3L, -2L, 0L, 1L, 2L, 3L)), c(-4L, -3L, -2L, 0L, 1L, 2L, 3L), 3L, "W=12")
salvar_csv(rbind(h6$perfil, h12$perfil), E, "E_perfis_evento")
salvar_csv(rbind(h6$honest, h12$honest, fill = TRUE), E, "E_honestdid_W6_W12")

# ---------------------------------------------------------------------------
# F. BJS com bootstrap que reestima a imputação
# ---------------------------------------------------------------------------
it <- ler_rds("c1_itens")
it <- cp[, .(numero_controle_pncp, ui, ti)][it, on = "numero_controle_pncp"][!is.na(ti) & ti >= 1 & ti <= b$T_out]
it[, `:=`(y = 100 * lnP, cnpj = un$cnpj[ui])]
com_evento <- unique(b$ev_abe$ui)
r0 <- pp$r0
prep_bjs <- lapply(c(1L, -1L), function(sg) {
  ev_s <- evm[s == sg]; ev_s[, ev_id := paste0("E", .I)]
  modo_partida <- if (sg == 1L) "A" else "AF"
  nt <- it[!(ui %in% com_evento) & modo == modo_partida][, g := paste0("U", ui)]
  pre <- rbindlist(lapply(seq_len(nrow(ev_s)), function(k) it[ui == ev_s$ui[k] & ti >= ev_s$ti[k] - 6 & ti <= ev_s$ti[k] - 1][, g := ev_s$ev_id[k]]))
  pos <- rbindlist(lapply(seq_len(nrow(ev_s)), function(k) it[ui == ev_s$ui[k] & ti >= ev_s$ti[k] & ti <= ev_s$ti[k] + 5][, `:=`(g = ev_s$ev_id[k], k = k)]))
  nt <- rbind(nt, pre, fill = TRUE)
  nt[, cel := paste(produto, trim_abe)]; pos[, cel := paste(produto, trim_abe)]
  ev_s[, h := r0$h[match(paste(ui, ti), paste(r0$ui, r0$ti))]]
  list(sg = sg, ev = ev_s, nt = nt[, .(y, g, cel, cnpj)], pos = pos[, .(y, g, cel, cnpj, k)])
})
bjs_tau <- function(mult = NULL) {
  num <- 0; den <- 0
  for (p in prep_bjs) {
    nt <- p$nt; pos <- p$pos
    if (!is.null(mult)) { nt <- nt[, m := mult[cnpj]][m > 0]; pos <- pos[, m := mult[cnpj]][m > 0] } else { nt[, m := 1]; pos[, m := 1] }
    ncel <- nt[, .(N = sum(m)), by = cel]
    fit <- feols(y ~ 1 | g + cel, nt, weights = ~m, notes = FALSE, warn = FALSE)
    fe <- fixef(fit)
    pos <- pos[cel %in% ncel[N >= 3, cel]]
    pos[, yhat := fe$g[g] + fe$cel[cel]]
    z <- pos[is.finite(yhat), .(did = mean(y - yhat)), by = k]
    z[, `:=`(h = p$ev$h[k], cnpj = p$ev$cnpj[k])]
    z <- z[!is.na(h)]
    wm <- (1 / (AB[1] + AB[2] * z$h)) * (if (is.null(mult)) 1 else mult[z$cnpj])
    num <- num + sum(wm * p$sg * z$did); den <- den + sum(wm)
  }
  num / den
}
tb0 <- bjs_tau()
cj <- unique(unlist(lapply(prep_bjs, function(p) c(p$nt$cnpj, p$pos$cnpj))))
set.seed(SEMENTE); t_ini <- Sys.time(); reps <- numeric()
B_BJS <- as.integer(Sys.getenv("P1_B_BJS", "199")); LIM_MIN <- 60
for (bb in seq_len(B_BJS)) {
  mm <- tabulate(sample.int(length(cj), length(cj), TRUE), length(cj)); names(mm) <- cj
  reps[bb] <- tryCatch(bjs_tau(mm), error = function(e) NA_real_)
  if (as.numeric(difftime(Sys.time(), t_ini, units = "mins")) > LIM_MIN) { msg("BJS: limite de tempo após ", bb, " réplicas"); break }
}
salvar_csv(resumo_boot(tb0, reps, "BJS produto×trimestre, bootstrap de CNPJ com reestimação da imputação"), E, "F_bjs_bootstrap_imputacao")

# ---------------------------------------------------------------------------
# G. Wald (reescala)
# ---------------------------------------------------------------------------
fs <- x0$r[, sum(w * s * (dif_modo - dif_modo_controles)) / sum(w)]
salvar_json(list(tau = t0, primeiro_estagio_dif_parcela_AF = fs, wald = t0 / fs,
                 leitura = paste("Reescala τ pela variação média da parcela AF (com sinal). Só é efeito por 100 p.p. de AF se a troca",
                                 "afetar o preço apenas pela parcela AF (exclusão) e de forma monótona; não é variável instrumental exógena.")),
          E, "G_wald_reescala")

# ---------------------------------------------------------------------------
# H. Calibração com eventos fictícios (efeito verdadeiro zero)
# ---------------------------------------------------------------------------
R_SIM <- as.integer(Sys.getenv("P1_R_SIM", "200"))
cpre_all <- function(t) soma_jan(Oe$CC, t - 6, t - 1); cpos_all <- function(t) soma_jan(Oe$CC, t, t + 5)
elegiveis <- function(t, s, esf) {
  aP <- soma_jan(b$modo_abe$CA, t - 6, t - 1); fP <- soma_jan(b$modo_abe$CAF, t - 6, t - 1)
  aQ <- soma_jan(b$modo_abe$CA, t, t + 5); fQ <- soma_jan(b$modo_abe$CAF, t, t + 5)
  shP <- fP / (aP + fP); shQ <- fQ / (aQ + fQ)
  est <- if (s == 1L) shP <= .10 & shQ <= .10 else shP >= .90 & shQ >= .90
  which(est & cpre_all(t) >= 2 & cpos_all(t) >= 2 & !b$prox_abe[, t] & un$esfera == esf)
}
cache_el <- list()
sim <- vector("list", R_SIM); set.seed(SEMENTE + 1L)
for (rr in seq_len(R_SIM)) {
  pe <- rbindlist(lapply(seq_len(nrow(evm)), function(k) {
    key <- paste(evm$ti[k], evm$s[k], evm$esfera[k])
    el <- cache_el[[key]] %||% { v <- elegiveis(evm$ti[k], evm$s[k], evm$esfera[k]); cache_el[[key]] <<- v; v }
    if (length(el) < 7) return(NULL)
    u <- el[sample.int(length(el), 1L)]
    data.table(ui = u, ti = evm$ti[k], s = evm$s[k], cnpj = un$cnpj[u], esfera = un$esfera[u])
  }))
  pe <- unique(pe, by = c("ui", "ti"))
  x <- tryCatch(contrastes(pe, Oe, b, ab = AB), error = function(e) NULL)
  if (is.null(x) || nrow(x$r) < 20) next
  a <- agregar(x$r[, .(did, s, cnpj, h)], AB, "precisao", B = 999L)
  iff <- variancia_if(x)
  bc <- boot_conjunto(list(x), B = 499L, semente = SEMENTE + rr)
  rb <- resumo_boot(tau_de(x), bc[, 1])
  sim[[rr]] <- data.table(r = rr, eventos = nrow(x$r), tau = a$tau, p_cr1 = a$p, p_escores = a$p_wcr, p_if = iff$p_if,
                          p_boot_conj = rb$p_boot_conj, cobre_boot_conj = rb$ic_perc_inf <= 0 & rb$ic_perc_sup >= 0)
  if (rr %% 20 == 0) msg("eventos fictícios: ", rr, " de ", R_SIM)
}
sim <- rbindlist(sim)
salvar_csv(sim, E, "H_eventos_ficticios_replicas")
calib <- sim[, .(replicas = .N, eventos_medio = mean(eventos), dp_tau = sd(tau),
                 rejeicao_cr1 = mean(p_cr1 < .05), rejeicao_escores = mean(p_escores < .05),
                 rejeicao_if = mean(p_if < .05), rejeicao_boot_conj = mean(p_boot_conj < .05),
                 cobertura_ic_boot_conj = mean(cobre_boot_conj))]
calib[, ep_monte_carlo_rejeicao := sqrt(.05 * .95 / replicas)]
salvar_csv(calib, E, "H_calibracao_resumo")
# ---------------------------------------------------------------------------
# I. DiD sintético: Frank–Wolfe (v1) × solver exato
# ---------------------------------------------------------------------------
sdid_ev <- function(evs, W, ab) {
  rr <- did_eventos(evs, Oe, b$modo_abe, un, b$prox_abe, W = W, guardar_controles = TRUE)
  cl <- attr(rr, "controles"); nq <- W %/% 3L
  rbindlist(lapply(seq_len(nrow(rr)), function(k) {
    t <- rr$ti[k]; u <- rr$ui[k]; cc <- cl[[rr$k[k]]]
    qs <- c(seq(-nq, -1), seq(0, nq - 1))
    Y <- sapply(qs, function(q) soma_jan(Oe$CS, t + 3 * q, t + 3 * q + 2) / soma_jan(Oe$CC, t + 3 * q, t + 3 * q + 2))
    Yk <- Y[c(u, cc), , drop = FALSE]; ok <- apply(is.finite(Yk), 1, all)
    if (!ok[1] || sum(ok[-1]) < 5) return(NULL)
    Yk <- Yk[ok, , drop = FALSE]
    data.table(k = k, s = rr$s[k], cnpj = rr$cnpj[k], h = rr$h[k], did_fw = sdid(Yk, 1L, nq), did_qp = sdid_qp(Yk, 1L, nq))
  }))
}
sdtab <- rbindlist(lapply(list(list(evm, 6L, AB, "W=6"), list(e12, 12L, pp$AB12, "W=12")), function(a) {
  z <- sdid_ev(a[[1]], a[[2]], a[[3]])
  rbind(agregar(z[, .(did = did_fw, s, cnpj, h)], a[[3]], rotulo = paste("DiD sintético", a[[4]], "Frank–Wolfe (v1)"), B = 9999L),
        agregar(z[, .(did = did_qp, s, cnpj, h)], a[[3]], rotulo = paste("DiD sintético", a[[4]], "solver exato"), B = 9999L))[,
        max_dif_evento := max(abs(z$did_fw - z$did_qp))]
}), fill = TRUE)
salvar_csv(sdtab, E, "I_did_sintetico_solver")
saveRDS(list(x0 = x0, xF1 = xF1, xin = xin, xout = xout), file.path(DIR_TRAB, "p1_contrastes.rds"))
fechar_log()
