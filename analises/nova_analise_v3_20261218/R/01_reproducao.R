# =============================================================================
# 01_reproducao.R — M1.1: REESTIMA (não copia) os resultados centrais da V2 e
# concilia com os arquivos originais. Usa a semente da V2 para que bootstraps
# com o mesmo B sejam comparáveis número a número.
#  a. C1: τ, CR1, escores, IF (CNPJ, UASG), bootstrap conjunto, τ_in, τ_out
#  b. BJS com bootstrap da imputação (199 réplicas, semente V2)
#  c. A2 e A5: β, EP CR1, p de escores (9.999)
#  d. P4: as seis especificações da sensibilidade (recalcula a assinatura)
#  e. P2: primeiras 25 réplicas de cada placebo (D1, D2 × A2, A5)
# Tolerâncias (protocolo): ponto 1e−6; mesmo B e semente 1e−6.
# Saída: resultados/01_reproducao/conciliacao.csv e tabelas por parte.
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R"); source("R/00_c1_dependencia.R")
source("R/00_amostras.R")
abrir_log("01_reproducao")
E <- "01_reproducao"
SEMENTE <- SEMENTE_V2                       # reprodução com a semente da V2
conc <- list()
concilia <- function(item, v3, v2, tol, arquivo_v2) {
  d <- abs(v3 - v2)
  conc[[length(conc) + 1L]] <<- data.table(item = item, v3 = v3, v2 = v2, dif_abs = d, tolerancia = tol,
                                           status = fifelse(is.na(d), "sem comparação", fifelse(d <= tol, "reproduzido", "DIVERGE")),
                                           arquivo_v2 = arquivo_v2)
}

# a. C1 ----------------------------------------------------------------------
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal")
un <- b$un; cp <- b$cp; T <- b$T; AB <- pp$AB; evm <- pp$evm
O <- function(y) { z <- cp[!is.na(ti) & ti >= 1 & ti <= T]; matrizes_desfecho(z, y, un$ui, T) }
Oe <- O("e")
# o motor é rodado de novo a partir da base (eventos detectados → janela → controles)
ev <- b$ev_abe[ti - 6 >= 1 & ti + 5 <= b$T_out]
r0 <- did_eventos(ev, Oe, b$modo_abe, un, b$prox_abe, W = 6L, cmin = 2L)
msg("eventos detectados ", nrow(b$ev_abe), "; com janela ", nrow(ev), "; estimados ", nrow(r0))
x0 <- contrastes(ev[r0$k], Oe, b, ab = AB, rotulo = "τ_AF principal")
sub_x <- function(x, keep) { r <- x$r[keep]; mp <- setNames(seq_len(nrow(r)), r$i); cl <- x$cl[i %in% r$i][, i := mp[as.character(i)]]
  r[, i := .I]; list(r = r, cl = cl, rotulo = x$rotulo) }
xs <- list(x0, sub_x(x0, x0$r$s == 1L), sub_x(x0, x0$r$s == -1L))
A2v <- ler_res_v2("P1_C1_diagnosticos", "A_estimativas_inferencias.csv")
tabC1 <- rbindlist(lapply(1:3, function(j) {
  x <- xs[[j]]; r <- x$r
  a <- agregar(r[, .(did, s, cnpj, h)], AB, "precisao", B = 9999L)
  iff <- variancia_if(x, "cnpj"); ifu <- variancia_if(x, "uasg")
  bc <- boot_conjunto(list(x), B = 4999L, semente = SEMENTE_V2)
  rb <- resumo_boot(tau_de(x), bc[, 1])
  data.table(estimando = A2v$rotulo[j], tau = a$tau, eventos = a$eventos, cnpjs = a$cnpjs, g_efetivo = a$g_efetivo,
             ep_cr1 = a$ep, p_cr1 = a$p, ic_cr1_inf = a$ic_inf, ic_cr1_sup = a$ic_sup, p_escores = a$p_wcr,
             ep_if_cnpj = iff$ep_if, G_uniao = iff$G_if, ep_if_uasg = ifu$ep_if, ep_boot_conj = rb$ep_boot_conj,
             ic_boot_conj_inf = rb$ic_perc_inf, ic_boot_conj_sup = rb$ic_perc_sup, p_boot_conj = rb$p_boot_conj)
}))
salvar_csv(tabC1, E, "a_C1_reestimado")
f <- "P1_C1_diagnosticos/A_estimativas_inferencias.csv"
for (j in 1:3) {
  nm <- c("τ_AF", "τ_in", "τ_out")[j]
  concilia(paste(nm, "estimativa"), tabC1$tau[j], A2v$tau[j], 1e-6, f)
  concilia(paste(nm, "eventos"), tabC1$eventos[j], A2v$eventos[j], 0, f)
  concilia(paste(nm, "EP CR1"), tabC1$ep_cr1[j], A2v$ep_cr1[j], 1e-6, f)
  concilia(paste(nm, "p escores (B 9.999)"), tabC1$p_escores[j], A2v$p_escores[j], 1e-6, f)
  concilia(paste(nm, "EP IF CNPJ"), tabC1$ep_if_cnpj[j], A2v$ep_if_cnpj[j], 1e-6, f)
  concilia(paste(nm, "EP IF UASG"), tabC1$ep_if_uasg[j], A2v$ep_if_uasg[j], 1e-6, f)
  concilia(paste(nm, "EP bootstrap conjunto (B 4.999)"), tabC1$ep_boot_conj[j], A2v$ep_boot_conj[j], 1e-6, f)
  concilia(paste(nm, "IC boot conjunto inf"), tabC1$ic_boot_conj_inf[j], A2v$ic_boot_conj_inf[j], 1e-6, f)
  concilia(paste(nm, "IC boot conjunto sup"), tabC1$ic_boot_conj_sup[j], A2v$ic_boot_conj_sup[j], 1e-6, f)
}
saveRDS(list(x0 = x0, xin = xs[[2]], xout = xs[[3]]), file.path(DIR_TRAB, "x_c1.rds"))

# b. BJS -----------------------------------------------------------------------
it <- ler_rds("c1_itens")
it <- cp[, .(numero_controle_pncp, ui, ti)][it, on = "numero_controle_pncp"][!is.na(ti) & ti >= 1 & ti <= b$T_out]
it[, `:=`(y = 100 * lnP, cnpj = un$cnpj[ui])]
com_evento <- unique(b$ev_abe$ui)
prep_bjs <- lapply(c(1L, -1L), function(sg) {
  ev_s <- evm[s == sg]; ev_s[, ev_id := paste0("E", .I)]
  modo_partida <- if (sg == 1L) "A" else "AF"
  nt <- it[!(ui %in% com_evento) & modo == modo_partida][, g := paste0("U", ui)]
  pre <- rbindlist(lapply(seq_len(nrow(ev_s)), function(k) it[ui == ev_s$ui[k] & ti >= ev_s$ti[k] - 6 & ti <= ev_s$ti[k] - 1][, g := ev_s$ev_id[k]]))
  pos <- rbindlist(lapply(seq_len(nrow(ev_s)), function(k) it[ui == ev_s$ui[k] & ti >= ev_s$ti[k] & ti <= ev_s$ti[k] + 5][, `:=`(g = ev_s$ev_id[k], k = k)]))
  nt <- rbind(nt, pre, fill = TRUE)
  nt[, cel := paste(produto, trim_abe)]; pos[, cel := paste(produto, trim_abe)]
  ev_s[, h := pp$r0$h[match(paste(ui, ti), paste(pp$r0$ui, pp$r0$ti))]]
  list(sg = sg, ev = ev_s, nt = nt[, .(y, g, cel, cnpj)], pos = pos[, .(y, g, cel, cnpj, k)])
})
rm(it); gc(FALSE)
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
set.seed(SEMENTE_V2); reps <- numeric()
for (bb in seq_len(199L)) {
  mm <- tabulate(sample.int(length(cj), length(cj), TRUE), length(cj)); names(mm) <- cj
  reps[bb] <- tryCatch(bjs_tau(mm), error = function(e) NA_real_)
}
bjs <- resumo_boot(tb0, reps, "BJS reestimado (199 réplicas, semente V2)")
salvar_csv(bjs, E, "b_BJS_reestimado")
bv <- ler_res_v2("P1_C1_diagnosticos", "F_bjs_bootstrap_imputacao.csv")
f <- "P1_C1_diagnosticos/F_bjs_bootstrap_imputacao.csv"
concilia("BJS estimativa", bjs$tau, bv$tau, 1e-6, f)
concilia("BJS EP bootstrap (199)", bjs$ep_boot_conj, bv$ep_boot_conj, 1e-6, f)
concilia("BJS IC inf", bjs$ic_perc_inf, bv$ic_perc_inf, 1e-6, f)
concilia("BJS IC sup", bjs$ic_perc_sup, bv$ic_perc_sup, 1e-6, f)
rm(prep_bjs); gc(FALSE)

# c. A2 e A5 ------------------------------------------------------------------
pr <- ler_trab("preco")
dA2 <- amostra_painel("prioritarias", pr = pr); dA2[, ben := factor(beneficio)]
ck <- ler_rds("cesta")
dA5 <- pr[modo %in% c("A", "AF")]
dA5 <- ck$cesta[dA5, on = c(familia = "produto"), nomatch = 0][!is.na(e)]
dA5[, `:=`(produto = familia, AF = as.integer(modo == "AF"))]
rm(pr); gc(FALSE)
w1 <- ler_res_v2("P2_validacao_inferencia", "1_wcr_classico_vs_escores.csv")
f <- "P2_validacao_inferencia/1_wcr_classico_vs_escores.csv"
assoc <- list()
for (sp in list(list("A2", dA2, "lnP100 ~ AF + FA + lnq + srp + ben + uf | cnpj^produto + produto^mes_abe", "lnP100", c("FA", "lnq", "srp"), c("cnpj^produto", "produto^mes_abe", "ben", "uf")),
                list("A5", dA5, "e ~ AF + lnq | uasg6 + produto^trim_abe", "e", "lnq", c("uasg6", "produto^trim_abe")))) {
  m <- feols(as.formula(sp[[3]]), sp[[2]], cluster = ~cnpj, fixef.rm = "singletons", notes = FALSE, warn = FALSE)
  d <- sp[[2]][obs(m)]
  rr <- residualizar(d, sp[[4]], "AF", sp[[6]], sp[[5]], NULL, "cnpj")
  ws <- wcr(rr, B = 9999L, ic = FALSE, semente = SEMENTE_V2)
  z <- data.table(espec = sp[[1]], beta = coef(m)["AF"], ep_cr1 = se(m)["AF"], p_cr1 = pvalue(m)["AF"], p_escores = ws$p_wcr,
                  g_efetivo = ws$g_efetivo, G = ws$G, N = nrow(d), compras = uniqueN(d$numero_controle_pncp), uasgs = uniqueN(d$uasg6))
  assoc[[sp[[1]]]] <- z
  v <- w1[espec == sp[[1]]]
  concilia(paste(sp[[1]], "β"), z$beta, v$beta, 1e-6, f)
  concilia(paste(sp[[1]], "EP CR1"), z$ep_cr1, v$ep_cr1, 1e-6, f)
  concilia(paste(sp[[1]], "p escores (9.999)"), z$p_escores, v$p_escores_v1, 1e-6, f)
  concilia(paste(sp[[1]], "N"), z$N, v$N, 0, f)
  concilia(paste(sp[[1]], "G*"), z$g_efetivo, v$g_efetivo, 1e-6, f)
}
salvar_csv(rbindlist(assoc), E, "c_A2_A5_reestimados")

# e. P2: primeiras 25 réplicas dos placebos (semente V2) ------------------------
specs <- list(A2 = list(d = dA2, y = "lnP100", ctrl = c("FA", "lnq", "srp"), fe = c("cnpj^produto", "produto^mes_abe", "ben", "uf"),
                        f = "lnP100 ~ AF + FA + lnq + srp + ben + uf | cnpj^produto + produto^mes_abe"),
              A5 = list(d = dA5, y = "e", ctrl = "lnq", fe = c("uasg6", "produto^trim_abe"), f = "e ~ AF + lnq | uasg6 + produto^trim_abe"))
rm(dA2, dA5); gc(FALSE)
source("R/00_placebos.R")
rep2 <- ler_res_v2("P2_validacao_inferencia", "2_placebos_replicas.csv")
pl <- list()
for (nm in names(specs)) for (ds in c("D1", "D2")) {
  z <- placebo_painel(specs[[nm]], ds, R = 25L, semente = SEMENTE_V2 + if (ds == "D1") 11L else 22L, semente_wcr = function(r) SEMENTE_V2 + r)
  z[, espec := nm]; pl[[paste(nm, ds)]] <- z
  v <- rep2[espec == nm & desenho == ds & r <= 25]
  zz <- merge(z, v, by = "r", suffixes = c("", "_v2"))
  concilia(paste("P2", nm, ds, "25 réplicas: máx |Δβ|"), max(abs(zz$beta - zz$beta_v2)), 0, 1e-6, "P2_validacao_inferencia/2_placebos_replicas.csv")
  concilia(paste("P2", nm, ds, "25 réplicas: máx |Δp escores|"), max(abs(zz$p_escores - zz$p_escores_v2)), 0, 1e-6, "P2_validacao_inferencia/2_placebos_replicas.csv")
}
salvar_csv(rbindlist(pl), E, "e_P2_25_replicas")
rm(specs); gc(FALSE)

# d. P4 --------------------------------------------------------------------------
source("R/00_assinatura.R")
d4 <- itens_cesta_assinatura()            # grava trabalho/p4_itens.fst (usado no M2)
estA <- function(f, dd, rot) { m <- feols(as.formula(f), dd, cluster = ~cnpj, fixef.rm = "singletons", notes = FALSE, warn = FALSE)
  coef_tab(m, "AF", rot)[, G := uniqueN(dd$cnpj[obs(m)])] }
d <- d4[!is.na(assinatura)]
sens <- rbind(
  estA("y ~ AF + lnq | uasg6 + familia^trim_abe", d, "produto = família (v1), itens com descrição PDF"),
  estA("y ~ AF + lnq | uasg6 + prod_sig^trim_abe", d, "produto = família × assinatura técnica"),
  estA("y ~ AF + lnq | uasg6 + familia^trim_abe", d[homog_base == TRUE], "só famílias homogêneas (regra base)"),
  estA("y ~ AF + lnq | uasg6 + familia^trim_abe", d[homog_rigorosa == TRUE], "só famílias homogêneas (regra rigorosa)"),
  estA("y ~ AF + lnq | uasg6^familia + familia^trim_abe", d, "UASG×família (dentro do comprador)"),
  estA("y ~ AF + lnq | uasg6^prod_sig + prod_sig^trim_abe", d, "UASG×família×assinatura"))
salvar_csv(sens, E, "d_P4_reestimado")
s4 <- ler_res_v2("P4_cesta_auditoria", "3_sensibilidade_associacao.csv")
for (j in seq_len(nrow(s4))) {
  concilia(paste("P4", s4$modelo[j], "β"), sens$beta[j], s4$beta[j], 1e-6, "P4_cesta_auditoria/3_sensibilidade_associacao.csv")
  concilia(paste("P4", s4$modelo[j], "n"), sens$n[j], s4$n[j], 0, "P4_cesta_auditoria/3_sensibilidade_associacao.csv")
}

cc <- rbindlist(conc)
salvar_csv(cc, E, "conciliacao")
msg("conciliação: ", paste(names(table(cc$status)), table(cc$status), collapse = "; "))
fechar_log()
