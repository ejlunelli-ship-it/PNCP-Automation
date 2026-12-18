# 00_sdid_v2.R — DiD sintético com solver EXATO (2ª versão). Mesmo objetivo e
# mesma regularização da v1 (00_sdid_v1.R); só troca o Frank–Wolfe (que pode
# parar antes do ótimo; ver P3) por programação quadrática (quadprog).
qp_simplex <- function(A, bb, eta, ...) {
  n <- ncol(A)
  Dm <- 2 * (crossprod(A) + eta * diag(n)); Dm <- Dm + diag(1e-10 * max(1, mean(diag(Dm))), n)
  dv <- 2 * as.vector(crossprod(A, bb))
  x <- quadprog::solve.QP(Dm, dv, cbind(rep(1, n), diag(n)), c(1, rep(0, n)), meq = 1)$solution
  x[x < 0] <- 0; x / sum(x)
}
sdid_qp <- function(Y, tr, T0) {
  # Y: unidades × períodos; tr: índice da tratada (1 linha); T0: nº de períodos pré
  co <- setdiff(seq_len(nrow(Y)), tr); Tt <- ncol(Y); post <- (T0 + 1):Tt; pre <- 1:T0
  Yc <- Y[co, , drop = FALSE]
  sig <- sd(as.vector(diff(t(Yc[, pre, drop = FALSE])))); if (!is.finite(sig) || sig == 0) sig <- sd(as.vector(Yc))
  zeta <- (1 * length(post))^(1 / 4) * sig
  # pesos de unidade: com intercepto (centrar nas linhas de tempo pré)
  A <- t(Yc[, pre, drop = FALSE]); bb <- Y[tr, pre]
  A <- sweep(A, 2, colMeans(A)); bb <- bb - mean(bb)
  om <- qp_simplex(A, bb, zeta^2 * length(pre))
  # pesos de tempo: com intercepto (centrar nas unidades de controle)
  A2 <- Yc[, pre, drop = FALSE]; b2 <- rowMeans(Yc[, post, drop = FALSE])
  A2 <- sweep(A2, 2, colMeans(A2)); b2 <- b2 - mean(b2)
  la <- qp_simplex(A2, b2, (1e-6 * sig)^2 * length(co))
  (mean(Y[tr, post]) - sum(la * Y[tr, pre])) - sum(om * (rowMeans(Yc[, post, drop = FALSE]) - Yc[, pre, drop = FALSE] %*% la))
}
