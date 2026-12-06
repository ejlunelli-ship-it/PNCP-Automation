"""P2 (protocolo licitantes_cobertura_protocolo_20261205, aprovado 06/12/2026): matching anual (17/11) com licitantes. DESCRITIVO.
Estimativas (a)-(d) por sigilo 0/1; principal (orgao,produto,ano,srp,beneficio,faixa_q) e simples (orgao,produto,ano).
Nao estima causalidade. Uso: python -I p2.py"""
import json, sys, time
from pathlib import Path
import numpy as np, pandas as pd
AQ = Path(__file__).resolve().parent
RAIZ = AQ.parents[2]                                     # PNCP(arquivos)
PAINEL = RAIZ / "analise" / "painel_efeitos_fixos_20261116"
COB = AQ.parent / "licitantes_cobertura_protocolo_20261205" / "itens_cobertura_matching.csv.gz"
IA = AQ.parent / "aberto_licitantes_matching_20261123" / "itens_aberto.csv.gz"
B, SEED = 1999, 20261206
T0 = time.time()
log = lambda *a: print(f"[{time.time() - T0:5.0f}s]", *a, flush=True)
FAIXAS = [0, 1, 2, 5, 10, 10 ** 9]                        # 1 | 2 | 3-5 | 6-10 | >10


def carregar():
    d = pd.read_pickle(PAINEL / "painel_principal.pkl")
    d = d[d.sigilo.isin([0, 1]) & d.modo.isin([0, 1])].copy()
    d["faixa_q"] = np.floor(np.log2(d.q)).astype("int32")
    mapas = json.loads((PAINEL / "mapas.json").read_text(encoding="utf-8"))
    inv = pd.Series(list(mapas["compra"].keys()), index=list(mapas["compra"].values()))
    d["compra_s"] = inv.loc[d.compra].to_numpy()
    ia = pd.read_csv(IA, dtype={"compra": str, "idCompra": str}); ia["item"] = ia["item"].astype(int)
    ia = ia.drop_duplicates(["compra", "item"])[["compra", "item", "idCompra"]].rename(columns={"compra": "compra_s"})
    d["item"] = d["item"].astype(int)
    d = d.merge(ia, on=["compra_s", "item"], how="left")
    cob = pd.read_csv(COB, dtype={"idCompra": str}, usecols=["idCompra", "item", "ok", "lic"])
    cob["item"] = cob["item"].astype(int)
    cob = cob.sort_values("ok", ascending=False).drop_duplicates(["idCompra", "item"])
    d = d.merge(cob, on=["idCompra", "item"], how="left")
    d["ok"] = d.ok.fillna(False).astype(bool)
    d["lnlic"] = np.where(d.ok, np.log(d.lic.where(d.ok)), np.nan)
    d["faixa_lic"] = pd.cut(d.lic.where(d.ok), FAIXAS, labels=False)
    return d


def cod(d, cols):
    return pd.factorize(pd.MultiIndex.from_frame(d[cols]), sort=True)[0]


def suporte(d, keys, y="logp"):
    z = d[np.isfinite(d[y])].copy()
    z["s"] = cod(z, keys)
    ok = z.groupby("s").modo.nunique().eq(2)
    z = z[z.s.isin(ok[ok].index)].copy()
    z["s"] = pd.factorize(z.s, sort=True)[0]
    return z.reset_index(drop=True)


def fe_reg(z, y="logp", x=None, mult=None):
    """Regressao ponderada com efeitos fixos de estrato; pesos ATT (AF=1; A=nAF/nA no estrato) x multiplicidade do orgao.
    Sem x reproduz exatamente o estimador por celulas de 17/11. Devolve beta, escores por item (para EP por orgao)."""
    s, t, v = z.s.to_numpy(), z.modo.to_numpy(float), z[y].to_numpy(float)
    S = s.max() + 1
    nA = np.bincount(s, weights=(t == 0), minlength=S); nF = np.bincount(s, weights=(t == 1), minlength=S)
    w = np.where(t == 1, 1.0, (nF / np.where(nA > 0, nA, 1))[s])
    if mult is not None: w = w * mult
    W = np.bincount(s, weights=w, minlength=S)
    def dm(a): return a - (np.bincount(s, weights=w * a, minlength=S) / W)[s]
    cols = [dm(t)]
    if x is not None: cols.append(dm(z[x].to_numpy(float)))
    Xd = np.column_stack(cols); yd = dm(v)
    A = np.linalg.inv(Xd.T @ (w[:, None] * Xd)); b = A @ (Xd.T @ (w * yd))
    e = yd - Xd @ b
    sc = (Xd * (w * e)[:, None]) @ A[:, 0]
    return float(b[0]), sc, (float(b[1]) if x is not None else None)


def ep_orgao(z, sc):
    gs = pd.Series(sc).groupby(z.orgao.to_numpy()).sum().to_numpy(); G = len(gs)
    return float(np.sqrt(G / (G - 1) * (gs @ gs))), G


def efetivos(z):
    p = z[z.modo == 1].groupby("orgao").size(); p = p / p.sum()
    return float(1 / (p ** 2).sum())


def boot(z, y, x, orgs, cnt):
    """beta por replicata, resorteando orgaos (multiplicidade); mesmas multiplicidades em todas as especificacoes."""
    idx = pd.Series(range(len(orgs)), index=orgs)
    o = idx.loc[z.orgao.to_numpy()].to_numpy()
    out = np.full(len(cnt), np.nan)
    for r in range(len(cnt)):
        m = cnt[r][o].astype(float)
        if m.sum() == 0: continue
        try: out[r] = fe_reg(z[m > 0], y, x, m[m > 0])[0] if False else fe_reg_m(z, y, x, m)
        except Exception: pass
    return out


def fe_reg_m(z, y, x, m):
    keep = m > 0
    zz = z[keep]
    # estratos que perdem um dos modos nao contribuem (peso ATT zero via nA=0 ou nF=0)
    s, t = zz.s.to_numpy(), zz.modo.to_numpy(float)
    return fe_reg(zz, y, x, m[keep])[0]


def resumo(z, y="logp", x=None):
    b, sc, g = fe_reg(z, y, x)
    se, G = ep_orgao(z, sc)
    return {"beta": b, "ep": se, "G": G, "ef": efetivos(z), "itens": len(z), "estratos": int(z.s.nunique()),
            "itens_A": int((z.modo == 0).sum()), "itens_AF": int((z.modo == 1).sum()), "gamma": g}


def principal(d, sig, keys, nome, R, ref=None):
    z0 = d[d.sigilo.eq(sig)]
    A = suporte(z0, keys)                                        # (a) amostra completa
    r = {"a": resumo(A)}
    # conferencia com o estimador por celulas de 17/11
    g = A.groupby(keys + ["modo"]).logp.agg(["size", "mean"]).reset_index()
    nA = g[g.modo == 0].set_index(keys); nF = g[g.modo == 1].set_index(keys)
    c = nF.join(nA, lsuffix="F", rsuffix="A", how="inner")
    beta_cel = float(np.sum(c.sizeF * (c.meanF - c.meanA)) / c.sizeF.sum())
    r["conferencia_celulas"] = {"beta_celulas": beta_cel, "dif_abs": abs(beta_cel - r["a"]["beta"])}
    # amostra comum: itens com licitantes; estratos com >=1 item OK nos dois lados
    Z = suporte(z0[z0.ok], keys)
    r["b"] = resumo(Z)
    r["a_menos_b"] = r["a"]["beta"] - r["b"]["beta"]
    Zc = suporte(z0[z0.ok & z0.faixa_lic.notna()], keys + ["faixa_lic"])
    r["c"] = resumo(Zc)
    r["b_no_suporte_de_c"] = resumo(suporte(Zc.drop(columns=["s"]), keys))      # referencia extra (exploratoria)
    r["d"] = resumo(Z, x="lnlic")
    # bootstrap por orgao, mesmas multiplicidades
    orgs = np.sort(z0.orgao.unique())
    cnt = np.random.default_rng(SEED).multinomial(len(orgs), np.ones(len(orgs)) / len(orgs), size=B)
    bb, bc, bd, bbc = (boot(Z, "logp", None, orgs, cnt), boot(Zc, "logp", None, orgs, cnt),
                       boot(Z, "logp", "lnlic", orgs, cnt), boot(suporte(Zc.drop(columns=["s"]), keys), "logp", None, orgs, cnt))
    def ic(dif_obs, rep):
        rep = rep[np.isfinite(rep)]
        return {"dif": dif_obs, "ic95": [float(np.quantile(rep, .025)), float(np.quantile(rep, .975))], "n_rep": int(len(rep)),
                "ep_boot": float(rep.std())}
    r["b_menos_c"] = ic(r["b"]["beta"] - r["c"]["beta"], bb - bc)
    r["b_menos_d"] = ic(r["b"]["beta"] - r["d"]["beta"], bb - bd)
    r["bprime_menos_c"] = ic(r["b_no_suporte_de_c"]["beta"] - r["c"]["beta"], bbc - bc)
    R[f"{nome}_s{sig}"] = r
    log(nome, sig, {k: (round(r[k]["beta"], 4), r[k]["G"], round(r[k]["ef"], 1), r[k]["itens"]) for k in ("a", "b", "c", "d")},
        "a-b", round(r["a_menos_b"], 4), "b-c", round(r["b_menos_c"]["dif"], 4), r["b_menos_c"]["ic95"])


def main():
    d = carregar()
    log("itens", len(d), "com lic OK:", int(d.ok.sum()), "sem idCompra:", int(d.idCompra.isna().sum()))
    R = {}
    k0 = ["orgao", "produto", "ano"]; k1 = k0 + ["srp", "beneficio", "faixa_q"]
    for nome, keys in [("principal", k1), ("simples", k0)]:
        for sig in (0, 1):
            principal(d, sig, keys, nome, R)
    R["conferencia_17_11"] = {"principal_s0_beta_esperado": -0.0351, "principal_s1_beta_subamostra_estimado": -0.0725,
                              "principal_s1_beta_amostra_toda": -0.0733, "simples_s0": -0.0135, "simples_s1": -0.0439}
    (AQ / "resultados_p2.json").write_text(json.dumps(R, ensure_ascii=False, indent=1, default=float), encoding="utf-8")
    log("FIM")


if __name__ == "__main__":
    main()
