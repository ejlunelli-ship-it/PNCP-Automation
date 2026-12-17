# =============================================================================
# C1a_base_eventos.R — base do estudo de eventos por UASG (C1, C4, C5)
#
# 1. Painel de modo UASG × mês de abertura (2022-11 a 2026-09), todas as compras
#    A/AF do Compras.gov.br.
# 2. Eventos de troca de regime detectados SÓ pelo modo (00_motor_eventos.R):
#    |Δ parcela AF| ≥ 0,5 entre [j−6, j−1] e [j, j+5], ≥ 5 compras de cada lado,
#    supressão de não máximos a 6 meses. Versão por publicação (antecipação).
# 3. Tabela por compra com os desfechos: índice e (principal), eR (estimado),
#    placebos (ln nº de itens, SRP, exclusiva ME/EPP, sigilo, índice de
#    quantidade, mix, parcela médica) e secundários (sucesso, fracassado,
#    deserto, prazo, desconto, fornecedor novo). Desfechos de preço só até
#    2026-03 (CATMAT censurado depois de 17/04/2026).
# Grava trabalho/c1_base.rds. Nenhuma estimação é feita aqui.
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R")
abrir_log("C1a_base_eventos")
E <- "C1_eventos_uasg"

M0 <- mes_num(as.IDate("2022-11-01")); M_MODO <- mes_num(as.IDate("2026-09-01"))
M_OUT <- mes_num(as.IDate("2026-03-01"))
T <- M_MODO - M0 + 1L; T_out <- M_OUT - M0 + 1L

co <- ler_trab("compras_base")[fonte == "dados_abertos" & modo %in% c("A", "AF") & !is.na(uasg6)]
un <- co[, .(esfera = names(which.max(table(esfera_c))), cnpj = names(which.max(table(cnpj))),
             regiao = names(which.max(table(fcoalesce(regiao, "?")))), compras = .N), by = uasg6]
un[, ui := .I]
co <- un[, .(uasg6, ui)][co, on = "uasg6"]

painel_modo <- function(mcol) {
  x <- co[!is.na(get(mcol)) & get(mcol) >= M0 & get(mcol) <= M_MODO, .(nA = sum(modo == "A"), nAF = sum(modo == "AF")),
          by = .(ui, ti = get(mcol) - M0 + 1L)]
  MA <- matrix(0, nrow(un), T); MAF <- matrix(0, nrow(un), T)
  MA[cbind(x$ui, x$ti)] <- x$nA; MAF[cbind(x$ui, x$ti)] <- x$nAF
  list(MA = MA, MAF = MAF, CA = acum(MA), CAF = acum(MAF))
}
prox_de <- function(ev) {
  P <- matrix(FALSE, nrow(un), T)
  for (r in seq_len(nrow(ev))) { a <- max(1, ev$ti[r] - 5); b <- min(T, ev$ti[r] + 5); P[ev$ui[r], a:b] <- TRUE }
  P
}
modo_abe <- painel_modo("mes_abe"); modo_pub <- painel_modo("mes_pub")
ev_abe <- detectar_eventos(modo_abe$MA, modo_abe$MAF)
ev_pub <- detectar_eventos(modo_pub$MA, modo_pub$MAF)
ev_abe <- un[, .(ui, cnpj, esfera, uasg6)][ev_abe, on = "ui"]
ev_pub <- un[, .(ui, cnpj, esfera, uasg6)][ev_pub, on = "ui"]
msg(sprintf("eventos (abertura): %d (A→AF %d, AF→A %d; estritos %d)", nrow(ev_abe), sum(ev_abe$s == 1), sum(ev_abe$s == -1), sum(ev_abe$estrito)))

# ---------------------------------------------------------------------------
# Tabela por compra com os desfechos
# ---------------------------------------------------------------------------
pr <- ler_trab("preco", c("numero_controle_pncp", "modo", "mes_abe", "mes_pub", "e", "e_bruto", "eR", "eq",
                          "nivel_mercado", "desconto", "produto", "catmat", "uf", "cod_fornecedor", "lnP", "trim_abe", "uasg6",
                          "sigilo", "srp", "beneficio", "classe"))
# competição esperada do item: nº de fornecedores distintos que venceram o mesmo
# CATMAT na mesma UF nos 4 trimestres anteriores, em OUTRAS UASGs (todos os modos)
vw <- unique(pr[!is.na(cod_fornecedor) & cod_fornecedor != "" & !is.na(uf) & !is.na(catmat),
                .(catmat, uf, trim_abe, cod_fornecedor, uasg6)])
vw <- rbindlist(lapply(1:4, function(k) vw[, .(catmat, uf, tq = trim_abe + k, cod_fornecedor, uasg6)]))
vw <- unique(vw)
# vw já é única em (catmat, uf, tq, fornecedor, uasg): contagens com .N (rápidas), sem uniqueN agrupado
tot_f <- unique(vw[, .(catmat, uf, tq, cod_fornecedor)])[, .(nf = .N), by = .(catmat, uf, tq)]
exc <- vw[, .(nu = .N, u1 = first(uasg6)), by = .(catmat, uf, tq, cod_fornecedor)][nu == 1L]
exc <- exc[, .(n_exc = .N), by = .(catmat, uf, tq, uasg6 = u1)]
rm(vw); gc(FALSE)
pr <- tot_f[pr, on = .(catmat, uf, tq = trim_abe)]
pr <- exc[pr, on = .(catmat, uf, tq, uasg6)]
pr[, comp_esp := log1p(pmax(fcoalesce(nf, 0L) - fcoalesce(n_exc, 0L), 0L))]
setnames(pr, "tq", "trim_abe")
pr[, c("nf", "n_exc") := NULL]
rm(tot_f, exc); gc(FALSE)
pr <- pr[modo %in% c("A", "AF")]
cp_e <- pr[!is.na(e), .(e = mean(e), n_e = .N, e_tr = mean(pmax(pmin(e_bruto, 300), -300)),
                        eR = mean(eR, na.rm = TRUE), eq = mean(eq, na.rm = TRUE), mix = mean(nivel_mercado),
                        comp_esp = mean(comp_esp), desconto = mean(desconto, na.rm = TRUE)), by = numero_controle_pncp]
cp_e[is.nan(eR), eR := NA_real_]; cp_e[is.nan(eq), eq := NA_real_]; cp_e[is.nan(desconto), desconto := NA_real_]
it <- ler_trab("itens_base", c("numero_controle_pncp", "modo", "uasg6", "material", "medico", "srp", "sigilo", "beneficio",
                               "homol", "fracassado", "deserto", "decidido", "d_abe", "d_res", "cod_fornecedor", "n_lic"))
it <- it[modo %in% c("A", "AF")]
# fornecedor novo: vencedor sem vitória (homologação) na mesma UASG nos 365 dias anteriores
vit <- unique(it[homol == TRUE & !is.na(cod_fornecedor) & cod_fornecedor != "" & !is.na(d_res),
                 .(uasg6, cod_fornecedor, numero_controle_pncp, d = d_res)])
setorder(vit, uasg6, cod_fornecedor, d)
vit[, d_ant := shift(d), by = .(uasg6, cod_fornecedor)]
vit[, novo := is.na(d_ant) | as.integer(d - d_ant) > 365]
nov <- vit[, .(fornecedor_novo = 100 * mean(novo)), by = numero_controle_pncp]
cp_i <- it[, .(ln_itens = log(.N), srp = 100 * srp[1], exclusiva = 100 * mean(beneficio == "exclusiva"),
               sigilo = 100 * mean(fcoalesce(sigilo, 0L)), medico = 100 * mean(medico & material),
               sucesso = fifelse(sum(decidido) > 0, 100 * sum(homol) / sum(decidido), NA_real_),
               fracassado = fifelse(sum(decidido) > 0, 100 * sum(fracassado) / sum(decidido), NA_real_),
               deserto = fifelse(sum(decidido) > 0, 100 * sum(deserto) / sum(decidido), NA_real_),
               prazo = { z <- as.integer(d_res[homol] - d_abe[homol]); z <- z[!is.na(z) & z >= 0]
                         if (length(z)) mean(log1p(z)) else NA_real_ },
               ln_lic = { z <- n_lic[!is.na(n_lic)]; if (length(z)) mean(log(z)) else NA_real_ }),
           by = numero_controle_pncp]
rm(it, vit); gc(FALSE)
cp <- co[, .(numero_controle_pncp, ui, uasg6, cnpj, modo, mes_abe, mes_pub)]
cp <- cp_e[cp, on = "numero_controle_pncp"]
cp <- cp_i[cp, on = "numero_controle_pncp"]
cp <- nov[cp, on = "numero_controle_pncp"]
cp[, `:=`(ti = mes_abe - M0 + 1L, ti_pub = mes_pub - M0 + 1L)]
# desfechos de preço e de processo só até 2026-03 (abertura)
cols_out <- c("e", "e_tr", "eR", "eq", "mix", "comp_esp", "desconto", "ln_itens", "srp", "exclusiva", "sigilo", "medico",
              "sucesso", "fracassado", "deserto", "prazo", "fornecedor_novo", "ln_lic")
cp[is.na(ti) | ti < 1 | ti > T_out, (cols_out) := NA]
# placebos e secundários exigem compra com índice (mesma população do desfecho principal)
salvar_csv(cp[!is.na(e), .(compras = .N), by = .(modo, ano = (mes_abe %/% 12L))][order(modo, ano)], E, "base_compras_com_indice")

base <- list(un = un, T = T, T_out = T_out, M0 = M0, modo_abe = modo_abe, modo_pub = modo_pub,
             ev_abe = ev_abe, ev_pub = ev_pub, prox_abe = prox_de(ev_abe), prox_pub = prox_de(ev_pub),
             cp = cp, cols_out = cols_out)
saveRDS(base, file.path(DIR_TRAB, "c1_base.rds"), compress = FALSE)
# itens com índice (para a ponderação por item e a composição)
saveRDS(pr[!is.na(e), .(numero_controle_pncp, produto, catmat, uf, e, eR, eq, lnP, trim_abe, cod_fornecedor, uasg6, comp_esp, nivel_mercado, sigilo, srp, beneficio, classe, modo, mes_abe)],
        file.path(DIR_TRAB, "c1_itens.rds"), compress = FALSE)
salvar_csv(ev_abe[, .(uasg6, cnpj, esfera, mes = mes_txt(ti + M0 - 1L), s, dif, af_pre, af_pos, estrito)], E, "eventos_detectados_abertura")
salvar_csv(ev_pub[, .(uasg6, cnpj, esfera, mes = mes_txt(ti + M0 - 1L), s, dif, af_pre, af_pos, estrito)], E, "eventos_detectados_publicacao")
fechar_log()
