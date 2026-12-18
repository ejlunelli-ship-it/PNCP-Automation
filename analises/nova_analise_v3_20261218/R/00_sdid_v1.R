# Funções do DiD sintético copiadas SEM ALTERAÇÃO de v1_referencia/C1c_alternativos.R (para validação no P3)
fw_simplex <- function(A, bb, eta, iters = 5000L, tol = 1e-10) {
  # min_x ||A x − bb||² + eta ||x||², x no simplex (Frank–Wolfe com busca exata)
  n <- ncol(A); x <- rep(1 / n, n); Ax <- A %*% x
  for (it_ in seq_len(iters)) {
    g <- 2 * crossprod(A, Ax - bb) + 2 * eta * x
    i <- which.min(g); d <- -x; d[i] <- d[i] + 1
    Ad <- A[, i] - Ax
    den <- 2 * (sum(Ad^2) + eta * sum(d^2)); if (den <= 0) break
    st <- min(1, max(0, -sum(g * d) / den))
    if (st * sqrt(sum(d^2)) < tol) break
    x <- x + st * d; Ax <- Ax + st * Ad
  }
  as.vector(x)
}
sdid <- function(Y, tr, T0) {
  # Y: unidades × períodos; tr: índice da tratada (1 linha); T0: nº de períodos pré
  co <- setdiff(seq_len(nrow(Y)), tr); Tt <- ncol(Y); post <- (T0 + 1):Tt; pre <- 1:T0
  Yc <- Y[co, , drop = FALSE]
  sig <- sd(as.vector(diff(t(Yc[, pre, drop = FALSE])))); if (!is.finite(sig) || sig == 0) sig <- sd(as.vector(Yc))
  zeta <- (1 * length(post))^(1 / 4) * sig
  # pesos de unidade: com intercepto (centrar nas linhas de tempo pré)
  A <- t(Yc[, pre, drop = FALSE]); bb <- Y[tr, pre]
  A <- sweep(A, 2, colMeans(A)); bb <- bb - mean(bb)
  om <- fw_simplex(A, bb, zeta^2 * length(pre))
  # pesos de tempo: com intercepto (centrar nas unidades de controle)
  A2 <- Yc[, pre, drop = FALSE]; b2 <- rowMeans(Yc[, post, drop = FALSE])
  A2 <- sweep(A2, 2, colMeans(A2)); b2 <- b2 - mean(b2)
  la <- fw_simplex(A2, b2, (1e-6 * sig)^2 * length(co))
  (mean(Y[tr, post]) - sum(la * Y[tr, pre])) - sum(om * (rowMeans(Yc[, post, drop = FALSE]) - Yc[, pre, drop = FALSE] %*% la))
}
