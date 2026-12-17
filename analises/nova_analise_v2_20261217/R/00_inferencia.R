# =============================================================================
# 00_inferencia.R — funções estatísticas comuns (implementação própria em R)
#
#  * coef_tab(): extrai β, EP, t, p e IC de um modelo fixest (CR1 por cluster).
#  * residualizar(): Frisch–Waugh–Lovell — tira efeitos fixos e controles de y e x.
#  * wcr(): bootstrap selvagem de ESCORES restrito por cluster (Kline e Santos,
#    2012; pesos de Webb) para um coeficiente, com p-valor e IC95 por inversão.
#  * g_efetivo(): número efetivo de clusters = 1 / HHI das participações dos
#    clusters na variação identificadora (Σ x̃² por cluster); é o G* de Carter,
#    Schnepel e Steigerwald (2017) com ρ = 0.
#  * boot_cluster(): bootstrap de pares por cluster para uma estatística qualquer.
#  * holm(), pct().
#
# Sobre o bootstrap: trabalha com y e x já residualizados (FWL) e sorteia o sinal
# dos escores restritos por cluster, A_g(β0) = Σ_{i∈g} w x̃ (ỹ − β0 x̃).
# - β* coincide EXATAMENTE com reestimar o modelo com todos os efeitos fixos em
#   y* = ŷ_restrito + u_r·v (porque x̃'M = x̃').
# - O EP* coincide exatamente só quando todas as colunas absorvidas (efeitos
#   fixos e controles) são constantes dentro do cluster. Caso contrário,
#   M(u_r·v) ≠ u_r·v e o procedimento é o bootstrap de
#   escores (Kline e Santos 2012), assintoticamente válido, e não o WCR clássico
#   com reestimação. A diferença e o tamanho/cobertura em amostras sintéticas
#   estão em testes/teste_inferencia.R. Reestimar com efeitos fixos de alta
#   dimensão em 9.999 réplicas não é viável nesta máquina.
# =============================================================================

pct <- function(b_lp) 100 * (exp(b_lp / 100) - 1)   # log-pontos (×100) → %
holm <- function(p) p.adjust(p, method = "holm")

# --- coeficientes de um modelo fixest -------------------------------------------
# O EP é o do vcov guardado no modelo (ex.: cluster = ~cnpj); fixest usa
# CR1 com ajuste G/(G-1)·(N-1)/(N-K) e t com min(G)-1 graus de liberdade.
coef_tab <- function(m, vars = NULL, rotulo = NA_character_) {
  ct <- as.data.table(coeftable(m), keep.rownames = "termo")
  setnames(ct, c("termo", "beta", "ep", "t", "p"))
  ci <- as.data.table(confint(m, level = 0.95), keep.rownames = "termo")
  setnames(ci, c("termo", "ic_inf", "ic_sup"))
  ct <- ci[ct, on = "termo"]
  if (!is.null(vars)) ct <- ct[termo %in% vars]
  ct[, `:=`(n = nobs(m), modelo = rotulo)]
  setcolorder(ct, c("modelo", "termo", "beta", "ep", "t", "p", "ic_inf", "ic_sup", "n"))
  ct[]
}
`%||%` <- function(a, b) if (is.null(a) || length(a) == 0) b else a
n_clusters <- function(dt, obs, cluster) uniqueN(dt[[cluster]][obs])

# --- residualização FWL ----------------------------------------------------------
# dt: data.table; y, x: nomes; fe: fórmula de efeitos fixos no formato fixest
# (ex.: ~ uasg + produto^trim) ou NULL; ctrl: vetor de nomes de controles;
# peso: nome da coluna de pesos ou NULL. Devolve lista com ytil, xtil, cluster.
residualizar <- function(dt, y, x, fe = NULL, ctrl = character(), peso = NULL, cluster) {
  vars <- c(y, x, ctrl)
  w <- if (is.null(peso)) NULL else dt[[peso]]
  if (!is.null(fe)) {
    # fe: fórmula (~ a + b^c) ou vetor de termos; interações "a^b" viram fatores combinados
    termos <- if (inherits(fe, "formula")) trimws(strsplit(sub("^~", "", paste(deparse(fe), collapse = "")), "\\+")[[1]]) else fe
    fl <- lapply(termos, function(tt) {
      partes <- strsplit(tt, "\\^")[[1]]
      if (length(partes) == 1) dt[[partes]] else do.call(paste, c(lapply(partes, function(p) dt[[p]]), sep = "|"))
    })
    names(fl) <- termos
    M <- fixest::demean(X = as.matrix(dt[, ..vars]), f = as.data.frame(fl), weights = w,
                        tol = 1e-8, iter = 5000)
  } else {
    M <- as.matrix(dt[, ..vars])
    mu <- if (is.null(w)) colMeans(M) else colSums(M * w) / sum(w)
    M <- sweep(M, 2, mu)
  }
  yt <- M[, 1]; xt <- M[, 2]
  if (length(ctrl)) {
    C <- M[, -(1:2), drop = FALSE]
    sw <- if (is.null(w)) rep(1, nrow(C)) else w
    rq <- function(v) v - C %*% qr.coef(qr(C * sqrt(sw)), v * sqrt(sw))
    yt <- as.vector(rq(yt)); xt <- as.vector(rq(xt))
  }
  list(y = yt, x = xt, w = if (is.null(w)) rep(1, length(yt)) else w, cl = dt[[cluster]])
}

# --- pesos de Webb -----------------------------------------------------------------
pesos_webb <- function(B, G) {
  v <- c(-sqrt(1.5), -1, -sqrt(0.5), sqrt(0.5), 1, sqrt(1.5))
  matrix(sample(v, B * G, replace = TRUE), nrow = B, ncol = G)
}

# --- WCR para um coeficiente -------------------------------------------------------
# r: saída de residualizar(). Devolve beta, ep CR1, p WCR e IC95 por inversão.
wcr <- function(r, B = 9999L, semente = SEMENTE, alfa = 0.05, ic = TRUE, bloco = 2000L) {
  cl <- as.integer(factor(r$cl)); G <- max(cl)
  wx <- r$w * r$x
  Sxx_g <- as.vector(rowsum(wx * r$x, cl, reorder = TRUE))
  Sxy_g <- as.vector(rowsum(wx * r$y, cl, reorder = TRUE))
  Sxx <- sum(Sxx_g); b <- sum(Sxy_g) / Sxx
  # EP CR1 (constante G/(G-1); cancela no p-valor do bootstrap)
  u <- r$y - b * r$x
  s_g <- as.vector(rowsum(wx * u, cl, reorder = TRUE))
  cfac <- G / (G - 1)
  se <- sqrt(cfac * sum(s_g^2)) / Sxx
  set.seed(semente)
  V <- pesos_webb(B, G)
  p_de <- function(b0) {
    A <- Sxy_g - b0 * Sxx_g                  # escores restritos por cluster
    t_obs <- (b - b0) / (sqrt(cfac * sum((A - (b - b0) * Sxx_g)^2)) / Sxx)
    cont <- 0
    for (ini in seq(1L, B, by = bloco)) {
      idx <- ini:min(B, ini + bloco - 1L)
      Vb <- V[idx, , drop = FALSE]
      d <- as.vector(Vb %*% A) / Sxx
      sc <- sweep(Vb, 2, A, `*`) - outer(d, Sxx_g)
      tb <- d / (sqrt(cfac * rowSums(sc^2)) / Sxx)
      cont <- cont + sum(abs(tb) >= abs(t_obs))
    }
    (cont + 1) / (B + 1)
  }
  p0 <- p_de(0)
  lim <- c(NA_real_, NA_real_)
  if (ic && is.finite(se) && se > 0) {
    f <- function(b0) p_de(b0) - alfa
    largura <- 8 * se
    lo <- tryCatch(uniroot(f, c(b - largura, b), tol = se / 200)$root, error = function(e) NA_real_)
    hi <- tryCatch(uniroot(f, c(b, b + largura), tol = se / 200)$root, error = function(e) NA_real_)
    lim <- c(lo, hi)
  }
  data.table(beta = b, ep_cr1 = se, p_wcr = p0, ic_wcr_inf = lim[1], ic_wcr_sup = lim[2],
             G = G, B = B, g_efetivo = g_efetivo(r))
}

# --- número efetivo de clusters: 1 / HHI da variação identificadora -------------------
g_efetivo <- function(r) {
  cl <- as.integer(factor(r$cl))
  sh <- as.vector(rowsum(r$w * r$x^2, cl)); sh <- sh / sum(sh)
  1 / sum(sh^2)
}

# --- bootstrap de pares por cluster ----------------------------------------------------
# f: função(data.table) -> vetor numérico. Devolve matriz B × length(f(dt)).
boot_cluster <- function(dt, cluster, f, B = 999L, semente = SEMENTE) {
  set.seed(semente)
  ids <- unique(dt[[cluster]])
  idx <- split(seq_len(nrow(dt)), dt[[cluster]])[as.character(ids)]
  res <- vapply(seq_len(B), function(b) {
    s <- sample(length(ids), length(ids), replace = TRUE)
    rows <- unlist(idx[s], use.names = FALSE)
    f(dt[rows])
  }, numeric(length(f(dt))))
  # estatística escalar: vapply devolve vetor (não matriz); sempre B × k
  if (is.null(dim(res))) matrix(res, ncol = 1) else t(res)
}

# IC básico e p bilateral centrado a partir das réplicas
ic_boot <- function(est, reps) {
  reps <- reps[is.finite(reps)]
  q <- quantile(reps, c(0.025, 0.975), names = FALSE)
  d <- reps - est
  p <- min(1, 2 * min((sum(d >= abs(est)) + 1) / (length(reps) + 1),
                      (sum(d <= -abs(est)) + 1) / (length(reps) + 1)))
  c(ic_basico_inf = 2 * est - q[2], ic_basico_sup = 2 * est - q[1],
    ic_perc_inf = q[1], ic_perc_sup = q[2], p_boot = p, B_valido = length(reps))
}

# Resumo padronizado de um coeficiente fixest + WCR opcional ---------------------------
resumo_coef <- function(m, var, rotulo, dt = NULL, y = NULL, fe = NULL, ctrl = character(),
                        peso = NULL, cluster = NULL, B = 0L) {
  ct <- coef_tab(m, var, rotulo)
  if (B > 0 && !is.null(dt)) {
    obs <- obs(m)                                # linhas efetivamente usadas (sem singletons/NA)
    r <- residualizar(dt[obs], y, var, fe, ctrl, peso, cluster)
    w <- wcr(r, B = B)
    ct[, `:=`(p_wcr = w$p_wcr, ic_wcr_inf = w$ic_wcr_inf, ic_wcr_sup = w$ic_wcr_sup,
              g_efetivo = w$g_efetivo, G = w$G)]
  }
  ct[]
}
