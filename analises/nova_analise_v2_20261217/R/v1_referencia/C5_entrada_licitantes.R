# =============================================================================
# C5_entrada_licitantes.R — a troca de regime A ↔ AF muda a entrada de licitantes?
#
# Mesmo desenho do C1 (eventos detectados só pelo modo, W = 6, controles limpos
# da mesma esfera), com o desfecho y = média por compra de ln(licitantes),
# licitantes do parser 2.1.0 ligados ao item.
# Gate (fixado antes de olhar o efeito): a cobertura define a amostra — ≥ 2
# compras com licitantes em cada meia janela (tratada e controles); pesos de
# precisão recalculados nos placebos deste desfecho; o efeito mínimo detectável
# é reportado antes do efeito.
# Falsificações: F1 pré-tendência, F2 simetria, F4 placebo no tempo; placebo
# ln(nº de itens por compra). Secundário: ln(licitantes) na amostra do preço.
# Nota: notas_metodologicas/C5_entrada_licitantes.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R")
abrir_log("C5_entrada_licitantes")
E <- "C5_entrada_licitantes"
b <- readRDS(file.path(DIR_TRAB, "c1_base.rds"))
un <- b$un; cp <- b$cp; T <- b$T; T_out <- b$T_out
O <- function(y) { z <- cp[!is.na(ti) & ti >= 1 & ti <= T]; matrizes_desfecho(z, y, un$ui, T) }
Ol <- O("ln_lic")
ev <- b$ev_abe[ti - 6 >= 1 & ti + 5 <= T_out]
cob <- cp[!is.na(ti) & ti <= T_out, .(compras = .N, com_licitantes = sum(!is.na(ln_lic)), com_indice = sum(!is.na(e))),
          by = .(modo, ano = mes_abe %/% 12L)][order(modo, ano)]
salvar_csv(cob, E, "cobertura")

# gate: placebos → pesos e poder, antes do efeito
r <- did_eventos(ev, Ol, b$modo_abe, un, b$prox_abe, cmin = 2L, guardar_placebo = TRUE)
plc <- attr(r, "placebo")
ab <- pmax(unname(coef(lm(I(did_placebo^2) ~ h, plc))), c(1e-6, 0))
r[, k_orig := k]; r[, k := .I]; plc[, k := match(k, unique(k))]
pl <- aleatorizacao(r, plc, ab, 0, D = 2000L)
gate <- list(eventos = nrow(r), cnpjs = uniqueN(r$cnpj), a = ab[1], b = ab[2], ep_placebo = pl$sd,
             mde_80 = (qnorm(.975) + qnorm(.8)) * pl$sd,
             g_efetivo = { w <- 1 / (ab[1] + ab[2] * r$h); sh <- as.vector(rowsum(w, r$cnpj)); sh <- sh / sum(sh); 1 / sum(sh^2) })
salvar_json(gate, E, "gate_antes_do_efeito")

# efeito
p1 <- agregar(r, ab, rotulo = "τ_AF em ln(licitantes)")
ri <- aleatorizacao(r, plc, ab, p1$tau, D = 5000L)
p1[, p_aleatorizacao := ri$p]
evm <- ev[r$k_orig]
tin <- agregar(r[s == 1L], ab, sinal = FALSE, rotulo = "τ_in (A→AF)"); tout <- agregar(r[s == -1L], ab, sinal = FALSE, rotulo = "τ_out (AF→A)")
w0 <- 1 / (ab[1] + ab[2] * r$h)
sc <- ifelse(r$s == 1, w0 * (r$did - tin$tau) / sum(w0[r$s == 1]), w0 * (r$did - tout$tau) / sum(w0[r$s == -1]))
G <- uniqueN(r$cnpj); se2 <- sqrt(G / (G - 1) * sum(rowsum(sc, r$cnpj)^2))
F1 <- agregar(did_eventos(evm, Ol, b$modo_abe, un, b$prox_abe, rel_a = c(-3L, -1L), rel_b = c(-6L, -4L)), ab, rotulo = "F1 pré-tendência")
evf <- eventos_ficticios(evm, b$modo_abe)
F4 <- agregar(did_eventos(evf, Ol, b$modo_abe, un, b$prox_abe), ab, rotulo = "F4 placebo no tempo (−12 meses)")
PL <- agregar(did_eventos(evm, O("ln_itens"), b$modo_abe, un, b$prox_abe, O_am = Ol), ab, rotulo = "placebo ln(nº de itens)")
Oe <- O("e")
SEC <- agregar(did_eventos(ev, Ol, b$modo_abe, un, b$prox_abe, O_am = Oe), ab, rotulo = "ln(licitantes) na amostra do índice de preço")
tab <- rbindlist(list(p1, tin, tout, F1, F4, PL, SEC), fill = TRUE)
tab <- rbind(tab, data.table(rotulo = "F2 simetria τ_in + τ_out", tau = tin$tau + tout$tau, ep = se2,
                             p = 2 * pt(-abs((tin$tau + tout$tau) / se2), G - 1)), fill = TRUE)
salvar_csv(tab, E, "resultados")
fechar_log()
