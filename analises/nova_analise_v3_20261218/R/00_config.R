# =============================================================================
# 00_config.R — configuração da 3ª versão (auditoria; R, sobre pncp_v3.db)
#
# Carregado por todos os scripts com source("R/00_config.R") a partir da raiz
# "D:/nova analise". Define caminhos, pacotes, conexão somente leitura ao banco,
# registro (log) e funções de gravação. As funções estatísticas ficam em
# R/00_inferencia.R.
#
# 2ª versão (revisão a partir do parecer externo de 16/12/2026): lê os arquivos
# de trabalho da 1ª versão (D:/nova analise/trabalho, mesma extração do mesmo
# banco) SÓ PARA LEITURA, e grava tudo em D:/nova analise segunda versao.
# ler_trab() procura primeiro em trabalho/ da v2 e depois no da v1.
# =============================================================================

options(stringsAsFactors = FALSE, scipen = 6, width = 160,
        datatable.print.nrows = 50, warn = 1)

RAIZ      <- "D:/nova analise terceira versao"
RAIZ_V2   <- "D:/nova analise segunda versao"   # 2ª versão: só leitura
DIR_TRAB_V2 <- file.path(RAIZ_V2, "trabalho")
DIR_RES_V2  <- file.path(RAIZ_V2, "resultados")
RAIZ_V1   <- "D:/nova analise"                 # 1ª versão: só leitura
DIR_TRAB_V1 <- file.path(RAIZ_V1, "trabalho")
BANCO     <- "D:/pncp_v3.db"
DIR_R     <- file.path(RAIZ, "R")
DIR_TRAB  <- file.path(RAIZ, "trabalho")
DIR_RES   <- file.path(RAIZ, "resultados")
DIR_LOG   <- file.path(RAIZ, "logs")
DIR_NOTAS <- file.path(RAIZ, "notas")
DIR_FIG   <- file.path(RAIZ, "figuras")
SEMENTE   <- 20261218L                          # semente da 3ª versão
SEMENTE_V2 <- 20261217L                         # para reproduzir a 2ª versão

suppressPackageStartupMessages({
  library(DBI); library(RSQLite); library(data.table); library(fixest)
  library(jsonlite); library(fst)
})
setDTthreads(4L)
setFixest_nthreads(4L)
fst::threads_fst(4L)

# ---------------------------------------------------------------------------
# Registro (log): cada script abre o seu arquivo em logs/<nome>.log
# ---------------------------------------------------------------------------
.LOG <- new.env()
abrir_log <- function(nome) {
  .LOG$arquivo <- file.path(DIR_LOG, paste0(nome, ".log"))
  .LOG$inicio  <- Sys.time()
  cat(sprintf("\n===== %s — início %s =====\n", nome, format(.LOG$inicio)),
      file = .LOG$arquivo, append = TRUE)
  invisible(.LOG$arquivo)
}
msg <- function(...) {
  linha <- sprintf("[%s] %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), paste0(...))
  message(linha)
  if (!is.null(.LOG$arquivo)) cat(linha, "\n", file = .LOG$arquivo, append = TRUE, sep = "")
  invisible(linha)
}
fechar_log <- function() {
  dur <- difftime(Sys.time(), .LOG$inicio, units = "mins")
  msg(sprintf("fim; duração %.1f min; memória máx. R %.0f MB", as.numeric(dur),
              sum(gc()[, ncol(gc())])))
}

# ---------------------------------------------------------------------------
# Banco: somente leitura, com impressão digital antes e depois
# ---------------------------------------------------------------------------
impressao_banco <- function() {
  fi <- file.info(BANCO)
  list(arquivo = BANCO, bytes = as.character(fi$size),
       mtime = format(fi$mtime, "%Y-%m-%d %H:%M:%OS3"))
}
conectar <- function() {
  # mode=ro + immutable=1: o SQLite não cria journal nem bloqueio e não escreve nada.
  con <- dbConnect(RSQLite::SQLite(),
                   dbname = paste0("file:", BANCO, "?mode=ro&immutable=1"),
                   flags = RSQLite::SQLITE_RO)
  dbExecute(con, "PRAGMA query_only = 1")
  dbExecute(con, "PRAGMA cache_size = -400000")   # ~400 MB de cache de páginas
  dbExecute(con, "PRAGMA temp_store = 1")         # temporários em disco
  con
}
conferir_impressao <- function(antes) {
  depois <- impressao_banco()
  if (!identical(antes$bytes, depois$bytes) || !identical(antes$mtime, depois$mtime))
    stop("O banco mudou durante a execução: ", toJSON(list(antes = antes, depois = depois)))
  msg("impressão digital do banco conferida (tamanho e mtime iguais)")
  invisible(TRUE)
}

# ---------------------------------------------------------------------------
# Gravação
# ---------------------------------------------------------------------------
dir_res <- function(estudo) { d <- file.path(DIR_RES, estudo); dir.create(d, FALSE, TRUE); d }
salvar_csv <- function(x, estudo, nome) {
  f <- file.path(dir_res(estudo), paste0(nome, ".csv"))
  fwrite(as.data.table(x), f, bom = TRUE)   # BOM: abre certo no Excel
  msg("gravado ", f, " (", NROW(x), " linhas)")
  invisible(f)
}
salvar_json <- function(x, estudo, nome) {
  f <- file.path(dir_res(estudo), paste0(nome, ".json"))
  write_json(x, f, auto_unbox = TRUE, pretty = TRUE, digits = NA, na = "null")
  msg("gravado ", f)
  invisible(f)
}
salvar_trab <- function(x, nome) {
  f <- file.path(DIR_TRAB, paste0(nome, ".fst"))
  write_fst(as.data.table(x), f, compress = 60)
  msg("trabalho: ", f, " (", nrow(x), " linhas, ", round(file.size(f) / 2^20), " MB)")
  invisible(f)
}
caminho_trab <- function(arquivo) {
  for (d in c(DIR_TRAB, DIR_TRAB_V2, DIR_TRAB_V1)) { f <- file.path(d, arquivo); if (file.exists(f)) return(f) }
  file.path(DIR_TRAB, arquivo)
}
ler_rds <- function(nome) readRDS(caminho_trab(paste0(nome, ".rds")))
ler_trab <- function(nome, colunas = NULL) {
  f <- caminho_trab(paste0(nome, ".fst"))
  if (!file.exists(f)) stop("falta o arquivo de trabalho ", f, ": rode antes o script que o cria")
  read_fst(f, columns = colunas, as.data.table = TRUE)
}
existe_trab <- function(nome) file.exists(caminho_trab(paste0(nome, ".fst")))

# Itens do Compras.gov.br gravados em partes por 02_extrair.R
ler_itens <- function(colunas = NULL, desc = FALSE) {
  padrao <- if (desc) "^itens_desc_parte_\\d+\\.fst$" else "^itens_parte_\\d+\\.fst$"
  fs <- sort(list.files(DIR_TRAB_V1, padrao, full.names = TRUE))
  if (!length(fs)) stop("faltam as partes dos itens: rode R/02_extrair.R")
  rbindlist(lapply(fs, read_fst, columns = colunas, as.data.table = TRUE))
}

# Datas e períodos -----------------------------------------------------------
mes_num   <- function(d) { d <- as.IDate(d); year(d) * 12L + month(d) - 1L }   # índice mensal contínuo
mes_txt   <- function(m) sprintf("%04d-%02d", m %/% 12L, m %% 12L + 1L)
trim_num  <- function(d) { d <- as.IDate(d); year(d) * 4L + (month(d) - 1L) %/% 3L }
trim_txt  <- function(t) sprintf("%04dT%d", t %/% 4L, t %% 4L + 1L)

# ---------------------------------------------------------------------------
# 3ª versão: checkpoints, resultados da V2, figuras
# ---------------------------------------------------------------------------
ler_res_v2 <- function(modulo, arquivo) fread(file.path(DIR_RES_V2, modulo, arquivo))
checkpoint <- function(nome, expr) {          # avalia expr uma vez e guarda em trabalho/ck_<nome>.rds
  f <- file.path(DIR_TRAB, paste0("ck_", nome, ".rds"))
  if (file.exists(f)) { msg("checkpoint lido: ", nome); return(readRDS(f)) }
  v <- force(expr); saveRDS(v, f); msg("checkpoint gravado: ", nome); v
}
salvar_fig <- function(p, nome, w = 8, h = 5) {
  dir.create(DIR_FIG, FALSE, TRUE)
  f <- file.path(DIR_FIG, paste0(nome, ".png"))
  ggplot2::ggsave(f, p, width = w, height = h, dpi = 200, bg = "white")
  msg("figura ", f); invisible(f)
}
`%||%` <- function(a, b) if (is.null(a)) b else a
