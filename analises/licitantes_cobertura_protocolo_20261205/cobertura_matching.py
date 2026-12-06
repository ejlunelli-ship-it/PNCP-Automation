"""Cobertura do numero de licitantes nos estratos dos matchings A x AF (mensal e anual). NAO estima efeito.
Reconstroi os estratos como em aberto_licitantes_matching_20261123/listar.py (mesma logica, agora guardando as chaves)."""
import json, sys
from pathlib import Path
import numpy as np, pandas as pd
sys.path.insert(0, str(Path(__file__).parent))
from comum import RAIZ, BANCOS, impressao, buscar

AQUI = Path(__file__).parent
ANALISE = RAIZ / "analise"
ANT = RAIZ / "PNCP-Automation" / "analises" / "aberto_licitantes_matching_20261123" / "itens_aberto.csv.gz"


def itens_matchings():
    ia = pd.read_csv(ANT, dtype={"compra": str, "idCompra": str})
    ia["item"] = ia["item"].astype(int)
    out = []
    # mensal: estrato ja vem na amostra
    for nome, rot in [("A_desconto", "mensal_desconto"), ("B_preco_mediana_historica", "mensal_preco")]:
        d = pd.read_csv(ANALISE / "materiais_corrigido_20261113" / f"amostra_mensal_{nome}.csv.gz", dtype={"compra": str, "orgao": str})
        d = d.assign(matching=rot, af=d.t.eq(1), estrato_id=d["estrato"].astype(str), ano=d["ano"], sigilo=d["sigilo"])
        out.append(d[["compra", "item", "matching", "af", "orgao", "estrato_id", "ano", "sigilo"]])
    # anual: reconstrucao
    pasta = ANALISE / "painel_efeitos_fixos_20261116"
    d = pd.read_pickle(pasta / "painel_principal.pkl")
    d = d[d.sigilo.isin([0, 1]) & d.modo.isin([0, 1]) & np.isfinite(d.logp)].copy()
    d["faixa_q"] = np.floor(np.log2(d.q)).astype("int32")
    mapas = json.loads((pasta / "mapas.json").read_text(encoding="utf-8"))
    inv = pd.Series(list(mapas["compra"].keys()), index=list(mapas["compra"].values()))
    k0 = ["orgao", "produto", "ano"]; k1 = k0 + ["srp", "beneficio", "faixa_q"]
    for rot, ch in [("anual_principal", k1), ("anual_simples", k0)]:
        for sig in (0, 1):
            z = d[d.sigilo.eq(sig)]
            z = z[z.groupby(ch, observed=True).modo.transform("nunique").eq(2)].copy()
            z["estrato_id"] = z.groupby(ch, observed=True).ngroup().astype(str) + f"_s{sig}"
            out.append(pd.DataFrame({"compra": inv.loc[z.compra].to_numpy(), "item": z["item"].to_numpy().astype(int),
                                     "matching": rot, "af": z.modo.eq(1).to_numpy(),
                                     "orgao": z.orgao.astype(str).to_numpy(), "estrato_id": z.estrato_id.to_numpy(),
                                     "ano": z.ano.to_numpy(), "sigilo": sig}))
    it = pd.concat(out, ignore_index=True)
    it["item"] = it["item"].astype(int)
    id_ = ia.drop_duplicates(["compra", "item"])[["compra", "item", "idCompra"]]
    it = it.merge(id_, on=["compra", "item"], how="left")
    return it


def efetivos(orgaos):
    s = orgaos.value_counts(normalize=True)
    return float(1 / (s ** 2).sum()) if len(s) else 0.0, float(s.iloc[0]) if len(s) else 0.0


def main():
    imp0 = {m: impressao(p) for m, p in BANCOS.items()}
    it = itens_matchings()
    sem_id = it.idCompra.isna().sum()
    res = {"impressao_bancos_antes": imp0, "itens_sem_idCompra": int(sem_id)}
    # um item pode estar em mais de um matching; busca unica
    bA = buscar("A", it[~it.af].dropna(subset=["idCompra"]))
    bF = buscar("AF", it[it.af].dropna(subset=["idCompra"]))
    res["linhas_busca"] = {"A": len(bA), "AF": len(bF)}
    res["chaves_multiplas"] = {"A": int((bA.n_lin > 1).sum()), "AF": int((bF.n_lin > 1).sum())}
    bA = bA.sort_values("ok", ascending=False).drop_duplicates(["idCompra", "item"])
    bF = bF.sort_values("ok", ascending=False).drop_duplicates(["idCompra", "item"])
    cols = ["idCompra", "item", "ok", "lic", "status_extracao", "modo_disputa", "versao_parser"]
    it = it.merge(pd.concat([bA[cols], bF[cols]]), on=["idCompra", "item"], how="left", suffixes=("", "_b"))
    it["achado"] = it.status_extracao.notna()
    it["ok"] = it.ok.fillna(False).astype(bool)
    # modo no banco bate com o lado?
    res["modo_no_banco"] = it[it.achado].groupby(["af", "modo_disputa"]).size().rename("n").reset_index().to_dict("records")
    linhas, estr = [], []
    for mt, g in it.groupby("matching", sort=False):
        base_e = g.groupby("estrato_id").af.nunique().eq(2)
        base_ids = set(base_e[base_e].index)
        g2 = g[g.estrato_id.isin(base_ids)]
        # estrato com licitantes: ao menos 1 item OK em cada lado
        t = g2[g2.ok].groupby("estrato_id").af.nunique()
        ids_ok = set(t[t.eq(2)].index)
        g3 = g2[g2.estrato_id.isin(ids_ok)]
        g4 = g3[g3.ok]  # so itens com licitantes dentro dos estratos retidos
        for nome, gg in [("todos os itens do matching", g2), ("estratos com licitantes nos dois lados (todos os itens)", g3),
                         ("estratos com licitantes nos dois lados (so itens com licitantes)", g4)]:
            ef, top = efetivos(gg.orgao)
            linhas.append({"matching": mt, "amostra": nome, "estratos": gg.estrato_id.nunique(),
                           "itens_A": int((~gg.af).sum()), "itens_AF": int(gg.af.sum()),
                           "compras": gg.compra.nunique(), "orgaos": gg.orgao.nunique(),
                           "orgaos_efetivos_por_itens": round(ef, 1), "maior_orgao_pct": round(100 * top, 1)})
        for lado, gg in g2.groupby("af"):
            linhas.append({"matching": mt, "amostra": f"cobertura item-nivel lado {'AF' if lado else 'A'}",
                           "itens": len(gg), "achado_no_banco": int(gg.achado.sum()),
                           "com_licitantes_OK": int(gg.ok.sum()), "pct_com_licitantes": round(100 * gg.ok.mean(), 1),
                           "compras": gg.compra.nunique(),
                           "compras_com_algum_item_OK": int(gg[gg.ok].compra.nunique())})
        for (ano, lado), gg in g2.groupby(["ano", "af"]):
            estr.append({"matching": mt, "ano": int(ano), "lado": "AF" if lado else "A", "itens": len(gg),
                         "pct_com_licitantes": round(100 * gg.ok.mean(), 1)})
    pd.DataFrame(linhas).to_csv(AQUI / "cobertura_matching.csv", index=False, encoding="utf-8")
    pd.DataFrame(estr).to_csv(AQUI / "cobertura_matching_por_ano.csv", index=False, encoding="utf-8")
    # por que falta no lado A: fora do periodo do banco (resultado antes de 2024-01 ou depois de 2026-04)?
    res["impressao_bancos_depois"] = {m: impressao(p) for m, p in BANCOS.items()}
    assert res["impressao_bancos_antes"] == res["impressao_bancos_depois"], "banco mudou"
    (AQUI / "cobertura_matching.json").write_text(json.dumps(res, ensure_ascii=False, indent=1, default=int), encoding="utf-8")
    it.drop(columns=["compra"]).to_csv(AQUI / "itens_cobertura_matching.csv.gz", index=False, compression="gzip")
    pd.set_option("display.width", 250); pd.set_option("display.max_columns", 30)
    print(json.dumps(res, ensure_ascii=False, indent=1, default=int))
    print(pd.DataFrame(linhas).to_string())
    print(pd.DataFrame(estr).pivot_table(index=["matching", "ano"], columns="lado", values="pct_com_licitantes").to_string())


if __name__ == "__main__":
    main()
