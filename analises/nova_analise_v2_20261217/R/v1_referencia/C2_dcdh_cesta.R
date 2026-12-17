# =============================================================================
# C2_dcdh_cesta.R — efeitos intertemporais de de Chaisemartin–D'Haultfœuille
# (tratamento binário reversível, primeira troca) na cesta padronizada
# (exploratório). IMPLEMENTAÇÃO PRÓPRIA: o pacote DIDmultiplegtDYN instalado exige o
# pacote `polars`, que não está no CRAN (ver desvios.md).
#
# Painel UASG × trimestre de abertura. Regime: D = 1 (AF) se a fração AF das
# compras A/AF da UASG no trimestre (todas as compras, não só as da cesta) for
# ≥ 0,5. Desfecho: Y = média do índice e dos itens da cesta comprados no
# trimestre; peso = nº de itens. Trimestres 2023T2–2026T1.
#
# Estimador (de Chaisemartin e D'Haultfœuille, 2024, "DID_ℓ"):
#  - status inicial D_g1 = regime no primeiro trimestre observado da UASG;
#  - F_g = primeiro trimestre com D ≠ D_g1; a UASG só é "trocadora" se o trimestre
#    F_g − 1 for observado (troca datada sem lacuna);
#  - para ℓ = 1..L: DID_g,ℓ = [Y_g(F−1+ℓ) − Y_g(F−1)] − média ponderada da mesma
#    diferença nos controles: UASGs com o MESMO status inicial que ainda não
#    trocaram até F−1+ℓ e têm Y nos dois períodos (exige ≥ 5 controles);
#  - DID_ℓ = média ponderada (nº de itens em F−1+ℓ) com sinal δ_g = +1 nas
#    adoções (A → AF) e −1 nos abandonos, ou seja, efeito do AF;
#  - placebo ℓ: [Y_g(F−1−ℓ) − Y_g(F−1)] com os controles do efeito ℓ;
#  - agregado = média dos DID_ℓ ponderada pelo peso dos trocadores em cada ℓ;
#  - separado: só adoções e só abandonos.
# Inferência: bootstrap de pares por CNPJ (499 réplicas) refazendo todo o
# estimador; IC percentil e EP. HonestDiD (Δ^RM e Δ^SD) com a covariância
# conjunta do bootstrap, alvo = média dos efeitos.
# Níveis: cesta e A ∩ rigoroso (S1). L = 2 (6 meses, principal) e 4.
# Nota: notas_metodologicas/C1_C6_causais.md (C2)
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R")
suppressPackageStartupMessages(library(HonestDiD))
abrir_log("C2_dcdh_cesta")
E <- "C2_dcdh_cesta"
ck <- readRDS(file.path(DIR_TRAB, "cesta.rds"))
co <- ler_trab("compras_base", c("fonte", "modo", "uasg6", "cnpj", "trim_abe"))[fonte == "dados_abertos" & modo %in% c("A", "AF") & !is.na(uasg6)]
reg <- co[, .(fAF = mean(modo == "AF"), cnpj = names(which.max(table(cnpj)))), by = .(uasg6, trim_abe)]
reg[, D := as.integer(fAF >= 0.5)]
it <- readRDS(file.path(DIR_TRAB, "c1_itens.rds"))
it <- ck$cesta[it, on = c(familia = "produto"), nomatch = 0]
t_ini <- trim_num(as.IDate("2023-04-01")); t_fim <- trim_num(as.IDate("2026-01-01"))

# --- estimador DID_ℓ -------------------------------------------------------------
# prep(): matrizes unidade × trimestre uma única vez; est(): estimador com
# multiplicidades m_g (1 na amostra; nº de sorteios do CNPJ no bootstrap). Usar
# multiplicidades equivale a duplicar as UASGs sorteadas, sem reconstruir o painel.
prep <- function(pn) {
  Tn <- max(pn$t); G <- max(pn$g)
  Y <- matrix(NA_real_, G, Tn); W <- matrix(0, G, Tn); Dm <- matrix(NA_integer_, G, Tn)
  Y[cbind(pn$g, pn$t)] <- pn$Y; W[cbind(pn$g, pn$t)] <- pn$n_itens; Dm[cbind(pn$g, pn$t)] <- pn$D
  prim <- apply(Dm, 1, function(d) which(!is.na(d))[1])
  D1 <- Dm[cbind(seq_len(G), prim)]
  Fg <- vapply(seq_len(G), function(g) { o <- which(!is.na(Dm[g, ]) & Dm[g, ] != D1[g]); if (length(o)) o[1] else Inf }, numeric(1))
  ok <- is.finite(Fg) & Fg > 1
  ok[ok] <- !is.na(Dm[cbind(which(ok), Fg[ok] - 1)]) & Dm[cbind(which(ok), Fg[ok] - 1)] == D1[ok]
  cl <- pn[, .(cnpj = cnpj[1]), by = g][order(g), cnpj]
  list(Y = Y, W = W, D1 = D1, Fg = Fg, trocador = ok, Tn = Tn, G = G, cl = cl)
}
est_dcdh <- function(P, L, quem, m = rep(1, P$G)) {
  sw <- which(P$trocador & m > 0)
  if (quem == "in") sw <- sw[P$D1[sw] == 0L]
  if (quem == "out") sw <- sw[P$D1[sw] == 1L]
  out <- numeric(0); pes <- numeric(0); nsw <- integer(0)
  for (tipo in c("placebo", "efeito")) for (l in seq_len(L)) {
    num <- 0; den <- 0; n_sw <- 0L
    for (g in sw) {
      f1 <- P$Fg[g] - 1; tl <- f1 + l; tp <- if (tipo == "efeito") tl else f1 - l
      if (tl > P$Tn || tp < 1 || is.na(P$Y[g, f1]) || is.na(P$Y[g, tp])) next
      ctrl <- which(P$D1 == P$D1[g] & P$Fg > tl & m > 0 & !is.na(P$Y[, f1]) & !is.na(P$Y[, tp]))
      ctrl <- ctrl[ctrl != g]
      if (length(ctrl) < 5) next
      wc <- (P$W[ctrl, tl] + P$W[ctrl, f1]) * m[ctrl]
      dg <- (P$Y[g, tp] - P$Y[g, f1]) - sum(wc * (P$Y[ctrl, tp] - P$Y[ctrl, f1])) / sum(wc)
      wg <- max(P$W[g, tl], 1) * m[g]
      num <- num + wg * (if (P$D1[g] == 0L) 1 else -1) * dg; den <- den + wg; n_sw <- n_sw + 1L
    }
    out <- c(out, if (den > 0) num / den else NA_real_); pes <- c(pes, den); nsw <- c(nsw, n_sw)
  }
  ef <- (L + 1):(2 * L); okf <- is.finite(out[ef])
  agg <- if (any(okf)) sum(out[ef][okf] * pes[ef][okf]) / sum(pes[ef][okf]) else NA_real_
  list(est = c(out, agg), peso = c(pes, sum(pes[ef])), trocadores = c(nsw, max(nsw[ef])))
}
dcdh <- function(P, L, quem) {
  e <- est_dcdh(P, L, quem)
  data.table(tipo = c(rep("placebo", L), rep("efeito", L), "agregado"), l = c(seq_len(L), seq_len(L), NA),
             est = e$est, peso = e$peso, trocadores = e$trocadores)
}
boot_dcdh <- function(P, L, quem, B = 499L) {
  set.seed(SEMENTE)
  cj <- unique(P$cl); k <- match(P$cl, cj)
  t(vapply(seq_len(B), function(b) {
    m <- tabulate(sample.int(length(cj), length(cj), TRUE), length(cj))[k]
    est_dcdh(P, L, quem, m)$est
  }, numeric(2 * L + 1)))
}

res <- list(); hd <- list()
for (nv in c("cesta", "A_rigoroso")) {
  ii <- if (nv == "cesta") it else it[nivel == "A_rigoroso"]
  y <- ii[modo %in% c("A", "AF") & trim_abe >= t_ini & trim_abe <= t_fim, .(Y = mean(e), n_itens = .N), by = .(uasg6, trim_abe)]
  pn <- y[reg, on = .(uasg6, trim_abe), nomatch = 0]
  pn[, `:=`(g = as.integer(factor(uasg6)), t = trim_abe - t_ini + 1L)]
  tr <- pn[order(g, t), .(trocas = sum(diff(D) != 0), adocoes = sum(diff(D) == 1), abandonos = sum(diff(D) == -1)), by = g]
  salvar_csv(data.table(nivel = nv, uasgs = uniqueN(pn$uasg6), cnpjs = uniqueN(pn$cnpj), celulas = nrow(pn),
                        trimestres = uniqueN(pn$trim_abe), trocas = sum(tr$trocas), adocoes = sum(tr$adocoes),
                        abandonos = sum(tr$abandonos), uasgs_que_trocam = sum(tr$trocas > 0)), E, paste0("painel_", nv))
  for (L in c(2L, 4L)) for (quem in c("todos", "in", "out")) {
    rot <- paste(nv, "L =", L, "trocas:", quem)
    msg(rot)
    P <- prep(pn)
    est <- dcdh(P, L, quem)
    bs <- boot_dcdh(P, L, quem)
    e0 <- est$est
    pb <- vapply(seq_len(ncol(bs)), function(j) { z <- bs[, j]; z <- z[is.finite(z)]
      if (!length(z) || !is.finite(e0[j])) NA_real_ else
        min(1, 2 * min(mean(z - e0[j] >= abs(e0[j])) + 1 / length(z), mean(z - e0[j] <= -abs(e0[j])) + 1 / length(z))) }, numeric(1))
    est[, `:=`(ep = apply(bs, 2, sd, na.rm = TRUE), ic_inf = apply(bs, 2, quantile, .025, na.rm = TRUE),
               ic_sup = apply(bs, 2, quantile, .975, na.rm = TRUE), p_boot = pb,
               especificacao = rot, nivel = nv, L = L, trocas = quem)]
    res[[rot]] <- est
    if (quem == "todos") {
      ord <- c(which(est$tipo == "placebo")[L:1], which(est$tipo == "efeito"))   # pré do mais antigo ao mais recente
      bet <- est$est[ord]; V <- cov(bs[, ord], use = "pairwise.complete.obs")
      if (all(is.finite(bet)) && all(is.finite(V))) {
        hd[[rot]] <- tryCatch(rbind(
          as.data.table(createSensitivityResults_relativeMagnitudes(betahat = bet, sigma = V, numPrePeriods = L, numPostPeriods = L,
                                                                    Mbarvec = c(0, .5, 1, 1.5, 2), l_vec = rep(1 / L, L)))[, restricao := "Delta^RM"],
          as.data.table(createSensitivityResults(betahat = bet, sigma = V, numPrePeriods = L, numPostPeriods = L,
                                                 Mvec = c(0, .5, 1, 2), l_vec = rep(1 / L, L)))[, restricao := "Delta^SD"], fill = TRUE)[, especificacao := rot],
          error = function(e) data.table(especificacao = rot, erro = conditionMessage(e)))
      }
    }
  }
}
salvar_csv(rbindlist(res, fill = TRUE), E, "efeitos_placebos")
salvar_csv(rbindlist(hd, fill = TRUE), E, "honestdid")
fechar_log()
