# =============================================================================
# A7_licitantes.R — número de licitantes × resultado do pregão (associação)
#
# O nº de licitantes não é atribuído pelo órgão: resulta do preço esperado, do
# objeto e da divulgação (simultaneidade). Tudo é associação condicional (dose-
# resposta), nunca efeito causal da competição; não há IV nem estudo de eventos.
# Licitantes: parser 2.1.0 (status OK), ligado ao item do PNCP.
# Tratamento contínuo (principal): ln_lic = ln(licitantes); β = variação em
# 100·ln P por 1 log-ponto de licitantes. Binário (CEM, IPW, Oster, brutas):
# alta = 1[licitantes ≥ mediana], com a mediana medida nos itens de preço com
# licitantes ANTES de olhar o preço (registrada em resultados).
# Controles pré-determinados: sigilo, modo, SRP, benefício, ln q, ln valor
# estimado da compra (este só nos desfechos que não dependem do estimado).
# Desfechos: D1, D2, D3, D5 e o placebo V1 (o estimado é fixado antes da disputa:
# associação de V1 com licitantes dentro de UASG × produto indica seleção).
# Família principal (Holm): D1 e D2 em M3 e M4 com ln_lic (4 testes).
# Bloco K: ganho da etapa fechada no AF × licitantes.
# Nota: notas_metodologicas/A7_licitantes.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_fatores.R")
abrir_log("A7_licitantes")
E <- "A7_licitantes"
it <- carregar_fator()
pr <- preparar_preco(it)
cob <- pr[, .(itens = .N, com_licitantes = sum(!is.na(ln_lic))), by = .(modo, ano_pub)][order(modo, ano_pub)]
salvar_csv(cob, E, "cobertura_licitantes")
pr <- pr[!is.na(ln_lic)]
corte <- median(exp(pr$ln_lic))
salvar_json(list(mediana_licitantes = corte, itens = nrow(pr), definida_antes_do_preco = TRUE), E, "corte_binario")
pr[, alta := as.integer(exp(ln_lic) >= corte)]
CTRL <- c("sigilo", "lnq", "modo", "srp", "ben")

salvar_csv(pr[, .(itens = .N, D1 = mean(D1, na.rm = TRUE), D2 = mean(D2, na.rm = TRUE), V1 = mean(V1, na.rm = TRUE)),
              by = .(faixa = cut(exp(ln_lic), c(0, 1, 2, 5, 10, Inf)))][order(faixa)], E, "A_por_faixa")
salvar_csv(rbindlist(lapply(c("D1", "D2", "V1"), function(y) brutas(pr, y, "alta"))), E, "B_testes_brutos")
C <- rbindlist(list(
  escada(pr, "D1", "ln_lic", CTRL, B = 9999L, com_vtot = FALSE),
  escada(pr, "D2", "ln_lic", CTRL, B = 9999L),
  escada(pr, "D3", "ln_lic", CTRL),
  escada(pr, "D5", "ln_lic", CTRL, com_vtot = FALSE),
  escada(pr, "V1", "ln_lic", CTRL, com_vtot = FALSE)), fill = TRUE)
fam <- C[modelo %in% c("M3", "M4") & desfecho %in% c("D1", "D2")][, `:=`(p_holm = holm(p), p_holm_wcr = holm(p_wcr))]
C <- fam[, .(modelo, desfecho, p_holm, p_holm_wcr)][C, on = .(modelo, desfecho)]
C[, efeito_dobrar_pct := pct(beta * log(2))]
salvar_csv(C, E, "C_escada")
salvar_csv(rbindlist(lapply(c("D1", "D2", "V1"), function(y) cem(pr, y, "alta"))), E, "D_cem")
salvar_csv(rbindlist(lapply(c("D1", "D2", "V1"), function(y) ipw_aipw(pr, y, "alta"))), E, "E_ipw_aipw")
salvar_csv(rbindlist(lapply(c("D1", "D2", "V1"), function(y) oster(pr, y, "ln_lic", CTRL))), E, "F_oster")
pr[, terc_q := cut(frank(quantidade) / .N, c(0, 1/3, 2/3, 1), labels = FALSE, include.lowest = TRUE), by = produto]
# heterogeneidade: M3 estimado SEPARADAMENTE em cada subgrupo (a versão com interações
# esgotava a memória de 8 GB em 3 milhões de itens)
I <- rbindlist(lapply(c("modo", "esfera_c", "terc_q", "ano_pub"), function(h) rbindlist(lapply(c("D1", "D2"), function(y) {
  x <- pr[!is.na(get(y)) & !is.na(ln_vtot)]
  rbindlist(lapply(sort(unique(x[[h]])), function(lv) {
    xx <- x[get(h) == lv]
    if (nrow(xx) < 1000) return(NULL)
    m <- tryCatch(feols(as.formula(paste(y, "~ ln_lic + sigilo + lnq + srp + ln_vtot | produto^ano_pub + uf^mes_pub + uasg6 + modo + ben")),
                        xx, cluster = ~cnpj, notes = FALSE, warn = FALSE), error = function(e) NULL)
    if (is.null(m)) return(NULL)
    coef_tab(m, "ln_lic", paste("M3 no subgrupo", h, "=", lv))[, `:=`(desfecho = y, grupo = h, nivel = as.character(lv))]
  }))
}))), fill = TRUE)
salvar_csv(I, E, "I_heterogeneidade")
# K. ganho da etapa fechada no AF × licitantes
pa <- ler_trab("parser_base", c("numero_controle_pncp", "numero_item", "modo_pdf", "status_extracao",
                                "valor_estimado", "melhor_lance_modo_aberto", "melhor_lance_modo_fechado"))
pa <- pa[modo_pdf == "Aberto/Fechado" & status_extracao == "OK" & !is.na(numero_controle_pncp)]
pa[, ganho := fifelse(valor_estimado > 0 & melhor_lance_modo_aberto > 0,
                      100 * (melhor_lance_modo_aberto - pmin(melhor_lance_modo_aberto, fcoalesce(as.numeric(melhor_lance_modo_fechado), Inf))) / valor_estimado,
                      NA_real_)]
# mesmo filtro de plausibilidade do D3: descontos da aberta e após a fechada em [−100, 99]
pa[, `:=`(d1_ = 100 * (1 - melhor_lance_modo_aberto / valor_estimado),
          dap_ = 100 * (1 - pmin(melhor_lance_modo_aberto, fcoalesce(as.numeric(melhor_lance_modo_fechado), Inf)) / valor_estimado))]
pa[!(d1_ >= -100 & d1_ <= 99 & dap_ >= -100 & dap_ <= 99), ganho := NA_real_]
pk <- pa[, .(numero_controle_pncp, numero_item, ganho)][it[modo == "AF" & !is.na(ln_lic)], on = .(numero_controle_pncp, numero_item), nomatch = 0]
K <- escada(pk, "ganho", "ln_lic", c("sigilo", "lnq", "srp", "ben"), rot = "ganho da etapa fechada (AF, p.p.)")
salvar_csv(K, E, "K_ganho_fechada_af")
fechar_log()
