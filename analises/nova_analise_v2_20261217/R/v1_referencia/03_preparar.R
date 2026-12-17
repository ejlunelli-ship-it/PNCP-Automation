# =============================================================================
# 03_preparar.R — bases comuns a todos os módulos (a partir de trabalho/*.fst)
#
# Grava em trabalho/:
#   compras_base.fst  todas as compras (duas fontes) com campos padronizados e
#                     agregados dos itens; base do uso dos modos (D1)
#   itens_base.fst    itens do Compras.gov.br com campos da compra, produto,
#                     flags de amostra e licitantes do parser
#   preco.fst         amostra de preço (material, Menor preço, homologado, P > 0,
#                     produto válido) com índices leave-one-UASG-out
#   parser_base.fst   itens dos PDFs com campos de etapa (D3) e ligação ao PNCP
# e em resultados/03_preparar/ o perfil dos itens (CATMAT por mês, situação,
# cobertura do parser) e o funil das amostras.
#
# Definições detalhadas: notas_metodologicas/01_dados_e_definicoes.md
# =============================================================================
source("R/00_config.R")
abrir_log("03_preparar")
E <- "03_preparar"

# ---------------------------------------------------------------------------
# Funções de padronização
# ---------------------------------------------------------------------------
sem_acento <- function(x) {
  x <- toupper(x)
  chartr("ÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ", "AAAAAEEEEIIIIOOOOOUUUUCN", x)
}
# Unidade de fornecimento: só a GRAFIA é unificada; grandezas não são convertidas
# (1000 ML ≠ 1 L; CAIXA 100 ≠ UNIDADE). Números "100,00" → "100".
SINONIMOS <- c(
  "UN" = "UNIDADE", "UND" = "UNIDADE", "UNID" = "UNIDADE", "UNIDAD" = "UNIDADE", "UNIDADES" = "UNIDADE",
  "UNI" = "UNIDADE", "UNIT" = "UNIDADE", "U" = "UNIDADE",
  "CX" = "CAIXA", "CXA" = "CAIXA", "PCT" = "PACOTE", "PC" = "PECA", "PÇ" = "PECA", "PCA" = "PECA",
  "FR" = "FRASCO", "FRS" = "FRASCO", "AMP" = "AMPOLA", "CP" = "COMPRIMIDO", "COMP" = "COMPRIMIDO",
  "CPR" = "COMPRIMIDO", "CAP" = "CAPSULA", "CAPS" = "CAPSULA", "RL" = "ROLO", "KG" = "QUILOGRAMA",
  "QUILO" = "QUILOGRAMA", "L" = "LITRO", "LT" = "LITRO", "M" = "METRO", "MT" = "METRO",
  "M2" = "METRO QUADRADO", "M3" = "METRO CUBICO", "G" = "GRAMA", "GR" = "GRAMA", "ML" = "MILILITRO",
  "GL" = "GALAO", "FD" = "FARDO", "TB" = "TUBO", "BL" = "BLOCO", "RM" = "RESMA", "SC" = "SACO",
  "BD" = "BALDE", "BB" = "BOMBONA", "DZ" = "DUZIA", "PAR" = "PAR", "JG" = "JOGO", "KIT" = "KIT",
  "ENV" = "ENVELOPE", "BIS" = "BISNAGA", "SER" = "SERINGA", "BLS" = "BOLSA", "CJ" = "CONJUNTO",
  "CONJ" = "CONJUNTO", "LAT" = "LATA", "POTE" = "POTE", "CART" = "CARTELA", "FL" = "FOLHA",
  "FLS" = "FOLHA", "TON" = "TONELADA", "T" = "TONELADA", "SV" = "SERVICO", "MES" = "MES",
  "HR" = "HORA", "H" = "HORA", "DIA" = "DIA")
normalizar_unidade <- function(u) {
  u <- sem_acento(trimws(u))
  u <- gsub("[[:space:]]+", " ", u)
  u <- gsub("(\\d+),0+\\b", "\\1", u)                 # 100,00 → 100
  u <- gsub("(\\d+),(\\d*[1-9])0*\\b", "\\1.\\2", u)  # 0,50 → 0.5
  u <- gsub("[.]$", "", u)
  toks <- strsplit(u, " ", fixed = TRUE)
  vapply(toks, function(t) {
    if (!length(t)) return(NA_character_)
    t <- ifelse(t %in% names(SINONIMOS), SINONIMOS[t], t)
    paste(t, collapse = " ")
  }, character(1))
}
REGIAO <- c(AC = "N", AM = "N", AP = "N", PA = "N", RO = "N", RR = "N", TO = "N",
            AL = "NE", BA = "NE", CE = "NE", MA = "NE", PB = "NE", PE = "NE", PI = "NE", RN = "NE", SE = "NE",
            DF = "CO", GO = "CO", MS = "CO", MT = "CO",
            ES = "SE", MG = "SE", RJ = "SE", SP = "SE",
            PR = "S", RS = "S", SC = "S")
modo_cod <- function(m) fcase(m == "Aberto", "A", m == "Aberto-Fechado", "AF", m == "Fechado-Aberto", "FA",
                              default = NA_character_)

# ---------------------------------------------------------------------------
# 1. Compras
# ---------------------------------------------------------------------------
co <- ler_trab("compras")
ag <- ler_trab("compras_agregados")
co <- ag[co, on = "numero_controle_pncp"]
rm(ag)
co[, modo := modo_cod(modo_disputa)]
co[, uasg6 := fifelse(grepl("^[0-9]+$", uasg), sprintf("%06d", as.integer(uasg)), NA_character_)]
co[, cnpj := gsub("\\D", "", orgao_cnpj)]
co[, `:=`(d_pub = as.IDate(substr(data_publicacao, 1, 10)),
          d_abe = as.IDate(substr(data_abertura_proposta, 1, 10)))]
co[, `:=`(mes_pub = mes_num(d_pub), mes_abe = mes_num(d_abe),
          trim_pub = trim_num(d_pub), trim_abe = trim_num(d_abe), ano_pub = year(d_pub), ano_abe = year(d_abe))]
co[, esfera_c := fcase(esfera %in% c("F", "Federal"), "F", esfera %in% c("E", "Estadual"), "E",
                       esfera %in% c("M", "Municipal"), "M", esfera %in% c("D", "Distrital"), "D",
                       default = "outra")]
co[, regiao := REGIAO[uf]]
# unidade compradora: UASG (Compras.gov.br); CNPJ + código da unidade nas demais
co[, unidade := fifelse(fonte == "dados_abertos", paste0("U", uasg6), paste0(cnpj, "|", codigo_unidade))]
co[, plataforma := fifelse(fonte == "dados_abertos", "Compras.gov.br", fcoalesce(usuario_nome, "(vazio)"))]
salvar_trab(co, "compras_base")
salvar_csv(co[, .N, by = .(fonte, modo_disputa, ano_pub)][order(fonte, modo_disputa, ano_pub)], E, "compras_fonte_modo_ano")

# ---------------------------------------------------------------------------
# 2. Itens do Compras.gov.br
# ---------------------------------------------------------------------------
it <- ler_itens()
msg("itens lidos: ", nrow(it))
cc <- co[fonte == "dados_abertos", .(numero_controle_pncp, modo, uasg6, cnpj, esfera_c, uf, regiao, srp,
                                     d_pub, d_abe, mes_pub, mes_abe, trim_pub, trim_abe, ano_pub, ano_abe,
                                     modalidade_nome, n_itens_compra = n_itens)]
it <- cc[it, on = "numero_controle_pncp"]
rm(cc); gc(FALSE)

# produto = CATMAT × unidade normalizada (tabela de grafias para não normalizar 6 mi de strings)
un <- unique(it[, .(unidade_medida)])
un[, unidade_norm := normalizar_unidade(unidade_medida)]
salvar_csv(un[order(unidade_norm)], E, "unidades_normalizacao")
it <- un[it, on = "unidade_medida"]; rm(un)
it[, catmat := fifelse(cod_item_catalogo > 0, as.integer(cod_item_catalogo), NA_integer_)]
it[, material := material_ou_servico == "M"]
it[, produto := fifelse(!is.na(catmat) & !is.na(unidade_norm) & unidade_norm != "",
                        paste0(catmat, "|", unidade_norm), NA_character_)]
it[, classe := as.integer(codigo_classe)]
it[, medico := !is.na(classe) & classe %/% 100L == 65L]
it[, menor_preco := grepl("menor pre", criterio_julgamento, ignore.case = TRUE)]
it[, beneficio := fcase(grepl("exclusiv", tipo_beneficio, ignore.case = TRUE), "exclusiva",
                        grepl("cota", tipo_beneficio, ignore.case = TRUE), "cota",
                        is.na(tipo_beneficio) | tipo_beneficio == "", "nao_informado",
                        default = "sem_beneficio")]
it[, grupo := !is.na(numero_grupo) & numero_grupo > 0]
it[, sigilo := as.integer(orcamento_sigiloso)]
it[, `:=`(homol = situacao_item == "Homologado",
          fracassado = situacao_item == "Fracassado", deserto = situacao_item == "Deserto")]
it[, decidido := homol | fracassado | deserto]
it[, P := fifelse(valor_unitario_resultado > 0, valor_unitario_resultado, NA_real_)]
it[, R := fifelse(valor_unitario_estimado > 0, valor_unitario_estimado, NA_real_)]
it[, d_res := as.IDate(substr(data_resultado, 1, 10))]
it[, lnq := fifelse(quantidade > 0, log(quantidade), NA_real_)]
it[, c("valor_unitario_resultado", "valor_unitario_estimado", "data_resultado", "data_atualizacao",
       "tipo_beneficio", "criterio_julgamento", "orcamento_sigiloso") := NULL]
gc(FALSE)

# perfil dos itens (sem comparar preços entre modos)
salvar_csv(it[, .(itens = .N, material = sum(material), com_catmat = sum(!is.na(catmat)),
                  material_com_catmat = sum(material & !is.na(catmat)), homologados = sum(homol),
                  decididos = sum(decidido), em_andamento = sum(situacao_item == "Em andamento", na.rm = TRUE),
                  com_preco = sum(!is.na(P))),
              by = .(mes_pub = mes_txt(mes_pub))][order(mes_pub)], E, "perfil_itens_mes")
salvar_csv(it[, .N, by = .(modo, situacao_item)][order(modo, -N)], E, "perfil_itens_modo_situacao")

# ---------------------------------------------------------------------------
# 3. Parser (PDFs): licitantes e etapas ligados ao item
# ---------------------------------------------------------------------------
pa <- ler_trab("parser")
pa[, ok := status_extracao == "OK"]
pa[, n_lic := fifelse(ok & quantidade_licitantes > 0, as.integer(quantidade_licitantes),
                      fifelse(ok & quantidade_fornecedores > 0, as.integer(quantidade_fornecedores), NA_integer_))]
salvar_trab(pa, "parser_base")
lic <- pa[status_integracao == "associado" & !is.na(n_lic),
          .(n_lic = n_lic[1], modo_pdf = modo_pdf[1], n_pdf = .N), by = .(numero_controle_pncp, numero_item)]
salvar_csv(lic[, .N, by = n_pdf], E, "parser_linhas_por_item")
it <- lic[, .(numero_controle_pncp, numero_item, n_lic, modo_pdf)][it, on = .(numero_controle_pncp, numero_item)]
rm(pa, lic); gc(FALSE)
salvar_csv(it[decidido == TRUE, .(itens = .N, com_licitantes = sum(!is.na(n_lic))), by = .(modo, ano_pub)][order(modo, ano_pub)],
           E, "cobertura_licitantes")

salvar_trab(it, "itens_base")

# ---------------------------------------------------------------------------
# 4. Amostra de preço e índices leave-one-UASG-out
# ---------------------------------------------------------------------------
# e  = 100·(ln P − média de ln P do produto no trimestre nas OUTRAS UASGs)
# eR = idem para o estimado R (só não sigiloso), referência dos estimados das outras UASGs
# eq = idem para ln(quantidade prevista)
# A referência usa os itens de preço de todos os modos (A, AF, FA).
indice_loo <- function(dt, v, cel, min_itens = 5L, min_uasg = 3L) {
  x <- dt[[v]]
  ok <- !is.na(x)
  tmp <- data.table(cel = dt[[cel]], u = dt$uasg6, x = x)[ok]
  c1 <- tmp[, .(S = sum(x), N = .N, U = uniqueN(u)), by = cel]
  c2 <- tmp[, .(Su = sum(x), Nu = .N), by = .(cel, u)]
  m <- c2[c1, on = "cel"]
  m[, `:=`(ref = (S - Su) / (N - Nu), n_out = N - Nu, u_out = U - 1L)]
  m[n_out < min_itens | u_out < min_uasg, ref := NA_real_]
  chave <- data.table(cel = dt[[cel]], u = dt$uasg6)   # montada fora do [ ] (escopo de colunas)
  m[chave, on = .(cel, u), .(ref, n_out, u_out)]
}
filtro_preco <- quote(material & !is.na(produto) & menor_preco & homol & !is.na(P) & !grupo &
                        !is.na(uasg6) & !is.na(cnpj) & modo %in% c("A", "AF", "FA") & !is.na(d_abe))
fun <- list()
fun[["itens Compras.gov.br (registro principal)"]] <- nrow(it)
fun[["material"]] <- it[material == TRUE, .N]
fun[["com produto (CATMAT + unidade)"]] <- it[material & !is.na(produto), .N]
fun[["Menor preço"]] <- it[material & !is.na(produto) & menor_preco, .N]
fun[["homologado com P > 0"]] <- it[material & !is.na(produto) & menor_preco & homol & !is.na(P), .N]
fun[["fora de grupo (lote)"]] <- it[material & !is.na(produto) & menor_preco & homol & !is.na(P) & !grupo, .N]
pr <- it[eval(filtro_preco)]
fun[["UASG, CNPJ, modo A/AF/FA e abertura válidos"]] <- nrow(pr)
rm(it); gc(FALSE)

pr[, lnP := log(P)]
pr[, lnR := fifelse(sigilo == 0 & !is.na(R), log(R), NA_real_)]
pr[, cel_t := paste0(produto, "#", trim_abe)]
r1 <- indice_loo(pr, "lnP", "cel_t")
pr[, `:=`(e = 100 * (lnP - r1$ref), e_nout = r1$n_out, e_uout = r1$u_out)]
r2 <- indice_loo(pr, "lnR", "cel_t")
pr[, eR := 100 * (lnR - r2$ref)]
# índice de quantidade (ln q contra as outras UASGs) e nível de mercado do produto
# (média de ln P de todas as UASGs no produto × trimestre): placebos do estudo de eventos
pr[, lnq_ := fifelse(quantidade > 0, log(quantidade), NA_real_)]
r3 <- indice_loo(pr, "lnq_", "cel_t")
pr[, eq := 100 * (lnq_ - r3$ref)]
# mix: nível médio de preço do PRODUTO em toda a base (100·média de ln P); a média
# por compra mede se a unidade passou a comprar produtos mais caros ou mais baratos
pr[, nivel_mercado := 100 * mean(lnP), by = produto]
pr[, lnq_ := NULL]
rm(r1, r2, r3)
pr[, e_bruto := e]                                # antes do corte, para a sensibilidade "truncado em ±300"
pr[abs(e) > 100 * log(10), e := NA_real_]        # erro de unidade provável (fator > 10)
pr[abs(eR) > 100 * log(10), eR := NA_real_]
fun[["com índice e (≥ 5 itens de ≥ 3 outras UASGs; |e| ≤ 100 ln 10)"]] <- pr[!is.na(e), .N]
pr[, desconto := fifelse(sigilo == 0 & !is.na(R), 100 * (1 - P / R), NA_real_)]
salvar_trab(pr, "preco")
funil <- data.table(etapa = names(fun), itens = unlist(fun))
salvar_csv(funil, E, "funil_preco")
salvar_csv(pr[, .(itens = .N, com_indice = sum(!is.na(e)), compras = uniqueN(numero_controle_pncp),
                  uasgs = uniqueN(uasg6), cnpjs = uniqueN(cnpj)), by = .(modo, ano_abe)][order(modo, ano_abe)],
           E, "preco_por_modo_ano")
fechar_log()
