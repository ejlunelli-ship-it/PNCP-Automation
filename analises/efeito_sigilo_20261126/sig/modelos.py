"""Funções de estimação: regressão com FE (escada M1–M5), 2SLS com FE, logit agregado, Oster, quantis com bootstrap."""
import numpy as np
import pandas as pd
from scipy import stats

from sig.inferencia import codificar, demean, remover_singletons, vcov_cluster, wild_cluster

FES = {
    "M1": [("produto", "ano")],
    "M2": [("produto", "ano"), ("uf", "mes")],
    "M3": [("produto", "ano"), ("uf", "mes"), ("uasg",)],
    "M4": [("uasg", "produto"), ("mes",)],
    "M5": [("ncp",), ("produto", "ano")],
}
CTRL_ITEM = ["lnq", "me_epp", "exclusiva"]
CTRL_COMPRA = ["af", "fa", "srp", "ln_vte"]


def controles(modelo, y, usar_vte=True):
    if modelo == "M1":
        return []
    c = list(CTRL_ITEM)
    if modelo != "M5":
        c += [x for x in CTRL_COMPRA if usar_vte or x != "ln_vte"]
    return c


def preparar_amostra(d, y, x, ctrl, fes, extra=()):
    cols = [y, x] + list(ctrl) + list(extra)
    m = np.ones(len(d), bool)
    for c in cols:
        m &= d[c].notna().to_numpy()
    # copia só as colunas necessárias (memória)
    usar = list(dict.fromkeys(cols + [c for f in fes for c in f] + ["cnpj", "produto", "ano", "ncp"] +
                              [c for c in ("cnpj_txt", "uf", "uasg") if c in d]))
    sub = d.loc[m, [c for c in usar if c in d]]
    codes = [codificar(*[sub[c].to_numpy() for c in f]) for f in fes]
    keep = remover_singletons(codes) if codes else np.ones(len(sub), bool)
    sub = sub.iloc[np.flatnonzero(keep)]
    codes = [codificar(c[keep]) for c in codes]
    return sub, codes


def reg_fe(d, y, x="sigilo", ctrl=(), fes=(), cluster="cnpj", peso=None, wcr=0, cluster2=None, semente=1,
           tol=1e-7, max_iter=3000, rotulo=None):
    """y ~ x + ctrl + FE. Retorna dict com β de x, EP CR1 por cluster, IC, p e diagnósticos."""
    sub, codes = preparar_amostra(d, y, x, ctrl, fes, extra=[cluster] + ([peso] if peso else []))
    if len(sub) < 10 or sub[cluster].nunique() < 2 or sub[x].nunique() < 2:
        return {"rotulo": rotulo, "y": y, "obs": len(sub), "beta": np.nan, "nota": "amostra degenerada"}
    w = np.ones(len(sub)) if peso is None else sub[peso].to_numpy(float)
    M = np.column_stack([sub[y].to_numpy(float), sub[x].to_numpy(float)] + [sub[c].to_numpy(float) for c in ctrl])
    D = demean(M, codes, w, tol, max_iter)
    yd, Xd = D[:, 0], D[:, 1:]
    # remove colunas degeneradas (absorvidas pelos FE)
    viva = np.sqrt((w[:, None] * Xd ** 2).sum(0)) > 1e-8 * np.sqrt(len(w))
    if not viva[0]:
        return {"rotulo": rotulo, "y": y, "obs": len(sub), "beta": np.nan, "nota": "x absorvido pelos FE"}
    Xd = Xd[:, viva]
    b = np.linalg.pinv((Xd * w[:, None]).T @ Xd) @ ((Xd * w[:, None]).T @ yd)
    e = yd - Xd @ b
    cl = codificar(sub[cluster].to_numpy())
    V, G = vcov_cluster(Xd, e, cl, w)
    se = float(np.sqrt(max(V[0, 0], 0)))
    tc = stats.t.ppf(0.975, G - 1)
    beta = float(b[0])
    # variação identificadora de x por cluster (após FWL nos controles)
    x1 = Xd[:, 0].copy()
    if Xd.shape[1] > 1:
        Z = Xd[:, 1:]
        x1 -= Z @ (np.linalg.pinv((Z * w[:, None]).T @ Z) @ ((Z * w[:, None]).T @ x1))
    sh = np.bincount(cl, weights=w * x1 ** 2, minlength=cl.max() + 1)
    sh = sh / sh.sum()
    yv = sub[y].to_numpy(float)
    sst = float(np.sum(w * (yv - np.average(yv, weights=w)) ** 2))
    out = {"rotulo": rotulo, "y": y, "x": x, "fes": " + ".join("×".join(f) for f in fes) or "nenhum",
           "controles": ",".join(ctrl), "obs": int(len(sub)), "obs_s1": int(sub[x].sum()) if set(np.unique(sub[x])) <= {0, 1} else None,
           "media_y_s0": float(np.average(yv[sub[x].to_numpy() == 0], weights=w[sub[x].to_numpy() == 0])) if (sub[x] == 0).any() else np.nan,
           "beta": beta, "ep": se, "ic_inf": beta - tc * se, "ic_sup": beta + tc * se,
           "p": float(2 * stats.t.sf(abs(beta / se), G - 1)) if se > 0 else np.nan, "clusters": int(G),
           "n_efetivo_clusters": float(1 / np.sum(sh ** 2)), "share_top1_cluster": float(sh.max()),
           "top1_cluster": str(pd.Series(sub[cluster + "_txt"].to_numpy() if cluster + "_txt" in sub else sub[cluster].to_numpy()).groupby(cl).first().iloc[int(sh.argmax())]),
           "r2": 1 - float(np.sum(w * e ** 2)) / sst if sst > 0 else np.nan,
           "var_ident_rel": float(np.sum(w * x1 ** 2) / np.sum(w * (sub[x] - np.average(sub[x], weights=w)) ** 2))}
    if cluster2:
        V2, G2 = vcov_cluster(Xd, e, (cl, codificar(sub[cluster2].to_numpy())), w)
        se2 = float(np.sqrt(max(V2[0, 0], 0)))
        out.update({"ep_2vias": se2, "p_2vias": float(2 * stats.t.sf(abs(beta / se2), G2 - 1)) if se2 > 0 else np.nan})
    if wcr:
        wb = wild_cluster(yd, Xd, cl, w, wcr, semente)
        out.update({"p_wcr": wb["p_wcr"], "ic_wcu_inf": wb["ic_wcu_inf"], "ic_wcu_sup": wb["ic_wcu_sup"]})
    return out


def iv_fe(d, y, x, z, ctrl=(), fes=(), cluster="cnpj", tol=1e-7, max_iter=3000, rotulo=None):
    """2SLS com FE (FWL): x instrumentado por z. Retorna β, EP CR1, F da 1ª etapa (CR1, Kleibergen-Paap 1 instr.)."""
    sub, codes = preparar_amostra(d, y, x, list(ctrl) + [z], fes, extra=[cluster])
    M = np.column_stack([sub[c].to_numpy(float) for c in [y, x, z] + list(ctrl)])
    D = demean(M, codes, None, tol, max_iter)
    yd, xd, zd, W = D[:, 0], D[:, 1], D[:, 2], D[:, 3:]
    if W.shape[1]:
        P = lambda v: v - W @ np.linalg.lstsq(W, v, rcond=None)[0]
        yd, xd, zd = P(yd), P(xd), P(zd)
    cl = codificar(sub[cluster].to_numpy())
    # 1ª etapa
    pi = (zd @ xd) / (zd @ zd)
    u = xd - pi * zd
    V1, G = vcov_cluster(zd[:, None], u, cl)
    F = float(pi ** 2 / V1[0, 0])
    # forma reduzida
    rf = (zd @ yd) / (zd @ zd)
    b = (zd @ yd) / (zd @ xd)
    e = yd - b * xd
    S = np.bincount(cl, weights=zd * e, minlength=cl.max() + 1)
    n, k = len(yd), 1 + W.shape[1]
    c = G / (G - 1) * (n - 1) / max(n - k, 1)
    se = float(np.sqrt(c * np.sum(S ** 2)) / abs(zd @ xd))
    tc = stats.t.ppf(0.975, G - 1)
    return {"rotulo": rotulo, "y": y, "x": x, "instrumento": z, "obs": int(n), "beta": float(b), "ep": se,
            "ic_inf": b - tc * se, "ic_sup": b + tc * se, "p": float(2 * stats.t.sf(abs(b / se), G - 1)),
            "clusters": int(G), "primeira_etapa": float(pi), "F_primeira_etapa": F, "forma_reduzida": float(rf),
            "fes": " + ".join("×".join(f) for f in fes)}


def logit_agregado(X, n1, n, max_iter=50, tol=1e-10):
    """Logit binomial em células: X (células × k, com constante), n1 sucessos, n totais. Newton-Raphson."""
    b = np.zeros(X.shape[1])
    for _ in range(max_iter):
        eta = X @ b
        p = 1 / (1 + np.exp(-eta))
        g = X.T @ (n1 - n * p)
        H = (X * (n * p * (1 - p))[:, None]).T @ X + 1e-8 * np.eye(X.shape[1])
        passo = np.linalg.solve(H, g)
        b += passo
        if np.max(np.abs(passo)) < tol:
            break
    return b


def oster(beta_c, r2_c, beta_t, r2_t, rmax_fator=1.3):
    """Aproximação de Oster (2019): δ* para β = 0 e β*(δ = 1, Rmax = fator·R̃²).
    c = modelo curto (FE mínimos), t = modelo completo."""
    rmax = min(1.0, rmax_fator * r2_t)
    den = (beta_c - beta_t) * (rmax - r2_t)
    delta = beta_t * (r2_t - r2_c) / den if den != 0 else np.inf
    beta_star = beta_t - (beta_c - beta_t) * (rmax - r2_t) / (r2_t - r2_c) if r2_t != r2_c else np.nan
    return {"beta_curto": beta_c, "r2_curto": r2_c, "beta_completo": beta_t, "r2_completo": r2_t, "rmax": rmax,
            "delta_para_beta_zero": float(delta), "beta_star_delta1": float(beta_star)}


def quantis_boot(y, s, cl, qs=(0.1, 0.25, 0.5, 0.75, 0.9), B=199, semente=7):
    """Diferenças de quantis S1 − S0 com bootstrap de clusters (pesos multinomiais por cluster)."""
    rng = np.random.default_rng(semente)
    y = np.asarray(y, float)
    s = np.asarray(s, int)
    cl = codificar(cl)
    G = cl.max() + 1
    o = np.argsort(y, kind="stable")
    y, s, cl = y[o], s[o], cl[o]

    def wq(mask, wt):
        yy, ww = y[mask], wt[mask]
        cw = np.cumsum(ww)
        tot = cw[-1]
        return np.array([yy[min(np.searchsorted(cw, q * tot), len(yy) - 1)] for q in qs])

    um = np.ones(len(y))
    est = wq(s == 1, um) - wq(s == 0, um)
    bs = np.empty((B, len(qs)))
    for b in range(B):
        wc = rng.multinomial(G, np.full(G, 1 / G)).astype(float)
        wt = wc[cl]
        m1, m0 = (s == 1) & (wt > 0), (s == 0) & (wt > 0)
        bs[b] = wq(m1, wt) - wq(m0, wt)
    se = bs.std(0, ddof=1)
    return pd.DataFrame({"quantil": qs, "dif_s1_s0": est, "ep_boot": se, "ic_inf": np.quantile(bs, 0.025, axis=0),
                         "ic_sup": np.quantile(bs, 0.975, axis=0),
                         "p_normal": 2 * stats.norm.sf(np.abs(est / np.where(se > 0, se, np.nan)))})
