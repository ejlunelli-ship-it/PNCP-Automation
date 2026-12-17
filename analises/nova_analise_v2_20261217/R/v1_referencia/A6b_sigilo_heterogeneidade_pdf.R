# =============================================================================
# A6b_sigilo_heterogeneidade_pdf.R — blocos I (heterogeneidade) e K (PDFs do AF)
# do A6, em processo separado.
#
# Motivo: na execução completa de 16/12 os blocos A–H do A6 terminaram e foram
# gravados, mas a heterogeneidade com interações esgotou a memória de 8 GB
# (10,8 GB de memória privada, paginação). O bloco I passou a estimar o M3
# separadamente em cada subgrupo. O código de I e K é idêntico ao do fim de
# R/A6_sigilo.R, que roda tudo numa execução completa.
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_fatores.R")
abrir_log("A6b_sigilo_heterogeneidade_pdf")
E <- "A6_sigilo"
it <- carregar_fator()
pr <- preparar_preco(it)
it <- it[modo == "AF"]; gc(FALSE)
# I. heterogeneidade (M3 por subgrupo)
pr[, terc_q := cut(frank(quantidade) / .N, c(0, 1/3, 2/3, 1), labels = FALSE, include.lowest = TRUE), by = produto]
# heterogeneidade: M3 estimado SEPARADAMENTE em cada subgrupo (a versão com interações
# esgotava a memória de 8 GB em 3 milhões de itens)
I <- rbindlist(lapply(c("modo", "esfera_c", "terc_q", "ano_pub"), function(h) rbindlist(lapply(c("D1", "D2"), function(y) {
  x <- pr[!is.na(get(y)) & !is.na(ln_vtot)]
  rbindlist(lapply(sort(unique(x[[h]])), function(lv) {
    xx <- x[get(h) == lv]
    if (nrow(xx) < 1000) return(NULL)
    m <- tryCatch(feols(as.formula(paste(y, "~ sigilo + lnq + srp + ln_vtot | produto^ano_pub + uf^mes_pub + uasg6 + modo + ben")),
                        xx, cluster = ~cnpj, notes = FALSE, warn = FALSE), error = function(e) NULL)
    if (is.null(m)) return(NULL)
    coef_tab(m, "sigilo", paste("M3 no subgrupo", h, "=", lv))[, `:=`(desfecho = y, grupo = h, nivel = as.character(lv))]
  }))
}))), fill = TRUE)
salvar_csv(I, E, "I_heterogeneidade")
# K. PDFs (Aberto-Fechado): nº de fornecedores e ganho da etapa fechada
pa <- ler_trab("parser_base", c("numero_controle_pncp", "numero_item", "modo_pdf", "status_extracao", "n_lic",
                                "valor_estimado", "melhor_lance_modo_aberto", "melhor_lance_modo_fechado"))
pa <- pa[modo_pdf == "Aberto/Fechado" & status_extracao == "OK" & !is.na(numero_controle_pncp)]
pa[, ganho := fifelse(valor_estimado > 0 & melhor_lance_modo_aberto > 0,
                      100 * (melhor_lance_modo_aberto - pmin(melhor_lance_modo_aberto, fcoalesce(as.numeric(melhor_lance_modo_fechado), Inf))) / valor_estimado,
                      NA_real_)]
# mesmo filtro de plausibilidade do D3: descontos da aberta e após a fechada em [−100, 99]
pa[, `:=`(d1_ = 100 * (1 - melhor_lance_modo_aberto / valor_estimado),
          dap_ = 100 * (1 - pmin(melhor_lance_modo_aberto, fcoalesce(as.numeric(melhor_lance_modo_fechado), Inf)) / valor_estimado))]
pa[!(d1_ >= -100 & d1_ <= 99 & dap_ >= -100 & dap_ <= 99), ganho := NA_real_]
pk <- pa[, .(numero_controle_pncp, numero_item, n_forn = n_lic, ganho)][it[modo == "AF"], on = .(numero_controle_pncp, numero_item), nomatch = 0]
pk[, ln_forn := log(n_forn)]
K <- rbind(escada(pk, "ln_forn", "sigilo", c("lnq", "srp", "ben"), rot = "ln nº de fornecedores (AF)")[modelo %in% c("M3", "M4")],
           escada(pk, "ganho", "sigilo", c("lnq", "srp", "ben"), rot = "ganho da etapa fechada (AF, p.p.)")[modelo %in% c("M3", "M4")], fill = TRUE)
salvar_csv(K, E, "K_pdf_af")
fechar_log()
