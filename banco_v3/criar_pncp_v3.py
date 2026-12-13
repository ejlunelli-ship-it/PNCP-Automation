"""Cria D:\\pncp_v3.db integrando D:\\pncp.db, D:\\aberto_parser-2.1.0.db e D:\\af_fa_parser-2.1.0.db.

Segue o desenho da v2 (itens_integrados + integracao_parser), so pregoes eletronicos, e traz tambem
licitantes e lances dos dois parsers. Nenhuma das tres fontes e alterada. Grava em .tmp e renomeia no fim.
Recusa sobrescrever a saida. Uso (cwd qualquer, python -I): criar_pncp_v3.py
"""
import csv
import glob
import json
import os
import re
import shutil
import sqlite3
import sys
import time
from datetime import datetime

sys.stdout.reconfigure(encoding="utf-8", line_buffering=True)
PNCP = "D:/pncp.db"
FONTES_PARSER = {"aberto": "D:/aberto_parser-2.1.0.db", "af_fa": "D:/af_fa_parser-2.1.0.db"}
SAIDA = "D:/pncp_v3.db"
TMP = SAIDA + ".tmp"
IDS_API = "D:/extracao_af_fa_2.1.0/api_ids_total.db"
LISTAS = "C:/Users/Absalão/Desktop/PNCP/PNCP(arquivos)/PNCP-Automation/registro/"
RX_ID = re.compile(r"_(\d{17})[\\/]")
T0 = time.time()


def log(*a):
    print(f"[{time.time() - T0:7.0f}s]", *a, flush=True)


if os.path.exists(SAIDA) or os.path.exists(TMP):
    sys.exit("saida ja existe; nao sobrescrevo")
for p in [PNCP] + list(FONTES_PARSER.values()):
    if not os.path.exists(p):
        sys.exit(f"falta {p}")
log("espaco livre em D:", round(shutil.disk_usage("D:/").free / 2**30), "GB")

# A. copia do pncp.db
log("copiando pncp.db")
shutil.copyfile(PNCP, TMP)
c = sqlite3.connect(TMP, uri=True)
c.execute("PRAGMA journal_mode=OFF")
c.execute("PRAGMA synchronous=OFF")
c.execute("PRAGMA temp_store=FILE")
c.execute("PRAGMA cache_size=-200000")
meta = {"fontes": [PNCP] + list(FONTES_PARSER.values()), "criado_em": datetime.now().isoformat(timespec="seconds")}

# B. somente pregoes eletronicos (como a v2)
log("filtrando pregoes eletronicos")
c.execute("create temp table excluir as select numero_controle_pncp from compras where modalidade_nome not like 'Preg%Eletr%'")
c.execute("create index temp.ix_excluir on excluir(numero_controle_pncp)")
rem = {}
for t in ("itens", "resultados", "relatorios_pdf", "busca_pdf", "compras_duplicadas", "compras"):
    rem[t] = c.execute(f"delete from {t} where numero_controle_pncp in (select numero_controle_pncp from excluir)").rowcount
rem["coleta_pncp_meses"] = c.execute("delete from coleta_pncp_meses").rowcount
c.commit()
meta["removidos_nao_eletronicos"] = rem
log("removidos", rem)

# C. extracao_parser, licitantes_parser, lances_parser
for nome, caminho in FONTES_PARSER.items():
    c.execute(f"attach database 'file:{caminho}?mode=ro' as {nome}")
cols_itens = [r[1] for r in c.execute("pragma af_fa.table_info(itens)")]
assert cols_itens == [r[1] for r in c.execute("pragma aberto.table_info(itens)")], "colunas de itens diferem"
defs = {r[1]: (r[2] or "") for r in c.execute("pragma af_fa.table_info(itens)")}
pk_itens = [r[1] for r in sorted(c.execute("pragma af_fa.table_info(itens)"), key=lambda r: r[5]) if r[5]]
col_sql = ", ".join(f'"{n}" {defs[n]}' for n in cols_itens)
c.execute(f"create table extracao_parser (parser_rowid INTEGER PRIMARY KEY, origem_banco TEXT NOT NULL, {col_sql}, "
          f"UNIQUE (origem_banco, {', '.join(pk_itens)}))")
lista = ", ".join(f'"{n}"' for n in cols_itens)
for nome in FONTES_PARSER:
    n = c.execute(f"insert into extracao_parser (origem_banco, {lista}) select '{nome}', {lista} from {nome}.itens").rowcount
    c.commit()
    log("extracao_parser", nome, n)
meta["extracao_parser"] = c.execute("select origem_banco,count(*) from extracao_parser group by 1").fetchall()

for tabela in ("licitantes", "lances"):
    info = list(c.execute(f"pragma af_fa.table_info({tabela})"))
    assert [r[1] for r in info] == [r[1] for r in c.execute(f"pragma aberto.table_info({tabela})")], f"colunas de {tabela} diferem"
    cols = [r[1] for r in info]
    pk = [r[1] for r in sorted(info, key=lambda r: r[5]) if r[5]]
    sql = ", ".join(f'"{r[1]}" {r[2] or ""}' for r in info)
    c.execute(f"create table {tabela}_parser (origem_banco TEXT NOT NULL, {sql})")
    lst = ", ".join(f'"{n}"' for n in cols)
    for nome in FONTES_PARSER:
        n = c.execute(f"insert into {tabela}_parser select '{nome}', {lst} from {nome}.{tabela}").rowcount
        c.commit()
        log(f"{tabela}_parser", nome, n)
    c.execute(f"create unique index {tabela}_parser_chave on {tabela}_parser (origem_banco, {', '.join(pk)})")
    log("indice unico", tabela)
    c.execute(f"create index {tabela}_parser_documento on {tabela}_parser (chave_documento)")
    c.commit()
    meta[f"{tabela}_parser"] = c.execute(f"select origem_banco,count(*) from {tabela}_parser group by 1").fetchall()
    log("indice documento", tabela)
for nome in FONTES_PARSER:
    c.execute(f"detach database {nome}")

# D. mapa id_compra -> numero_controle_pncp
log("montando mapa id_compra")
c.execute("create table mapa_id_compra (id_compra TEXT NOT NULL, numero_controle_pncp TEXT NOT NULL, fonte_mapa TEXT, PRIMARY KEY (id_compra, numero_controle_pncp))")
c.execute("insert or ignore into mapa_id_compra select id_compra, numero_controle_pncp, 'pncp.db' from compras where id_compra is not null")
ap = sqlite3.connect(f"file:{IDS_API}?mode=ro", uri=True)
pares = [(i, n, "api") for n, i in ap.execute("select numero_controle_pncp,id_compra from ids where id_compra is not null")]
for d in ("compras", "compras_aberto", "compras_fechado-aberto"):
    for p in glob.glob(LISTAS + d + "/*.csv"):
        for r in csv.DictReader(open(p, encoding="utf-8")):
            if r["idCompra"]:
                pares.append((r["idCompra"], r["numeroControlePNCP"], "lista_" + d))
dup = dict(c.execute("select numero_controle_pncp,duplicata_de from compras_duplicadas"))
presentes = {r[0] for r in c.execute("select numero_controle_pncp from compras")}
novos = 0
for idc, nc, fonte in pares:
    if nc not in presentes:
        nc = dup.get(nc)
        if nc is None or nc not in presentes:
            continue
        fonte += "+duplicata"
    novos += c.execute("insert or ignore into mapa_id_compra values (?,?,?)", (idc, nc, fonte)).rowcount
c.commit()
log("mapa", c.execute("select count(*),count(distinct id_compra) from mapa_id_compra").fetchone(), "novos", novos)
del pares, dup, presentes

# E. integracao_parser
log("integrando")
c.execute("create table integracao_parser (parser_rowid INTEGER PRIMARY KEY, origem_banco TEXT, id_compra TEXT, numero_item INTEGER, "
          "metodo TEXT, status TEXT, numero_controle_pncp TEXT, candidatos INTEGER)")
mapa = {}
for idc, nc in c.execute("select id_compra,numero_controle_pncp from mapa_id_compra"):
    mapa.setdefault(idc, []).append(nc)
fallback = {}
for u, nc_, ano, nc in c.execute("select uasg,numero_compra,ano_compra,numero_controle_pncp from compras where uasg is not null"):
    fallback.setdefault((u, str(nc_), ano), []).append(nc)
resumo = {}
n = 0
ultimo = 0
while True:
    pagina = c.execute("select parser_rowid, origem_banco, arquivo_origem, item from extracao_parser "
                       "where parser_rowid > ? order by parser_rowid limit 50000", (ultimo,)).fetchall()
    if not pagina:
        break
    lote = []
    for rowid, origem, arq, item in pagina:
        m = RX_ID.search(arq or "")
        idc = m.group(1) if m else None
        cand, metodo = [], None
        if idc and idc in mapa:
            cand, metodo = mapa[idc], "id_compra"
        elif idc:
            cand = fallback.get((idc[:6], idc[8:13], int(idc[13:17])), [])
            metodo = "uasg_modalidade_numero_ano"
        if len(cand) == 1 and item is not None:
            existe = c.execute("select 1 from itens where numero_controle_pncp=? and numero_item=? limit 1", (cand[0], item)).fetchone()
            status, nc = ("associado", cand[0]) if existe else ("item_ausente", cand[0])
        elif len(cand) > 1:
            status, nc = "compra_ambigua", None
        else:
            status, nc = "compra_ausente", None
        resumo[(metodo, status)] = resumo.get((metodo, status), 0) + 1
        lote.append((rowid, origem, idc, item, metodo, status, nc, len(cand)))
    c.executemany("insert into integracao_parser values (?,?,?,?,?,?,?,?)", lote)
    c.commit()
    ultimo = pagina[-1][0]
    n += len(pagina)
    if n % 500000 < 50000:
        log("integrados", n)

c.execute("create index ix_integracao_item on integracao_parser(numero_controle_pncp, numero_item, status)")
c.execute("create index ix_integracao_compra on integracao_parser(id_compra)")
c.commit()
meta["associacoes"] = {f"{k[0]}|{k[1]}": v for k, v in resumo.items()}
log("associacoes", meta["associacoes"])

# F. view itens_integrados
log("criando view")
itens_cols = [r[1] for r in c.execute("pragma table_info(itens)")]
sub = {"melhor_lance_modo_aberto": "melhor_lance_modo_aberto", "melhor_lance_modo_fechado": "melhor_lance_modo_fechado",
       "melhor_lance_desempate": "melhor_lance_desempate", "lance_aceito": "lance_aceito",
       "valor_negociado_aceito": "valor_negociado_aceito", "valor_estimado_pdf": "valor_estimado",
       "quantidade_fornecedores": "quantidade_fornecedores", "status_extracao": "status_extracao",
       "erros_extracao": "erros_extracao", "versao_parser": "versao_parser", "arquivo_origem": "arquivo_origem"}
partes = []
for col in itens_cols:
    if col in sub:
        partes.append(f'CASE WHEN p.parser_rowid IS NOT NULL THEN e."{sub[col]}" ELSE i."{col}" END AS "{col}"')
    else:
        partes.append(f'i."{col}"')
partes += [f'e."{col}" AS "parser_{col}"' for col in cols_itens]
partes += ['e."origem_banco" AS parser_origem_banco', "p.parser_rowid AS integracao_parser_rowid"]
c.execute("create view itens_integrados as select " + ", ".join(partes) +
          " from itens i left join integracao_parser p on p.numero_controle_pncp=i.numero_controle_pncp "
          "and p.numero_item=i.numero_item and p.status='associado' left join extracao_parser e on e.parser_rowid=p.parser_rowid")
c.execute("create view parser_nao_associados as select p.*, e.* from integracao_parser p "
          "join extracao_parser e on e.parser_rowid=p.parser_rowid where p.status<>'associado'")
c.execute("create table integracao_metadados (chave TEXT PRIMARY KEY, valor TEXT)")
meta["contagens"] = {t: c.execute(f"select count(*) from {t}").fetchone()[0]
                     for t in ("compras", "itens", "resultados", "compras_duplicadas", "extracao_parser", "integracao_parser", "mapa_id_compra")}
meta["politica"] = ("Tabelas PNCP preservadas (so pregoes eletronicos); view itens_integrados substitui campos de extracao pelo parser "
                    "associado e expoe parser_*. Todos os registros dos parsers preservados em extracao_parser, licitantes_parser e lances_parser.")
c.execute("insert into integracao_metadados values ('relatorio', ?)", (json.dumps(meta, ensure_ascii=False),))
c.commit()
log("contagens", meta["contagens"])
c.execute("PRAGMA optimize")
c.close()
os.replace(TMP, SAIDA)
log("FIM_CRIACAO (integrity/quick_check nao executado)", SAIDA, round(os.path.getsize(SAIDA) / 2**30, 1), "GB")
