# =============================================================================
# 06_inferencia.R — M5: dependência estatística e inferência do C1.
#  1. Todas as inferências lado a lado (CR1 CNPJ/UASG, IF CNPJ/UASG, bootstrap
#     conjunto, e as novas: CR1/IF por mês do evento e IF de cluster duplo
#     CNPJ × mês — Cameron, Gelbach e Miller — como SENSIBILIDADE)
#  2. Leave-one-CNPJ-out (o CNPJ sai em todos os papéis) e leave-one-evento-out
#  3. Pesos, G*, concentração; correlação dos resíduos entre eventos do mesmo mês
#  4. Calibração com eventos fictícios (500 réplicas, semente V3), incluindo os
#     métodos novos. Calibração de código/tamanho, não de identificação.
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R"); source("R/00_c1_dependencia.R")
source("R/00_indices.R"); suppressPackageStartupMessages(library(ggplot2))
abrir_log("06_inferencia")
E <- "06_inferencia"
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal"); xc <- readRDS(file.path(DIR_TRAB, "x_c1.rds")); x0 <- xc$x0
un <- b$un; cp <- b$cp; T <- b$T; AB <- pp$AB; evm <- pp$evm
Oe <- matrizes_desfecho(cp[!is.na(ti) & ti >= 1 & ti <= T], "e", un$ui, T)

# IF com agrupamento arbitrário (vetores de grupo para tratadas e controles)
if_grupo <- function(x, gt, gc) {
  r <- x$r; cl <- x$cl; tau <- tau_de(x); om <- r$w / sum(r$w)
  n_k <- cl[, .N, by = i][order(i)]$N
  psi_t <- om * r$s * (r$delta_tratada - r$delta_controles - r$s * tau)
  psi_c <- -om[cl$i] * r$s[cl$i] * (cl$dc - r$delta_controles[cl$i]) / n_k[cl$i]
  ps <- rowsum(c(psi_t, psi_c), c(gt, gc)); G <- nrow(ps)
  list(V = G / (G - 1) * sum(ps^2), G = G)
}
inf_mes <- function(x) {
  r <- x$r; cl <- x$cl; tau <- tau_de(x)
  mt <- as.character(r$ti); mc <- as.character(r$ti[cl$i])
  a <- if_grupo(x, r$cnpj, cl$cnpj_c); m <- if_grupo(x, mt, mc)
  im <- if_grupo(x, paste(r$cnpj, mt), paste(cl$cnpj_c, mc))
  V2 <- a$V + m$V - im$V
  w <- r$w; y <- r$s * r$did; Gm <- uniqueN(mt)
  se_cr1m <- sqrt(Gm / (Gm - 1) * sum(rowsum(w * (y - tau), mt)^2)) / sum(w)
  Gd <- min(a$G, m$G)
  data.table(tau = tau, ep_cr1_mes = se_cr1m, G_meses = Gm, p_cr1_mes = 2 * pt(-abs(tau / se_cr1m), Gm - 1),
             ep_if_mes = sqrt(m$V), p_if_mes = 2 * pt(-abs(tau / sqrt(m$V)), m$G - 1),
             ep_if_duplo = if (V2 > 0) sqrt(V2) else NA_real_, V_duplo_negativa = V2 <= 0,
             ic_duplo_inf = tau - qt(.975, Gd - 1) * sqrt(max(V2, 0)), ic_duplo_sup = tau + qt(.975, Gd - 1) * sqrt(max(V2, 0)),
             p_if_duplo = if (V2 > 0) 2 * pt(-abs(tau / sqrt(V2)), Gd - 1) else NA_real_, G_duplo = Gd)
}

# 1. inferências lado a lado ---------------------------------------------------------
sub_x <- function(x, keep) { r <- x$r[keep]; mp <- setNames(seq_len(nrow(r)), r$i); cl <- x$cl[i %in% r$i][, i := mp[as.character(i)]]
  r[, i := .I]; list(r = r, cl = cl, rotulo = x$rotulo) }
xs <- list("τ_AF" = x0, "τ_in" = xc$xin, "τ_out" = xc$xout)
tab <- rbindlist(lapply(names(xs), function(nm) {
  x <- xs[[nm]]
  cbind(resumo_x(x, AB, nm), variancia_if(x, "uasg")[, .(ep_if_uasg = ep_if, p_if_uasg = p_if, G_uasg = G_if)], inf_mes(x)[, -1])
}))
salvar_csv(tab, E, "1_inferencias_lado_a_lado")

# 2. leave-one-out ----------------------------------------------------------------------
recalc <- function(x, keep_r, keep_cl, min_ctrl = 5L) {
  r <- x$r[keep_r]; cl <- x$cl[keep_cl][i %in% r$i]
  m <- cl[, .(m = mean(dc), n = .N), by = i][n >= min_ctrl]
  r <- m[r, on = "i", nomatch = 0]
  if (!nrow(r)) return(NA_real_)
  r[, did := delta_tratada - m]
  sum(r$w * r$s * r$did) / sum(r$w)
}
t0 <- tau_de(x0)
cn <- unique(c(x0$r$cnpj, x0$cl$cnpj_c))
loo_c <- rbindlist(lapply(cn, function(cc) data.table(cnpj = cc, tratado = cc %in% x0$r$cnpj, eventos_tratados = sum(x0$r$cnpj == cc),
  vezes_controle = sum(x0$cl$cnpj_c == cc), tau_sem = recalc(x0, x0$r$cnpj != cc, x0$cl$cnpj_c != cc))))
loo_c[, delta := tau_sem - t0]
salvar_csv(loo_c[order(-abs(delta))], E, "2_leave_one_cnpj_out")
loo_e <- rbindlist(lapply(seq_len(nrow(x0$r)), function(k) data.table(i = k, cnpj = x0$r$cnpj[k], s = x0$r$s[k], peso = x0$r$w[k] / sum(x0$r$w),
  did = x0$r$did[k], tau_sem = recalc(x0, seq_len(nrow(x0$r)) != k, rep(TRUE, nrow(x0$cl))))))
loo_e[, delta := tau_sem - t0]
salvar_csv(loo_e[order(-abs(delta))], E, "2_leave_one_evento_out")
salvar_json(list(tau = t0,
  cnpj = list(min = min(loo_c$tau_sem, na.rm = TRUE), max = max(loo_c$tau_sem, na.rm = TRUE), maior_mudanca = loo_c[which.max(abs(delta)), delta]),
  evento = list(min = min(loo_e$tau_sem), max = max(loo_e$tau_sem), maior_mudanca = loo_e[which.max(abs(delta)), delta]),
  sem_os_5_cnpjs_mais_influentes = { top <- head(loo_c[order(-abs(delta)), cnpj], 5); recalc(x0, !x0$r$cnpj %in% top, !x0$cl$cnpj_c %in% top) },
  sem_os_10_eventos_mais_influentes = { top <- head(loo_e[order(-abs(delta)), i], 10); recalc(x0, !seq_len(nrow(x0$r)) %in% top, rep(TRUE, nrow(x0$cl))) }),
  E, "2_leave_one_out_resumo")
g1 <- ggplot(loo_c[tratado == TRUE], aes(x = reorder(cnpj, tau_sem), y = tau_sem)) + geom_hline(yintercept = t0, colour = "grey40") +
  geom_hline(yintercept = 0, linetype = 2) + geom_point(size = 1.2) + labs(x = "CNPJ tratado retirado (todos os papéis)", y = "τ sem o CNPJ (lp)",
  title = "C1: leave-one-CNPJ-out", subtitle = sprintf("linha cheia: τ = %.2f lp; tracejada: zero", t0)) +
  theme_minimal(11) + theme(axis.text.x = element_blank())
salvar_fig(g1, "m5_leave_one_cnpj_out")
g2 <- ggplot(loo_e, aes(x = peso, y = delta, colour = factor(s, labels = c("AF→A", "A→AF")))) + geom_hline(yintercept = 0) + geom_point() +
  labs(x = "peso do evento (ω_k)", y = "τ sem o evento − τ (lp)", colour = "sentido", title = "C1: leave-one-evento-out") + theme_minimal(11)
salvar_fig(g2, "m5_leave_one_evento_out")

# 3. pesos, concentração, correlação entre eventos do mesmo mês ----------------------------------
r <- x0$r
sh <- r[, .(peso = sum(w)), by = cnpj][, peso := peso / sum(peso)][order(-peso)]
salvar_csv(sh[, .(cnpj, peso, acumulado = cumsum(peso))], E, "3_pesos_por_cnpj")
res <- r$s * r$did - t0
mm <- data.table(mes = r$ti, res = res)[, .(n = .N, m = mean(res)), by = mes]
icc <- { vb <- var(rep(mm$m, mm$n)); vt <- var(res); vb / vt }
salvar_json(list(G_efetivo = tab$g_efetivo[1], peso_maior_cnpj = sh$peso[1], peso_5_maiores = sum(head(sh$peso, 5)),
                 meses_com_eventos = nrow(mm), eventos_por_mes_max = max(mm$n),
                 parcela_variancia_entre_meses = icc,
                 nota = "parcela_variancia_entre_meses = var das médias mensais (ponderada por nº de eventos) / var total dos resíduos s·DiD − τ; sob independência entre meses e sem choque comum, fica perto de 1/(eventos por mês)."),
          E, "3_concentracao_dependencia")
g3 <- ggplot(data.table(w = r$w / sum(r$w)), aes(w)) + geom_histogram(bins = 30) + labs(x = "peso normalizado do evento", y = "eventos", title = "C1: distribuição dos pesos de precisão") + theme_minimal(11)
salvar_fig(g3, "m5_pesos_eventos")

# 4. calibração com eventos fictícios (efeito verdadeiro 0) -------------------------------------
R_SIM <- as.integer(Sys.getenv("V3_R_SIM", "500"))
cpre_all <- function(t) soma_jan(Oe$CC, t - 6, t - 1); cpos_all <- function(t) soma_jan(Oe$CC, t, t + 5)
elegiveis <- function(t, s, esf) {
  aP <- soma_jan(b$modo_abe$CA, t - 6, t - 1); fP <- soma_jan(b$modo_abe$CAF, t - 6, t - 1)
  aQ <- soma_jan(b$modo_abe$CA, t, t + 5); fQ <- soma_jan(b$modo_abe$CAF, t, t + 5)
  shP <- fP / (aP + fP); shQ <- fQ / (aQ + fQ)
  est <- if (s == 1L) shP <= .10 & shQ <= .10 else shP >= .90 & shQ >= .90
  which(est & cpre_all(t) >= 2 & cpos_all(t) >= 2 & !b$prox_abe[, t] & un$esfera == esf)
}
cache_el <- list()
sim <- checkpoint("calibracao_m5", {
  out <- vector("list", R_SIM); set.seed(SEMENTE + 5L)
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
    a <- agregar(x$r[, .(did, s, cnpj, h)], AB, "precisao", B = 0L)
    iff <- variancia_if(x); ifu <- variancia_if(x, "uasg"); im <- inf_mes(x)
    bc <- boot_conjunto(list(x), B = 499L, semente = SEMENTE + 1000L + rr)
    rb <- resumo_boot(tau_de(x), bc[, 1])
    out[[rr]] <- data.table(r = rr, eventos = nrow(x$r), tau = a$tau, p_cr1 = a$p, p_if = iff$p_if, p_if_uasg = ifu$p_if,
                            p_boot_conj = rb$p_boot_conj, cobre_boot = rb$ic_perc_inf <= 0 & rb$ic_perc_sup >= 0,
                            p_cr1_mes = im$p_cr1_mes, p_if_duplo = im$p_if_duplo)
    if (rr %% 25 == 0) msg("eventos fictícios: ", rr, " de ", R_SIM)
  }
  rbindlist(out)
})
salvar_csv(sim, E, "4_calibracao_replicas")
mc <- function(p) { r <- mean(p < .05, na.rm = TRUE); n <- sum(!is.na(p)); c(r, sqrt(r * (1 - r) / n)) }
cal <- rbindlist(lapply(c("p_cr1", "p_if", "p_if_uasg", "p_boot_conj", "p_cr1_mes", "p_if_duplo"), function(v) {
  z <- mc(sim[[v]]); data.table(metodo = v, replicas = sum(!is.na(sim[[v]])), rejeicao_5pct = z[1], ep_monte_carlo = z[2]) }))
cal <- rbind(cal, data.table(metodo = "cobertura IC bootstrap conjunto", replicas = nrow(sim), rejeicao_5pct = mean(sim$cobre_boot),
                             ep_monte_carlo = sqrt(mean(sim$cobre_boot) * (1 - mean(sim$cobre_boot)) / nrow(sim))))
salvar_csv(cal, E, "4_calibracao_resumo")
fechar_log()
