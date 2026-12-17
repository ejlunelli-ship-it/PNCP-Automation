# =============================================================================
# P6_duracao_aleatoria.R — VIABILIDADE de uma nova fonte de identificação
# (parecer, item 8.5): o encerramento aleatório da etapa aberta no modo
# Aberto-Fechado.
#
# Regra (Lei 14.133/2021 e IN SEGES 73/2022): no AF, a etapa aberta dura
# 15 minutos; depois, há um período de até 10 minutos, determinado
# aleatoriamente pelo sistema, ao fim do qual a recepção de lances se encerra.
# O componente aleatório U ∈ [0, 10] min é exógeno por construção. Se U fosse
# observado, a duração adicional da disputa aberta seria um tratamento
# "como se aleatório" dentro do AF (efeito da duração da etapa aberta sobre o
# preço e sobre a etapa fechada — não o efeito do modo).
#
# O banco não registra o instante de encerramento; só os horários dos lances
# (X1). Medida observada: L = (último lance − primeiro lance da etapa aberta)
# − 15 min, que é um limite inferior de U e só se aproxima dele quando há
# lances até o encerramento. Por isso esta análise é de VIABILIDADE:
#  1. distribuição da duração observada da etapa aberta no AF e no Aberto
#     (no Aberto, prorrogações de 2 min, sem componente aleatório);
#  2. nos itens AF "ativos até o fim" (≥ 10 lances nos 15 primeiros minutos e
#     ≥ 3 lances nos 2 minutos finais), L ∈ [0, 10] min deveria ser ~uniforme
#     (teste KS) e não deveria ser explicado por características anteriores ao
#     minuto 15 (balanço: regressão de L em nº de lances e licitantes até 15 min,
#     ln do estimado e desconto no minuto 15; F conjunto);
#  3. só se 2 for satisfatório, a relação dose–resposta é informativa:
#     Δ15 = 100·ln(melhor lance aberto final / melhor lance até 15 min) e o ganho
#     da etapa fechada em função de L (exploratório; cluster UASG).
# Nota: notas_metodologicas/P6_duracao_aleatoria.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R")
abrir_log("P6_duracao_aleatoria")
E <- "P6_duracao_aleatoria"
la <- ler_trab("lances_item_etapa")[dup == 1L]
pa <- ler_trab("parser", c("origem_banco", "uasg_pdf", "numero_compra_pdf", "item_pdf", "grupo_pdf", "modo_pdf", "valor_estimado",
                           "melhor_lance_modo_aberto", "melhor_lance_modo_fechado", "quantidade_licitantes", "status_extracao"))
pa[, chave := paste(origem_banco, uasg_pdf, numero_compra_pdf, item_pdf, fcoalesce(as.character(grupo_pdf), ""), sep = "|")]
pa <- unique(pa, by = "chave")
ab <- la[etapa == "aberta"]
fe <- la[etapa == "fechada", .(chave, n_lances_fechada = n_lances, melhor_fechada = melhor)]
d <- pa[ab, on = "chave", nomatch = 0]
d <- fe[d, on = "chave"]
d[, `:=`(dur_min = (t_ultimo - t_primeiro) / 60, uasg = uasg_pdf)]
d[, L_min := dur_min - 15]
salvar_csv(d[, .(itens = .N, mediana_dur = median(dur_min), p10 = quantile(dur_min, .1), p90 = quantile(dur_min, .9),
                 pct_15_a_25 = 100 * mean(dur_min >= 15 & dur_min <= 25), pct_acima_25 = 100 * mean(dur_min > 25)), by = modo_pdf], E, "1_duracao_por_modo")
hist_t <- d[dur_min >= 0 & dur_min <= 40, .N, by = .(modo_pdf, minuto = floor(dur_min))][order(modo_pdf, minuto)]
salvar_csv(hist_t, E, "1_histograma_duracao_minuto")

af <- d[modo_pdf == "Aberto/Fechado" & n_lances_15min >= 10 & n_lances_2min_finais >= 3 & !is.na(valor_estimado) & valor_estimado > 0 &
          !is.na(melhor_15min) & melhor_15min > 0 & !is.na(melhor) & melhor > 0]
af[, `:=`(desc15 = 100 * (1 - melhor_15min / valor_estimado), d15 = 100 * log(melhor / melhor_15min),
          ln_est = log(valor_estimado), ln_l15 = log(n_lances_15min), ln_lic = log(pmax(n_licitantes, 1)))]
af <- af[desc15 > -100 & desc15 < 99 & d15 <= 0 & d15 > -300]
dentro <- af[L_min >= 0 & L_min <= 10]
ks <- suppressWarnings(ks.test(dentro$L_min, "punif", 0, 10))
salvar_json(list(itens_af_ativos = nrow(af), pct_L_entre_0_e_10 = 100 * nrow(dentro) / nrow(af),
                 pct_L_negativo = 100 * mean(af$L_min < 0), pct_L_acima_10 = 100 * mean(af$L_min > 10),
                 ks_uniforme_D = unname(ks$statistic), ks_p = ks$p.value,
                 quantis_L = as.list(quantile(dentro$L_min, c(.1, .25, .5, .75, .9)))), E, "2_uniformidade_L")
bal <- feols(L_min ~ ln_l15 + ln_lic + ln_est + desc15, dentro, cluster = ~uasg, notes = FALSE, warn = FALSE)
wb <- wald(bal, print = FALSE)
salvar_csv(coef_tab(bal, rotulo = "balanço: L (min) ~ características até 15 min")[, `:=`(F_conjunto = wb$stat, p_F = wb$p, r2 = r2(bal, "r2"))],
           E, "2_balanco_L")
dentro[, ganho_fechada := fifelse(!is.na(melhor_fechada) & melhor_fechada > 0, 100 * (pmin(melhor, melhor_fechada) / melhor - 1), 0)]
dr <- rbind(
  coef_tab(feols(d15 ~ L_min + ln_l15 + ln_lic + ln_est + desc15, dentro, cluster = ~uasg, notes = FALSE, warn = FALSE), "L_min",
           "Δ após 15 min (lp) ~ L (min)"),
  coef_tab(feols(ganho_fechada ~ L_min + ln_l15 + ln_lic + ln_est + desc15, dentro, cluster = ~uasg, notes = FALSE, warn = FALSE), "L_min",
           "variação na etapa fechada (%) ~ L (min)"))
salvar_csv(dr, E, "3_dose_resposta_exploratoria")
fechar_log()
