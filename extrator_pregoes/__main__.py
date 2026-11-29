"""CLI: python -m extrator_pregoes [pasta] [--saida arquivo.xlsx] [--db arquivo.db] ..."""

import argparse
import logging
import sys
from pathlib import Path

from config import DADOS
from extrator_homologacao.__main__ import configurar_log, dados_das_compras, pasta_de
from extrator_homologacao.selecao import id_compra, selecionar

from . import VERSAO_PARSER
from .banco import gravar
from .excel import gerar_excel
from .lote import descobrir_pdfs, processar_lote

PASTA_PADRAO = DADOS / "filtrados"
SAIDA_PADRAO = DADOS / "extracao" / "pregoes.xlsx"


def main(argv=None):
    ap = argparse.ArgumentParser(
        description="Extrai os relatórios de pregão (Aberto, Aberto/Fechado e Fechado/Aberto) e todos os licitantes.")
    ap.add_argument("pasta", nargs="?", default=PASTA_PADRAO, type=Path, help=f"pasta com os PDFs (padrão: {PASTA_PADRAO})")
    ap.add_argument("--saida", default=SAIDA_PADRAO, type=Path, help=f"arquivo Excel (padrão: {SAIDA_PADRAO})")
    ap.add_argument("--db", type=Path, help="banco SQLite (padrão: --saida com extensão .db)")
    ap.add_argument("--padrao", default="*.pdf", help='glob dos arquivos, ex.: "relatorio-termo-homologacao-*.pdf"')
    ap.add_argument("--todos", action="store_true",
                    help="não escolhe um relatório por item (homologação ou julgamento); o SQLite não é atualizado")
    ap.add_argument("--reprocessar", action="store_true", help="ignora o cache e extrai todos os PDFs novamente")
    ap.add_argument("--sem-ocr", action="store_true", help="não tenta OCR em PDFs sem camada de texto")
    ap.add_argument("--workers", type=int, default=1, help="processos paralelos (padrão: 1)")
    args = ap.parse_args(argv)

    configurar_log(args.saida.with_suffix(".log"))
    log = logging.getLogger("extrator_pregoes")
    log.info("início - versão do parser %s - pasta %s", VERSAO_PARSER, args.pasta)

    pdfs = descobrir_pdfs(args.pasta, args.padrao)
    if not args.todos:
        pdfs = selecionar(pdfs)
    if not pdfs:
        print(f"Nenhum PDF encontrado em {args.pasta} ({args.padrao})")
        return 1

    registros, licitantes, lances = processar_lote(
        pdfs, cache_path=args.saida.with_name(args.saida.stem + ".cache.json"),
        reprocessar=args.reprocessar, ocr=not args.sem_ocr, workers=args.workers)
    compras = dados_das_compras(args.pasta, PASTA_PADRAO)
    vazio = {"esfera": None, "uf": None}
    pasta_raiz = Path(args.pasta)
    registros = [r.model_copy(update={"pasta": _pasta(p, pasta_raiz), **compras.get(id_compra(p), vazio)})
                 for r, p in zip(registros, pdfs)]
    gerar_excel(registros, licitantes, lances, args.saida)

    db = args.db or args.saida.with_suffix(".db")
    if args.todos:
        print(f"--todos: SQLite não atualizado ({db})")
    else:
        itens, sem_chave, n_lic, n_lan = gravar(registros, licitantes, lances, db)
        extra = f", {sem_chave} sem uasg/compra/item ignorado(s)" if sem_chave else ""
        log.info("sqlite - %d item(ns), %d licitante(s) e %d lance(s) gravado(s)%s - %s", itens, n_lic, n_lan, extra, db)
        print(f"SQLite: {itens} item(ns), {n_lic} licitante(s) e {n_lan} lance(s) gravado(s){extra} -> {db}")

    contagem = {}
    for r in registros:
        contagem[r.status_extracao] = contagem.get(r.status_extracao, 0) + 1
    resumo = ", ".join(f"{s}: {n}" for s, n in sorted(contagem.items()))
    log.info("fim - %d PDF(s) - %s - %s", len(registros), resumo, args.saida)
    print(f"{len(registros)} PDF(s) processados ({resumo}); {len(licitantes)} licitante(s); {len(lances)} lance(s) -> {args.saida}")
    print(f"Log: {args.saida.with_suffix('.log')}")
    return 0


def _pasta(pdf, raiz):
    try:
        return pasta_de(pdf, raiz)
    except ValueError:
        return None


if __name__ == "__main__":
    sys.exit(main())
