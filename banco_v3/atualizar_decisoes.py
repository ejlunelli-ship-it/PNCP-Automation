"""Atualiza em D:\\pncp.db a situacao/resultado dos itens das compras que ainda tem item 'Em andamento'.

Consulta cada compra na API do PNCP (itens e resultados, como coleta_pncp.detalhar) e atualiza so os
campos de decisao. Nao cria compras novas.

Uso (cwd = PNCP-Automation, python -I):
  atualizar_decisoes.py --piloto N          mede velocidade, sem gravar
  atualizar_decisoes.py --montar            monta a fila de alvos (leitura de pncp.db)
  atualizar_decisoes.py --rodar [--threads 3] [--limite N]   processa a fila e grava em pncp.db
"""
import argparse
import sqlite3
import sys
import time
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, r"C:\Users\Absalão\Desktop\PNCP\PNCP(arquivos)\PNCP-Automation")
sys.stdout.reconfigure(encoding="utf-8", line_buffering=True)
import coleta_pncp as cp
from banco_unificado import linha_item, linha_resultado, resultado_principal, RESULTADOS
from pncp_arquivos import API, FalhaAPI

PNCP = "D:/pncp.db"
FILA = "D:/extracao_af_fa_2.1.0/atualiza_fila.db"
CAMPOS_ITEM = ["situacao_item", "homologado", "tem_resultado", "quantidade_resultado", "valor_unitario_resultado",
               "valor_total_resultado", "data_resultado", "data_atualizacao", "cod_fornecedor", "nome_fornecedor"]


def partes(controle):
    cnpj, resto = controle.split("-1-")
    seq, ano = resto.split("/")
    return cnpj, int(ano), int(seq)


def buscar(controle):
    cnpj, ano, seq = partes(controle)
    x = {"numeroControlePNCP": controle, "orgaoEntidade": {"cnpj": cnpj}, "anoCompra": ano, "sequencialCompra": seq}
    try:
        d = cp.detalhar(x)
        base = f"{API}/orgaos/{cnpj}/compras/{ano}/{seq}"
        r = cp._obter(base)
        cab = r.json() if r is not None and r.status_code == 200 and r.content else {}
        return controle, d["itens"], cab
    except FalhaAPI:
        return controle, None, None
    except Exception as e:  # resposta inesperada: nao derruba o processo
        return controle, None, {"erro": repr(e)}


def montar():
    f = sqlite3.connect(FILA)
    f.execute("create table if not exists alvos(numero_controle_pncp text primary key, fonte text, pub text, "
              "estado text, antes integer, depois integer, ts text)")
    c = sqlite3.connect(f"file:{PNCP}?mode=ro", uri=True)
    t0 = time.time()
    cs = {r[0]: (r[1], r[2]) for r in c.execute(
        "select numero_controle_pncp,fonte,data_publicacao from compras where modalidade_nome like 'Preg%Eletr%'")}
    n = 0
    for (controle,) in c.execute("select distinct numero_controle_pncp from itens where situacao_item='Em andamento'"):
        if controle in cs:
            f.execute("insert or ignore into alvos values(?,?,?,NULL,NULL,NULL,NULL)", (controle, cs[controle][0], cs[controle][1]))
            n += 1
    f.commit()
    print("alvos", n, round(time.time() - t0), "s", flush=True)
    print(f.execute("select fonte,count(*) from alvos group by 1").fetchall(), flush=True)


def piloto(n):
    c = sqlite3.connect(f"file:{PNCP}?mode=ro", uri=True)
    alvos = [r[0] for r in c.execute(
        "select numero_controle_pncp from compras where fonte='pncp' and modalidade_nome like 'Preg%Eletr%' "
        "and data_publicacao between '2026-08-01' and '2026-10-31' order by random() limit ?", (n,))]
    t0 = time.time()
    trans = {}
    chamadas_itens = 0
    with ThreadPoolExecutor(3) as ex:
        for controle, itens, cab in ex.map(buscar, alvos):
            if itens is None:
                trans["falha"] = trans.get("falha", 0) + 1
                continue
            for i in itens:
                chamadas_itens += 1
                banco = c.execute("select situacao_item from itens where numero_controle_pncp=? and numero_item=? and registro_principal=1",
                                  (controle, i["numeroItem"])).fetchone()
                k = (banco[0] if banco else "(novo)", i.get("situacaoCompraItemNome"))
                trans[k] = trans.get(k, 0) + 1
    dt = time.time() - t0
    print(f"piloto: {len(alvos)} compras, {chamadas_itens} itens em {dt:.0f}s ({dt / len(alvos):.1f}s/compra com 3 threads)")
    for k, v in sorted(trans.items(), key=lambda kv: -kv[1]):
        print(" ", k, v)


def gravar(con, controle, itens, cab):
    """Atualiza compra, itens e resultados de uma compra; devolve (em_andamento_antes, depois)."""
    antes = con.execute("select count(*) from itens where numero_controle_pncp=? and situacao_item='Em andamento'", (controle,)).fetchone()[0]
    fonte, uasg = con.execute("select fonte,uasg from compras where numero_controle_pncp=?", (controle,)).fetchone()
    depois = 0
    for i in itens:
        l = linha_item(controle, uasg, i)
        depois += l["situacao_item"] == "Em andamento"
        cur = con.execute(f"update itens set {', '.join(c + '=?' for c in CAMPOS_ITEM)} "
                          "where numero_controle_pncp=? and numero_item=? and registro_principal=1",
                          [l[c] for c in CAMPOS_ITEM] + [controle, l["numero_item"]])
        if cur.rowcount == 0 and not con.execute("select 1 from itens where numero_controle_pncp=? and numero_item=?", (controle, l["numero_item"])).fetchone():
            cols = list(l)
            con.execute(f"insert into itens ({', '.join(cols)}) values ({', '.join('?' * len(cols))})", [l[c] for c in cols])
        for r in i.get("resultados") or []:
            con.execute(f"insert or replace into resultados values ({', '.join('?' * len(RESULTADOS))})", linha_resultado(controle, r))
    existe = int(any(resultado_principal(i.get("resultados") or []) for i in itens))
    if fonte == "pncp":
        con.execute("update compras set existe_resultado=?, valor_total_homologado=coalesce(?,valor_total_homologado), "
                    "situacao_compra=coalesce(?,situacao_compra) where numero_controle_pncp=?",
                    (existe, cab.get("valorTotalHomologado"), cab.get("situacaoCompraNome"), controle))
    else:
        con.execute("update compras set existe_resultado=?, valor_total_homologado=coalesce(?,valor_total_homologado) "
                    "where numero_controle_pncp=?", (existe, cab.get("valorTotalHomologado"), controle))
    return antes, depois


def rodar(threads, limite):
    f = sqlite3.connect(FILA)
    con = sqlite3.connect(PNCP, timeout=600)
    pend = [r[0] for r in f.execute("select numero_controle_pncp from alvos where estado is null order by pub desc" + (f" limit {limite}" if limite else ""))]
    print("pendentes", len(pend), flush=True)
    t0, feitos, LOTE = time.time(), 0, 200
    with ThreadPoolExecutor(threads) as ex:
        for k in range(0, len(pend), LOTE):
            lote = pend[k:k + LOTE]
            res = list(ex.map(buscar, lote))
            con.execute("begin")
            marcas = []
            for controle, itens, cab in res:
                if itens is None:
                    marcas.append(("falha", None, None, controle))
                elif not itens:
                    marcas.append(("sem_itens", None, None, controle))
                else:
                    a, d = gravar(con, controle, itens, cab or {})
                    marcas.append(("ok", a, d, controle))
            con.commit()
            f.executemany("update alvos set estado=?, antes=?, depois=?, ts=datetime('now') where numero_controle_pncp=?", [(m[0], m[1], m[2], m[3]) for m in marcas])
            f.commit()
            feitos += len(lote)
            if (k // LOTE) % 5 == 4:
                print(f"{feitos}/{len(pend)} em {time.time() - t0:.0f}s", flush=True)
    print(f.execute("select estado,count(*),sum(antes),sum(depois) from alvos group by 1").fetchall(), flush=True)
    print("FIM", flush=True)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--piloto", type=int)
    p.add_argument("--montar", action="store_true")
    p.add_argument("--rodar", action="store_true")
    p.add_argument("--threads", type=int, default=3)
    p.add_argument("--limite", type=int)
    a = p.parse_args()
    if a.piloto:
        piloto(a.piloto)
    if a.montar:
        montar()
    if a.rodar:
        rodar(a.threads, a.limite)
