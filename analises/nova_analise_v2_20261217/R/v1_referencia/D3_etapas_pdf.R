# =============================================================================
# D3_etapas_pdf.R — desconto por etapa nos PDFs (Aberto-Fechado e Fechado-Aberto)
#
# Fonte: tabela extracao_parser do pncp_v3.db (parser 2.1.0), via trabalho/parser_base.fst.
# Para cada modo, 1ª e 2ª etapa:
#   AF: 1ª = aberta (melhor lance aberto), 2ª = fechada; FA: 1ª = fechada, 2ª = aberta.
# Duas medidas principais, sempre juntas:
#   TODOS: melhor lance de cada etapa como registrado na disputa;
#   VÁLIDOS: sem desclassificados, recusados e inabilitados (colunas *_validos).
# desconto_k = 100·(1 − valor_k / estimado); após a 2ª etapa = mín(1ª, 2ª);
# ganho da 2ª etapa = d_apos − d_1; final = valor negociado (ou lance aceito);
# decomposição: final = d_1 + ganho + ajuste pós-disputa.
# Amostra: status OK, Menor preço, estimado > 0, 1ª etapa > 0, descontos (1ª,
# após, final) em [−100, 99].
# Regressão: Δ = 100·[ln(após) − ln(1ª)] (= painel empilhado com efeito fixo de
# item) sobre constante e covariáveis centradas; EP agrupado por UASG.
# IC das médias: bootstrap por compra (B = 2.000).
# Nota: notas_metodologicas/D3_etapas_pdf.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R")
abrir_log("D3_etapas_pdf")
E <- "D3_etapas_pdf"

pa <- ler_trab("parser_base")
if (existe_trab("parser_extra")) pa <- ler_trab("parser_extra")[pa, on = "parser_rowid"]
salvar_csv(pa[, .N, by = .(origem_banco, modo_pdf, status_extracao)][order(origem_banco, modo_pdf, -N)], E, "parser_modo_status")
# ligação com o PNCP para quantidade, sigilo, natureza, data e esfera
ib <- ler_trab("itens_base", c("numero_controle_pncp", "numero_item", "quantidade", "sigilo", "material", "mes_abe",
                               "ano_abe", "esfera_c", "regiao", "srp", "uasg6", "cnpj", "catmat", "R", "P", "modo"))
pa <- ib[pa, on = .(numero_controle_pncp, numero_item)]
rm(ib); gc(FALSE)
pa[, compra_id := fifelse(!is.na(numero_controle_pncp), numero_controle_pncp, paste(uasg_pdf, numero_compra_pdf))]
pa[, uasg_cl := fifelse(!is.na(uasg6), uasg6, sprintf("%06d", suppressWarnings(as.integer(uasg_pdf))))]
# mês: abertura da compra no PNCP; sem associação (≈ 2,6% dos itens) o mês fica ausente
# (a coluna `pasta` do banco vale sempre "relatorios" e não identifica o mês)
pa[, mes := mes_abe]
pa[, ano := mes %/% 12L]

MODOS <- list(
  AF = list(rot = "Aberto/Fechado", c1 = "melhor_lance_modo_aberto", c2 = "melhor_lance_modo_fechado",
            c1v = "melhor_lance_modo_aberto_validos", c2v = "melhor_lance_modo_fechado_validos",
            e1 = "aberta", e2 = "fechada"),
  FA = list(rot = "Fechado/Aberto", c1 = "melhor_lance_modo_fechado", c2 = "melhor_lance_modo_aberto",
            c1v = "melhor_lance_modo_fechado_validos", c2v = "melhor_lance_modo_aberto_validos",
            e1 = "fechada", e2 = "aberta"))

boot_media <- function(x, g, B = 2000L) {          # IC95 da média por bootstrap de compra
  ok <- is.finite(x); x <- x[ok]; g <- g[ok]
  s <- rowsum(x, g); n <- rowsum(rep(1, length(x)), g); G <- length(s)
  set.seed(SEMENTE)
  bs <- replicate(B, { k <- sample.int(G, G, TRUE); sum(s[k]) / sum(n[k]) })
  c(media = mean(x), ic_inf = quantile(bs, .025, names = FALSE), ic_sup = quantile(bs, .975, names = FALSE), n = length(x))
}

todos_res <- list()
for (mk in names(MODOS)) {
  e <- MODOS[[mk]]
  d <- pa[modo_pdf == e$rot & status_extracao == "OK" &
          grepl("menor pre", criterio_julgamento_item, ignore.case = TRUE)]
  fun <- list(itens_do_modo_ok_menor_preco = nrow(d))
  d[, Rp := fifelse(valor_estimado > 0, as.numeric(valor_estimado), NA_real_)]
  d <- d[!is.na(Rp)]; fun$estimado_positivo <- nrow(d)
  for (med in c("todos", "validos")) {
    v1 <- if (med == "todos") e$c1 else e$c1v
    v2 <- if (med == "todos") e$c2 else e$c2v
    x <- copy(d)
    x[, `:=`(L1 = as.numeric(get(v1)), L2 = as.numeric(get(v2)))]
    x <- x[L1 > 0]
    x[, apos := pmin(L1, fifelse(L2 > 0, L2, Inf), na.rm = TRUE)]
    # final = valor negociado; na falta, o lance aceito (fcoalesce: fifelse com condição NA devolveria NA)
    x[, fin := fcoalesce(fifelse(valor_negociado_aceito > 0, as.numeric(valor_negociado_aceito), NA_real_),
                         fifelse(lance_aceito > 0, as.numeric(lance_aceito), NA_real_))]
    x[, `:=`(d1 = 100 * (1 - L1 / Rp), d_apos = 100 * (1 - apos / Rp), d_fin = 100 * (1 - fin / Rp))]
    x <- x[d1 >= -100 & d1 <= 99 & d_apos >= -100 & d_apos <= 99 & (is.na(d_fin) | (d_fin >= -100 & d_fin <= 99))]
    x[, `:=`(ganho = d_apos - d1, pos = d_fin - d_apos, tem2 = L2 > 0 & !is.na(L2), melhora = apos < L1 - 1e-9)]
    x[, dlog := 100 * (log(apos) - log(L1))]
    fun[[paste0("amostra_", med)]] <- nrow(x)
    # médias com IC por bootstrap de compra
    med_tab <- rbindlist(lapply(c("d1", "d_apos", "d_fin", "ganho", "pos", "dlog"), function(v)
      as.data.table(as.list(boot_media(x[[v]], x$compra_id)))[, variavel := v]))
    med_tab[, `:=`(modo = mk, medida = med, etapa1 = e$e1, etapa2 = e$e2)]
    # proporções e testes pareados
    tt <- t.test(x$ganho); wl <- suppressWarnings(wilcox.test(x$ganho, mu = 0))
    prop <- data.table(modo = mk, medida = med, itens = nrow(x), compras = uniqueN(x$compra_id),
                       uasgs = uniqueN(x$uasg_cl), com_lance_2a_etapa = mean(x$tem2),
                       segunda_melhora = mean(x$melhora), segunda_acima_da_primeira = mean(x$tem2 & x$L2 > x$L1),
                       t_ganho = unname(tt$statistic), p_t = tt$p.value, p_wilcoxon = wl$p.value)
    # regressão em primeira diferença (efeito fixo de item), EP por UASG
    x[, `:=`(ln_lic = log(pmax(n_lic, 1)), ln_vt = log(pmax(Rp * fcoalesce(quantidade, 1), 1e-6)))]
    x[, `:=`(ln_lic_c = ln_lic - mean(ln_lic, na.rm = TRUE), ln_vt_c = ln_vt - mean(ln_vt, na.rm = TRUE),
             t_c = (mes - mean(mes, na.rm = TRUE)) / 12)]
    x[, `:=`(sig_c = sigilo - mean(sigilo, na.rm = TRUE), serv_c = (!material) - mean(!material, na.rm = TRUE))]
    regs <- list(
      R0 = feols(dlog ~ 1, x, cluster = ~uasg_cl),
      R1 = feols(dlog ~ ln_lic_c + ln_vt_c + t_c, x, cluster = ~uasg_cl),
      R2 = feols(dlog ~ ln_lic_c + ln_vt_c + t_c + sig_c + serv_c, x, cluster = ~uasg_cl))
    reg_tab <- rbindlist(lapply(names(regs), function(r) coef_tab(regs[[r]], NULL, r)))[, `:=`(modo = mk, medida = med)]
    # heterogeneidade (médias do ganho por grupo)
    x[, `:=`(faixa_lic = cut(n_lic, c(0, 1, 2, 5, 10, 20, Inf), right = TRUE),
             faixa_valor = cut(ln_vt, quantile(ln_vt, 0:5 / 5, na.rm = TRUE), include.lowest = TRUE))]
    het <- rbindlist(lapply(c("ano", "faixa_lic", "sigilo", "material", "esfera_c", "regiao", "srp", "faixa_valor"), function(g)
      x[, .(variavel = g, itens = .N, d1 = mean(d1), ganho = mean(ganho), d_fin = mean(d_fin, na.rm = TRUE),
            melhora = mean(melhora)), by = .(grupo = as.character(get(g)))]))[, `:=`(modo = mk, medida = med)]
    # testes de diferença de médias do ganho entre grupos (CR1 por UASG)
    tg <- rbindlist(lapply(c("sigilo", "material", "srp"), function(g) {
      xx <- x[!is.na(get(g))]
      m <- feols(as.formula(paste("ganho ~", g, "+ ln_lic_c")), xx, cluster = ~uasg_cl)
      coef_tab(m, g, g)
    }))[, `:=`(modo = mk, medida = med)]
    # série mensal
    serie <- x[, .(itens = .N, d1 = mean(d1), d_apos = mean(d_apos), d_fin = mean(d_fin, na.rm = TRUE),
                   ganho = mean(ganho), melhora = mean(melhora)), by = .(mes = mes_txt(mes))][order(mes)][, `:=`(modo = mk, medida = med)]
    # economia em R$: (1ª − após) × quantidade, nos itens ligados ao PNCP com quantidade
    eco <- x[!is.na(quantidade) & quantidade > 0, .(itens = .N,
             economia_segunda_etapa = sum((L1 - apos) * quantidade),
             valor_estimado = sum(Rp * quantidade), valor_apos = sum(apos * quantidade),
             top1pct_participacao = { z <- sort((L1 - apos) * quantidade, decreasing = TRUE); sum(head(z, ceiling(length(z) / 100))) / sum(z) }),
             by = .(ano)][order(ano)][, `:=`(modo = mk, medida = med, versao = "bruta (quantidade do PNCP)")]
    # versão consistente: estimado × quantidade do PNCP a ±10% do valor estimado total do próprio PDF
    if ("valor_estimado_total" %in% names(x)) {
      eco2 <- x[!is.na(quantidade) & quantidade > 0 & valor_estimado_total > 0 &
                abs(log(Rp * quantidade / as.numeric(valor_estimado_total))) < log(1.1),
                .(itens = .N, economia_segunda_etapa = sum((L1 - apos) * quantidade),
                  valor_estimado = sum(Rp * quantidade), valor_apos = sum(apos * quantidade),
                  top1pct_participacao = { z <- sort((L1 - apos) * quantidade, decreasing = TRUE); sum(head(z, ceiling(length(z) / 100))) / sum(z) }),
                by = .(ano)][order(ano)][, `:=`(modo = mk, medida = med, versao = "consistente com o valor total do PDF (±10%)")]
      eco <- rbind(eco, eco2)
    }
    # marcas do parser (sensibilidades no AF)
    if (mk == "AF") {
      x[, `:=`(marca_A = lider_aberto_lance_fechado == 0 & !is.na(lider_aberto_lance_fechado),
               marca_B = reinicios_etapa_fechada > 0 & !is.na(reinicios_etapa_fechada),
               marca_D = tem2 & L2 > 3 * L1)]
      if ("melhor_lance_modo_aberto_outro_fornecedor" %in% names(x))
        x[, marca_C := melhor_lance_modo_aberto_outro_fornecedor > 0 & L1 < 0.5 * as.numeric(melhor_lance_modo_aberto_outro_fornecedor)]
      else x[, marca_C := FALSE]
      sens <- rbindlist(list(
        x[, .(cenario = "todos", itens = .N, ganho = mean(ganho), d1 = mean(d1))],
        x[marca_A == FALSE, .(cenario = "sem A (líder sem lance fechado)", itens = .N, ganho = mean(ganho), d1 = mean(d1))],
        x[marca_B == FALSE, .(cenario = "sem B (fechada reiniciada)", itens = .N, ganho = mean(ganho), d1 = mean(d1))],
        x[marca_C == FALSE, .(cenario = "sem C (aberto isolado)", itens = .N, ganho = mean(ganho), d1 = mean(d1))],
        x[marca_D == FALSE, .(cenario = "sem D (fechado > 3× aberto)", itens = .N, ganho = mean(ganho), d1 = mean(d1))],
        x[!(marca_B | marca_C | marca_D), .(cenario = "sem B, C e D", itens = .N, ganho = mean(ganho), d1 = mean(d1))]))
      sens[, `:=`(modo = mk, medida = med)]
      salvar_csv(sens, E, paste0("marcas_", mk, "_", med))
      salvar_csv(x[, .(marca_A = mean(marca_A), marca_B = mean(marca_B), marca_C = mean(marca_C), marca_D = mean(marca_D))],
                 E, paste0("marcas_frequencia_", mk, "_", med))
    }
    salvar_csv(med_tab, E, paste0("medias_", mk, "_", med))
    salvar_csv(prop, E, paste0("proporcoes_testes_", mk, "_", med))
    salvar_csv(reg_tab, E, paste0("regressao_primeira_diferenca_", mk, "_", med))
    salvar_csv(het, E, paste0("heterogeneidade_", mk, "_", med))
    salvar_csv(tg, E, paste0("testes_grupos_", mk, "_", med))
    salvar_csv(serie, E, paste0("serie_mensal_", mk, "_", med))
    salvar_csv(eco, E, paste0("economia_", mk, "_", med))
    todos_res[[paste(mk, med)]] <- x[, .(modo = mk, medida = med, compra_id, uasg_cl, d1, d_apos, d_fin, ganho)]
    rm(x); gc(FALSE)
  }
  salvar_json(fun, E, paste0("funil_", mk))
}

# AF × FA nas UASGs que usam os dois modos (associação; medida "todos")
ax <- rbindlist(todos_res[c("AF todos", "FA todos")])
ambos <- ax[, uniqueN(modo), by = uasg_cl][V1 == 2, uasg_cl]
ax <- ax[uasg_cl %in% ambos]
afa <- rbindlist(lapply(c("d1", "d_apos", "d_fin", "ganho"), function(v) {
  m <- feols(as.formula(paste(v, "~ i(modo, ref = 'AF') | uasg_cl")), ax, cluster = ~uasg_cl)
  coef_tab(m, NULL, v)
}))
afa[, `:=`(uasgs_com_os_dois = length(ambos), itens = nrow(ax))]
salvar_csv(afa, E, "AF_x_FA_mesmas_uasgs")
fechar_log()
