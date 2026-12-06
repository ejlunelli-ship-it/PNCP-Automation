"""Funcoes comuns da medicao de cobertura do numero de licitantes (05/12/2026). Somente leitura dos bancos."""
import os, sqlite3
from pathlib import Path
import pandas as pd

RAIZ = Path(__file__).resolve().parents[3]          # PNCP(arquivos)
BANCOS = {"A": Path("D:/aberto_parser-2.1.0.db"), "AF": Path("D:/aberto-fechado_parser-1.9.1.db")}


def impressao(p):
    s = os.stat(p)
    return {"bytes": s.st_size, "mtime_ns": s.st_mtime_ns}


def chave(id_compra):
    """idCompra (17 digitos: UASG 6 + modalidade 2 + numero 5 + ano 4) -> (uasg, numero_compra 'N/AAAA')."""
    s = str(id_compra)
    if len(s) != 17 or not s.isdigit():
        return None, None
    return str(int(s[:6])), f"{int(s[8:13])}/{s[13:]}"   # UASG sem zero a esquerda, como nos bancos


def buscar(modo, itens):
    """itens: DataFrame com idCompra e item. Devolve uma linha por (idCompra, item) com campos do banco do modo."""
    k = itens[["idCompra", "item"]].drop_duplicates().copy()
    kk = [chave(x) for x in k.idCompra]
    k["uasg"] = [a for a, _ in kk]
    k["numero_compra"] = [b for _, b in kk]
    k = k.dropna(subset=["uasg"])
    con = sqlite3.connect(f"file:{BANCOS[modo].as_posix()}?mode=ro&immutable=1", uri=True)
    con.execute("create temp table k(uasg text, numero_compra text, item integer)")
    con.executemany("insert into temp.k values (?,?,?)", list(zip(k.uasg, k.numero_compra, k["item"].astype(int))))
    extra = ", i.quantidade_licitantes" if modo == "A" else ", null as quantidade_licitantes"
    r = pd.read_sql_query(
        f"""select i.uasg, i.numero_compra, i.item, i.modalidade_compra, i.modo_disputa, i.status_extracao,
                   i.quantidade_fornecedores{extra}, i.versao_parser, i.situacao_item, i.resultado
            from temp.k join itens i on i.uasg = k.uasg and i.numero_compra = k.numero_compra and i.item = k.item""", con)
    con.close()
    r = r.merge(k, on=["uasg", "numero_compra", "item"])
    r["lic"] = pd.to_numeric(r.quantidade_fornecedores, errors="coerce")
    # mesma chave com modalidades diferentes: fica a de pregao se houver; senao sinaliza
    r["n_lin"] = r.groupby(["idCompra", "item"]).uasg.transform("size")
    r["ok"] = r.status_extracao.eq("OK") & r.lic.gt(0)
    return r
