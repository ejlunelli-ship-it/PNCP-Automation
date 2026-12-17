# =============================================================================
# X1_extrair_lances_licitantes.R — única leitura nova do banco na 2ª versão.
#
# Lê, em varredura sequencial e em blocos, as tabelas do parser 2.1.0 que a 1ª
# versão não usou:
#  * licitantes_parser (≈ 30,8 milhões de linhas): um registro por licitante ×
#    item do PDF. Grava trabalho/licitantes.fst com a chave do item no PDF, o CNPJ
#    (chave_documento), vencedor, desclassificado, nº de lances e melhor lance.
#  * lances_parser (≈ 203,6 milhões de linhas): um registro por lance. Não cabe
#    na memória; cada bloco é agregado por item (chave do PDF) e etapa:
#      - nº de lances válidos (excluido = 0) e de licitantes distintos;
#      - instante do primeiro e do último lance (segundos desde 00:00 do dia do
#        primeiro lance do item);
#      - melhor (menor) lance válido; melhor lance até 15 min após o primeiro
#        lance da etapa aberta (desenho de duração, P6); nº de lances nos 2 min
#        finais da etapa.
#    Itens cujas linhas atravessam a fronteira de dois blocos são reunidos
#    (as linhas do item no fim do bloco passam para o bloco seguinte). Se um item
#    aparecer em blocos não contíguos, fica marcado (dup > 1) e sai do P6.
# Nenhuma estimação é feita aqui. Banco aberto só em leitura, com impressão
# digital conferida antes e depois.
# =============================================================================
source("R/00_config.R")
abrir_log("X1_extrair_lances_licitantes")
antes <- impressao_banco()
v1 <- jsonlite::fromJSON(file.path(DIR_TRAB_V1, "extracao_meta.json"))
if (!identical(antes$bytes, v1$banco_antes$bytes) || !identical(antes$mtime, v1$banco_antes$mtime))
  stop("o banco não é o mesmo lido pela 1ª versão")
msg("impressão digital igual à da leitura da 1ª versão: ", antes$bytes, " bytes, ", antes$mtime)
con <- conectar()
TESTE <- Sys.getenv("X1_TESTE") == "1"   # teste rápido: 60 mil linhas, blocos de 7 mil
BLOCO <- if (TESTE) 7000L else 1000000L   # 1 milhão: menos memória (8 GB)
LIM <- if (TESTE) " LIMIT 60000" else ""
SUF <- if (TESTE) "_teste" else ""

chave_de <- function(d) paste(d$origem_banco, d$uasg, d$numero_compra, d$item, fcoalesce(d$grupo, ""), sep = "|")

# ---------------------------------------------------------------------------
# 1. licitantes_parser (pulado se o arquivo já existe)
# ---------------------------------------------------------------------------
if (!file.exists(file.path(DIR_TRAB, paste0("licitantes", SUF, ".fst")))) {
t0 <- Sys.time()
rs <- dbSendQuery(con, paste0("SELECT origem_banco, uasg, numero_compra, item, grupo, modo_disputa, chave_documento,
                               tipo_documento, desclassificado, vencedor, quantidade_lances, melhor_lance, valor_ofertado
                        FROM licitantes_parser", LIM))
partes <- list(); n <- 0L
repeat {
  d <- as.data.table(dbFetch(rs, n = BLOCO))
  if (!nrow(d)) break
  d[, chave := chave_de(d)]
  d[, c("origem_banco", "uasg", "numero_compra", "item", "grupo") := NULL]
  partes[[length(partes) + 1L]] <- d
  n <- n + nrow(d)
  if (length(partes) %% 5 == 0) msg("licitantes: ", format(n, big.mark = ","), " linhas")
}
dbClearResult(rs)
lic <- rbindlist(partes); rm(partes); gc(FALSE)
msg(sprintf("licitantes: %s linhas em %.1f min", format(nrow(lic), big.mark = ","), as.numeric(difftime(Sys.time(), t0, units = "mins"))))
salvar_trab(lic, paste0("licitantes", SUF))
rm(lic); gc(FALSE)
} else msg("licitantes: arquivo já existe; leitura pulada")

# ---------------------------------------------------------------------------
# 2. lances_parser, agregado por item × etapa
# ---------------------------------------------------------------------------
segs <- function(x) {   # "AAAA-MM-DD HH:MM:SS" -> segundos desde 2020-01-01
  d <- as.integer(as.IDate(substr(x, 1, 10))) - as.integer(as.IDate("2020-01-01"))
  h <- as.integer(as.ITime(substr(x, 12, 19)))
  as.numeric(d) * 86400 + h
}
agrega <- function(d) {
  d[, ts := segs(data_hora)]
  d <- d[!is.na(ts)]
  d[, valido := fcoalesce(excluido, 0L) == 0L & !is.na(valor) & valor > 0]
  ini <- d[etapa == "aberta", .(t_ini_aberta = min(ts)), by = chave]
  d <- ini[d, on = "chave"]
  d[, em15 := fcoalesce(ts <= t_ini_aberta + 900, FALSE)]   # itens sem etapa aberta: NA → FALSE
  d[, `:=`(t_fim = max(ts)), by = .(chave, etapa)]
  d[, .(n_lances = sum(valido), n_lances_todos = .N, n_licitantes = uniqueN(chave_documento[valido]),
        t_primeiro = min(ts), t_ultimo = max(ts), melhor = if (any(valido)) min(valor[valido]) else NA_real_,
        melhor_15min = if (any(valido & em15)) min(valor[valido & em15]) else NA_real_,
        n_lances_15min = sum(valido & em15),
        n_lances_2min_finais = sum(valido & ts >= t_fim - 120),
        modo = modo_disputa[1]), by = .(chave, etapa)]
}
t0 <- Sys.time()
rs <- dbSendQuery(con, paste0("SELECT origem_banco, uasg, numero_compra, item, grupo, modo_disputa, etapa, data_hora, valor,
                               excluido, chave_documento FROM lances_parser", LIM))
out <- list(); resto <- NULL; n <- 0L
dir_partes <- file.path(DIR_TRAB, paste0("lances_partes", SUF))
unlink(dir_partes, recursive = TRUE); dir.create(dir_partes)
n_parte <- 0L
gravar_partes <- function() {   # agregados vão para o disco a cada 20 blocos: a memória não cresce
  if (!length(out)) return(invisible())
  n_parte <<- n_parte + 1L
  fst::write_fst(rbindlist(out), file.path(dir_partes, sprintf("parte_%04d.fst", n_parte)), compress = 50)
  out <<- list(); gc(FALSE)
}
repeat {
  d <- as.data.table(dbFetch(rs, n = BLOCO))
  fim <- !nrow(d)
  if (!fim) {
    d[, chave := chave_de(d)]
    d[, c("origem_banco", "uasg", "numero_compra", "item", "grupo") := NULL]
    n <- n + nrow(d)
  }
  if (fim) d <- if (is.null(resto)) d[0] else resto else if (!is.null(resto)) d <- rbind(resto, d)
  if (!nrow(d)) break
  if (!fim) {   # o último item do bloco pode continuar no próximo
    ult <- d$chave[nrow(d)]
    resto <- d[chave == ult]; d <- d[chave != ult]
  } else resto <- NULL
  if (nrow(d)) out[[length(out) + 1L]] <- agrega(d)
  if (length(out) %% 10 == 0 && length(out)) msg("lances: ", format(n, big.mark = ","), " linhas; ",
                                  sprintf("%.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins"))))
  if (length(out) >= 20) gravar_partes()
  if (fim) break
}
gravar_partes()
dbClearResult(rs)
dbDisconnect(con)
conferir_impressao(antes)
la <- rbindlist(lapply(sort(list.files(dir_partes, full.names = TRUE)), function(f) setDT(fst::read_fst(f)))); gc(FALSE)
la[, dup := .N, by = .(chave, etapa)]
msg(sprintf("lances: %s linhas lidas; %s itens × etapa; %d com blocos não contíguos; %.1f min",
            format(n, big.mark = ","), format(nrow(la), big.mark = ","), sum(la$dup > 1),
            as.numeric(difftime(Sys.time(), t0, units = "mins"))))
salvar_trab(la, paste0("lances_item_etapa", SUF))
salvar_json(list(banco = antes, linhas_lances = n, itens_etapa = nrow(la), dup = sum(la$dup > 1),
                 fim = format(Sys.time())), "X1_extracao", paste0("extracao_lances_licitantes", SUF))
fechar_log()
