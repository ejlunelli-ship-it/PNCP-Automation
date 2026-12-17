# =============================================================================
# C1b_principal.R — estudo de eventos por UASG: estimativa principal,
# falsificações F1–F4, placebos, sensibilidades, aleatorização e poder.
#
# Especificação principal (fixada antes): janela W = 6 meses, cmin = 2 compras
# com índice por meia janela, controles limpos da mesma esfera, pesos de
# precisão w = 1/(a + b·h), h = 1/c_pré + 1/c_pós, com (a, b) estimados SÓ nos
# placebos (controles tratados como falsos tratados), antes de olhar as tratadas.
# τ_AF = Σ w·s·DiD / Σ w. EP CR1 por CNPJ, t(G−1); bootstrap de escores (Webb,
# 9.999) com IC por inversão; aleatorização (5.000 sorteios).
# Leitura: (a) F1–F4 passam (p ≥ 0,10) e p < 0,05 → efeito; (b) passam e
# p ≥ 0,05 → sem evidência; (c) algum falha → descritivo. Vale o maior p entre
# WCR e aleatorização se divergirem.
# Nota: notas_metodologicas/C1_eventos_uasg.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R")
abrir_log("C1b_principal")
E <- "C1_eventos_uasg"
b <- readRDS(file.path(DIR_TRAB, "c1_base.rds"))
un <- b$un; cp <- b$cp; T <- b$T; T_out <- b$T_out
O <- function(y, tcol = "ti", dd = cp) { z <- dd[!is.na(get(tcol)) & get(tcol) >= 1 & get(tcol) <= T]
  z[, ti := get(tcol)]; matrizes_desfecho(z, y, un$ui, T) }
Oe <- O("e")
ev <- b$ev_abe[ti - 6 >= 1 & ti + 5 <= T_out]
msg("eventos com janela [m−6, m+5] dentro de 2022-11..2026-03: ", nrow(ev))

# ---------------------------------------------------------------------------
# 1. Placebos (só controles) → pesos de precisão e poder; ANTES do efeito
# ---------------------------------------------------------------------------
poder_tab <- list(); ab_tab <- list()
for (W in c(6L, 12L)) for (cm in c(1L, 2L, 3L, 5L)) {
  evw <- if (W == 6L) ev else b$ev_abe[ti - W >= 1 & ti + W - 1 <= T_out]
  r <- did_eventos(evw, Oe, b$modo_abe, un, b$prox_abe, W = W, cmin = cm, guardar_placebo = TRUE)
  if (!nrow(r)) next
  plc <- attr(r, "placebo")
  fit <- lm(I(did_placebo^2) ~ h, plc)
  ab <- pmax(unname(coef(fit)), c(1e-6, 0))
  ab_tab[[paste(W, cm)]] <- ab
  rp <- aleatorizacao(r, plc, ab, 0, D = 2000L, pesos = "precisao")
  ri <- aleatorizacao(r, plc, ab, 0, D = 2000L, pesos = "iguais")
  z <- qnorm(.975) + qnorm(.80)
  poder_tab[[length(poder_tab) + 1]] <- data.table(W = W, cmin = cm, eventos = nrow(r), cnpjs = uniqueN(r$cnpj),
    a = ab[1], b = ab[2], ep_placebo_precisao = rp$sd, ep_placebo_iguais = ri$sd,
    mde_precisao = z * rp$sd, mde_iguais = z * ri$sd,
    poder_4.5pct = pnorm(abs(100 * log(1 - .045)) / rp$sd - qnorm(.975)),
    poder_6pct = pnorm(abs(100 * log(1 - .06)) / rp$sd - qnorm(.975)),
    poder_8pct = pnorm(abs(100 * log(1 - .08)) / rp$sd - qnorm(.975)))
}
poder_tab <- rbindlist(poder_tab)
salvar_csv(poder_tab, E, "poder_placebos_por_especificacao")
AB <- ab_tab[["6 2"]]
msg(sprintf("pesos de precisão (placebos W=6, cmin=2): a = %.4f, b = %.4f", AB[1], AB[2]))

# ---------------------------------------------------------------------------
# 2. Estimativa principal
# ---------------------------------------------------------------------------
r0 <- did_eventos(ev, Oe, b$modo_abe, un, b$prox_abe, W = 6L, cmin = 2L, guardar_placebo = TRUE, guardar_controles = TRUE)
plc0 <- attr(r0, "placebo"); ctl0 <- attr(r0, "controles")
evm <- ev[r0$k]                       # eventos efetivamente usados
r0[, k_orig := k]
r0[, k := .I]; plc0[, k := match(k, unique(k))]
principal <- agregar(r0, AB, "precisao", rotulo = "principal τ_AF (pesos de precisão)")
ri <- aleatorizacao(r0, plc0, AB, principal$tau, D = 5000L)
principal[, `:=`(p_aleatorizacao = ri$p, p_decisao = max(p_wcr, ri$p))]
tin <- agregar(r0[s == 1L], AB, "precisao", sinal = FALSE, rotulo = "τ_in (A→AF)")
tout <- agregar(r0[s == -1L], AB, "precisao", sinal = FALSE, rotulo = "τ_out (AF→A)")
# F2 simetria: τ_in + τ_out = 0 (escores por CNPJ das duas médias)
w0 <- 1 / (AB[1] + AB[2] * r0$h)
Win <- sum(w0[r0$s == 1]); Wout <- sum(w0[r0$s == -1])
sc <- ifelse(r0$s == 1, w0 * (r0$did - tin$tau) / Win, w0 * (r0$did - tout$tau) / Wout)
G <- uniqueN(r0$cnpj); scg <- rowsum(sc, r0$cnpj)
se_sim <- sqrt(G / (G - 1) * sum(scg^2)); est_sim <- tin$tau + tout$tau
F2 <- data.table(teste = "F2 simetria τ_in + τ_out = 0", estimativa = est_sim, ep = se_sim,
                 p = 2 * pt(-abs(est_sim / se_sim), G - 1))
salvar_csv(r0[, .(k, uasg6 = un$uasg6[ui], cnpj, esfera, mes = mes_txt(ti + b$M0 - 1L), s, did, delta_tratada,
                  delta_controles, h, peso = w0, c_pre, c_pos, n_controles, dif_modo)], E, "eventos_usados_principal")

# ---------------------------------------------------------------------------
# 3. Falsificações F1, F3, F4
# ---------------------------------------------------------------------------
f1r <- did_eventos(evm, Oe, b$modo_abe, un, b$prox_abe, W = 6L, cmin = 2L, rel_a = c(-3L, -1L), rel_b = c(-6L, -4L))
F1 <- agregar(f1r, AB, rotulo = "F1 pré-tendência (trimestre −2 contra −1)")
F3 <- agregar(did_eventos(evm, O("eR"), b$modo_abe, un, b$prox_abe, O_am = Oe), AB, rotulo = "F3 índice do estimado eR")
# F4: evento fictício 12 meses antes, unidade estável no modo de partida em [m−18, m−7]
evf <- copy(evm)[, ti := ti - 12L][ti - 6 >= 1]
CA <- b$modo_abe$CA; CAF <- b$modo_abe$CAF
evf[, ok := {
  aP <- CA[cbind(ui, ti - 1)] - fifelse(ti - 7 >= 1, CA[cbind(ui, pmax(ti - 7, 1))], 0)
  fP <- CAF[cbind(ui, ti - 1)] - fifelse(ti - 7 >= 1, CAF[cbind(ui, pmax(ti - 7, 1))], 0)
  aQ <- CA[cbind(ui, ti + 5)] - CA[cbind(ui, ti - 1)]; fQ <- CAF[cbind(ui, ti + 5)] - CAF[cbind(ui, ti - 1)]
  shP <- fP / (aP + fP); shQ <- fQ / (aQ + fQ)
  fifelse(s == 1L, shP <= .10 & shQ <= .10, shP >= .90 & shQ >= .90)
}]
F4 <- agregar(did_eventos(evf[ok == TRUE], Oe, b$modo_abe, un, b$prox_abe), AB, rotulo = "F4 placebo no tempo (−12 meses)")
fals <- rbindlist(list(F1, F3, F4), fill = TRUE)
fals <- rbind(fals, data.table(rotulo = F2$teste, tau = F2$estimativa, ep = F2$ep, p = F2$p), fill = TRUE)
fals[, passa := fifelse(is.na(p_wcr), p, pmax(p, p_wcr, na.rm = TRUE)) >= 0.10]
salvar_csv(fals, E, "falsificacoes_F1_F4")

# ---------------------------------------------------------------------------
# 4. Desfechos placebo (Holm)
# ---------------------------------------------------------------------------
plac <- rbindlist(lapply(c("ln_itens", "srp", "exclusiva", "sigilo", "eq", "mix", "medico"), function(y)
  agregar(did_eventos(evm, O(y), b$modo_abe, un, b$prox_abe, O_am = Oe), AB, rotulo = y, B = 1999L)))
plac[, p_holm := holm(p)]
salvar_csv(plac, E, "desfechos_placebo")

# ---------------------------------------------------------------------------
# 5. Sensibilidades pré-especificadas
# ---------------------------------------------------------------------------
sen <- list()
sen$iguais <- agregar(r0, AB, "iguais", rotulo = "1 pesos iguais")
sen$cmin3 <- agregar(did_eventos(ev, Oe, b$modo_abe, un, b$prox_abe, cmin = 3L), AB, rotulo = "2 cmin = 3")
# 3. janela de 12 meses: sem outro evento a < 12 meses e |Δ AF| ≥ 0,5 nas meias janelas de 12 meses
e12 <- copy(b$ev_abe)[, viz := { d <- outer(ti, ti, function(a, c) abs(a - c)); diag(d) <- 99L; apply(d, 1, min) }, by = ui][viz >= 12]
e12 <- e12[ti - 12 >= 1 & ti + 11 <= T_out]
e12[, dif12 := mapply(function(u, t) {
  aP <- CA[u, t - 1] - (if (t - 13 >= 1) CA[u, t - 13] else 0); fP <- CAF[u, t - 1] - (if (t - 13 >= 1) CAF[u, t - 13] else 0)
  aQ <- CA[u, t + 11] - CA[u, t - 1]; fQ <- CAF[u, t + 11] - CAF[u, t - 1]
  fQ / (aQ + fQ) - fP / (aP + fP) }, ui, ti)]
e12 <- e12[abs(dif12) >= 0.5]
AB12 <- ab_tab[["12 2"]] %||% AB
r12 <- did_eventos(e12, Oe, b$modo_abe, un, b$prox_abe, W = 12L, cmin = 2L)
sen$W12 <- agregar(r12, AB12, rotulo = "3 janela de 12 meses")
pre12 <- rbindlist(lapply(list(c(-12L, -10L), c(-9L, -7L), c(-6L, -4L)), function(q) {
  z <- did_eventos(e12[r12$k], Oe, b$modo_abe, un, b$prox_abe, W = 12L, cmin = 2L, rel_a = c(-3L, -1L), rel_b = q)
  agregar(z, AB12, rotulo = paste0("W12 pré-tendência trimestre ", q[1] %/% 3, " contra −1"), B = 1999L)
}))
sen$estritos <- agregar(r0[evm$estrito], AB, rotulo = "4 só eventos estritos")
Oe_tr <- O("e_tr")
sen$truncado <- agregar(did_eventos(ev, Oe_tr, b$modo_abe, un, b$prox_abe), AB, rotulo = "5 índice truncado em ±300 lp, sem descarte")
it <- readRDS(file.path(DIR_TRAB, "c1_itens.rds"))
it <- cp[, .(numero_controle_pncp, ui, ti)][it, on = "numero_controle_pncp"][!is.na(ti) & ti >= 1 & ti <= T]
Oitem <- matrizes_desfecho(it, "e", un$ui, T)
sen$item <- agregar(did_eventos(ev, Oitem, b$modo_abe, un, b$prox_abe, O_am = Oe), AB, rotulo = "6 ponderação por item")
sen$esferas <- agregar(did_eventos(ev, Oe, b$modo_abe, un, b$prox_abe, mesma_esfera = FALSE), AB, rotulo = "7 controles de todas as esferas")
tot <- data.table(ui = un$ui, n = rowSums(b$modo_abe$MA) + rowSums(b$modo_abe$MAF), af = rowSums(b$modo_abe$MAF))
pool_nunca <- tot[n >= 20 & (af / n < .05 | af / n > .95), ui]
sen$nunca <- agregar(did_eventos(ev, Oe, b$modo_abe, un, b$prox_abe, pool = pool_nunca), AB, rotulo = "8 controles que nunca mudam")
Oe_pub <- O("e", "ti_pub")
evp <- b$ev_pub[ti - 6 >= 1 & ti + 5 <= T_out]
sen$antecipacao <- agregar(did_eventos(evp, Oe_pub, b$modo_pub, un, b$prox_pub), AB, rotulo = "9 antecipação: datas de publicação")
# 10. composição: só produtos que a tratada comprou nas duas meias janelas
setkey(it, produto)
comp <- rbindlist(lapply(seq_len(nrow(r0)), function(k) {
  u <- r0$ui[k]; t <- r0$ti[k]; ctrl <- ctl0[[r0$k_orig[k]]] %||% integer()
  iu <- it[ui == u & ti >= t - 6 & ti <= t + 5]
  pk <- intersect(iu[ti < t, unique(produto)], iu[ti >= t, unique(produto)])
  if (!length(pk) || !length(ctrl)) return(NULL)
  z <- it[J(pk), nomatch = 0][ui %in% c(u, ctrl) & ti >= t - 6 & ti <= t + 5]
  z <- z[, .(y = mean(e), pos = ti[1] >= t), by = .(numero_controle_pncp, ui)]
  m <- z[, .(Ypre = mean(y[!pos]), Ypos = mean(y[pos])), by = ui][is.finite(Ypre) & is.finite(Ypos)]
  if (!(u %in% m$ui) || sum(m$ui != u) < 5) return(NULL)
  d <- m[, Ypos - Ypre]; names(d) <- m$ui
  data.table(k = k, ui = u, ti = t, s = r0$s[k], cnpj = r0$cnpj[k], h = r0$h[k],
             did = d[as.character(u)] - mean(d[names(d) != as.character(u)]))
}))
sen$composicao <- agregar(comp, AB, rotulo = "10 composição fixa (produtos da tratada nas duas meias janelas)")
# 11. Wald: τ / primeiro estágio (Δ parcela AF com sinal), bootstrap de pares por CNPJ
fs <- r0[, s * (dif_modo - dif_modo_controles)]
wald_f <- function(z) { w <- 1 / (AB[1] + AB[2] * z$h)
  sum(w * z$s * z$did) / sum(w * z$s * (z$dif_modo - z$dif_modo_controles)) }
wb <- boot_cluster(r0, "cnpj", function(z) wald_f(z), B = 1999L)
sen$wald <- data.table(rotulo = "11 Wald (efeito por 100 p.p. de parcela AF)", tau = wald_f(r0),
                       primeiro_estagio = sum(w0 * fs) / sum(w0), eventos = nrow(r0))
sen$wald <- cbind(sen$wald, as.data.table(t(ic_boot(sen$wald$tau, wb[, 1]))))
sens <- rbindlist(sen, fill = TRUE)
salvar_csv(sens, E, "sensibilidades")
salvar_csv(pre12, E, "sensibilidade_W12_pre_tendencias")

# ---------------------------------------------------------------------------
# 6. Quadro principal e leitura
# ---------------------------------------------------------------------------
tab <- rbindlist(list(principal, tin, tout), fill = TRUE)
salvar_csv(tab, E, "principal")
passa <- all(fals$passa, na.rm = TRUE)
leitura <- if (!passa) "(c) algum teste de falsificação falha: as estimativas ficam como descritivas" else
  if (principal$p_decisao < 0.05) "(a) falsificações passam e p < 0,05: efeito causal da troca de regime, estimado em τ_AF" else
  "(b) falsificações passam e p ≥ 0,05: sem evidência de efeito; o IC delimita os efeitos compatíveis"
salvar_json(list(tau_AF_lp = principal$tau, pct = principal$pct, ic_cr1 = c(principal$ic_inf, principal$ic_sup),
                 ic_wcr = c(principal$ic_wcr_inf, principal$ic_wcr_sup), p_cr1 = principal$p, p_wcr = principal$p_wcr,
                 p_aleatorizacao = principal$p_aleatorizacao, eventos = principal$eventos, cnpjs = principal$cnpjs,
                 g_efetivo = principal$g_efetivo, pesos_precisao = list(a = AB[1], b = AB[2]),
                 falsificacoes_passam = passa, leitura = leitura,
                 mde_80pct = poder_tab[W == 6 & cmin == 2, mde_precisao]), E, "leitura")
saveRDS(list(r0 = r0, evm = evm, AB = AB, ctl0 = ctl0, plc0 = plc0, AB12 = AB12, e12 = e12, r12 = r12),
        file.path(DIR_TRAB, "c1_principal.rds"))
msg(leitura)
fechar_log()
