# =============================================================================
# 08_tendencias.R — M7: perfis de evento em AMOSTRA CONSTANTE com bandas
# simultâneas (sup-t, bootstrap conjunto), F1/F3/F4 como diagnósticos (IC, poder,
# MDE, TOST ±5), HonestDiD Δ^RM e Δ^SD na amostra constante, e quadro comparativo
# dos estimadores com estimandos, populações e hipóteses discriminados.
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R"); source("R/00_c1_dependencia.R")
source("R/00_indices.R")
suppressPackageStartupMessages({ library(HonestDiD); library(ggplot2) })
abrir_log("08_tendencias")
E <- "08_tendencias"
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal"); xc <- readRDS(file.path(DIR_TRAB, "x_c1.rds")); x0 <- xc$x0
un <- b$un; cp <- b$cp; T <- b$T; AB <- pp$AB; evm <- pp$evm
Oe <- matrizes_desfecho(cp[!is.na(ti) & ti >= 1 & ti <= T], "e", un$ui, T)
B <- 4999L

# perfis por trimestre (base ℓ = −1), restritos aos eventos com TODOS os ℓ
perfil_const <- function(evs, W, ab, ls) {
  xs <- lapply(ls, function(l) contrastes(evs, Oe, b, W = W, ab = ab, rel_a = c(-3L, -1L), rel_b = c(3L * l, 3L * l + 2L), rotulo = paste0("ℓ=", l)))
  comuns <- Reduce(intersect, lapply(xs, function(x) x$r$k))
  lapply(xs, function(x) { keep <- x$r$k %in% comuns; r <- x$r[keep]; mp <- setNames(seq_len(nrow(r)), r$i)
    cl <- x$cl[i %in% r$i][, i := mp[as.character(i)]]; r[, i := .I]; list(r = r, cl = cl, rotulo = x$rotulo) })
}
banda <- function(xs, ls, janela) {
  th <- vapply(xs, tau_de, 0)
  bs <- boot_conjunto(xs, B = B, semente = SEMENTE + 8L); bs <- bs[stats::complete.cases(bs), , drop = FALSE]
  se <- apply(bs, 2, sd)
  sup <- apply(abs(sweep(bs, 2, th)) / matrix(se, nrow(bs), length(se), byrow = TRUE), 1, max)
  cr <- unname(quantile(sup, .95))
  list(tab = data.table(janela = janela, l = ls, theta = th, ep = se, ic_pont_inf = th - 1.96 * se, ic_pont_sup = th + 1.96 * se,
                        banda_inf = th - cr * se, banda_sup = th + cr * se, valor_critico_sup_t = cr, eventos = nrow(xs[[1]]$r), B = nrow(bs)),
       V = cov(bs), th = th)
}
ls6 <- c(-2L, 0L, 1L); ls12 <- c(-4L, -3L, -2L, 0L, 1L, 2L, 3L)
x6 <- perfil_const(evm, 6L, AB, ls6)
e12 <- pp$e12[pp$r12$k]
x12 <- perfil_const(e12, 12L, pp$AB12, ls12)
b6 <- banda(x6, ls6, "W=6"); b12 <- banda(x12, ls12, "W=12")
perf <- rbind(b6$tab, b12$tab)
salvar_csv(perf, E, "1_perfis_amostra_constante_bandas")
g <- ggplot(perf, aes(l, theta)) + geom_hline(yintercept = 0) + geom_vline(xintercept = -1, linetype = 3) +
  geom_ribbon(aes(ymin = banda_inf, ymax = banda_sup), alpha = .15) + geom_errorbar(aes(ymin = ic_pont_inf, ymax = ic_pont_sup), width = .15) +
  geom_point() + facet_wrap(~janela, scales = "free_x") + labs(x = "trimestre relativo à troca (base ℓ = −1)", y = "efeito do AF (lp)",
  title = "C1: perfil de evento em amostra constante", subtitle = "barras: IC95 pontual; faixa: banda simultânea sup-t 95% (bootstrap conjunto)") + theme_minimal(11)
salvar_fig(g, "m7_perfis_bandas", 9, 4.5)

# HonestDiD na amostra constante ------------------------------------------------------------
hd <- function(bb, npre, janela) {
  npos <- length(bb$th) - npre; lv <- rep(1 / npos, npos)
  o <- as.data.table(constructOriginalCS(betahat = bb$th, sigma = bb$V, numPrePeriods = npre, numPostPeriods = npos, l_vec = lv))[, restricao := "original"]
  rm_ <- tryCatch(as.data.table(createSensitivityResults_relativeMagnitudes(betahat = bb$th, sigma = bb$V, numPrePeriods = npre, numPostPeriods = npos,
          Mbarvec = c(0, .5, 1, 1.5, 2), l_vec = lv))[, restricao := "Delta^RM"], error = function(e) data.table(restricao = "Delta^RM", erro = conditionMessage(e)))
  sd_ <- tryCatch(as.data.table(createSensitivityResults(betahat = bb$th, sigma = bb$V, numPrePeriods = npre, numPostPeriods = npos,
          Mvec = c(0, .5, 1, 2, 4), l_vec = lv))[, restricao := "Delta^SD"], error = function(e) data.table(restricao = "Delta^SD", erro = conditionMessage(e)))
  z <- rbindlist(list(o, rm_, sd_), fill = TRUE)[, `:=`(janela = janela, alvo = mean(bb$th[(npre + 1):length(bb$th)]))]
  z
}
hon <- rbind(hd(b6, 1L, "W=6"), hd(b12, 3L, "W=12"), fill = TRUE)
salvar_csv(hon, E, "2_honestdid_amostra_constante")
salvar_json(list(
  justificativa_RM = "Mbar = razão entre a maior violação pós permitida e a maior variação observada entre períodos pré. 0: só a extrapolação observada; 0,5–1: violações pós da mesma ordem das pré; 1,5–2: maiores. Em W = 6 há um único período pré; a escala depende de um único ponto.",
  justificativa_SD = "M = mudança máxima da inclinação da tendência entre trimestres consecutivos (lp/trimestre²). M = 0: tendência linear extrapolada; 0,5–4 cobre de desvios pequenos a desvios da ordem do EP do perfil.",
  relacao_com_tau = "a largura dos intervalos robustos mostra quanto viés de tendência é compatível com os dados; comparar com o τ central e com o MDE."), E, "2_honestdid_parametros")

# F1, F3, F4 como diagnósticos ---------------------------------------------------------------
xF1 <- contrastes(evm, Oe, b, ab = AB, rel_a = c(-3L, -1L), rel_b = c(-6L, -4L), rotulo = "F1 pré-tendência (trim. −2 contra −1)")
OeR <- matrizes_desfecho(cp[!is.na(ti) & ti >= 1 & ti <= T], "eR", un$ui, T)
xF3 <- contrastes(evm, OeR, b, ab = AB, O_am = Oe, rotulo = "F3 índice do estimado eR")
evf <- eventos_ficticios(copy(evm), b$modo_abe)
xF4 <- contrastes(evf, Oe, b, ab = AB, rotulo = "F4 placebo no tempo (−12 meses)")
MARGEM <- 5
fals <- rbindlist(lapply(list(xF1, xF3, xF4), function(x) {
  s <- resumo_x(x, AB, x$rotulo, B = B, semente = SEMENTE + 9L)
  se <- s$ep_boot; est <- s$tau; z <- qnorm(.975) + qnorm(.80)
  s[, `:=`(mde_80 = z * pmax(ep_cr1, ep_if, ep_boot), p_tost_5lp = max(pnorm((est - MARGEM) / se), 1 - pnorm((est + MARGEM) / se)),
           menor_margem_equivalencia = abs(est) + qnorm(.95) * se)]
}))
salvar_csv(fals, E, "3_falsificacoes_diagnosticos")

# quadro comparativo dos estimadores (estimandos diferentes!) --------------------------------------
v1 <- function(m, f) fread(file.path(RAIZ_V1, "resultados", m, f))
alt <- v1("C1_eventos_uasg", "estimadores_alternativos.csv")
c2 <- v1("C2_dcdh_cesta", "efeitos_placebos.csv")[tipo == "agregado" & especificacao == "cesta L = 2 trocas: todos"]
c6 <- v1("C6_did_orgao_produto", "att_simples.csv")
bjs3 <- fread(file.path(DIR_RES, "01_reproducao", "b_BJS_reestimado.csv"))
a1 <- fread(file.path(DIR_RES, "01_reproducao", "a_C1_reestimado.csv"))
cmp <- rbind(
  data.table(estimador = "C1 DiD empilhado, controles limpos (V2/V3)", estimando = "ATT médio com sinal da troca de regime da UASG sobre o índice e (média por compra)",
             populacao = "158 eventos (77 A→AF, 81 AF→A), 2023–2026-03, mesma esfera", hipoteses = "tendências paralelas tratada × controles estáveis; sem antecipação; controles sem evento próximo",
             estimativa = tau_de(x0), ic_inf = a1$ic_boot_conj_inf[1], ic_sup = a1$ic_boot_conj_sup[1], fonte = "resultados/01_reproducao/a_C1_reestimado.csv (IC bootstrap conjunto)"),
  data.table(estimador = "BJS (imputação produto×trimestre)", estimando = "mesmo ATT, contrafactual imputado nos não tratados com efeitos fixos de unidade e produto×trimestre",
             populacao = "mesmos eventos; itens (não compras) na imputação", hipoteses = "modelo aditivo unidade + produto×trimestre correto para os não tratados",
             estimativa = bjs3$tau, ic_inf = bjs3$ic_perc_inf, ic_sup = bjs3$ic_perc_sup, fonte = "resultados/01_reproducao/b_BJS_reestimado.csv"),
  data.table(estimador = "DiD sintético, W = 6 (V1)", estimando = "ATT por evento com pesos sintéticos sobre controles e períodos", populacao = sprintf("%d eventos com perfil trimestral completo", alt[grepl("sintético, janela de 6", rotulo), eventos]),
             hipoteses = "estrutura de fatores aproximada pelos pesos; poucos períodos pré (2 trimestres)", estimativa = alt[grepl("sintético, janela de 6", rotulo), tau],
             ic_inf = alt[grepl("sintético, janela de 6", rotulo), ic_inf], ic_sup = alt[grepl("sintético, janela de 6", rotulo), ic_sup], fonte = "D:/nova analise/resultados/C1_eventos_uasg/estimadores_alternativos.csv"),
  data.table(estimador = "C2 dCDH reversível na cesta (V1)", estimando = "efeito médio das trocas (todas) no painel CNPJ×produto da cesta, L = 2", populacao = sprintf("%s trocadores (CNPJ×produto) na cesta", c2$trocadores),
             hipoteses = "tendências paralelas entre trocadores e não trocadores no mesmo período; efeitos sem carregamento além de L; o placebo ℓ = 1 da V1 foi +8,1 (p 0,02)",
             estimativa = c2$est, ic_inf = c2$ic_inf, ic_sup = c2$ic_sup, fonte = "D:/nova analise/resultados/C2_dcdh_cesta/efeitos_placebos.csv"),
  data.table(estimador = "C6 Callaway–Sant'Anna (V1)", estimando = "ATT da PRIMEIRA exposição ao AF (absorvente, intenção de tratar) no par CNPJ×produto",
             populacao = "classes prioritárias, adoções", hipoteses = "tendências paralelas com not-yet-treated; adoção tratada como absorvente",
             estimativa = c6[amostra == "prioritarias", att], ic_inf = c6[amostra == "prioritarias", ic_inf], ic_sup = c6[amostra == "prioritarias", ic_sup],
             fonte = "D:/nova analise/resultados/C6_did_orgao_produto/att_simples.csv"))
cmp[, leitura := "estimandos e populações diferentes: concordância NÃO prova paralelismo; divergência não indica qual está certo"]
salvar_csv(cmp, E, "4_comparacao_estimadores")
fechar_log()
