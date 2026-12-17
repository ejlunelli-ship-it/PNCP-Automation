# =============================================================================
# AK_pdf_af.R — bloco K de A6 (sigilo) e A7 (licitantes), refeito em separado
#
# Na primeira execução, o ganho da etapa fechada no bloco K não tinha o filtro de
# plausibilidade do D3 (descontos da aberta e após a fechada em [−100, 99]) e
# estimados em unidade errada geraram ganhos de milhares de p.p. O filtro foi
# incluído em R/A6_sigilo.R e R/A7_licitantes.R (que o aplicam numa reexecução
# completa); este script refaz só o bloco K, sem refazer as referências
# leave-out (o bloco K não as usa). Grava resultados/A6_sigilo/K_pdf_af.csv e
# resultados/A7_licitantes/K_ganho_fechada_af.csv.
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_fatores.R")
abrir_log("AK_pdf_af")
it <- carregar_fator()
it <- it[modo == "AF"]
pa <- ler_trab("parser_base", c("numero_controle_pncp", "numero_item", "modo_pdf", "status_extracao", "n_lic",
                                "valor_estimado", "melhor_lance_modo_aberto", "melhor_lance_modo_fechado"))
pa <- pa[modo_pdf == "Aberto/Fechado" & status_extracao == "OK" & !is.na(numero_controle_pncp)]
pa[, ganho := fifelse(valor_estimado > 0 & melhor_lance_modo_aberto > 0,
                      100 * (melhor_lance_modo_aberto - pmin(melhor_lance_modo_aberto, fcoalesce(as.numeric(melhor_lance_modo_fechado), Inf))) / valor_estimado,
                      NA_real_)]
pa[, `:=`(d1_ = 100 * (1 - melhor_lance_modo_aberto / valor_estimado),
          dap_ = 100 * (1 - pmin(melhor_lance_modo_aberto, fcoalesce(as.numeric(melhor_lance_modo_fechado), Inf)) / valor_estimado))]
pa[!(d1_ >= -100 & d1_ <= 99 & dap_ >= -100 & dap_ <= 99), ganho := NA_real_]
msg("itens AF com ganho plausível: ", pa[!is.na(ganho), .N])
# A6: sigilo
pk <- pa[, .(numero_controle_pncp, numero_item, n_forn = n_lic, ganho)][it, on = .(numero_controle_pncp, numero_item), nomatch = 0]
pk[, ln_forn := log(n_forn)]
K <- rbind(escada(pk, "ln_forn", "sigilo", c("lnq", "srp", "ben"), rot = "ln nº de fornecedores (AF)")[modelo %in% c("M3", "M4")],
           escada(pk, "ganho", "sigilo", c("lnq", "srp", "ben"), rot = "ganho da etapa fechada (AF, p.p.)")[modelo %in% c("M3", "M4")], fill = TRUE)
salvar_csv(K, "A6_sigilo", "K_pdf_af")
# A7: licitantes
pk2 <- pa[, .(numero_controle_pncp, numero_item, ganho)][it[!is.na(ln_lic)], on = .(numero_controle_pncp, numero_item), nomatch = 0]
K2 <- escada(pk2, "ganho", "ln_lic", c("sigilo", "lnq", "srp", "ben"), rot = "ganho da etapa fechada (AF, p.p.)")
salvar_csv(K2, "A7_licitantes", "K_ganho_fechada_af")
fechar_log()
