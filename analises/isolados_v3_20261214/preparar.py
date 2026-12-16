"""Monta as amostras analíticas (escrito do zero em 14/12/2026; ver protocolo.md §2–§3).

Entrada: D:/isolados_v3_trabalho/itens.parquet e parser.parquet (de extrair.py).
Saída: dec_<ms>.parquet (itens decididos) e prec_<ms>.parquet (itens de preço com benchmarks) para ms = M, S;
mapas.json (rótulos dos códigos) e funil.csv.  Uso: python preparar.py
"""
import json
import os
import sys

import numpy as np
import pandas as pd
import pyarrow as pa
import pyarrow.compute as pc
import pyarrow.parquet as pq

import fe

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

TRAB = "D:/isolados_v3_trabalho"
RES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "resultados")
LIM = 100 * np.log(10)
os.makedirs(RES, exist_ok=True)
MODOS = {"Aberto": 0, "Aberto-Fechado": 1, "Fechado-Aberto": 2}
funil = []


def reg(ms, rotulo, d, col="sigilo"):
    funil.append({"ms": ms, "etapa": rotulo, "itens": len(d), "sigilosos": int((d[col] == 1).sum()),
                  "srp": int((d["srp"] == 1).sum())})
    print(ms, rotulo, len(d), flush=True)


def carregar(ms):
    arq = f"{TRAB}/itens.parquet"
    esq = pq.ParquetFile(arq).schema_arrow
    texto = [c for c in esq.names if pa.types.is_string(esq.field(c).type)]
    t = pq.read_table(arq, read_dictionary=texto)
    funil.append({"ms": ms, "etapa": "itens dados_abertos, registro_principal = 1", "itens": t.num_rows,
                  "sigilosos": int(pc.sum(pc.equal(t["sigilo"], 1)).as_py() or 0),
                  "srp": int(pc.sum(pc.equal(t["srp"], 1)).as_py() or 0)})
    m = pc.equal(t["ms"].cast(pa.string()), ms)
    m = pc.and_(m, pc.is_valid(t["catmat_txt"]))
    m = pc.and_(m, pc.is_in(t["sigilo"], value_set=pa.array([0.0, 1.0])))
    m = pc.and_(m, pc.is_in(t["srp"], value_set=pa.array([0.0, 1.0])))
    m = pc.and_(m, pc.is_in(t["modo"].cast(pa.string()), value_set=pa.array(list(MODOS))))
    m = pc.and_(m, pc.is_valid(t["data_publicacao"]))
    t = t.filter(m)
    d = t.to_pandas(self_destruct=True, split_blocks=True)
    return d


def construir(ms, mapas):
    d = carregar(ms)
    reg(ms, "com catálogo, sigilo, SRP, modo e data conhecidos", d)
    s = d.data_publicacao.astype(str)
    d["ano"] = s.str[:4].astype(int)
    mm = s.str[5:7].astype(int)
    d["mes"] = d.ano * 12 + mm - 1
    d["tri"] = d.ano * 4 + (mm - 1) // 3
    unid = d.unid.astype(str).str.upper().str.strip()
    d["produto"] = fe.codif(d.catmat_txt.astype(str).to_numpy(), unid.to_numpy())
    d["cnpj_txt"] = d.cnpj.astype(object).where(d.cnpj.notna(), "NA").astype(str)
    d["cnpj"] = pd.factorize(d.cnpj_txt)[0].astype(np.int32)
    d["uasg"] = pd.factorize(d.uasg.astype(str))[0].astype(np.int32)
    d["uf"] = pd.factorize(d.uf.astype(str))[0].astype(np.int32)
    esf, mapas["esfera"] = pd.factorize(d.esfera.astype(str))
    d["esfera"] = esf.astype(np.int8)
    d["grupo2"] = pd.factorize(d.classe_txt.astype(str).str[:2])[0].astype(np.int16)
    d["lnq"] = np.log(d.quantidade.where(d.quantidade > 0))
    d["ln_vte"] = np.log(d.vte.where(d.vte > 0))
    ben = d.beneficio.astype(str)
    d["me_epp"] = ben.str.contains("ME/EPP").astype(np.int8)
    d["exclusiva"] = ben.str.startswith("Participa").astype(np.int8)
    d["menor"] = d.criterio.astype(str).str.startswith("Menor").astype(np.int8)
    modo = d.modo.astype(str).map(MODOS)
    d["af"] = (modo == 1).astype(np.int8)
    d["fa"] = (modo == 2).astype(np.int8)
    d["sigilo"] = d.sigilo.astype(np.int8)
    d["srp"] = d.srp.astype(np.int8)
    d["ncp_cod"] = pd.factorize(d.ncp.astype(str))[0].astype(np.int64)
    mapas[f"cnpj_{ms}"] = dict(zip(range(d.cnpj.max() + 1), d.groupby("cnpj").cnpj_txt.first().tolist()))
    # licitantes (parser 2.1.0): um registro por item, o de maior parser_rowid
    p = pd.read_parquet(f"{TRAB}/parser.parquet")
    p = p[(p.status_pdf == "OK") & (p.lic >= 1)].sort_values("parser_rowid").drop_duplicates(["ncp", "numero_item"], keep="last")
    cats = pd.Index(d.ncp.astype(str).unique())
    pk = cats.get_indexer(p.ncp.astype(str)).astype(np.int64)
    p = p[pk >= 0]
    pk = pk[pk >= 0]
    chave_p = pd.Series(p.lic.to_numpy(), index=pk * 1_000_000 + p.numero_item.astype(np.int64).to_numpy())
    chave_d = cats.get_indexer(d.ncp.astype(str)).astype(np.int64) * 1_000_000 + d.numero_item.astype(np.int64).to_numpy()
    d["lic"] = pd.Series(chave_d).map(chave_p).to_numpy()
    for c in ("lance_aberto", "lance_fechado"):
        d[c] = pd.Series(chave_d).map(pd.Series(p[c].to_numpy(), index=chave_p.index)).to_numpy()
    d["modo_pdf"] = pd.Series(chave_d).map(pd.Series(p.origem.to_numpy(), index=chave_p.index)).to_numpy()
    d["ln_lic"] = np.log(d.lic)
    d["alta"] = np.where(d.lic.notna(), (d.lic >= 6).astype(float), np.nan)
    d = d.drop(columns=["unid", "catmat_txt", "classe_txt", "beneficio", "criterio", "quantidade", "vte", "ncp", "modo",
                        "data_publicacao", "modo_pdf"], errors="ignore")
    reg(ms, "com licitantes (parser 2.1.0)", d[d.lic.notna()])
    # ---- decididos
    dec = d[d.situacao_item.isin(["Homologado", "Deserto", "Fracassado"])].copy()
    reg(ms, "decididos (homologado, deserto ou fracassado)", dec)
    dec["deserto"] = (dec.situacao_item == "Deserto").astype(np.int8)
    dec["fracassado"] = (dec.situacao_item == "Fracassado").astype(np.int8)
    dec["homol"] = (dec.situacao_item == "Homologado").astype(np.int8)
    dec = dec.drop(columns=["situacao_item", "valor_hom"], errors="ignore")
    # ---- preço
    p = d[(d.situacao_item == "Homologado") & (d.menor == 1)].copy()
    reg(ms, "homologados, Menor preço", p)
    p = p[p.valor_hom > 0].copy()
    reg(ms, "valor homologado > 0", p)
    del d
    p["lnp"] = np.log(p.valor_hom)
    p["g"] = fe.codif(p.produto.to_numpy(), p.ano.to_numpy())
    par = p[["g", "cnpj"]].drop_duplicates().reset_index(drop=True)
    gt, ct = par.g.to_numpy(), par.cnpj.to_numpy()
    par["med_all"], par["n_all"], par["c_all"] = fe.loo_bench(p.g.to_numpy(), p.cnpj.to_numpy(), p.valor_hom.to_numpy(), gt, ct)
    par["mlog_all"] = fe.loo_geomean(p.g.to_numpy(), p.cnpj.to_numpy(), p.lnp.to_numpy(), gt, ct)
    print(ms, "benchmark geral pronto", flush=True)
    for nome, col in (("s0", "sigilo"), ("r0", "srp")):
        k = (p[col] == 0).to_numpy()
        par[f"med_{nome}"], par[f"n_{nome}"], par[f"c_{nome}"] = fe.loo_bench(
            p.g.to_numpy()[k], p.cnpj.to_numpy()[k], p.valor_hom.to_numpy()[k], gt, ct)
        print(ms, "benchmark", nome, flush=True)
    p = p.merge(par, on=["g", "cnpj"], how="left")
    tem_e = p.estimado > 0
    e = p.estimado.where(tem_e)
    p["D1"] = 100 * np.log(e / p.valor_hom)
    p["D5"] = np.where(tem_e, (p.valor_hom > p.estimado * (1 + 1e-9)).astype(float), np.nan)
    p["D2"] = 100 * (p.lnp - np.log(p.med_all))
    p["D3"] = 100 * (p.lnp - p.mlog_all)
    p["D4s"] = 100 * (p.lnp - np.log(p.med_s0))
    p["D4r"] = 100 * (p.lnp - np.log(p.med_r0))
    p["V1"] = 100 * (np.log(e) - np.log(p.med_all))
    cortes = {}
    for c in ("D1", "D2", "D3", "D4s", "D4r", "V1"):
        fora = p[c].abs() >= LIM
        cortes[c] = {"fora_corte": int(fora.sum()), "validos": int((p[c].notna() & ~fora).sum())}
        p.loc[fora, c] = np.nan
    p["D5"] = p.D5.where(p.D1.notna())
    mapas[f"cortes_{ms}"] = cortes
    p["cd_all"] = p.c_all
    p = p.drop(columns=["med_all", "mlog_all", "med_s0", "med_r0", "n_all", "c_all", "n_s0", "c_s0", "n_r0", "c_r0",
                        "menor", "situacao_item"], errors="ignore")
    reg(ms, "preço com D2 (suporte do benchmark e corte)", p[p.D2.notna()])
    reg(ms, "preço com D1 (estimado > 0 e corte)", p[p.D1.notna()])
    dec.reset_index(drop=True).to_parquet(f"{TRAB}/dec_{ms}.parquet", index=False)
    p.reset_index(drop=True).to_parquet(f"{TRAB}/prec_{ms}.parquet", index=False)


def main():
    mapas = {}
    for ms in ("M", "S"):
        construir(ms, mapas)
        pd.DataFrame(funil).to_csv(f"{RES}/funil.csv", index=False)
        json.dump(mapas, open(f"{TRAB}/mapas.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1, default=str)
    print(pd.DataFrame(funil).to_string())


if __name__ == "__main__":
    main()
