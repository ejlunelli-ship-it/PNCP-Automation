# =============================================================================
# 11_materiais_af.R — pedido do usuário (17/12/2026): quais materiais usam o
# Aberto-Fechado (AF) com mais frequência, com estatísticas.
#
# Unidade de análise: compra × classe de material (cada compra conta uma vez em
# cada classe que compra). Material do catálogo (CATMAT com classe), Compras.gov.br,
# modos A, AF e FA, aberturas de 2022-11 a 2026-10. y = 100·1[compra em AF].
#
#  1. Por grupo (2 primeiros dígitos da classe), classe (4 dígitos) e PDM: nº de
#     compras, itens, UASGs, CNPJs; % AF com IC95 por cluster de CNPJ (a mesma
#     unidade decide muitas compras: tratar compras como independentes subestima
#     a incerteza).
#  2. Diferenças entre classes são estatisticamente significativas? Wald conjunto
#     (cluster CNPJ) de igualdade das % AF entre classes (a) bruto e (b) DENTRO do
#     comprador: desvio de cada compra em relação à média de AF da própria UASG
#     (a escolha do modo é sobretudo da unidade: R² ≈ 0,83 na V1).
#  3. Cada classe contra a média geral, com p de Holm (bruto e dentro da UASG).
#  4. Pedido do usuário (17/12): a concentração do AF é por TIPO DE MATERIAL ou só
#     por UASG/CNPJ? Duas hipóteses, testadas na compra (classe principal = classe
#     com mais itens):
#     H1 (material): a classe explica o AF ALÉM do comprador → Wald das classes com
#        efeito fixo de UASG (cluster CNPJ) e teste de permutação (classes
#        embaralhadas DENTRO de cada UASG; estatística = ganho de R² ajustado).
#     H2 (comprador): a UASG/CNPJ explica o AF ALÉM da classe → permutação das UASGs
#        (e dos CNPJs) entre compras DENTRO de cada classe; estatística = ganho de R²
#        ajustado. Mais: R² de cada fator sozinho (contra a permutação total) e
#        polarização das parcelas AF por UASG × por classe.
# Rótulo da classe/grupo: o nome de PDM mais frequente nos itens da classe (o banco
# não tem a tabela de nomes das classes); é um rótulo descritivo, não o nome oficial.
# É DESCRITIVO: não mede efeito do material sobre o modo nem do modo sobre o preço.
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R"); source("R/00_inferencia.R")
suppressPackageStartupMessages(library(ggplot2))
abrir_log("11_materiais_af")
E <- "11_materiais_af"
MIN_COMPRAS <- 200L     # classe/PDM com ≥ 200 compras e ≥ 20 UASGs entram nos rankings (fixado antes de ver os resultados)
MIN_UASGS <- 20L

it <- ler_trab("itens_base", c("id", "numero_controle_pncp", "modo", "uasg6", "cnpj", "mes_abe", "ano_abe", "material", "codigo_classe", "codigo_pdm"))
it <- it[material == TRUE & modo %in% c("A", "AF", "FA") & !is.na(codigo_classe) & codigo_classe > 0 & !is.na(uasg6) & !is.na(cnpj)]
ds <- ler_itens(c("id", "descricao_resumida"), desc = TRUE)
it <- ds[it, on = "id"]; rm(ds); gc(FALSE)
it[, `:=`(classe = as.integer(codigo_classe), grupo = as.integer(codigo_classe) %/% 100L)]
msg("itens de material com classe: ", nrow(it), "; compras: ", uniqueN(it$numero_controle_pncp))
rot_classe <- it[!is.na(descricao_resumida), .N, by = .(classe, descricao_resumida)][order(classe, -N)][, .(rotulo = descricao_resumida[1], pct_rotulo = 100 * N[1] / sum(N)), by = classe]
rot_grupo <- it[!is.na(descricao_resumida), .N, by = .(grupo, descricao_resumida)][order(grupo, -N)][, .(rotulo = descricao_resumida[1]), by = grupo]
rot_pdm <- it[!is.na(descricao_resumida), .N, by = .(codigo_pdm, descricao_resumida)][order(codigo_pdm, -N)][, .(rotulo = descricao_resumida[1]), by = codigo_pdm]

# unidade compra × classe ------------------------------------------------------------------------
cc <- it[, .(itens = .N, grupo = grupo[1]), by = .(numero_controle_pncp, classe, modo, uasg6, cnpj, ano_abe)]
cc[, `:=`(AF = 100 * (modo == "AF"), FA = 100 * (modo == "FA"))]
# média de AF da UASG (em todas as suas compras de material) para o contraste dentro do comprador
uc <- unique(cc[, .(numero_controle_pncp, uasg6, AF)])[, .(af_uasg = mean(AF), compras_uasg = .N), by = uasg6]
cc <- uc[cc, on = "uasg6"]
cc[, af_dentro := AF - af_uasg]
geral <- unique(cc[, .(numero_controle_pncp, AF, FA)])[, .(compras = .N, pct_AF = mean(AF), pct_FA = mean(FA))]
salvar_csv(geral, E, "0_geral")

# média com EP por cluster (CNPJ)
media_cl <- function(y, g) { n <- length(y); m <- mean(y); s <- rowsum(y - m, g); G <- nrow(s)
  se <- sqrt(G / (G - 1) * sum(s^2)) / n; list(m = m, se = se, G = G) }
resumo_nivel <- function(d, chave, rot) {
  z <- d[, { a <- media_cl(AF, cnpj); w <- media_cl(af_dentro, cnpj); f <- mean(FA)
    .(compras = .N, itens = sum(itens), uasgs = uniqueN(uasg6), cnpjs = a$G, pct_AF = a$m, ep_AF = a$se,
      ic_inf = a$m - qt(.975, max(a$G - 1, 1)) * a$se, ic_sup = a$m + qt(.975, max(a$G - 1, 1)) * a$se, pct_FA = f,
      desvio_dentro_uasg = w$m, ep_dentro = w$se) }, by = chave]
  z <- rot[z, on = chave]
  # contra a média geral (bruto) e contra zero (dentro da UASG), t com G−1 gl
  z[, `:=`(p_vs_media_geral = 2 * pt(-abs((pct_AF - geral$pct_AF) / ep_AF), pmax(cnpjs - 1, 1)),
           p_dentro_uasg = 2 * pt(-abs(desvio_dentro_uasg / ep_dentro), pmax(cnpjs - 1, 1)))]
  z[, elegivel := compras >= MIN_COMPRAS & uasgs >= MIN_UASGS]
  z[elegivel == TRUE, `:=`(p_holm_vs_media = holm(p_vs_media_geral), p_holm_dentro = holm(p_dentro_uasg))]
  z[order(-pct_AF)]
}
tg <- resumo_nivel(cc, "grupo", rot_grupo)
tc <- resumo_nivel(cc, "classe", rot_classe)
pd <- it[, .(itens = .N), by = .(numero_controle_pncp, codigo_pdm, modo, uasg6, cnpj)][cc[, .(numero_controle_pncp, af_uasg = af_uasg[1]), by = numero_controle_pncp], on = "numero_controle_pncp"]
pd[, `:=`(AF = 100 * (modo == "AF"), FA = 100 * (modo == "FA"))][, af_dentro := AF - af_uasg]
tp <- resumo_nivel(pd, "codigo_pdm", rot_pdm)
salvar_csv(tg, E, "1_por_grupo")
salvar_csv(tc, E, "1_por_classe")
salvar_csv(tp, E, "1_por_pdm")

# 2. testes conjuntos de igualdade entre classes (classes elegíveis) -----------------------------------
ce <- cc[classe %in% tc[elegivel == TRUE, classe]]
ce[, cls := factor(classe)]
w_bruto <- wald(feols(AF ~ i(cls) , ce, cluster = ~cnpj, notes = FALSE, warn = FALSE), keep = "cls", print = FALSE)
w_dentro <- wald(feols(AF ~ i(cls) | uasg6, ce, cluster = ~cnpj, notes = FALSE, warn = FALSE), keep = "cls", print = FALSE)
# mesma pergunta por grupo
ge <- cc[grupo %in% tg[elegivel == TRUE, grupo]][, grp := factor(grupo)]
wg_bruto <- wald(feols(AF ~ i(grp), ge, cluster = ~cnpj, notes = FALSE, warn = FALSE), keep = "grp", print = FALSE)
wg_dentro <- wald(feols(AF ~ i(grp) | uasg6, ge, cluster = ~cnpj, notes = FALSE, warn = FALSE), keep = "grp", print = FALSE)
# quanto da variação do modo é explicado pela classe e pela UASG (R² de MLP)
r2v <- c(classe = fitstat(feols(AF ~ 1 | cls, ce, notes = FALSE, warn = FALSE), "r2")[[1]],
         uasg = fitstat(feols(AF ~ 1 | uasg6, ce, notes = FALSE, warn = FALSE), "r2")[[1]],
         uasg_mais_classe = fitstat(feols(AF ~ 1 | uasg6 + cls, ce, notes = FALSE, warn = FALSE), "r2")[[1]])
salvar_json(list(
  classes_elegiveis = uniqueN(ce$classe), compras_classe = nrow(ce),
  wald_classes_bruto = list(F = w_bruto$stat, p = w_bruto$p, gl1 = w_bruto$df1, gl2 = w_bruto$df2),
  wald_classes_dentro_uasg = list(F = w_dentro$stat, p = w_dentro$p, gl1 = w_dentro$df1, gl2 = w_dentro$df2),
  grupos_elegiveis = uniqueN(ge$grupo),
  wald_grupos_bruto = list(F = wg_bruto$stat, p = wg_bruto$p, gl1 = wg_bruto$df1, gl2 = wg_bruto$df2),
  wald_grupos_dentro_uasg = list(F = wg_dentro$stat, p = wg_dentro$p, gl1 = wg_dentro$df1, gl2 = wg_dentro$df2),
  r2 = as.list(r2v),
  leitura = "Wald: H0 = todas as classes (grupos) têm a mesma % AF; cluster CNPJ. 'dentro da UASG' compara classes compradas pelo mesmo comprador (efeito fixo de UASG)."),
  E, "2_testes_conjuntos")

# 3. estabilidade por ano (classes elegíveis, top 15 por % AF) -----------------------------------------
top <- tc[elegivel == TRUE][order(-pct_AF)][1:15, classe]
salvar_csv(cc[classe %in% top, .(compras = .N, pct_AF = mean(AF)), by = .(classe, ano_abe)][order(classe, ano_abe)], E, "3_top15_classes_por_ano")
gg <- tc[elegivel == TRUE][order(-pct_AF)][1:25]
gg[, nome := paste0(classe, " ", substr(rotulo, 1, 38))]
g <- ggplot(gg, aes(x = reorder(nome, pct_AF), y = pct_AF)) + geom_hline(yintercept = geral$pct_AF, linetype = 2) +
  geom_pointrange(aes(ymin = ic_inf, ymax = ic_sup)) + coord_flip() +
  labs(x = NULL, y = "% das compras em Aberto-Fechado (IC95, cluster CNPJ)", title = "Classes de material com maior uso do Aberto-Fechado",
       subtitle = sprintf("classes com ≥ %d compras e ≥ %d UASGs; tracejado: média geral (%.1f%%); rótulo = PDM mais frequente", MIN_COMPRAS, MIN_UASGS, geral$pct_AF)) +
  theme_minimal(10)
salvar_fig(g, "m9_classes_maior_uso_af", 9, 7)

# 4. H1 (material) × H2 (comprador) ------------------------------------------------------------------
R_PERM <- 200L
cm <- it[, .N, by = .(numero_controle_pncp, classe)][order(numero_controle_pncp, -N, classe)][, .SD[1], by = numero_controle_pncp]
cm <- unique(it[, .(numero_controle_pncp, modo, uasg6, cnpj, ano_abe)])[cm, on = "numero_controle_pncp"]
cm[, AF := 100 * (modo == "AF")]
ok_cl <- cm[, .(n = .N, u = uniqueN(uasg6)), by = classe][n >= MIN_COMPRAS & u >= MIN_UASGS, classe]
cm <- cm[classe %in% ok_cl][, `:=`(cls = factor(classe), uas = factor(uasg6), cnp = factor(cnpj))]
msg("H1×H2: compras ", nrow(cm), "; classes ", uniqueN(cm$cls), "; UASGs ", uniqueN(cm$uas), "; CNPJs ", uniqueN(cm$cnp))
ar2 <- function(f, d) unname(r2(feols(as.formula(f), d, notes = FALSE, warn = FALSE), "ar2"))
obs <- c(classe = ar2("AF ~ 1 | cls", cm), uasg = ar2("AF ~ 1 | uas", cm), cnpj = ar2("AF ~ 1 | cnp", cm),
         uasg_classe = ar2("AF ~ 1 | uas + cls", cm), cnpj_classe = ar2("AF ~ 1 | cnp + cls", cm))
ganho_classe_sobre_uasg <- obs[["uasg_classe"]] - obs[["uasg"]]
ganho_uasg_sobre_classe <- obs[["uasg_classe"]] - obs[["classe"]]
ganho_cnpj_sobre_classe <- obs[["cnpj_classe"]] - obs[["classe"]]
set.seed(SEMENTE + 11L)
perm <- rbindlist(lapply(seq_len(R_PERM), function(r) {
  d <- copy(cm)
  d[, cls_p := cls[sample.int(.N)], by = uas]                    # H1: classes embaralhadas dentro da UASG
  d[, uas_p := uas[sample.int(.N)], by = cls]                    # H2: UASGs embaralhadas dentro da classe
  d[, cnp_p := cnp[sample.int(.N)], by = cls]
  d[, cls_t := cls[sample.int(.N)]]                              # nulos dos fatores sozinhos
  d[, uas_t := uas[sample.int(.N)]]
  data.table(r = r,
    h1 = ar2("AF ~ 1 | uas + cls_p", d) - obs[["uasg"]],
    h2_uasg = ar2("AF ~ 1 | uas_p + cls", d) - obs[["classe"]],
    h2_cnpj = ar2("AF ~ 1 | cnp_p + cls", d) - obs[["classe"]],
    so_classe = ar2("AF ~ 1 | cls_t", d), so_uasg = ar2("AF ~ 1 | uas_t", d))
}))
salvar_csv(perm, E, "4_permutacoes")
pp_ <- function(nulo, o) (sum(nulo >= o) + 1) / (length(nulo) + 1)
wc <- wald(feols(AF ~ i(cls) | uas, cm, cluster = ~cnp, notes = FALSE, warn = FALSE), keep = "cls", print = FALSE)
pol <- function(v) c(pct_abaixo_10 = 100 * mean(v <= 10), pct_entre_10_90 = 100 * mean(v > 10 & v < 90), pct_acima_90 = 100 * mean(v >= 90), dp = sd(v))
pu <- cm[, .(s = mean(AF), n = .N), by = uas][n >= 20]; pc <- cm[, .(s = mean(AF), n = .N), by = cls]
res <- list(
  amostra = list(compras = nrow(cm), classes = uniqueN(cm$cls), uasgs = uniqueN(cm$uas), cnpjs = uniqueN(cm$cnp), pct_AF = mean(cm$AF)),
  r2_ajustado_observado = as.list(obs),
  r2_ajustado_nulo_medio = list(classe = mean(perm$so_classe), uasg = mean(perm$so_uasg)),
  p_fator_sozinho = list(classe = pp_(perm$so_classe, obs[["classe"]]), uasg = pp_(perm$so_uasg, obs[["uasg"]])),
  H1_material_alem_do_comprador = list(ganho_r2_ajustado = ganho_classe_sobre_uasg, nulo_medio = mean(perm$h1), nulo_p95 = unname(quantile(perm$h1, .95)),
                                       p_permutacao = pp_(perm$h1, ganho_classe_sobre_uasg), wald_F = wc$stat, wald_p = wc$p, wald_gl = c(wc$df1, wc$df2)),
  H2_comprador_alem_do_material = list(ganho_r2_ajustado_uasg = ganho_uasg_sobre_classe, nulo_medio_uasg = mean(perm$h2_uasg), nulo_p95_uasg = unname(quantile(perm$h2_uasg, .95)),
                                       p_permutacao_uasg = pp_(perm$h2_uasg, ganho_uasg_sobre_classe),
                                       ganho_r2_ajustado_cnpj = ganho_cnpj_sobre_classe, nulo_medio_cnpj = mean(perm$h2_cnpj), p_permutacao_cnpj = pp_(perm$h2_cnpj, ganho_cnpj_sobre_classe)),
  polarizacao_UASGs_com_20_compras = as.list(pol(pu$s)), polarizacao_classes = as.list(pol(pc$s)),
  permutacoes = R_PERM, semente = SEMENTE + 11L,
  leitura = paste("R² ajustado de MLP (AF = 100 se a compra é AF). Permutação: p = (#nulo ≥ observado + 1)/(R + 1); o p mínimo possível com",
                  R_PERM, "permutações é", round(1 / (R_PERM + 1), 4), ". H1 testa se, para o MESMO comprador, algumas classes vão mais para AF;",
                  "H2 testa se, para a MESMA classe, alguns compradores usam mais AF."))
salvar_json(res, E, "4_H1_material_vs_H2_comprador")
fechar_log()
