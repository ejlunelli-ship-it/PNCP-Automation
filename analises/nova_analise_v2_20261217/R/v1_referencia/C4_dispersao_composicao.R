# =============================================================================
# C4_dispersao_composicao.R — robustez do estudo de eventos (exploratório)
#
# Mesmo desenho e mesmos eventos do C1 (W = 6, cmin = 2, controles limpos), com
# o desfecho recalculado em subconjuntos de itens:
# 1. Dispersão contemporânea: só itens em células produto × trimestre cujo DP de
#    ln P (todas as UASGs) ≤ p75 dos itens (corta o quarto mais disperso).
# 2. Dispersão pré-tratamento (histórica): DP de ln P do produto nos 4 trimestres
#    ANTERIORES ao do item ≤ p75; não usa o mesmo trimestre do desfecho.
# 3. Ponderação contínua: média por compra ponderada por 1/DP² da célula.
# 4. Medicamentos (classe 65xx) × demais materiais, e a diferença entre os dois
#    (bootstrap de pares por CNPJ, eventos comuns).
# 5. Composição: parcela de medicamentos e mix nos itens (placebos de composição
#    na troca), por sentido da troca.
# A amostra de cada variante é definida pelo próprio subconjunto (≥ 2 compras
# com o desfecho em cada meia janela); pesos de precisão do C1.
# Nota: notas_metodologicas/C4_dispersao_composicao.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R")
abrir_log("C4_dispersao_composicao")
E <- "C4_dispersao_composicao"
b <- readRDS(file.path(DIR_TRAB, "c1_base.rds")); pp <- readRDS(file.path(DIR_TRAB, "c1_principal.rds"))
un <- b$un; cp <- b$cp; T <- b$T; T_out <- b$T_out; AB <- pp$AB
ev <- b$ev_abe[ti - 6 >= 1 & ti + 5 <= T_out]
it <- readRDS(file.path(DIR_TRAB, "c1_itens.rds"))
it <- cp[, .(numero_controle_pncp, ui, ti)][it, on = "numero_controle_pncp"][!is.na(ti) & ti >= 1 & ti <= T]
# dispersão da célula (todas as UASGs, todos os modos) e histórica do produto
pr <- ler_trab("preco", c("produto", "trim_abe", "lnP"))
cel <- pr[, .(dp = sd(lnP), n = .N), by = .(produto, trim_abe)][n >= 5]
hist <- rbindlist(lapply(1:4, function(k) pr[, .(produto, tq = trim_abe + k, lnP)]))[, .(dp_hist = sd(lnP), nh = .N), by = .(produto, trim_abe = tq)][nh >= 5]
rm(pr); gc(FALSE)
it <- cel[it, on = .(produto, trim_abe)]
it <- hist[it, on = .(produto, trim_abe)]
q_c <- quantile(it$dp, .75, na.rm = TRUE); q_h <- quantile(it$dp_hist, .75, na.rm = TRUE)
salvar_json(list(p75_dp_contemporaneo = q_c, p75_dp_historico = q_h, itens = nrow(it),
                 com_dp = sum(!is.na(it$dp)), com_dp_hist = sum(!is.na(it$dp_hist))), E, "cortes")
it[, medicamento := classe %/% 100L == 65L]
para_compra <- function(z, peso = NULL) {
  if (is.null(peso)) z[, .(y = mean(e)), by = .(numero_controle_pncp, ui, ti)]
  else { z <- copy(z); z[, w_ := z[[peso]]]; z[, .(y = weighted.mean(e, w_)), by = .(numero_controle_pncp, ui, ti)] }
}
variante <- function(z, rot, peso = NULL, guardar = FALSE) {
  cz <- para_compra(z, peso)
  O <- matrizes_desfecho(cz, "y", un$ui, T)
  r <- did_eventos(ev, O, b$modo_abe, un, b$prox_abe)
  a <- agregar(r, AB, rotulo = rot)
  if (guardar) attr(a, "r") <- r
  a
}
res <- list()
res$todos <- variante(it, "todos os itens (= C1 principal)")
res$contemp <- variante(it[!is.na(dp) & dp <= q_c], "dispersão contemporânea ≤ p75")
res$hist <- variante(it[!is.na(dp_hist) & dp_hist <= q_h], "dispersão histórica (4 trimestres anteriores) ≤ p75")
it[, w_dp := fifelse(!is.na(dp) & dp > 0, 1 / dp^2, NA_real_)]
res$cont <- variante(it[!is.na(w_dp)], "ponderação contínua 1/DP² da célula", peso = "w_dp")
rm_ <- variante(it[medicamento == TRUE], "medicamentos (classe 65xx)", guardar = TRUE)
ro_ <- variante(it[medicamento == FALSE], "demais materiais", guardar = TRUE)
res$med <- rm_; res$out <- ro_
# diferença medicamentos − demais nos eventos comuns (bootstrap de pares por CNPJ)
r1 <- attr(rm_, "r"); r2 <- attr(ro_, "r")
cm <- merge(r1[, .(ui, ti, s, cnpj, h, d1 = did)], r2[, .(ui, ti, d2 = did)], by = c("ui", "ti"))
fdif <- function(z) { w <- 1 / (AB[1] + AB[2] * z$h); sum(w * z$s * (z$d1 - z$d2)) / sum(w) }
bb <- boot_cluster(cm, "cnpj", fdif, B = 1999L)
res$dif <- cbind(data.table(rotulo = "diferença medicamentos − demais (eventos comuns)", tau = fdif(cm), eventos = nrow(cm)),
                 as.data.table(t(ic_boot(fdif(cm), bb[, 1]))))
# composição: parcela de medicamentos e mix por sentido
itc <- it[, .(med = 100 * mean(medicamento), mix = mean(nivel_mercado)), by = .(numero_controle_pncp, ui, ti)]
for (v in c("med", "mix")) {
  O <- matrizes_desfecho(itc, v, un$ui, T)
  Oam <- matrizes_desfecho(para_compra(it), "y", un$ui, T)
  r <- did_eventos(ev, O, b$modo_abe, un, b$prox_abe, O_am = Oam)
  res[[paste0(v, "_in")]] <- agregar(r[s == 1L], AB, sinal = FALSE, rotulo = paste("composição", v, "na adoção (A→AF)"), B = 1999L)
  res[[paste0(v, "_out")]] <- agregar(r[s == -1L], AB, sinal = FALSE, rotulo = paste("composição", v, "no abandono (AF→A)"), B = 1999L)
}
salvar_csv(rbindlist(lapply(res, function(z) { attr(z, "r") <- NULL; z }), fill = TRUE), E, "resultados")
fechar_log()
