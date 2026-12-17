# Funções do dCDH copiadas SEM ALTERAÇÃO de v1_referencia/C2_dcdh_cesta.R (para validação no P3)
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
