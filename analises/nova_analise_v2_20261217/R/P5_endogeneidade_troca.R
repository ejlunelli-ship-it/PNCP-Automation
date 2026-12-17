# =============================================================================
# P5_endogeneidade_troca.R — por que as unidades trocam de modo? (parecer, item
# 8.4: documentar o mecanismo de atribuição do tratamento; Best, Hjort e
# Szakonyi 2023: heterogeneidade dos compradores).
#
#  1. Risco de troca (UASG × mês). Na população em risco de adotar (estável em A
#     nos 6 meses anteriores: AF ≤ 10%), y = 100·1[evento A→AF detectado em m].
#     Regressores defasados, medidos em [m−6, m−1]: índice de preço e, índice do
#     estimado eR, mix, porte (ln nº de compras) e a VARIAÇÃO do índice entre os
#     trimestres −2 e −1 (queda/subida antes da troca, "Ashenfelter dip").
#     MLP com efeitos fixos de mês e esfera; versão com efeito fixo de UASG
#     (variação dentro da unidade). O mesmo para AF→A (população estável em AF).
#     CR1 por CNPJ.
#  2. Coordenação: para cada evento, nº de outras UASGs do mesmo CNPJ com evento
#     no mesmo sentido a ≤ 2 meses; comparação com o esperado se os meses dos
#     eventos fossem sorteados ao acaso dentro do CNPJ (1.000 permutações).
#     Concentração dos eventos no calendário (qui-quadrado contra uniforme).
#  3. Efeito comprador (BHS): θ_u = média do índice e nos itens comprados em
#     modo A em 2023 (fora da amostra de 2024–2026), com encolhimento empírico
#     de Bayes (confiabilidade estimada por divisão aleatória dos itens). Testa
#     (i) se θ_u prediz a parcela AF de 2024–2026 e a adoção; (ii) quanto a
#     associação AF × preço entre unidades (sem efeito fixo de UASG, 2024–2026)
#     muda ao controlar θ_u.
# Nota: notas_metodologicas/P5_endogeneidade_troca.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R")
abrir_log("P5_endogeneidade_troca")
E <- "P5_endogeneidade_troca"
b <- ler_rds("c1_base"); un <- b$un; cp <- b$cp; T <- b$T; T_out <- b$T_out
O <- function(y) { z <- cp[!is.na(ti) & ti >= 1 & ti <= T]; matrizes_desfecho(z, y, un$ui, T) }
Oe <- O("e"); OeR <- O("eR"); Omix <- O("mix")
MA <- b$modo_abe$MA; MAF <- b$modo_abe$MAF; CA <- b$modo_abe$CA; CAF <- b$modo_abe$CAF
ev <- b$ev_abe

# ---------------------------------------------------------------------------
# 1. Risco de troca
# ---------------------------------------------------------------------------
janela_media <- function(Ob, a, z) soma_jan(Ob$CS, a, z) / soma_jan(Ob$CC, a, z)
linhas <- list()
for (t in 7:T_out) {
  aP <- soma_jan(CA, t - 6, t - 1); fP <- soma_jan(CAF, t - 6, t - 1); n <- aP + fP
  sh <- fP / n
  base <- data.table(ui = seq_len(nrow(un)), ti = t, n_pre = n, sh_pre = sh,
                     e_pre = janela_media(Oe, t - 6, t - 1), eR_pre = janela_media(OeR, t - 6, t - 1),
                     mix_pre = janela_media(Omix, t - 6, t - 1),
                     dip = janela_media(Oe, t - 3, t - 1) - janela_media(Oe, t - 6, t - 4))
  linhas[[t]] <- base[n >= 5 & (sh <= .10 | sh >= .90)]
}
rk <- rbindlist(linhas)
rk[, `:=`(cnpj = un$cnpj[ui], esfera = un$esfera[ui], uasg6 = un$uasg6[ui], porte = log(n_pre))]
rk[, risco := fifelse(sh_pre <= .10, "adoção (A→AF)", "abandono (AF→A)")]
rk <- ev[, .(ui, ti, s, ev = 100L)][rk, on = .(ui, ti)]
rk[, y := fcoalesce(fifelse((risco == "adoção (A→AF)" & s == 1L) | (risco == "abandono (AF→A)" & s == -1L), ev, 0L), 0L)]
rk[, `:=`(e10 = e_pre / 10, eR10 = eR_pre / 10, mix10 = mix_pre / 10, dip10 = dip / 10)]
haz <- rbindlist(lapply(c("adoção (A→AF)", "abandono (AF→A)"), function(rs) {
  d <- rk[risco == rs]
  ms <- list(
    sem_fe_uasg = feols(y ~ e10 + dip10 + eR10 + mix10 + porte | ti + esfera, d, cluster = ~cnpj, notes = FALSE, warn = FALSE),
    so_preco = feols(y ~ e10 + dip10 + porte | ti + esfera, d, cluster = ~cnpj, notes = FALSE, warn = FALSE),
    fe_uasg = feols(y ~ e10 + dip10 + eR10 + mix10 + porte | ti + uasg6, d, cluster = ~cnpj, notes = FALSE, warn = FALSE))
  rbindlist(lapply(names(ms), function(nm) coef_tab(ms[[nm]], rotulo = nm)[, `:=`(risco = rs, taxa_base_pct = mean(d$y),
                                                                                  unidades_mes = nrow(d), eventos = sum(d$y > 0))]))
}))
salvar_csv(haz, E, "1_risco_de_troca")

# ---------------------------------------------------------------------------
# 2. Coordenação dentro do CNPJ e calendário
# ---------------------------------------------------------------------------
ev[, n_uasg_cnpj := uniqueN(un$uasg6[un$cnpj == cnpj[1]]), by = cnpj]
viz <- function(e) e[, .(viz = { v <- integer(.N); for (i in seq_len(.N)) v[i] <- sum(abs(ti[-i] - ti[i]) <= 2L & s[-i] == s[i]); v }), by = cnpj]$viz
ev_m <- ev[cnpj %in% ev[, .N, by = cnpj][N >= 2, cnpj]]
obs_viz <- mean(viz(ev_m) > 0)
set.seed(SEMENTE)
perm <- replicate(1000, { e <- copy(ev_m); e[, ti := sample(7:(T - 5), .N, TRUE), by = cnpj]; mean(viz(e) > 0) })
cal <- ev[, .N, by = ti][order(ti)][, mes := mes_txt(ti + b$M0 - 1L)]
tab_cal <- tabulate(ev$ti, T)[7:(T - 5)]
qui <- suppressWarnings(chisq.test(tab_cal))
salvar_json(list(eventos = nrow(ev), cnpjs_com_2_ou_mais_eventos = uniqueN(ev_m$cnpj), eventos_nesses_cnpjs = nrow(ev_m),
                 pct_eventos_com_outra_uasg_do_cnpj_a_2_meses = 100 * obs_viz,
                 pct_esperado_meses_ao_acaso = 100 * mean(perm), p_permutacao = (sum(perm >= obs_viz) + 1) / 1001,
                 qui_quadrado_calendario = unname(qui$statistic), p_calendario = qui$p.value,
                 meses_com_mais_eventos = cal[order(-N)][1:8, .(mes, N)]), E, "2_coordenacao_calendario")
salvar_csv(cal, E, "2_eventos_por_mes")

# ---------------------------------------------------------------------------
# 3. Efeito comprador (Best, Hjort e Szakonyi)
# ---------------------------------------------------------------------------
pr <- ler_trab("preco", c("numero_controle_pncp", "uasg6", "cnpj", "modo", "ano_abe", "e", "produto", "trim_abe", "lnq"))[!is.na(e) & modo %in% c("A", "AF")]
p23 <- pr[ano_abe == 2023 & modo == "A"]
set.seed(SEMENTE); p23[, metade := sample(1:2, .N, TRUE)]
th <- p23[, .(theta = mean(e), n = .N, v = var(e), th1 = mean(e[metade == 1]), th2 = mean(e[metade == 2])), by = uasg6][n >= 20]
conf <- th[is.finite(th1) & is.finite(th2), cor(th1, th2)]
sig2_sinal <- max(var(th$theta) - mean(th$v / th$n, na.rm = TRUE), 1e-6)
th[, theta_eb := mean(theta) + (sig2_sinal / (sig2_sinal + v / n)) * (theta - mean(theta))]
salvar_json(list(uasgs = nrow(th), correlacao_metades = conf, dp_theta_bruto = sd(th$theta),
                 dp_sinal = sqrt(sig2_sinal), dp_theta_eb = sd(th$theta_eb)), E, "3_efeito_comprador_confiabilidade")
post <- pr[ano_abe >= 2024]
uf <- post[, .(sh_af = 100 * mean(modo == "AF"), n = .N, cnpj = cnpj[1]), by = uasg6][th, on = "uasg6", nomatch = 0]
uf[, theta10 := theta_eb / 10]
m_sel <- feols(sh_af ~ theta10 + log(n), uf, cluster = ~cnpj, notes = FALSE, warn = FALSE)
post <- th[, .(uasg6, theta_eb)][post, on = "uasg6", nomatch = 0]
post[, AF := as.integer(modo == "AF")]
m0 <- feols(e ~ AF + lnq | produto^trim_abe, post, cluster = ~cnpj, notes = FALSE, warn = FALSE)
m1 <- feols(e ~ AF + lnq + theta_eb | produto^trim_abe, post, cluster = ~cnpj, notes = FALSE, warn = FALSE)
m2 <- feols(e ~ AF + lnq | uasg6 + produto^trim_abe, post, cluster = ~cnpj, notes = FALSE, warn = FALSE)
salvar_csv(rbind(coef_tab(m_sel, rotulo = "parcela AF 2024–26 (p.p.) ~ θ_u (por 10 lp) + ln n"),
                 coef_tab(m0, c("AF"), "e ~ AF, sem θ_u nem UASG (2024–26, UASGs com θ)"),
                 coef_tab(m1, c("AF", "theta_eb"), "e ~ AF + θ_u (2023, só A)"),
                 coef_tab(m2, c("AF"), "e ~ AF | UASG (referência)")), E, "3_efeito_comprador_associacao")
fechar_log()
