"""Liga o número de licitantes (bancos de PDFs, somente leitura) aos itens do Compras.gov.br de D:/pncp_v2.db.
Saída: D:/efeito_licitantes_trabalho/lic.parquet (ncp, numero_item, lic, modo_banco, status_extracao). Impressão dos bancos antes e depois."""
import json, os, sqlite3, time
import pandas as pd
SAIDA = "D:/efeito_licitantes_trabalho"
BANCOS = {"A": "D:/aberto_parser-2.1.0.db", "AF": "D:/aberto-fechado_parser-1.9.1.db"}
V2 = "D:/pncp_v2.db"
imp = lambda p: {"bytes": os.stat(p).st_size, "mtime_ns": os.stat(p).st_mtime_ns}
antes = {k: imp(v) for k, v in {**BANCOS, "v2": V2}.items()}
t0 = time.time()
con = sqlite3.connect(f"file:{V2}?mode=ro&immutable=1", uri=True)
m = pd.read_sql_query("select numero_controle_pncp as ncp, id_compra from compras where fonte='dados_abertos' and id_compra is not null", con)
con.close()
m = m[m.id_compra.str.len().eq(17) & m.id_compra.str.isdigit()].copy()
m["uasg"] = m.id_compra.str[:6].astype(int).astype(str)
m["numero_compra"] = m.id_compra.str[8:13].astype(int).astype(str) + "/" + m.id_compra.str[13:]
print("compras", len(m), flush=True)
partes = []
for modo, p in BANCOS.items():
    c = sqlite3.connect(f"file:{p}?mode=ro&immutable=1", uri=True)
    b = pd.read_sql_query("select uasg, numero_compra, item, status_extracao, modo_disputa, quantidade_fornecedores from itens where status_extracao='OK'", c)
    c.close()
    b["uasg"] = b.uasg.astype(str); b["lic"] = pd.to_numeric(b.quantidade_fornecedores, errors="coerce"); b["modo_banco"] = modo
    print(modo, "itens OK", len(b), time.time() - t0, flush=True)
    partes.append(b[["uasg", "numero_compra", "item", "lic", "modo_banco", "modo_disputa"]])
b = pd.concat(partes)
b = b[b.lic > 0]
j = b.merge(m[["ncp", "uasg", "numero_compra"]], on=["uasg", "numero_compra"], how="inner")
j = j.rename(columns={"item": "numero_item"})
dup = int(j.duplicated(["ncp", "numero_item"]).sum())
j = j.sort_values("lic", ascending=False).drop_duplicates(["ncp", "numero_item"])[["ncp", "numero_item", "lic", "modo_banco", "modo_disputa"]]
j["numero_item"] = j.numero_item.astype(float)
j.to_parquet(f"{SAIDA}/lic.parquet", index=False)
depois = {k: imp(v) for k, v in {**BANCOS, "v2": V2}.items()}
meta = {"itens_lic": len(j), "duplicados_removidos": dup, "inalterado": antes == depois, "segundos": time.time() - t0}
json.dump(meta, open(f"{SAIDA}/extracao_lic_meta.json", "w"), indent=1)
print(meta, j.modo_banco.value_counts().to_dict())
