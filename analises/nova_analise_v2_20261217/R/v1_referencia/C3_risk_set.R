# =============================================================================
# C3_risk_set.R — risk-set matching + DiD (exploratório)
#
# FASE I (desenho; nenhum desfecho de t ≥ t0 é lido):
#  1. Regime UASG × trimestre de abertura com todas as compras A/AF: A ou AF só
#     se todas as compras do trimestre estão no mesmo modo; misto se não; sem
#     compra = não observado.
#  2. Evento (u, t0): regime inequívoco o em t0−1 e d ≠ o em t0.
#  3. Calendário: t0−6 ≥ 2023T2 e t0 ≤ 2026T1.
#  4. Histórico (tratadas e controles): nenhum trimestre misto ou no destino em
#     t0−6..t0−2; índice em t0−1 e t0−2; índice em ≥ 2 dos 4 trimestres de
#     formação (t0−6..t0−3).
#  5. Conjunto de risco: UASGs inequívocas na origem em t0−1 e t0, histórico
#     compatível, mesma esfera, outro CNPJ.
#  6. (Variantes por escore de propensão PS/PSM não implementadas: ver desvios.)
#  7. Pareamento M0: Mahalanobis regularizada (Σ + 0,01·I) com calibre
#     d² ≤ χ²_{0,95}(k), razão de escala de itens entre 1/3 e 3, até 5 controles,
#     com reposição, desempate pelo código da UASG.
#  8. Balanço do evento: média de |SMD| ≤ 0,5 nas covariáveis M0.
#  9. Suporte mínimo: 30 eventos e 10 CNPJs efetivos; abaixo disso, Fase II é
#     descritiva. O desenho é congelado (hash) antes da Fase II.
# FASE II: R1 = (Y_t0 − Y_t0−1) da tratada − média dos controles, peso igual por
# evento, sinal do AF; h = 1 (t0+1) e placebo t0−2 → t0−1. CR1 por CNPJ e
# bootstrap de escores; Holm {agregado, adoção, abandono}; TOST ±5 lp.
# Índice C1: item → compra → UASG × trimestre (peso igual por compra), itens da
# cesta A ∩ rigoroso (S1); variante com a cesta inteira.
# Nota: notas_metodologicas/C3_risk_set.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); suppressPackageStartupMessages(library(digest))
abrir_log("C3_risk_set")
E <- "C3_risk_set"
ck <- readRDS(file.path(DIR_TRAB, "cesta.rds"))
b <- readRDS(file.path(DIR_TRAB, "c1_base.rds"))
co <- ler_trab("compras_base", c("numero_controle_pncp", "fonte", "modo", "uasg6", "cnpj", "esfera_c", "trim_abe"))[
  fonte == "dados_abertos" & modo %in% c("A", "AF") & !is.na(uasg6) & !is.na(trim_abe)]
reg <- co[, .(nA = sum(modo == "A"), nAF = sum(modo == "AF"), n = .N), by = .(uasg6, trim_abe)]
reg[, regime := fifelse(nAF == 0, "A", fifelse(nA == 0, "AF", "misto"))]
un <- co[, .(cnpj = names(which.max(table(cnpj))), esfera = names(which.max(table(esfera_c)))), by = uasg6]
# covariáveis M0 por UASG × trimestre (compras com índice)
cp <- b$cp[!is.na(e)]
cp <- co[, .(numero_controle_pncp, trim_abe)][cp, on = "numero_controle_pncp", nomatch = 0]
it <- readRDS(file.path(DIR_TRAB, "c1_itens.rds"))
rodar <- function(nivel) {
  fam <- if (nivel == "S1") ck$cesta[nivel == "A_rigoroso", familia] else ck$cesta$familia
  y <- it[produto %in% fam, .(yc = mean(e), ni = .N), by = numero_controle_pncp]
  y <- co[, .(numero_controle_pncp, uasg6, trim_abe)][y, on = "numero_controle_pncp", nomatch = 0]
  Y <- y[, .(Y = mean(yc), itens = sum(ni)), by = .(uasg6, trim_abe)]
  X <- cp[, .(porte = log(.N), medico = mean(medico, na.rm = TRUE), mix = mean(mix, na.rm = TRUE),
              ln_itens = mean(ln_itens), srp = mean(srp), sigilo = mean(sigilo)), by = .(uasg6, trim_abe)]
  P <- merge(reg, Y, by = c("uasg6", "trim_abe"), all.x = TRUE)
  P <- merge(P, X, by = c("uasg6", "trim_abe"), all.x = TRUE)
  P <- un[P, on = "uasg6"]
  setkey(P, uasg6, trim_abe)
  t_min <- trim_num(as.IDate("2023-04-01")); t_max <- trim_num(as.IDate("2026-01-01"))
  get_reg <- function(u, t) P[J(u, t), regime]; get_Y <- function(u, t) P[J(u, t), Y]
  # ---- FASE I --------------------------------------------------------------
  P[, `:=`(reg_ant = shift(regime), t_ant = shift(trim_abe)), by = uasg6]
  ev <- P[regime %in% c("A", "AF") & reg_ant %in% c("A", "AF") & regime != reg_ant & t_ant == trim_abe - 1L &
          trim_abe - 6L >= t_min & trim_abe <= t_max, .(uasg6, t0 = trim_abe, origem = reg_ant, destino = regime, cnpj, esfera)]
  historico_ok <- function(u, t0, destino) {
    r <- P[J(u, (t0 - 6L):(t0 - 2L)), regime]
    if (any(r %in% c("misto", destino), na.rm = TRUE)) return(FALSE)
    yv <- P[J(u, (t0 - 6L):(t0 - 1L)), Y]
    !is.na(yv[6]) && !is.na(yv[5]) && sum(!is.na(yv[1:4])) >= 2
  }
  ev <- ev[mapply(historico_ok, uasg6, t0, destino)]
  M0 <- c("porte", "medico", "mix", "ln_itens", "srp", "sigilo")
  form <- function(u, t0) { z <- P[J(u, (t0 - 6L):(t0 - 3L))]; c(sapply(M0, function(v) mean(z[[v]], na.rm = TRUE)), itens = sum(z$itens, na.rm = TRUE)) }
  pares <- list(); diag_ev <- list()
  for (k in seq_len(nrow(ev))) {
    e_ <- ev[k]
    cand <- P[trim_abe == e_$t0 & regime == e_$origem & esfera == e_$esfera & cnpj != e_$cnpj, uasg6]
    cand <- cand[vapply(cand, function(u) identical(get_reg(u, e_$t0 - 1L), e_$origem) &&
                                          historico_ok(u, e_$t0, e_$destino), logical(1))]
    if (length(cand) < 1) { diag_ev[[k]] <- data.table(k = k, candidatos = 0L, pareados = 0L); next }
    Xt <- form(e_$uasg6, e_$t0); Xc <- t(vapply(cand, function(u) form(u, e_$t0), numeric(length(M0) + 1)))
    ok <- complete.cases(Xc[, M0, drop = FALSE]) & all(is.finite(Xt[M0]))
    cand <- cand[ok]; Xc <- Xc[ok, , drop = FALSE]
    if (!length(cand)) { diag_ev[[k]] <- data.table(k = k, candidatos = 0L, pareados = 0L); next }
    S <- cov(rbind(Xc[, M0, drop = FALSE], Xt[M0])); S <- S + diag(0.01, length(M0)); S[!is.finite(S)] <- 0
    Si <- tryCatch(solve(S), error = function(e) diag(1, length(M0)))
    d2 <- apply(Xc[, M0, drop = FALSE], 1, function(x) { dd <- x - Xt[M0]; as.numeric(t(dd) %*% Si %*% dd) })
    razao <- Xc[, "itens"] / max(Xt["itens"], 1)
    elig <- which(d2 <= qchisq(0.95, length(M0)) & razao >= 1/3 & razao <= 3)
    sel <- cand[elig][order(d2[elig], cand[elig])][seq_len(min(5, length(elig)))]
    smd <- if (length(sel)) mean(abs((Xt[M0] - colMeans(Xc[match(sel, cand), M0, drop = FALSE])) /
                                     pmax(apply(Xc[, M0, drop = FALSE], 2, sd), 1e-9))) else NA
    diag_ev[[k]] <- data.table(k = k, candidatos = length(cand), pareados = length(sel), smd_medio = smd)
    if (length(sel) && is.finite(smd) && smd <= 0.5) pares[[k]] <- data.table(k = k, tratada = e_$uasg6, controle = sel)
  }
  pares <- rbindlist(pares); dg <- rbindlist(diag_ev, fill = TRUE)
  evp <- ev[unique(pares$k)]
  ef_cnpj <- if (nrow(evp)) { sh <- as.vector(table(evp$cnpj)); sh <- sh / sum(sh); 1 / sum(sh^2) } else 0
  suporte <- nrow(evp) >= 30 && ef_cnpj >= 10
  congel <- list(nivel = nivel, eventos_inequivocos = nrow(P[regime %in% c("A", "AF") & reg_ant %in% c("A", "AF") & regime != reg_ant]),
                 eventos_com_historico = nrow(ev), eventos_pareados_balanceados = nrow(evp), cnpjs_efetivos = ef_cnpj,
                 suporte_suficiente = suporte, hash_pares = digest(pares, algo = "sha256"), congelado_em = format(Sys.time()))
  salvar_json(congel, E, paste0("fase1_congelamento_", nivel))
  salvar_csv(dg, E, paste0("fase1_diagnostico_eventos_", nivel))
  # ---- FASE II (só depois do congelamento) ----------------------------------
  stopifnot(identical(digest(pares, algo = "sha256"), congel$hash_pares))
  if (!nrow(evp)) return(data.table(nivel = nivel, eventos = 0L))
  did_h <- function(a, bq) rbindlist(lapply(unique(pares$k), function(kk) {
    e_ <- ev[kk]; cs <- pares[k == kk, controle]
    dt_ <- get_Y(e_$uasg6, e_$t0 + bq) - get_Y(e_$uasg6, e_$t0 + a)
    dc <- vapply(cs, function(u) get_Y(u, e_$t0 + bq) - get_Y(u, e_$t0 + a), numeric(1))
    if (!is.finite(dt_) || !any(is.finite(dc))) return(NULL)
    data.table(k = kk, s = fifelse(e_$destino == "AF", 1L, -1L), cnpj = e_$cnpj, h = 1, did = dt_ - mean(dc, na.rm = TRUE))
  }))
  source("R/00_motor_eventos.R", local = TRUE)
  r1 <- did_h(-1L, 0L); r2 <- did_h(-1L, 1L); rp <- did_h(-2L, -1L)
  tab <- rbindlist(list(agregar(r1, c(1, 0), "iguais", rotulo = "R1 h = 0 agregado"),
                        agregar(r1[s == 1L], c(1, 0), "iguais", rotulo = "R1 h = 0 adoção"),
                        agregar(r1[s == -1L], c(1, 0), "iguais", rotulo = "R1 h = 0 abandono"),
                        agregar(r2, c(1, 0), "iguais", rotulo = "h = 1 agregado"),
                        agregar(rp, c(1, 0), "iguais", rotulo = "placebo t0−2 → t0−1")), fill = TRUE)
  tab[1:3, p_holm := holm(p)]
  tab[, `:=`(tost_5lp = pmax(pt((tau + 5) / ep, pmax(cnpjs - 1, 1), lower.tail = FALSE),
                             pt((tau - 5) / ep, pmax(cnpjs - 1, 1))), nivel = nivel,
             leitura = fifelse(suporte, "inferencial (suporte mínimo atingido)", "descritiva (suporte insuficiente)"))]
  tab
}
res <- rbindlist(list(rodar("S1"), rodar("cesta")), fill = TRUE)
salvar_csv(res, E, "fase2_resultados")
fechar_log()
