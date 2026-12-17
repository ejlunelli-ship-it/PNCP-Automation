# =============================================================================
# D2_desfecho_modos.R — fracasso, deserção e homologação por modo (A, AF, FA)
#
# Amostra: Compras.gov.br (dados_abertos), Pregão Eletrônico, modos A/AF/FA,
# registro principal, publicação 2023-01 a 2026-06 (meses posteriores ainda em
# apuração). Itens decididos (Homologado, Fracassado, Deserto); compras com ao
# menos um item decidido.
# Desfechos (0/100, em p.p.): fracassado, deserto, nao_homologado (itens);
# compra_sem_hom, compra_toda_hom (compras).
# Especificações: E1 bruta; E2 mês×natureza + controles; E3 (principal) E2 +
# UASG; E4 UASG×CATMAT×ano + mês×natureza (só itens com CATMAT).
# Inferência: itens em duas vias (CNPJ, CATMAT; sem CATMAT → grupo da compra);
# compras por CNPJ. Holm: E3 × 5 desfechos × 2 contrastes = 10 testes.
# Nota: notas_metodologicas/D2_desfecho_modos.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R")
abrir_log("D2_desfecho_modos")
E <- "D2_desfecho_modos"

it <- ler_trab("itens_base", c("numero_controle_pncp", "numero_item", "modo", "uasg6", "cnpj", "mes_pub", "ano_pub",
                               "material", "catmat", "srp", "sigilo", "beneficio", "R", "quantidade",
                               "decidido", "homol", "fracassado", "deserto", "n_itens_compra",
                               "situacao_item", "menor_preco"))
it[, maior_desconto := as.integer(!menor_preco)]
it <- it[modo %in% c("A", "AF", "FA") & !is.na(mes_pub) &
         mes_pub >= mes_num(as.IDate("2023-01-01")) & mes_pub <= mes_num(as.IDate("2026-06-01"))]
salvar_csv(it[, .N, by = .(modo, situacao_item)][order(modo, -N)], E, "situacao_por_modo_todos")
it <- it[decidido == TRUE & !is.na(uasg6) & !is.na(cnpj)]
it[, modo := factor(modo, levels = c("A", "AF", "FA"))]
it[, `:=`(fracassado = 100 * fracassado, deserto = 100 * deserto, nao_homologado = 100 * (!homol))]
it[, valor_est := fifelse(!is.na(R) & quantidade > 0, R * quantidade, NA_real_)]
it[, `:=`(lnv = fifelse(!is.na(valor_est), log(valor_est), 0), v_ausente = as.integer(is.na(valor_est)))]
it[, lnn := log(pmax(n_itens_compra, 1L))]
it[, `:=`(exclusiva = as.integer(beneficio == "exclusiva"), cota = as.integer(beneficio == "cota"))]
it[, sigilo := fcoalesce(sigilo, 0L)]
it[, nat := fifelse(material, "M", "S")]
it[, cl_cat := fifelse(!is.na(catmat), paste0("C", catmat), paste0("P", numero_controle_pncp))]
msg("itens decididos: ", nrow(it))

desc <- it[, .(itens = .N, fracassado = mean(fracassado), deserto = mean(deserto), nao_homologado = mean(nao_homologado),
               compras = uniqueN(numero_controle_pncp), uasgs = uniqueN(uasg6), cnpjs = uniqueN(cnpj)), by = modo]
salvar_csv(desc[order(modo)], E, "descritivas_itens")

ctrl_i <- "srp + sigilo + maior_desconto + exclusiva + cota + lnv + v_ausente + lnn"
fe_i <- list(E1 = NULL, E2 = "mes_pub^nat", E3 = "mes_pub^nat + uasg6", E4 = "uasg6^catmat^ano_pub + mes_pub^nat")
res <- list()
for (y in c("fracassado", "deserto", "nao_homologado")) for (e in names(fe_i)) {
  d <- if (e == "E4") it[!is.na(catmat)] else it
  f <- if (e == "E1") as.formula(paste(y, "~ modo")) else
    as.formula(paste(y, "~ modo +", ctrl_i, "|", fe_i[[e]]))
  m <- feols(f, d, cluster = ~cnpj + cl_cat, fixef.rm = "singletons", warn = FALSE, notes = FALSE)
  res[[length(res) + 1]] <- coef_tab(m, c("modoAF", "modoFA"), paste("item", y, e))
  msg("item ", y, " ", e, " n=", nobs(m))
}

# compras: agregados dos itens decididos
cp <- it[, .(n_dec = .N, n_hom = sum(nao_homologado == 0), p_mat = mean(nat == "M"), p_sig = mean(sigilo),
             p_exc = mean(exclusiva), v_tot = sum(valor_est, na.rm = TRUE), srp = srp[1],
             modo = modo[1], uasg6 = uasg6[1], cnpj = cnpj[1], mes_pub = mes_pub[1]), by = numero_controle_pncp]
cp[, `:=`(compra_sem_hom = 100 * (n_hom == 0), compra_toda_hom = 100 * (n_hom == n_dec),
          lnv = fifelse(v_tot > 0, log(v_tot), 0), v_ausente = as.integer(v_tot <= 0), lnn = log(n_dec))]
salvar_csv(cp[, .(compras = .N, compra_sem_hom = mean(compra_sem_hom), compra_toda_hom = mean(compra_toda_hom)), by = modo][order(modo)],
           E, "descritivas_compras")
ctrl_c <- "srp + lnv + v_ausente + lnn + p_mat + p_sig + p_exc"
fe_c <- list(E1 = NULL, E2 = "mes_pub", E3 = "mes_pub + uasg6")
for (y in c("compra_sem_hom", "compra_toda_hom")) for (e in names(fe_c)) {
  f <- if (e == "E1") as.formula(paste(y, "~ modo")) else as.formula(paste(y, "~ modo +", ctrl_c, "|", fe_c[[e]]))
  m <- feols(f, cp, cluster = ~cnpj, fixef.rm = "singletons", warn = FALSE, notes = FALSE)
  res[[length(res) + 1]] <- coef_tab(m, c("modoAF", "modoFA"), paste("compra", y, e))
}
res <- rbindlist(res)
res[, c("nivel", "desfecho", "espec") := tstrsplit(modelo, " ")]
res[, contraste := sub("modo", "", termo)]
fam <- res[espec == "E3"][, p_holm := holm(p)]
res <- fam[, .(modelo, termo, p_holm)][res, on = .(modelo, termo)]
salvar_csv(res[, .(nivel, desfecho, espec, contraste, beta, ep, ic_inf, ic_sup, p, p_holm, n)], E, "modelos_E1_E4")
fechar_log()
