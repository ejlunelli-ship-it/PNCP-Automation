# =============================================================================
# S_sintese.R — quadro-síntese de todos os testes da nova análise
#
# Lê SÓ os resultados gravados pelos módulos desta pasta (resultados/<módulo>/)
# e monta resultados/S_sintese/quadro_sintese.csv e quadro_sintese.md, com a
# classificação (descritivo, associativo, causal), a estimativa principal, o IC,
# o p e a leitura de cada módulo.
# =============================================================================
source("R/00_config.R")
abrir_log("S_sintese")
E <- "S_sintese"
ler <- function(mod, arq) { f <- file.path(DIR_RES, mod, paste0(arq, ".csv"))
  if (file.exists(f)) fread(f, encoding = "UTF-8") else NULL }
linhas <- list()
add <- function(tipo, modulo, teste, est, ic_inf = NA, ic_sup = NA, p = NA, unidade = "lp", extra = "") {
  linhas[[length(linhas) + 1]] <<- data.table(tipo = tipo, modulo = modulo, teste = teste, estimativa = est,
                                              ic_inf = ic_inf, ic_sup = ic_sup, p = p, unidade = unidade, observacao = extra)
}
pega <- function(dt, cond) if (is.null(dt)) NULL else dt[eval(cond)]

# D2
d2 <- ler("D2_desfecho_modos", "modelos_E1_E4")
if (!is.null(d2)) for (r in seq_len(nrow(d2[espec == "E3"]))) with(d2[espec == "E3"][r],
  add("descritivo/associativo", "D2 desfecho", paste(nivel, desfecho, contraste, "− A (E3)"), beta, ic_inf, ic_sup, p_holm, "p.p.", "p de Holm (família de 10)"))
# D3
for (mk in c("AF", "FA")) for (med in c("todos", "validos")) {
  m <- ler("D3_etapas_pdf", paste0("medias_", mk, "_", med))
  if (!is.null(m)) for (v in c("d1", "ganho", "d_fin")) { z <- m[variavel == v]
    if (nrow(z)) add("descritivo", "D3 etapas nos PDFs", paste(mk, med, v), z$media, z$ic_inf, z$ic_sup, NA, "p.p. do estimado") }
}
# A1
a1 <- ler("A1_testes_medias", "diferencas_padronizadas")
if (!is.null(a1)) for (r in seq_len(nrow(a1[grepl("principal", modelo)]))) with(a1[grepl("principal", modelo)][r],
  add("associativo", "A1 testes de médias", paste(modelo, desfecho), beta, ic_inf, ic_sup, p_holm_trio,
      fifelse(desfecho == "A", "lp", fifelse(desfecho == "B", "p.p.", "índice")), "p de Holm (trio)"))
# A2
a2 <- ler("A2_painel_fe", "coeficientes")
if (!is.null(a2)) for (r in seq_len(nrow(a2[termo == "AF"]))) with(a2[termo == "AF"][r],
  add("associativo", "A2 painel FE", modelo, beta, ic_inf, ic_sup, p))
# A3
a3 <- ler("A3_matching_exato", "coeficientes")
if (!is.null(a3)) for (r in seq_len(nrow(a3))) with(a3[r], add("associativo", "A3 matching exato", paste(modelo, desfecho), beta, ic_inf, ic_sup, p,
  fifelse(desfecho == "lnP100", "lp", "p.p."), paste("itens AF", itens_AF)))
# A4
a4 <- ler("A4_athey_levin_seira", "coeficientes")
if (!is.null(a4)) for (r in seq_len(nrow(a4))) with(a4[r], add("associativo", "A4 Athey–Levin–Seira", modelo, beta, ic_inf, ic_sup, p))
# A5
a5 <- ler("A5_cesta_associacao", "coeficientes")
if (!is.null(a5)) for (r in seq_len(nrow(a5[grepl("^E3 \\(|^M[1-5]$|^E7", modelo)]))) with(a5[grepl("^E3 \\(|^M[1-5]$|^E7", modelo)][r],
  add("associativo", "A5 cesta", paste(nivel, modelo), beta, ic_inf, ic_sup, p, "lp", paste("G* =", round(g_efetivo, 1), "p WCR =", signif(p_wcr, 2))))
# A6, A7
for (mm in c("A6_sigilo", "A7_licitantes")) { a <- ler(mm, "C_escada")
  if (!is.null(a)) for (r in seq_len(nrow(a[modelo %in% c("M3", "M4")]))) with(a[modelo %in% c("M3", "M4")][r],
    add("associativo", mm, paste(desfecho, modelo), beta, ic_inf, ic_sup, p, "lp/p.p.", paste("Holm", signif(p_holm, 2)))) }
# C1
c1 <- ler("C1_eventos_uasg", "principal")
if (!is.null(c1)) for (r in seq_len(nrow(c1))) with(c1[r], add("causal", "C1 eventos UASG", rotulo, tau, ic_wcr_inf, ic_wcr_sup, p_wcr, "lp",
  paste("eventos", eventos, "CNPJs", cnpjs)))
f <- ler("C1_eventos_uasg", "falsificacoes_F1_F4")
if (!is.null(f)) for (r in seq_len(nrow(f))) with(f[r], add("causal (falsificação)", "C1 eventos UASG", rotulo, tau, ic_inf, ic_sup, p, "lp", paste("passa:", passa)))
for (arq in c("sensibilidades", "estimadores_alternativos")) { s <- ler("C1_eventos_uasg", arq)
  if (!is.null(s)) for (r in seq_len(nrow(s))) with(s[r], add("causal (sensibilidade)", "C1 eventos UASG", rotulo, tau,
    if (exists("ic_inf")) ic_inf else NA, if (exists("ic_sup")) ic_sup else NA, if (exists("p")) p else NA)) }
# C2
c2 <- ler("C2_dcdh_cesta", "efeitos_placebos")
if (!is.null(c2) && "est" %in% names(c2)) for (r in seq_len(nrow(c2[tipo %in% c("agregado", "placebo")]))) with(c2[tipo %in% c("agregado", "placebo")][r],
  add("causal (exploratório)", "C2 dCDH cesta", paste(especificacao, tipo, fifelse(is.na(l), "", paste0("ℓ=", l))), est, ic_inf, ic_sup, p_boot, "lp"))
# C3, C4, C5, C6
for (x in list(list("C3_risk_set", "fase2_resultados", "causal (exploratório)"), list("C4_dispersao_composicao", "resultados", "causal (exploratório)"),
               list("C5_entrada_licitantes", "resultados", "causal"))) { z <- ler(x[[1]], x[[2]])
  if (!is.null(z)) for (r in seq_len(nrow(z))) with(z[r], add(x[[3]], x[[1]], rotulo, tau, if (exists("ic_inf")) ic_inf else NA,
                                                               if (exists("ic_sup")) ic_sup else NA, if (exists("p")) p else NA)) }
c6 <- ler("C6_did_orgao_produto", "att_simples")
if (!is.null(c6)) for (r in seq_len(nrow(c6))) with(c6[r], add("causal", "C6 Callaway–Sant'Anna", amostra, att, ic_inf, ic_sup, NA))

q <- rbindlist(linhas, fill = TRUE)
salvar_csv(q, E, "quadro_sintese")
fmt <- function(x) ifelse(is.na(x), "", formatC(x, digits = 3, format = "fg", flag = "#"))
md <- c("# Quadro-síntese da nova análise", "", sprintf("Gerado em %s a partir de `resultados/`.", format(Sys.time())), "",
        "| Tipo | Módulo | Teste | Estimativa | IC95 | p | Unidade | Observação |", "|---|---|---|---|---|---|---|---|",
        q[, sprintf("| %s | %s | %s | %s | [%s; %s] | %s | %s | %s |", tipo, modulo, teste, fmt(estimativa), fmt(ic_inf), fmt(ic_sup), fmt(p), unidade, observacao)])
writeLines(md, file.path(dir_res(E), "quadro_sintese.md"), useBytes = TRUE)
fechar_log()
