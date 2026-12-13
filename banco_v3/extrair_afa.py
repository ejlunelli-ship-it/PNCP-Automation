"""Extrai um mes de AF ou FA (PDFs novos baixados em 08-09/12/2026) com extrator_pregoes (parser 2.1.0), gravando no banco em lotes e revisando ao final.
Sem Excel e sem cache em disco. Retomavel: PDFs ja gravados (mesmo arquivo e parser) sao pulados.
Uso: python -I extrair_afa.py aberto-fechado|fechado-aberto AAAA-MM [workers]   (cwd = PNCP-Automation)"""
import logging
import os
import sqlite3
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path.cwd()))
from config import DADOS
from extrator_homologacao.__main__ import configurar_log, dados_das_compras, pasta_de
from extrator_homologacao.selecao import id_compra, selecionar
from extrator_pregoes import VERSAO_PARSER
from extrator_pregoes.banco import gravar
from extrator_pregoes.lote import descobrir_pdfs, processar_lote
from extrator_pregoes.modelo import CHAVE_ITEM

OUT = Path("D:/extracao_af_fa_2.1.0")
DB = Path("D:/af_fa_parser-2.1.0.db")
LOTE = 500
RAIZ = os.environ.get("AFA_RAIZ", r"D:\PNCP_aberto\filtrados")  # raiz dos PDFs (padrao: downloads novos; backup: D:\PNCP - BACKUP)


def ja_gravados(mes_pasta):
    """arquivo_origem dos itens deste mes ja gravados pelo parser atual."""
    if not DB.exists():
        return set()
    with sqlite3.connect(DB) as con:
        try:
            return {r[0] for r in con.execute(
                "SELECT arquivo_origem FROM itens WHERE versao_parser=? AND arquivo_origem LIKE ?",
                (VERSAO_PARSER, f"%{mes_pasta}%"))}
        except sqlite3.OperationalError:
            return set()


def revisar(modo, mes, n_pdfs):
    """Revisao ao final do mes, direto no banco, com indices em arquivo_origem (faixa, sem varrer a tabela).
    O integrity_check do banco inteiro fica para o fim de todos os meses (varre o arquivo todo)."""
    ini = f"{RAIZ}\\{modo}_{mes}\\"
    fim = ini[:-1] + "]"  # "]" vem logo depois de "\" na ordem dos caracteres
    faixa = "arquivo_origem >= ? AND arquivo_origem < ?"
    chave = ", ".join(CHAVE_ITEM)
    with sqlite3.connect(DB) as con:
        for t in ("itens", "licitantes", "lances"):
            con.execute(f"CREATE INDEX IF NOT EXISTS idx_{t}_arquivo_origem ON {t}(arquivo_origem)")
        itens = con.execute(f"SELECT COUNT(*) FROM itens WHERE {faixa}", (ini, fim)).fetchone()[0]
        status = dict(con.execute(f"SELECT status_extracao, COUNT(*) FROM itens WHERE {faixa} GROUP BY 1", (ini, fim)))
        versoes = [r[0] for r in con.execute(f"SELECT DISTINCT versao_parser FROM itens WHERE {faixa}", (ini, fim))]
        modos = dict(con.execute(f"SELECT COALESCE(modo_disputa,'?'), COUNT(*) FROM itens WHERE {faixa} GROUP BY 1",
                                 (ini, fim)))
        lics = con.execute(f"SELECT COUNT(*) FROM licitantes WHERE {faixa}", (ini, fim)).fetchone()[0]
        lans = con.execute(f"SELECT COUNT(*) FROM lances WHERE {faixa}", (ini, fim)).fetchone()[0]
        com_lic = set(con.execute(f"SELECT DISTINCT {chave} FROM licitantes WHERE {faixa}", (ini, fim)))
        sem_lic = sum(1 for r in con.execute(
            f"SELECT {chave} FROM itens WHERE {faixa} AND resultado IS NOT 'DESERTO' AND status_extracao<>'ERRO'",
            (ini, fim)) if r not in com_lic)
    ok = versoes == [VERSAO_PARSER] and itens > 0
    txt = (f"{modo} {mes}{os.environ.get('AFA_TAG', '')} REVISAO: {n_pdfs} PDFs selecionados; {itens} itens no banco (status {status}; modos {modos}); "
           f"{lics} licitantes, {lans} lances; itens nao desertos sem licitantes: {sem_lic}; versoes {versoes}")
    return txt, ok

def main():
    modo, mes = sys.argv[1], sys.argv[2]
    workers = int(sys.argv[3]) if len(sys.argv) > 3 else 4
    pasta = Path(RAIZ) / f"{modo}_{mes}"
    configurar_log(OUT / f"{modo}_{mes}{os.environ.get('AFA_TAG', '')}.log")
    log = logging.getLogger("extrair_mes")
    log.info("inicio %s parser %s workers %d lote %d", mes, VERSAO_PARSER, workers, LOTE)
    pdfs = selecionar(descobrir_pdfs(pasta, "*.pdf"))
    feitos = ja_gravados(f"{modo}_{mes}")
    pend = [p for p in pdfs if str(p) not in feitos]
    log.info("%d PDFs selecionados, %d ja gravados, %d a processar", len(pdfs), len(pdfs) - len(pend), len(pend))
    compras = dados_das_compras(pasta, DADOS / "filtrados")
    vazio = {"esfera": None, "uf": None}

    def _p(p):
        try:
            return pasta_de(p, pasta)
        except ValueError:
            return None

    t0 = time.time()
    for i in range(0, len(pend), LOTE):
        lote = pend[i:i + LOTE]
        regs, lics, lans = processar_lote(lote, cache_path=None, ocr=True, workers=workers)
        regs = [r.model_copy(update={"pasta": _p(p), **compras.get(id_compra(p), vazio)}) for r, p in zip(regs, lote)]
        itens, sem_chave, n_lic, n_lan = gravar(regs, lics, lans, DB)
        log.info("lote %d-%d/%d gravado: %d itens, %d licitantes, %d lances (%d sem chave); %.0f min",
                 i + 1, i + len(lote), len(pend), itens, n_lic, n_lan, sem_chave, (time.time() - t0) / 60)

    txt, ok = revisar(modo, mes, len(pdfs))
    log.info(txt)
    with open(OUT / "resultado_meses.log", "a", encoding="utf-8") as f:
        f.write(f"{time.strftime('%Y-%m-%dT%H:%M:%S')} {txt}\n")
    sys.exit(0 if ok else 3)


if __name__ == "__main__":
    main()
