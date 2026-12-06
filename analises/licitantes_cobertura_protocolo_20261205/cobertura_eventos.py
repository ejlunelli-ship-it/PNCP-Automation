"""Cobertura do numero de licitantes nas janelas do estudo de eventos (76 A->AF e 76 AF->A). NAO estima efeito.
Janela do protocolo de 23/11: pre = [m-6, m-1], pos = [m, m+5] (m = indice de mes desde 2022-01); compras com indice de preco e."""
import json, sqlite3, sys
from pathlib import Path
import numpy as np, pandas as pd
sys.path.insert(0, str(Path(__file__).parent))
from comum import RAIZ, BANCOS, impressao, buscar

AQUI = Path(__file__).parent
TDC = RAIZ / "PNCP-Automation" / "analises" / "testes_desenho_causal_20261123"
DADOS = RAIZ / "PNCP-Automation" / "dados" / "testes_desenho_causal"
PNCP = Path("D:/pncp.db")
CMIN = 2
rng = np.random.default_rng(20261205)


def itens_das_compras(controles):
    con = sqlite3.connect(f"file:{PNCP.as_posix()}?mode=ro&immutable=1", uri=True)
    con.execute("create temp table alvo(c text primary key)")
    con.executemany("insert into temp.alvo values (?)", [(c,) for c in sorted(controles)])
    d = pd.read_sql_query("""select c.numero_controle_pncp as compra, c.id_compra as idCompra, i.numero_item as item
        from temp.alvo a join compras c on c.numero_controle_pncp = a.c
        join itens i on i.numero_controle_pncp = c.numero_controle_pncp
        where i.registro_principal = 1 and i.homologado = 1""", con)
    con.close()
    return d


def cobertura_compras(compras):
    """Por compra: itens homologados, itens com licitantes, no banco do modo da compra."""
    it = itens_das_compras(set(compras.compra))
    it = it.merge(compras[["compra", "af"]], on="compra")
    it = it.dropna(subset=["idCompra"])
    it["item"] = it["item"].astype(int)
    partes = []
    for af, modo in [(0, "A"), (1, "AF")]:
        g = it[it.af.eq(af)]
        b = buscar(modo, g)[["idCompra", "item", "ok", "lic"]].drop_duplicates(["idCompra", "item"])
        partes.append(g.merge(b, on=["idCompra", "item"], how="left"))
    it = pd.concat(partes)
    it["ok"] = it.ok.fillna(False).astype(bool)
    c = it.groupby("compra").agg(itens=("item", "size"), itens_lic=("ok", "sum"), lic_media=("lic", "mean")).reset_index()
    c["cob"] = c.itens_lic.gt(0)
    c["share"] = c.itens_lic / c["itens"]
    return compras.merge(c, on="compra", how="left").fillna({"itens": 0, "itens_lic": 0, "cob": False, "share": 0})


def efetivos(s):
    p = s.value_counts(normalize=True)
    return float(1 / (p ** 2).sum()) if len(p) else 0.0


def so_curva(cp, imp0):
    base = cp[(cp.m >= 24) & (cp.m <= 51)]
    amostra = pd.concat([d.sample(min(len(d), 1500), random_state=1)
                         for _, d in base.assign(ano=base.m // 12).groupby(["af", "ano"])])
    cobc = cobertura_compras(amostra[["compra", "u", "cnpj", "af", "m", "esfera"]])
    cobc["ano"] = 2022 + cobc.m // 12
    curva = cobc.groupby(["af", "ano"]).agg(compras=("compra", "size"), cobertas=("cob", "mean"),
                                           itens_lic=("share", "mean")).round(3).reset_index()
    curva.to_csv(AQUI / "cobertura_controles_amostra_por_modo_ano.csv", index=False)
    imp1 = {m: impressao(p) for m, p in BANCOS.items()}; imp1["pncp"] = impressao(PNCP)
    assert imp0 == imp1, "banco mudou"
    print(curva.to_string())


def main():
    imp0 = {m: impressao(p) for m, p in BANCOS.items()}
    imp0["pncp"] = impressao(PNCP)
    ev = pd.read_csv(TDC / "eventos_did.csv", dtype={"cnpj": str})
    cp = pd.read_pickle(DADOS / "compras.pkl")
    cp = cp[cp.e.notna() & cp.af.isin([0, 1])][["compra", "u", "cnpj", "af", "m", "esfera"]].copy()
    if "--so-curva" in sys.argv:
        return so_curva(cp, imp0)
    # compras nas janelas dos eventos
    jan = []
    for k, r in ev.iterrows():
        z = cp[(cp.u == r.u) & (cp.m >= r.m - 6) & (cp.m <= r.m + 5)].copy()
        z["k"] = k; z["lado"] = np.where(z.m < r.m, "pre", "pos"); z["tipo"] = r.tipo; z["m_ev"] = r.m
        jan.append(z)
    jan = pd.concat(jan)
    comp_ev = jan.drop_duplicates("compra")
    print("compras nas janelas:", len(comp_ev), "eventos:", len(ev))
    cob_ev = cobertura_compras(comp_ev[["compra", "u", "cnpj", "af", "m", "esfera"]])
    jan = jan.merge(cob_ev[["compra", "itens", "itens_lic", "cob", "share"]], on="compra")
    # por evento
    def agr(g):
        out = {}
        for lado in ("pre", "pos"):
            h = g[g.lado == lado]
            out[f"compras_{lado}"] = len(h); out[f"cobertas_{lado}"] = int(h.cob.sum())
            out[f"itens_{lado}"] = int(h["itens"].sum()); out[f"itens_lic_{lado}"] = int(h.itens_lic.sum())
        return pd.Series(out)
    pe = jan.groupby("k").apply(agr).reset_index()
    pe = pe.merge(ev[["u", "m", "tipo", "cnpj", "esfera"]].reset_index().rename(columns={"index": "k"}), on="k")
    pe["ano_ev"] = 2022 + pe.m // 12          # m = indice de mes desde 2022-01
    for lim in (1, CMIN, 3):
        pe[f"ok{lim}"] = (pe.cobertas_pre >= lim) & (pe.cobertas_pos >= lim)
    pe.to_csv(AQUI / "cobertura_eventos_por_evento.csv", index=False)
    lin = []
    for tipo, g in list(pe.groupby("tipo")) + [("todos", pe)]:
        row = {"tipo": tipo, "eventos": len(g), "cnpjs": g.cnpj.nunique(),
               "compras_janela": int(g.compras_pre.sum() + g.compras_pos.sum()),
               "compras_cobertas": int(g.cobertas_pre.sum() + g.cobertas_pos.sum()),
               "pct_compras_cobertas": round(100 * (g.cobertas_pre.sum() + g.cobertas_pos.sum()) / max(1, g.compras_pre.sum() + g.compras_pos.sum()), 1),
               "pct_itens_com_lic": round(100 * (g.itens_lic_pre.sum() + g.itens_lic_pos.sum()) / max(1, g.itens_pre.sum() + g.itens_pos.sum()), 1)}
        for lim in (1, CMIN, 3):
            h = g[g[f"ok{lim}"]]
            row[f"eventos_ok_cmin{lim}"] = len(h); row[f"cnpjs_ok_cmin{lim}"] = h.cnpj.nunique()
            row[f"cnpjs_efetivos_cmin{lim}"] = round(efetivos(h.cnpj), 1)
        lin.append(row)
    L = pd.DataFrame(lin); L.to_csv(AQUI / "cobertura_eventos_resumo.csv", index=False)
    por_ano = pe.assign(ano=pe.ano_ev).groupby(["tipo", "ano"]).agg(eventos=("k", "size"), ok2=("ok2", "sum")).reset_index()
    por_ano.to_csv(AQUI / "cobertura_eventos_por_ano.csv", index=False)
    # curva de cobertura dos controles: amostra de compras (todas as unidades) por modo e ano de abertura
    base = cp[(cp.m >= 24) & (cp.m <= 51)]
    amostra = pd.concat([d.sample(min(len(d), 1500), random_state=1)
                         for _, d in base.assign(ano=base.m // 12).groupby(["af", "ano"])])
    cobc = cobertura_compras(amostra[["compra", "u", "cnpj", "af", "m", "esfera"]])
    cobc["ano"] = 2022 + cobc.m // 12
    curva = cobc.groupby(["af", "ano"]).agg(compras=("compra", "size"), cobertas=("cob", "mean"), itens_lic=("share", "mean")).round(3).reset_index()
    curva.to_csv(AQUI / "cobertura_controles_amostra_por_modo_ano.csv", index=False)
    imp1 = {m: impressao(p) for m, p in BANCOS.items()}; imp1["pncp"] = impressao(PNCP)
    assert imp0 == imp1, "banco mudou"
    (AQUI / "cobertura_eventos.json").write_text(json.dumps({"impressao_antes_depois_iguais": True, "cmin": CMIN}, indent=1), encoding="utf-8")
    pd.set_option("display.width", 250); pd.set_option("display.max_columns", 40)
    print(L.T.to_string()); print(por_ano.to_string()); print(curva.to_string())


if __name__ == "__main__":
    main()
