# =============================================================================
# 00_motor_eventos.R — motor do estudo de eventos por unidade (DiD empilhado com
# controles limpos), usado por C1, C4 e C5.
#
# Estruturas:
#  * painel de modo: matrizes unidade × mês com nº de compras A e AF (todas as
#    compras A/AF da unidade, com ou sem item de preço);
#  * desfecho: matrizes unidade × mês com a SOMA dos desfechos por compra (S) e a
#    contagem de compras com desfecho (C). A média de uma janela [a, b] é
#    ΣS/ΣC — cada compra pesa igual, porque o pregão é a unidade de decisão.
#    Guardam-se as somas acumuladas no mês para obter janelas em O(1).
#
# Evento k = (unidade u, mês m, sentido s): s = +1 para A → AF e −1 para AF → A.
# Meia janela pré = [m−W, m−1]; pós = [m, m+W−1].
# Δ_u = Ȳ_pós − Ȳ_pré.  DiD_k = Δ_{u_k} − média(Δ_j, j ∈ C_k).
# Controles limpos C_k: mesma esfera (opcional); estáveis no modo de partida nas
# duas meias janelas (AF ≤ 10% se s = +1; ≥ 90% se s = −1); ≥ cmin compras com
# desfecho em cada meia janela; sem evento próprio a menos de 6 meses de m;
# ≥ 5 controles (senão o evento sai).
# =============================================================================

acum <- function(M) { M[is.na(M)] <- 0; t(apply(M, 1, cumsum)) }
soma_jan <- function(CS, a, b) {               # soma das colunas a..b (vetor por linha)
  T <- ncol(CS)
  if (a < 1 || b > T || a > b) return(rep(NA_real_, nrow(CS)))
  CS[, b] - (if (a > 1) CS[, a - 1] else 0)
}

# matrizes de desfecho a partir de uma tabela por compra (u, t, y)
matrizes_desfecho <- function(cp, y, unidades, T) {
  # vetor montado FORA do [ ]: dentro dele, `y` poderia ser lido como coluna da tabela
  vv <- cp[[y]]
  x <- data.table(ui = cp$ui, ti = cp$ti, v = vv)[!is.na(v), .(S = sum(v), C = .N), by = .(ui, ti)]
  S <- matrix(0, length(unidades), T); C <- matrix(0, length(unidades), T)
  S[cbind(x$ui, x$ti)] <- x$S; C[cbind(x$ui, x$ti)] <- x$C
  list(CS = acum(S), CC = acum(C))
}

# detecção de eventos (só com o modo de disputa; nenhum desfecho é lido)
detectar_eventos <- function(MA, MAF, W = 6L, min_compras = 5L, limiar = 0.5, supressao = 6L) {
  CA <- acum(MA); CAF <- acum(MAF); T <- ncol(MA)
  out <- list()
  for (j in (W + 1L):(T - W + 1L)) {
    aPre <- soma_jan(CA, j - W, j - 1); fPre <- soma_jan(CAF, j - W, j - 1)
    aPos <- soma_jan(CA, j, j + W - 1); fPos <- soma_jan(CAF, j, j + W - 1)
    ok <- (aPre + fPre) >= min_compras & (aPos + fPos) >= min_compras
    dif <- fPos / (aPos + fPos) - fPre / (aPre + fPre)
    i <- which(ok & abs(dif) >= limiar)
    if (length(i)) out[[length(out) + 1]] <- data.table(ui = i, ti = j, dif = dif[i],
                                                         af_pre = (fPre / (aPre + fPre))[i], af_pos = (fPos / (aPos + fPos))[i])
  }
  cand <- rbindlist(out)
  if (!nrow(cand)) return(cand)
  # supressão de não máximos por unidade: aceita o maior |dif| e descarta candidatos a < 6 meses dele
  cand[, adif := abs(dif)]; setorder(cand, ui, -adif); cand[, adif := NULL]
  cand[, aceito := {
    ac <- logical(.N); usados <- integer()
    for (r in seq_len(.N)) if (!any(abs(ti[r] - usados) < supressao)) { ac[r] <- TRUE; usados <- c(usados, ti[r]) }
    ac
  }, by = ui]
  ev <- cand[aceito == TRUE][, aceito := NULL]
  ev[, s := fifelse(dif > 0, 1L, -1L)]
  ev[, estrito := (s == 1L & af_pre <= 0.10 & af_pos >= 0.90) | (s == -1L & af_pre >= 0.90 & af_pos <= 0.10)]
  setorder(ev, ui, ti)
  ev[]
}

# estimador por evento -------------------------------------------------------------
# ev: data.table(ui, ti, s, cnpj, esfera); O: matrizes do desfecho; MODO: lista com
# CA, CAF (acumuladas); un: data.table das unidades (ui, esfera, cnpj); prox:
# matriz lógica unidade × mês "tem evento próprio a menos de 6 meses".
# rel_a/rel_b: janelas do desfecho relativas a m (padrão: meias janelas).
did_eventos <- function(ev, O, MODO, un, prox, W = 6L, cmin = 2L, mesma_esfera = TRUE, pool = NULL,
                        rel_a = c(-W, -1L), rel_b = c(0L, W - 1L), cmin_jan = 1L, guardar_placebo = FALSE,
                        estavel_lim = 0.10, O_am = O, guardar_controles = FALSE) {
  # O_am: matrizes que DEFINEM a amostra (≥ cmin compras com índice em cada meia
  # janela); O: matrizes do desfecho. Em placebos e secundários, O_am é o índice
  # principal, para manter os mesmos eventos e controles.
  T <- ncol(O$CS)
  ctl <- vector("list", nrow(ev))
  res <- vector("list", nrow(ev)); plc <- vector("list", nrow(ev))
  for (k in seq_len(nrow(ev))) {
    t <- ev$ti[k]; u <- ev$ui[k]; s <- ev$s[k]
    if (t - W < 1 || t + W - 1 > T) next
    # contagens das meias janelas (definição de amostra)
    cpre <- soma_jan(O_am$CC, t - W, t - 1); cpos <- soma_jan(O_am$CC, t, t + W - 1)
    if (cpre[u] < cmin || cpos[u] < cmin) next
    # janelas do desfecho (podem ser trimestres no perfil)
    ca <- soma_jan(O$CC, t + rel_a[1], t + rel_a[2]); cb <- soma_jan(O$CC, t + rel_b[1], t + rel_b[2])
    if (anyNA(ca[u]) || anyNA(cb[u]) || ca[u] < cmin_jan || cb[u] < cmin_jan) next
    Ya <- soma_jan(O$CS, t + rel_a[1], t + rel_a[2]) / ca
    Yb <- soma_jan(O$CS, t + rel_b[1], t + rel_b[2]) / cb
    aPre <- soma_jan(MODO$CA, t - W, t - 1); fPre <- soma_jan(MODO$CAF, t - W, t - 1)
    aPos <- soma_jan(MODO$CA, t, t + W - 1); fPos <- soma_jan(MODO$CAF, t, t + W - 1)
    shPre <- fPre / (aPre + fPre); shPos <- fPos / (aPos + fPos)
    est <- if (s == 1L) shPre <= estavel_lim & shPos <= estavel_lim else shPre >= 1 - estavel_lim & shPos >= 1 - estavel_lim
    ctrl <- which(est & cpre >= cmin & cpos >= cmin & ca >= cmin_jan & cb >= cmin_jan & !prox[, t])
    ctrl <- setdiff(ctrl, u)
    if (mesma_esfera) ctrl <- ctrl[un$esfera[ctrl] == ev$esfera[k]]
    if (!is.null(pool)) ctrl <- intersect(ctrl, pool)
    ctrl <- ctrl[is.finite(Ya[ctrl]) & is.finite(Yb[ctrl])]
    if (length(ctrl) < 5L) next
    dc <- Yb[ctrl] - Ya[ctrl]; dt_ <- Yb[u] - Ya[u]
    res[[k]] <- data.table(k = k, ui = u, ti = t, s = s, cnpj = ev$cnpj[k], esfera = ev$esfera[k],
                           delta_tratada = dt_, delta_controles = mean(dc), did = dt_ - mean(dc),
                           h = 1 / cpre[u] + 1 / cpos[u], c_pre = cpre[u], c_pos = cpos[u], n_controles = length(ctrl),
                           dif_modo = (fPos[u] / (aPos[u] + fPos[u])) - (fPre[u] / (aPre[u] + fPre[u])),
                           dif_modo_controles = mean(shPos[ctrl] - shPre[ctrl]))
    if (guardar_controles) ctl[[k]] <- ctrl
    if (guardar_placebo) {
      n <- length(ctrl)
      plc[[k]] <- data.table(k = k, s = s, cnpj = ev$cnpj[k], uj = ctrl,
                             did_placebo = (dc - mean(dc)) * n / (n - 1), h = 1 / cpre[ctrl] + 1 / cpos[ctrl])
    }
  }
  r <- rbindlist(res)
  if (guardar_placebo) attr(r, "placebo") <- rbindlist(plc)
  if (guardar_controles) attr(r, "controles") <- ctl
  r
}

# agregação com pesos e inferência -----------------------------------------------------
# pesos: "precisao" (1/(a + b h)) ou "iguais". y = s·DiD (efeito do AF).
agregar <- function(r, ab = NULL, pesos = c("precisao", "iguais"), B = 9999L, sinal = TRUE, rotulo = "") {
  pesos <- match.arg(pesos)
  if (is.null(r) || !nrow(r)) return(data.table(rotulo = rotulo, eventos = 0L))
  y <- if (sinal) r$s * r$did else r$did
  w <- if (pesos == "precisao") 1 / (ab[1] + ab[2] * r$h) else rep(1, nrow(r))
  tau <- sum(w * y) / sum(w)
  cl <- r$cnpj; G <- uniqueN(cl)
  sc <- rowsum(w * (y - tau), cl)
  se <- sqrt(G / (G - 1) * sum(sc^2)) / sum(w)
  p <- 2 * pt(-abs(tau / se), G - 1)
  q <- qt(0.975, G - 1)
  b <- if (G >= 3 && B > 0) wcr(list(y = y, x = rep(1, length(y)), w = w, cl = cl), B = B) else NULL
  data.table(rotulo = rotulo, tau = tau, ep = se, p = p, ic_inf = tau - q * se, ic_sup = tau + q * se,
             p_wcr = if (is.null(b)) NA_real_ else b$p_wcr, ic_wcr_inf = if (is.null(b)) NA_real_ else b$ic_wcr_inf,
             ic_wcr_sup = if (is.null(b)) NA_real_ else b$ic_wcr_sup, eventos = nrow(r),
             eventos_in = sum(r$s == 1L), eventos_out = sum(r$s == -1L), cnpjs = G,
             g_efetivo = { sh <- as.vector(rowsum(w, cl)); sh <- sh / sum(sh); 1 / sum(sh^2) },
             pct = pct(tau))
}

# aleatorização: placebo no espaço (um controle sorteado por evento, nas datas reais)
aleatorizacao <- function(r, plc, ab, tau_obs, D = 5000L, pesos = "precisao", semente = SEMENTE) {
  set.seed(semente)
  sp <- split(plc, plc$k)
  ks <- as.character(r$k)
  taus <- vapply(seq_len(D), function(d) {
    num <- 0; den <- 0
    for (kk in ks) { z <- sp[[kk]]; j <- sample.int(nrow(z), 1L)
      w <- if (pesos == "precisao") 1 / (ab[1] + ab[2] * z$h[j]) else 1
      num <- num + w * z$s[j] * z$did_placebo[j]; den <- den + w }
    num / den
  }, numeric(1))
  list(p = (sum(abs(taus) >= abs(tau_obs)) + 1) / (D + 1), sd = sd(taus), taus = taus)
}

# F4: evento fictício 12 meses antes; mantém só unidades estáveis no modo de
# partida nas duas meias janelas fictícias, [m−18, m−13] e [m−12, m−7]
eventos_ficticios <- function(evm, MODO, defas = 12L, W = 6L) {
  evf <- copy(evm)[, ti := ti - defas][ti - W >= 1]
  ok <- mapply(function(u, t, s) {
    aP <- soma_jan(MODO$CA, t - W, t - 1)[u]; fP <- soma_jan(MODO$CAF, t - W, t - 1)[u]
    aQ <- soma_jan(MODO$CA, t, t + W - 1)[u]; fQ <- soma_jan(MODO$CAF, t, t + W - 1)[u]
    shP <- fP / (aP + fP); shQ <- fQ / (aQ + fQ)
    isTRUE(if (s == 1L) shP <= .10 & shQ <= .10 else shP >= .90 & shQ >= .90)
  }, evf$ui, evf$ti, evf$s)
  evf[ok]
}
