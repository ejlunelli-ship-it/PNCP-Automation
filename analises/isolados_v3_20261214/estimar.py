"""Estimação dos efeitos isolados (protocolo.md §6). Escrito do zero em 14/12/2026.

Uso: python estimar.py <S|R|L> [bloco ...]      S = orçamento sigiloso, R = SRP, L = nº de licitantes
Blocos: A B C D E F G H I J K L M (ver protocolo). Cada bloco grava resultados/<teste>_<bloco>*.csv e pula se existir
(salvo --refazer).
"""
import json
import os
import sys
import time

import numpy as np
import pandas as pd
from scipy import stats

import fe

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

TRAB = "D:/isolados_v3_trabalho"
RES = os.environ.get("PNCP_ISOLADOS_RESULTADOS", os.path.join(os.path.dirname(os.path.abspath(__file__)), "resultados"))
os.makedirs(RES, exist_ok=True)
ARGS = [a for a in sys.argv[1:] if not a.startswith("--")]
T = ARGS[0]
PEDIDOS = ARGS[1:]
REFAZER = "--refazer" in sys.argv
SEMENTE = 20261214
LOG = open(os.path.join(os.environ.get("PNCP_ISOLADOS_LOGS", TRAB), f"log_estimar_{T}.txt"), "a", encoding="utf-8")

CFG = {
    "S": dict(xc="sigilo", xb="sigilo", pol=["srp"], d4="D4s", dec=True, evento=True, iv=True, m5=True, nome="sigilo"),
    "R": dict(xc="srp", xb="srp", pol=["sigilo"], d4="D4r", dec=True, evento=True, iv=True, m5=False, nome="SRP"),
    "L": dict(xc="ln_lic", xb="alta", pol=["sigilo", "srp"], d4=None, dec=False, evento=False, iv=False, m5=True,
              nome="licitantes"),
}[T]
XC, XB, POL = CFG["xc"], CFG["xb"], CFG["pol"]
FES = {"M1": [("produto", "ano")], "M2": [("produto", "ano"), ("uf", "mes")],
       "M3": [("produto", "ano"), ("uf", "mes"), ("uasg",)], "M4": [("uasg", "produto"), ("mes",)],
       "M5": [("ncp_cod",), ("produto", "ano")]}
PRECO = ["D1", "D2", "D3", "D4", "D5", "V1"] if CFG["d4"] else ["D1", "D2", "D3", "D5", "V1"]
PROC = ["deserto", "fracassado", "homol"] if CFG["dec"] else []
PRINC = {(y, m) for y in (("D1", "D2", "homol") if CFG["dec"] else ("D1", "D2")) for m in ("M3", "M4")}


def log(*a):
    s = time.strftime("%H:%M:%S ") + " ".join(str(x) for x in a)
    print(s, flush=True)
    LOG.write(s + "\n")
    LOG.flush()


def ctrls(model, y):
    if model == "M1":
        return []
    c = ["lnq", "me_epp", "exclusiva", "af", "fa"] + POL
    if y not in ("D1", "D5", "V1"):
        c.append("ln_vte")
    return c


def feito(n):
    return os.path.exists(f"{RES}/{T}_{n}.csv") and not REFAZER


def salvar(linhas, n):
    df = pd.DataFrame(linhas)
    df.to_csv(f"{RES}/{T}_{n}.csv", index=False)
    log("gravado", n, len(df))
    return df


COLS_P = ["produto", "ano", "mes", "tri", "uf", "uasg", "cnpj", "ncp_cod", "esfera", "grupo2", "af", "fa", "sigilo", "srp",
          "me_epp", "exclusiva", "lnq", "ln_vte", "estimado", "valor_hom", "lnp", "D1", "D2", "D3", "D4s", "D4r", "D5", "V1",
          "cd_all", "lic", "ln_lic", "alta", "lance_aberto", "lance_fechado", "numero_item"]
COLS_D = ["produto", "ano", "mes", "tri", "uf", "uasg", "cnpj", "ncp_cod", "esfera", "grupo2", "af", "fa", "sigilo", "srp",
          "me_epp", "exclusiva", "lnq", "ln_vte", "estimado", "deserto", "fracassado", "homol", "lic", "ln_lic", "alta",
          "lance_aberto", "lance_fechado", "numero_item"]


def carregar(nome, cols, ms="M"):
    d = pd.read_parquet(f"{TRAB}/{nome}_{ms}.parquet", columns=[c for c in cols])
    for c in d.columns:
        if d[c].dtype == np.float64 and c not in ("D1", "D2", "D3", "D4s", "D4r", "V1", "lnp", "lnq", "ln_vte", "estimado",
                                                  "valor_hom", "lic", "ln_lic", "alta", "lance_aberto", "lance_fechado", "D5"):
            d[c] = d[c].astype(np.float32)
    d["modo_c"] = (d.af + 2 * d.fa).astype(np.int8)
    return d


def preco(ms="M"):
    p = carregar("prec", COLS_P, ms)
    if CFG["d4"]:
        p["D4"] = p[CFG["d4"]]
    if T == "L":
        p = p[p.lic.notna()].copy()
    return p


def dec_amostra(ms="M"):
    return carregar("dec", COLS_D, ms)


def tratamento_binario(d):
    return d[XB]


# ------------------------------------------------------------------ A: descritivas e balanço
def bloco_A():
    p = preco()
    dec = dec_amostra() if CFG["dec"] else None
    linhas = []
    for s in (0, 1):
        q = p[p[XB] == s]
        r = {XB: s, "itens_preco": len(q), "compras": q.ncp_cod.nunique(), "cnpjs": q.cnpj.nunique(),
             "uasgs": q.uasg.nunique(), "produtos": q.produto.nunique()}
        for y in PRECO:
            v = q[y].dropna()
            r.update({f"{y}_n": len(v), f"{y}_media": v.mean(), f"{y}_mediana": v.median(), f"{y}_dp": v.std()})
        for c in ["af", "fa", "srp", "sigilo", "me_epp", "exclusiva", "lnq", "ln_vte", "lic"]:
            if c != XB:
                r[f"media_{c}"] = q[c].mean()
        for a in sorted(p.ano.unique()):
            r[f"ano_{a}"] = (q.ano == a).mean()
        if dec is not None:
            qd = dec[dec[XB] == s]
            r.update({"itens_decididos": len(qd), "taxa_deserto": qd.deserto.mean(), "taxa_fracassado": qd.fracassado.mean(),
                      "taxa_homologado": qd.homol.mean()})
        linhas.append(r)
    salvar(linhas, "A_descritivas")
    bal = []
    for c in ["af", "fa", "srp", "sigilo", "me_epp", "exclusiva", "lnq", "ln_vte"]:
        if c == XB:
            continue
        a, b = p.loc[p[XB] == 1, c].dropna(), p.loc[p[XB] == 0, c].dropna()
        bal.append({"variavel": c, "media_tratado": a.mean(), "media_controle": b.mean(),
                    "dif_padronizada": (a.mean() - b.mean()) / np.sqrt((a.var() + b.var()) / 2)})
    salvar(bal, "A_balanco_bruto")
    # concentração do fator por CNPJ
    top = p[p[XB] == 1].groupby("cnpj").size().sort_values(ascending=False)
    mapa = json.load(open(f"{TRAB}/mapas.json", encoding="utf-8")).get("cnpj_M", {})
    (top / top.sum()).head(30).rename("parcela").reset_index().assign(
        cnpj_txt=lambda x: x.cnpj.astype(str).map(mapa)).to_csv(f"{RES}/{T}_A_top_cnpj.csv", index=False)
    # uso do fator por ano e modo
    base = dec if dec is not None else p
    base.groupby(["ano", "modo_c"])[XB].agg(["mean", "size"]).reset_index().to_csv(f"{RES}/{T}_A_uso.csv", index=False)
    # mistura dentro da compra e da UASG
    mc = p.groupby("ncp_cod")[XB].agg(["min", "max"])
    mu = p.groupby("uasg")[XB].agg(["min", "max"])
    json.dump({"compras": int(len(mc)), "compras_mistas": int((mc["min"] != mc["max"]).sum()), "uasgs": int(len(mu)),
               "uasgs_mistas": int((mu["min"] != mu["max"]).sum())}, open(f"{RES}/{T}_A_mistura.json", "w"), indent=1)
    if T == "L":
        p["faixa"] = pd.cut(p.lic, [0, 1, 2, 5, 10, 1e9], labels=["1", "2", "3-5", "6-10", ">10"]).astype(str)
        p.groupby("faixa").agg(itens=("D2", "size"), D2=("D2", "mean"), D2_mediana=("D2", "median"), D1=("D1", "mean"),
                               V1=("V1", "mean")).reset_index().to_csv(f"{RES}/{T}_A_por_faixa.csv", index=False)


# ------------------------------------------------------------------ B: testes brutos e quantis
def bloco_B():
    p = preco()
    linhas = []
    for y in PRECO:
        q = p[p[y].notna()]
        a, b = q.loc[q[XB] == 1, y].to_numpy(), q.loc[q[XB] == 0, y].to_numpy()
        w = stats.ttest_ind(a, b, equal_var=False)
        mw = stats.mannwhitneyu(a, b, alternative="two-sided", method="asymptotic")
        ks = stats.ks_2samp(a, b, method="asymp")
        rc = fe.reg_fe(q, y, XB, rotulo="bruto CR1 por CNPJ")
        linhas.append({"y": y, "n_tratado": len(a), "n_controle": len(b), "media_tratado": a.mean(), "media_controle": b.mean(),
                       "dif": a.mean() - b.mean(), "welch_t": w.statistic, "welch_p": w.pvalue, "ep_cr1": rc.get("ep"),
                       "p_cr1": rc.get("p"), "mediana_tratado": np.median(a), "mediana_controle": np.median(b),
                       "mw_U": mw.statistic, "mw_p": mw.pvalue, "prob_superioridade": mw.statistic / (len(a) * len(b)),
                       "ks_D": ks.statistic, "ks_p": ks.pvalue})
        log("B", y, linhas[-1]["dif"])
    if CFG["dec"]:
        dec = dec_amostra()
        for y in PROC:
            a, b = dec.loc[dec[XB] == 1, y].to_numpy(), dec.loc[dec[XB] == 0, y].to_numpy()
            rc = fe.reg_fe(dec, y, XB, rotulo="bruto CR1")
            z = stats.ttest_ind(a, b, equal_var=False)
            linhas.append({"y": y, "n_tratado": len(a), "n_controle": len(b), "media_tratado": a.mean(),
                           "media_controle": b.mean(), "dif": a.mean() - b.mean(), "welch_t": z.statistic,
                           "welch_p": z.pvalue, "ep_cr1": rc.get("ep"), "p_cr1": rc.get("p")})
    salvar(linhas, "B_testes_brutos")
    qs = []
    for y in ("D1", "D2") + (("D4",) if CFG["d4"] else ()):
        q = p[p[y].notna()]
        r = fe.quantis_boot(q[y].to_numpy(), q[XB].to_numpy(), q.cnpj.to_numpy(), B=199, semente=SEMENTE)
        r.insert(0, "y", y)
        qs.append(r)
        log("B quantis", y)
    pd.concat(qs).to_csv(f"{RES}/{T}_B_quantis.csv", index=False)


# ------------------------------------------------------------------ C: escada de efeitos fixos
def bloco_C():
    p = preco()
    dec = dec_amostra() if CFG["dec"] else None
    linhas = []
    for base, ys in ((p, PRECO), (dec, PROC)):
        if base is None:
            continue
        for y in ys:
            for m, fes in FES.items():
                if m == "M5" and not CFG["m5"]:
                    linhas.append({"y": y, "modelo": m, "x": XC, "nota": "não identificado: o fator é constante na compra"})
                    continue
                princ = (y, m) in PRINC
                t = time.time()
                r = fe.reg_fe(base, y, XC, ctrls(m, y), fes, wcr=999 if princ else 0, cluster2="produto" if princ else None,
                              semente=SEMENTE, rotulo=m)
                r.update({"modelo": m, "principal": princ, "segundos": round(time.time() - t)})
                linhas.append(r)
                log("C", y, m, round(r.get("beta", np.nan), 3), round(r.get("ep", np.nan), 3), r.get("obs"), r["segundos"])
                pd.DataFrame(linhas).to_csv(f"{RES}/{T}_C_parcial.csv", index=False)
    df = pd.DataFrame(linhas)
    pr = df.get("principal", pd.Series(False, index=df.index)).fillna(False).astype(bool)
    df.loc[pr, "p_holm_cr1"] = fe.holm(df.loc[pr, "p"].to_numpy())
    df.loc[pr, "p_holm_wcr"] = fe.holm(df.loc[pr, "p_wcr"].to_numpy())
    df["dif_minima_detectavel_80"] = 2.8 * df.get("ep")
    salvar(df, "C_escada")


# ------------------------------------------------------------------ D: CEM
def bloco_D():
    p = preco()
    linhas, bal = [], []
    p["qq"] = p.groupby("produto").lnq.rank(pct=True).mul(5).clip(upper=4.999).fillna(-1).astype(int)
    p["cel"] = fe.codif(p.produto.to_numpy(), p.ano.to_numpy(), p.uf.to_numpy(), p.modo_c.to_numpy(), p.qq.to_numpy())
    ys = [y for y in ("D1", "D2", "D4", "D5", "V1") if y in p]
    for y in ys:
        s = p[p[y].notna() & p[XB].notna()].copy()
        g = s.groupby("cel")[XB].agg(["sum", "size"])
        ok = g.index[(g["sum"] > 0) & (g["size"] - g["sum"] > 0)]
        s = s[s.cel.isin(ok)].copy()
        n1 = s.groupby("cel")[XB].transform("sum")
        n0 = s.groupby("cel")[XB].transform("size") - n1
        N1, N0 = s[XB].sum(), (1 - s[XB]).sum()
        s["w_cem"] = np.where(s[XB] == 1, 1.0, (n1 / n0) * (N0 / N1))
        r = fe.reg_fe(s, y, XB, [], [("cel",)], peso="w_cem", rotulo="CEM (ATT)")
        r.update({"celulas_com_ambos": len(ok), "tratados_pareados": int(N1),
                  "tratados_total": int(p.loc[p[y].notna(), XB].sum())})
        r2 = fe.reg_fe(s, y, XB, ["lnq", "me_epp", "exclusiva"] + POL, [("cel",), ("uasg",)], peso="w_cem", rotulo="CEM + FE UASG")
        linhas += [r, r2]
        log("D", y, r.get("beta"), r2.get("beta"))
        if y == "D2":
            for c in ["lnq", "srp", "sigilo", "me_epp", "exclusiva", "ln_vte", "af"]:
                if c == XB:
                    continue
                ss = s[s[c].notna()]
                m1 = ss.loc[ss[XB] == 1, c].mean()
                m0 = np.average(ss.loc[ss[XB] == 0, c], weights=ss.loc[ss[XB] == 0, "w_cem"])
                sd = np.sqrt((ss.loc[ss[XB] == 1, c].var() + ss.loc[ss[XB] == 0, c].var()) / 2)
                bal.append({"variavel": c, "media_tratado": m1, "media_controle_ponderada": m0, "dif_padronizada": (m1 - m0) / sd})
    salvar(linhas, "D_cem")
    salvar(bal, "D_cem_balanco")


# ------------------------------------------------------------------ E: IPW e duplamente robusto
def bloco_E():
    p = preco()
    p["lnq_dec"] = pd.qcut(p.lnq.rank(method="first"), 10, labels=False)
    p["vte_dec"] = pd.qcut(p.ln_vte.fillna(p.ln_vte.median()).rank(method="first"), 10, labels=False)
    freq = p.grupo2.value_counts(normalize=True)
    p["g2"] = np.where(p.grupo2.map(freq) >= 0.01, p.grupo2, -1)
    covs = ["uf", "ano", "modo_c", "esfera", "g2", "me_epp", "exclusiva", "lnq_dec", "vte_dec"] + POL
    rng = np.random.default_rng(SEMENTE)
    amostra = rng.choice(len(p), size=min(250_000, len(p)), replace=False)
    colunas = None

    def dm(df):
        X = pd.get_dummies(df[covs].astype("category") if False else df[covs].astype(str), dtype=np.float32)
        return X

    Xa = dm(p.iloc[amostra])
    colunas = Xa.columns
    Xm = np.column_stack([np.ones(len(Xa)), Xa.to_numpy(np.float64)[:, 1:]]) if False else np.column_stack(
        [np.ones(len(Xa)), Xa.to_numpy(np.float64)])
    # remove colunas constantes e uma coluna por bloco para evitar colinearidade perfeita
    var = Xm.std(0) > 0
    var[0] = True
    manter = np.flatnonzero(var)
    b = fe.logit(Xm[:, manter], p[XB].to_numpy(float)[amostra])
    del Xm, Xa
    ps = np.empty(len(p))
    for i in range(0, len(p), 300_000):
        X = dm(p.iloc[i:i + 300_000]).reindex(columns=colunas, fill_value=0).to_numpy(np.float64)
        X = np.column_stack([np.ones(len(X)), X])[:, manter]
        ps[i:i + 300_000] = 1 / (1 + np.exp(-np.clip(X @ b, -30, 30)))
    p["ps"] = ps
    y1 = p[XB].to_numpy() == 1
    auc = float(stats.mannwhitneyu(ps[y1][:200000], ps[~y1][:200000]).statistic / (min(y1.sum(), 200000) * min((~y1).sum(), 200000)))
    sobre = {"ps_media_tratado": float(ps[y1].mean()), "ps_media_controle": float(ps[~y1].mean()),
             "fora_aparo": float(((ps < 0.02) | (ps > 0.98)).mean()), "amostra_ajuste": len(amostra),
             "parametros": len(manter), "auc": auc}
    q = p[(p.ps >= 0.02) & (p.ps <= 0.98)].copy()
    q["w_ipw"] = np.where(q[XB] == 1, 1.0, q.ps / (1 - q.ps))
    linhas = []
    ctrl_dr = ["lnq", "me_epp", "exclusiva", "af", "fa"] + POL
    for y in [y for y in ("D1", "D2", "D4", "D5", "V1") if y in q]:
        s = q[q[y].notna()]
        r = fe.reg_fe(s, y, XB, [], [], peso="w_ipw", rotulo="IPW ATT (Hájek)")
        r2 = fe.reg_fe(s, y, XB, ctrl_dr, FES["M2"][:2], peso="w_ipw", rotulo="DR: IPW + regressão (FE produto×ano, UF×mês)")
        r3 = fe.reg_fe(s, y, XB, ctrl_dr, FES["M3"], peso="w_ipw", rotulo="DR + FE UASG")
        linhas += [r, r2, r3]
        log("E", y, r.get("beta"), r2.get("beta"), r3.get("beta"))
    salvar(linhas, "E_ipw")
    json.dump(sobre, open(f"{RES}/{T}_E_propensao.json", "w"), indent=1)


# ------------------------------------------------------------------ F: Oster
def bloco_F():
    p = preco()
    linhas = []
    for y in [y for y in ("D1", "D2", "D4") if y in PRECO]:
        for completo in ("M3", "M4"):
            ct = ctrls(completo, y)
            cols = [y, XC] + ct
            sub = p[p[cols].notna().all(axis=1)]
            rt = fe.reg_fe(sub, y, XC, ct, FES[completo])
            for rot, kw in (("M1 (produto×ano)", dict(ctrl=[], fes=FES["M1"])), ("bruto", dict(ctrl=[], fes=[]))):
                rc = fe.reg_fe(sub, y, XC, **kw)
                for fator, nome in ((1.3, ""), (99, " | Rmax=1")):
                    o = fe.oster(rc["beta"], rc["r2"], rt["beta"], rt["r2"], rmax_fator=fator)
                    o.update({"y": y, "modelo_completo": completo, "modelo_curto": rot + nome, "obs": rt["obs"]})
                    linhas.append(o)
            log("F", y, completo)
    salvar(linhas, "F_oster")


# ------------------------------------------------------------------ G: variável instrumental (política da UASG)
def z_loo(dec):
    f = dec[XB].to_numpy(float)
    ut = fe.codif(dec.uasg.to_numpy(), dec.tri.to_numpy())
    nut = np.bincount(ut)
    sut = np.bincount(ut, weights=f)
    nc = dec.ncp_cod.to_numpy().astype(np.int64)
    n_c = np.bincount(nc)
    s_c = np.bincount(nc, weights=f)
    ut_c = np.zeros(len(n_c), np.int64)
    ut_c[nc] = ut
    den = nut[ut_c] - n_c
    with np.errstate(invalid="ignore", divide="ignore"):
        z = np.where(den > 0, (sut[ut_c] - s_c) / den, np.nan)
    return z


def bloco_G():
    p = preco()
    dec = dec_amostra()
    z = z_loo(dec)
    del dec
    p["z"] = z[p.ncp_cod.to_numpy().astype(np.int64)]
    linhas = []
    for y in [y for y in ("D1", "D2", "D4") if y in PRECO]:
        ct = ctrls("M3", y)
        for fes, rot in (([("uasg", "produto"), ("produto", "tri")], "FE UASG×produto + produto×trimestre"),
                         ([("uasg",), ("produto", "ano"), ("uf", "mes")], "FE UASG + produto×ano + UF×mês")):
            r = fe.iv_fe(p, y, XB, "z", ct, fes, rotulo="2SLS " + rot)
            linhas.append(r)
            q = p[p.z.notna()]
            rr = fe.reg_fe(q, y, "z", ct, fes, rotulo="forma reduzida " + rot)
            linhas.append(rr)
            ro = fe.reg_fe(q, y, XB, ct, fes, rotulo="MQO mesma amostra " + rot)
            linhas.append(ro)
            log("G", y, rot, r.get("beta"), r.get("F_primeira_etapa"), ro.get("beta"))
    dec = dec_amostra()
    dec["z"] = z[dec.ncp_cod.to_numpy().astype(np.int64)]
    for y in PROC:
        ct = ctrls("M3", "homol")
        r = fe.iv_fe(dec, y, XB, "z", ct, [("uasg", "produto"), ("produto", "tri")], rotulo="2SLS processo, FE UASG×produto + produto×trimestre")
        linhas.append(r)
        log("G", y, r.get("beta"))
    salvar(linhas, "G_iv")


# ------------------------------------------------------------------ H: estudo de eventos (mudança de política da UASG)
def achar_eventos(dec, sentido, baixo=0.10, alto=0.50, min_pre=2, min_pos=2):
    s = dec.groupby(["uasg", "tri"])[XB].mean().reset_index().sort_values(["uasg", "tri"])
    ev, nunca = {}, []
    for u, g in s.groupby("uasg", sort=False):
        v = g[XB].to_numpy()
        t = g.tri.to_numpy()
        if sentido == "adocao":
            a, b = v <= baixo, v >= alto
            ctr = a.all()
        else:
            a, b = v >= 1 - baixo, v <= 1 - alto   # abandono: de ≥ 90% para ≤ 50%
            ctr = a.all()
        if ctr:
            nunca.append(u)
            continue
        for k in range(min_pre, len(v) - min_pos + 1):
            if a[:k].all() and b[k:].all():
                ev[u] = int(t[k])
                break
    return ev, nunca


def bloco_H():
    dec = dec_amostra()
    eventos = {s: achar_eventos(dec, s) for s in ("adocao", "abandono")}
    del dec
    p = preco()
    p = p[["uasg", "tri", "produto", "cnpj", "D1", "D2", "ncp_cod"]].copy()
    rng = np.random.default_rng(SEMENTE)
    linhas, coefs, janela = [], [], 4
    for sentido in ("adocao", "abandono"):
        ev, nunca = eventos[sentido]
        nunca = np.array(sorted(nunca))
        ctr = set(rng.choice(nunca, size=max(1, int(0.25 * len(nunca))), replace=False).tolist()) if len(nunca) else set()
        log("H", sentido, "eventos", len(ev), "controles", len(nunca), "amostrados", len(ctr))
        pilhas = []
        for coorte in sorted(set(ev.values())):
            trat = [u for u, c in ev.items() if c == coorte]
            m = p.uasg.isin(trat + list(ctr)) & p.tri.between(coorte - janela, coorte + janela)
            st = p.loc[m].copy()
            st["pilha"] = coorte
            st["tratada"] = st.uasg.isin(trat).astype(np.int8)
            st["k"] = (st.tri - coorte).astype(np.int8)
            pilhas.append(st)
        if not pilhas:
            continue
        S = pd.concat(pilhas, ignore_index=True)
        del pilhas
        S["did"] = (S.tratada * (S.k >= 0)).astype(np.float32)
        n_trat = S.loc[S.tratada == 1].groupby("pilha").uasg.nunique().sum()
        fes = [("pilha", "uasg", "produto"), ("pilha", "produto", "tri")]
        for y in ("D2", "D1"):
            r = fe.reg_fe(S, y, "did", [], fes, rotulo=f"DiD empilhado ({sentido})", wcr=499, semente=SEMENTE)
            r.update({"sentido": sentido, "uasgs_tratadas": int(n_trat), "uasgs_controle_amostradas": len(ctr)})
            linhas.append(r)
            log("H", sentido, y, r.get("beta"), r.get("ep"), n_trat)
            ks = [k for k in range(-janela, janela + 1) if k != -1]
            for k in ks:
                S[f"e{k}"] = ((S.tratada == 1) & (S.k == k)).astype(np.float32)
            nomes, b, V, G, obs = fe.reg_multi(S, y, [f"e{k}" for k in ks], fes)
            se = np.sqrt(np.diag(V))
            pre = [i for i, nm in enumerate(nomes) if int(nm[1:]) < -1]
            if len(pre) >= 1 and G > 2:
                Vp = V[np.ix_(pre, pre)]
                wald = float(b[pre] @ np.linalg.pinv(Vp) @ b[pre])
                p_pre = float(stats.f.sf(wald / len(pre), len(pre), G - 1))
            else:
                p_pre = np.nan
            for i, nm in enumerate(nomes):
                coefs.append({"sentido": sentido, "y": y, "k": int(nm[1:]), "beta": b[i], "ep": se[i],
                              "ic_inf": b[i] - 1.96 * se[i], "ic_sup": b[i] + 1.96 * se[i], "p_pre_conjunto": p_pre,
                              "obs": obs, "clusters": G})
            S = S.drop(columns=[f"e{k}" for k in ks])
        del S
    salvar(linhas, "H_eventos")
    salvar(coefs, "H_eventos_coef")


# ------------------------------------------------------------------ I: heterogeneidade
def bloco_I():
    p = preco()
    p["faixa_q"] = pd.qcut(p.lnq.rank(method="first"), 3, labels=False)
    grupos = {"modo": "modo_c", "esfera": "esfera", "ano": "ano", "quantidade": "faixa_q"}
    linhas = []
    for y in ("D1", "D2"):
        ct = ctrls("M3", y)
        for gn, col in grupos.items():
            for val, sub in p.groupby(col):
                n1 = int((sub[XB] == 1).sum())
                n0 = int((sub[XB] == 0).sum())
                if n1 < 500 or n0 < 500:
                    continue
                ct2 = [c for c in ct if sub[c].nunique() > 1]
                r = fe.reg_fe(sub, y, XC, ct2, FES["M3"], rotulo=f"M3 | {gn} = {val}")
                r.update({"grupo": gn, "valor": str(val), "n_tratado": n1, "n_controle": n0})
                linhas.append(r)
                log("I", y, gn, val, r.get("beta"))
        for col in POL + ["af", "exclusiva"]:
            p["sx"] = p[XC] * p[col]
            r = fe.reg_fe(p, y, "sx", [XC] + [c for c in ct if c != col or True], FES["M3"], rotulo=f"interação {XC} × {col} (M3)")
            r.update({"grupo": "interação", "valor": col})
            linhas.append(r)
    salvar(linhas, "I_heterogeneidade")


# ------------------------------------------------------------------ J: sensibilidades
def bloco_J():
    p = preco()
    linhas = []
    top = p[p[XB] == 1].cnpj.value_counts().index[0]
    p["w_compra"] = 1.0 / p.groupby("ncp_cod").ncp_cod.transform("size")
    for y in ("D1", "D2"):
        ct = ctrls("M3", y)
        lim4 = 100 * np.log(4)
        casos = [
            ("J1 sem os outros fatores", p, dict(ctrl=[c for c in ct if c not in POL])),
            ("J2 sem ln_vte", p, dict(ctrl=[c for c in ct if c != "ln_vte"])),
            ("J3 corte ln 4", p[p[y].abs() < lim4], {}),
            ("J4 peso igual por compra", p, dict(peso="w_compra")),
            ("J5 sem o maior CNPJ do fator", p[p.cnpj != top], {}),
            ("J6 só Aberto", p[p.modo_c == 0], {}),
            ("J6 só Aberto-Fechado", p[p.modo_c == 1], {}),
            ("J7 produtos com ≥ 20 CNPJs doadores", p[p.cd_all >= 20], {}),
            ("J8 EP por UASG", p, dict(cluster="uasg")),
            ("só 2025–2026", p[p.ano >= 2025], {}),
            ("sem 2026", p[p.ano <= 2025], {}),
        ]
        for rot, sub, kw in casos:
            kw = dict(kw)
            c_ = kw.pop("ctrl", ct)
            c_ = [c for c in c_ if sub[c].nunique() > 1]
            r = fe.reg_fe(sub, y, XC, c_, FES["M3"], rotulo=rot, **kw)
            linhas.append(r)
            log("J", y, rot, r.get("beta"))
        lo, hi = p[y].quantile([0.01, 0.99])
        r = fe.reg_fe(p.assign(yw=p[y].clip(lo, hi)), "yw", XC, ct, FES["M3"], rotulo="J9 winsorizado 1/99")
        r["y"] = y
        linhas.append(r)
    del p
    ps = preco("S")
    for y in ("D1", "D2"):
        r = fe.reg_fe(ps, y, XC, ctrls("M3", y), FES["M3"], rotulo="J10 serviços (CATSER)")
        linhas.append(r)
        log("J serviços", y, r.get("beta"))
    salvar(linhas, "J_sensibilidade")


# ------------------------------------------------------------------ K / M: desfechos dos PDFs no Aberto-Fechado
def bloco_K():
    d = dec_amostra()
    q = d[(d.af == 1) & d.lic.notna()].copy()
    apos = np.fmin(q.lance_aberto, q.lance_fechado)
    ok = (q.lance_aberto > 0) & (apos > 0)
    q["ganho_fechada"] = (100 * np.log(q.lance_aberto / apos)).where(ok)
    q["fechada_melhora"] = (q.lance_fechado < q.lance_aberto).astype(float).where(q.lance_aberto > 0)
    linhas = [{"rotulo": "amostra AF com licitantes", "obs": len(q), "tratados": int(q[XB].sum())}]
    xs = XC
    for y in ("ln_lic", "ganho_fechada", "fechada_melhora"):
        if y == XC:
            continue
        for m in ("M1", "M3", "M4"):
            ct = [c for c in ctrls(m, "D2") if c not in ("af", "fa")]
            ct = [c for c in ct if c != XC]
            r = fe.reg_fe(q, y, xs, ct, FES[m], rotulo=f"AF/PDF {m}", wcr=499 if m in ("M3", "M4") else 0, semente=SEMENTE)
            linhas.append(r)
            log("K", y, m, r.get("beta"))
    salvar(linhas, "K_pdf")


# ------------------------------------------------------------------ L: licitantes como desfecho do fator (S e R)
def bloco_L():
    d = dec_amostra()
    q = d[d.lic.notna()].copy()
    linhas = [{"rotulo": "itens decididos com licitantes", "obs": len(q), "tratados": int(q[XB].sum())}]
    for y in ("ln_lic", "alta"):
        for m, fes in FES.items():
            if m == "M5" and not CFG["m5"]:
                linhas.append({"y": y, "modelo": m, "nota": "não identificado"})
                continue
            ct = ctrls(m, "D2")
            r = fe.reg_fe(q, y, XC, ct, fes, wcr=499 if (m in ("M3", "M4") and y == "ln_lic") else 0, semente=SEMENTE, rotulo=m)
            r["modelo"] = m
            linhas.append(r)
            log("L", y, m, r.get("beta"), r.get("ep"))
    # mediação descritiva: D2 em M3 com e sem ln_lic, na mesma amostra
    p = preco()
    p = p[p.lic.notna()]
    ct = ctrls("M3", "D2")
    r0 = fe.reg_fe(p, "D2", XC, ct, FES["M3"], rotulo="D2 M3, amostra com licitantes, sem ln_lic")
    r1 = fe.reg_fe(p, "D2", XC, ct + ["ln_lic"], FES["M3"], rotulo="D2 M3, amostra com licitantes, com ln_lic (mediador)")
    linhas += [r0, r1]
    salvar(linhas, "L_licitantes")


BLOCOS = {"A": bloco_A, "B": bloco_B, "C": bloco_C, "D": bloco_D, "E": bloco_E, "F": bloco_F, "G": bloco_G, "H": bloco_H,
          "I": bloco_I, "J": bloco_J, "K": bloco_K, "L": bloco_L, "M": bloco_K}
APLICA = {"S": "ABCDEFGHIJKL", "R": "ABCDEFGHIJKL", "L": "ABCDEFIJM"}


def main():
    pedidos = PEDIDOS or list(APLICA[T])
    log("início", T, pedidos)
    for b in pedidos:
        if b not in APLICA[T]:
            log("bloco", b, "não se aplica ao teste", T)
            continue
        if b in ("K", "M") and T == "L" and b == "K":
            continue
        t = time.time()
        BLOCOS[b]()
        log("bloco", b, "ok", round(time.time() - t), "s")


if __name__ == "__main__":
    main()
