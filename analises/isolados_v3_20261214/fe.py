"""Biblioteca estatística escrita do zero em 14/12/2026 (protocolo.md: nada reaproveitado).

- codif: combina colunas em códigos densos de grupo.
- remover_singletons, absorver: efeitos fixos de alta dimensão por projeções alternadas (bincount).
- reg_fe: MQO com FE, EP CR1 por cluster, duas vias (inclusão-exclusão), bootstrap selvagem restrito (Webb), clusters efetivos.
- iv_fe: 2SLS com FE.  logit: IRLS.  oster: limites de Oster (2019).  holm.
- loo_bench: mediana/média geométrica leave-out por grupo, com doadores arbitrários.
- quantis_boot: diferença de quantis entre dois grupos com bootstrap por cluster.
"""
import numpy as np
import pandas as pd
from scipy import stats

WEBB = np.array([-np.sqrt(1.5), -1.0, -np.sqrt(0.5), np.sqrt(0.5), 1.0, np.sqrt(1.5)])


# ------------------------------------------------------------------ códigos de grupo
def codif(*cols):
    """Códigos densos 0..K-1 da combinação das colunas (inteiros ou categorias)."""
    cod = None
    for c in cols:
        c = np.asarray(c)
        u = pd.factorize(c)[0].astype(np.int64)
        if cod is None:
            cod = u
        else:
            cod = pd.factorize(cod * (int(u.max()) + 1) + u)[0].astype(np.int64)
    return cod


def remover_singletons(codes):
    """Máscara das linhas que restam depois de remover iterativamente grupos com uma só observação em algum FE."""
    n = len(codes[0])
    manter = np.ones(n, bool)
    while True:
        mudou = False
        for c in codes:
            cnt = np.bincount(c[manter], minlength=int(c.max()) + 1)
            ruim = manter & (cnt[c] <= 1)
            if ruim.any():
                manter &= ~ruim
                mudou = True
        if not mudou:
            return manter


def absorver(M, codes, w=None, tol=1e-8, max_iter=2000):
    """Resíduo de M depois de projetar nos efeitos fixos. Um FE (ou nenhum): subtração exata de médias. Dois ou mais:
    mínimos quadrados esparsos (LSMR) nas dummies, que converge em dezenas de iterações onde as projeções alternadas
    levam milhares (desvio de implementação de 14/12/2026, ver desvios.md). Mesma solução, outro algoritmo."""
    if len(codes) <= 1:
        return absorver_ap(M, codes, w, tol, max_iter)
    from scipy import sparse
    from scipy.sparse.linalg import lsmr
    M = np.array(M, dtype=np.float64, copy=True)
    if M.ndim == 1:
        M = M[:, None]
    n = M.shape[0]
    cols, off = [], 0
    for c in codes:
        cols.append(c.astype(np.int64) + off)
        off += int(c.max()) + 1
    Z = sparse.csr_matrix((np.ones(n * len(codes)), (np.tile(np.arange(n), len(codes)), np.concatenate(cols))),
                          shape=(n, off))
    sw = None if w is None else np.sqrt(w)
    Zw = Z if sw is None else sparse.diags(sw) @ Z
    out = np.empty_like(M)
    for j in range(M.shape[1]):
        mj = M[:, j] if sw is None else M[:, j] * sw
        g = lsmr(Zw, mj, atol=tol * 1e-2, btol=tol * 1e-2, conlim=1e10, maxiter=max_iter)[0]
        r = mj - Zw @ g
        out[:, j] = r if sw is None else r / sw
    return out


def absorver_ap(M, codes, w=None, tol=1e-8, max_iter=2000):
    """Subtrai as médias (ponderadas) de cada FE, por projeções alternadas, até convergir. M: (n, k) float64."""
    M = np.array(M, dtype=np.float64, copy=True)
    if M.ndim == 1:
        M = M[:, None]
    if not codes:
        mu = np.average(M, axis=0, weights=w)
        return M - mu
    K = [int(c.max()) + 1 for c in codes]
    den = [np.bincount(c, weights=w, minlength=k) if w is not None else np.bincount(c, minlength=k).astype(float)
           for c, k in zip(codes, K)]
    escala = np.abs(M).max(axis=0) + 1e-30
    for it in range(max_iter):
        mx = 0.0
        for c, k, d in zip(codes, K, den):
            for j in range(M.shape[1]):
                s = np.bincount(c, weights=M[:, j] if w is None else M[:, j] * w, minlength=k)
                m = (s / d)[c]
                M[:, j] -= m
                mx = max(mx, float(np.abs(m).max() / escala[j]))
        if len(codes) == 1 or mx < tol:
            break
    return M


# ------------------------------------------------------------------ variância em cluster
def _scores(X, e, cl, w):
    S = X * (e if w is None else e * w)[:, None]
    G = int(cl.max()) + 1
    out = np.zeros((G, X.shape[1]))
    for j in range(X.shape[1]):
        out[:, j] = np.bincount(cl, weights=S[:, j], minlength=G)
    return out


def vcov_cr1(X, e, cl, w=None, XtX_inv=None, k_extra=0):
    N, K = X.shape
    S = _scores(X, e, cl, w)
    G = S.shape[0]
    if XtX_inv is None:
        XtX_inv = np.linalg.pinv((X * (1 if w is None else w[:, None])).T @ X)
    B = S.T @ S
    f = G / (G - 1) * (N - 1) / (N - K - k_extra)
    return f * XtX_inv @ B @ XtX_inv, G


def holm(p):
    p = np.asarray(p, float)
    o = np.argsort(p)
    m = len(p)
    aj = np.empty(m)
    mx = 0.0
    for r, i in enumerate(o):
        mx = max(mx, (m - r) * p[i])
        aj[i] = min(1.0, mx)
    return aj


# ------------------------------------------------------------------ regressão com FE
def preparar(d, cols, fes, extra=()):
    """Amostra completa nas colunas + códigos de FE sem singletons."""
    usar = list(dict.fromkeys(list(cols) + list(extra)))
    m = np.ones(len(d), bool)
    for c in usar:
        m &= d[c].notna().to_numpy()
    idx = np.flatnonzero(m)
    codes = [codif(*[d[c].to_numpy()[idx] for c in f]) for f in fes]
    if codes:
        keep = remover_singletons(codes)
        idx = idx[keep]
        codes = [codif(c[keep]) for c in codes]
    return idx, codes


def reg_fe(d, y, x, ctrl=(), fes=(), cluster="cnpj", peso=None, wcr=0, cluster2=None, semente=20261214, rotulo="",
           tol=1e-8):
    ctrl = list(ctrl)
    extra = [cluster] + ([cluster2] if cluster2 else []) + ([peso] if peso else [])
    idx, codes = preparar(d, [y, x] + ctrl, fes, extra)
    res = {"rotulo": rotulo, "y": y, "x": x}
    if len(idx) < 50:
        return {**res, "obs": len(idx), "beta": np.nan, "nota": "amostra pequena"}
    cl = codif(d[cluster].to_numpy()[idx])
    if cl.max() < 1 or np.unique(d[x].to_numpy()[idx]).size < 2:
        return {**res, "obs": len(idx), "beta": np.nan, "nota": "sem variação"}
    w = None if peso is None else d[peso].to_numpy(float)[idx]
    M = np.column_stack([d[y].to_numpy(float)[idx], d[x].to_numpy(float)[idx]] +
                        [d[c].to_numpy(float)[idx] for c in ctrl])
    tss = float(np.average((M[:, 0] - np.average(M[:, 0], weights=w)) ** 2, weights=w) * len(idx))
    D = absorver(M, codes, w, tol)
    yd, Xd = D[:, 0], D[:, 1:]
    viva = np.sqrt(((Xd ** 2) * (1 if w is None else w[:, None])).sum(0)) > 1e-7 * np.sqrt(len(yd))
    if not viva[0]:
        return {**res, "obs": len(idx), "beta": np.nan, "nota": "x absorvido pelos FE"}
    Xd = Xd[:, viva]
    ww = 1.0 if w is None else w[:, None]
    A = (Xd * ww).T @ Xd
    Ainv = np.linalg.pinv(A)
    b = Ainv @ ((Xd * ww).T @ yd)
    e = yd - Xd @ b
    ssr = float(np.sum((e ** 2) * (1 if w is None else w)))
    V, G = vcov_cr1(Xd, e, cl, w, Ainv)
    se = float(np.sqrt(max(V[0, 0], 0)))
    beta = float(b[0])
    t = beta / se if se > 0 else np.nan
    gl = G - 1
    res.update({"obs": len(idx), "clusters": G, "beta": beta, "ep": se, "t": t, "p": float(2 * stats.t.sf(abs(t), gl)),
                "ic_inf": beta - stats.t.ppf(0.975, gl) * se, "ic_sup": beta + stats.t.ppf(0.975, gl) * se,
                "r2": 1 - ssr / tss if tss > 0 else np.nan})
    # clusters efetivos da variação identificadora
    if Xd.shape[1] > 1:
        xt = Xd[:, 0] - Xd[:, 1:] @ np.linalg.lstsq(Xd[:, 1:], Xd[:, 0], rcond=None)[0]
    else:
        xt = Xd[:, 0]
    sg = np.bincount(cl, weights=xt ** 2 * (1 if w is None else w))
    sg = sg / sg.sum()
    res["clusters_efetivos"] = float(1 / np.sum(sg ** 2))
    res["parcela_maior_cluster"] = float(sg.max())
    # duas vias
    if cluster2 and cluster2 in d:
        c2 = codif(d[cluster2].to_numpy()[idx])
        c12 = codif(cl, c2)
        V2, G2 = vcov_cr1(Xd, e, c2, w, Ainv)
        V12, _ = vcov_cr1(Xd, e, c12, w, Ainv)
        v = V[0, 0] + V2[0, 0] - V12[0, 0]
        se2 = float(np.sqrt(v)) if v > 0 else np.nan
        g2 = min(G, G2) - 1
        res.update({"ep_2vias": se2, "p_2vias": float(2 * stats.t.sf(abs(beta / se2), g2)) if se2 == se2 else np.nan})
    if wcr:
        res["p_wcr"] = float(_wcr(Xd, yd, e, xt, cl, G, len(idx), w, t, wcr, semente))
    return res


def _wcr(Xd, yd, e_cheio, xt, cl, G, N, w, t_obs, B, semente):
    """Bootstrap selvagem restrito por cluster (H0: β = 0), pesos de Webb, via agregados por cluster."""
    ww = 1.0 if w is None else (w if w.ndim == 1 else w[:, 0])
    rng = np.random.default_rng(semente)
    Xc = Xd[:, 1:]
    k = Xc.shape[1]
    Sxx = float(np.sum(xt ** 2 * ww))
    if k:
        Q = np.linalg.pinv((Xc * (ww[:, None] if np.ndim(ww) else 1)).T @ Xc)
        bc = Q @ ((Xc * (ww[:, None] if np.ndim(ww) else 1)).T @ yd)
        e0 = yd - Xc @ bc
    else:
        e0 = yd
    A = np.bincount(cl, weights=xt * e0 * ww, minlength=G)
    Sg = np.bincount(cl, weights=xt ** 2 * ww, minlength=G)
    if k:
        C = np.column_stack([np.bincount(cl, weights=Xc[:, j] * e0 * ww, minlength=G) for j in range(k)])
        Bg = np.column_stack([np.bincount(cl, weights=xt * Xc[:, j] * ww, minlength=G) for j in range(k)])
    f = G / (G - 1) * (N - 1) / (N - k - 1)
    cont = 0
    tam = 100
    feito = 0
    while feito < B:
        b_ = min(tam, B - feito)
        W = WEBB[rng.integers(0, 6, size=(b_, G))]
        beta = (W @ A) / Sxx
        score = W * A - beta[:, None] * Sg
        if k:
            score = score - ((W @ C) @ Q) @ Bg.T
        se = np.sqrt(f * (score ** 2).sum(1)) / Sxx
        ts = beta / se
        cont += int(np.sum(np.abs(ts) >= abs(t_obs)))
        feito += b_
    return (cont + 1) / (B + 1)


def reg_multi(d, y, xs, fes=(), cluster="cnpj", peso=None, tol=1e-8):
    """MQO com vários regressores e FE; retorna (nomes, b, V, G, obs) com EP CR1 por cluster."""
    xs = list(xs)
    idx, codes = preparar(d, [y] + xs, fes, [cluster] + ([peso] if peso else []))
    cl = codif(d[cluster].to_numpy()[idx])
    w = None if peso is None else d[peso].to_numpy(float)[idx]
    M = np.column_stack([d[c].to_numpy(float)[idx] for c in [y] + xs])
    D = absorver(M, codes, w, tol)
    yd, Xd = D[:, 0], D[:, 1:]
    viva = np.sqrt(((Xd ** 2) * (1 if w is None else w[:, None])).sum(0)) > 1e-7 * np.sqrt(len(yd))
    Xd = Xd[:, viva]
    nomes = [x for x, v in zip(xs, viva) if v]
    ww = 1.0 if w is None else w[:, None]
    Ainv = np.linalg.pinv((Xd * ww).T @ Xd)
    b = Ainv @ ((Xd * ww).T @ yd)
    e = yd - Xd @ b
    V, G = vcov_cr1(Xd, e, cl, w, Ainv)
    return nomes, b, V, G, len(idx)


# ------------------------------------------------------------------ 2SLS com FE
def iv_fe(d, y, x, z, ctrl=(), fes=(), cluster="cnpj", rotulo=""):
    ctrl = list(ctrl)
    idx, codes = preparar(d, [y, x, z] + ctrl, fes, [cluster])
    res = {"rotulo": rotulo, "y": y, "x": x, "z": z}
    if len(idx) < 100:
        return {**res, "obs": len(idx), "beta": np.nan}
    cl = codif(d[cluster].to_numpy()[idx])
    M = np.column_stack([d[c].to_numpy(float)[idx] for c in [y, x, z] + ctrl])
    D = absorver(M, codes)
    yd, xd, zd = D[:, 0], D[:, 1], D[:, 2]
    if ctrl:
        Xc = D[:, 3:]
        P = lambda v: v - Xc @ np.linalg.lstsq(Xc, v, rcond=None)[0]
        yd, xd, zd = P(yd), P(xd), P(zd)
    szz, szx, szy = zd @ zd, zd @ xd, zd @ yd
    if abs(szx) < 1e-12:
        return {**res, "obs": len(idx), "beta": np.nan, "nota": "instrumento absorvido"}
    beta = szy / szx
    e = yd - beta * xd
    G = int(cl.max()) + 1
    N = len(yd)
    sc = np.bincount(cl, weights=zd * e, minlength=G)
    f = G / (G - 1) * (N - 1) / (N - 1 - len(ctrl))
    se = float(np.sqrt(f * (sc ** 2).sum()) / abs(szx))
    pi = szx / szz
    e1 = xd - pi * zd
    sc1 = np.bincount(cl, weights=zd * e1, minlength=G)
    se1 = float(np.sqrt(f * (sc1 ** 2).sum()) / szz)
    # forma reduzida e MQO na mesma amostra
    ols = (xd @ yd) / (xd @ xd)
    res.update({"obs": N, "clusters": G, "beta": float(beta), "ep": se, "p": float(2 * stats.t.sf(abs(beta / se), G - 1)),
                "ic_inf": float(beta - stats.t.ppf(0.975, G - 1) * se), "ic_sup": float(beta + stats.t.ppf(0.975, G - 1) * se),
                "primeira_etapa": float(pi), "F_primeira_etapa": float((pi / se1) ** 2), "mqo_mesma_amostra": float(ols)})
    return res


# ------------------------------------------------------------------ logit (IRLS), Oster
def logit(X, y, w=None, it=30):
    n, k = X.shape
    b = np.zeros(k)
    w = np.ones(n) if w is None else w
    for _ in range(it):
        eta = np.clip(X @ b, -30, 30)
        p = 1 / (1 + np.exp(-eta))
        W = w * p * (1 - p) + 1e-12
        z = eta + (y - p) / np.maximum(p * (1 - p), 1e-12)
        H = (X * W[:, None]).T @ X + 1e-8 * np.eye(k)
        nb = np.linalg.solve(H, (X * W[:, None]).T @ z)
        if np.max(np.abs(nb - b)) < 1e-7:
            b = nb
            break
        b = nb
    return b


def oster(beta_curto, r2_curto, beta_longo, r2_longo, rmax_fator=1.3, delta=1.0):
    """Limites de Oster (2019). Retorna β*(δ) e δ* (para β = 0)."""
    rmax = min(1.0, rmax_fator * r2_longo) if rmax_fator < 50 else 1.0
    den = r2_longo - r2_curto
    if abs(den) < 1e-12 or abs(beta_curto - beta_longo) < 1e-12:
        return {"beta_curto": beta_curto, "beta_longo": beta_longo, "rmax": rmax, "beta_delta1": np.nan, "delta_estrela": np.nan}
    b_star = beta_longo - delta * (beta_curto - beta_longo) * (rmax - r2_longo) / den
    d_star = beta_longo * den / ((beta_curto - beta_longo) * (rmax - r2_longo)) if rmax > r2_longo else np.nan
    return {"beta_curto": beta_curto, "r2_curto": r2_curto, "beta_longo": beta_longo, "r2_longo": r2_longo, "rmax": rmax,
            "beta_delta1": b_star, "delta_estrela": d_star}


# ------------------------------------------------------------------ benchmark leave-out
def loo_bench(gd, cd, vd, gt, ct, minn=5, mincnpj=2):
    """Para cada par alvo (grupo gt, cnpj ct): mediana dos preços dos doadores do grupo, excluído o cnpj ct.
    Doadores: (gd, cd, vd). Retorna mediana, n doadores restantes, n de cnpjs restantes (NaN se abaixo do mínimo)."""
    od = np.lexsort((vd, gd))
    gd, cd, vd = gd[od], cd[od], vd[od]
    ug, ini = np.unique(gd, return_index=True)
    fim = np.append(ini[1:], len(gd))
    ot = np.argsort(gt, kind="stable")
    gts, cts = gt[ot], ct[ot]
    med = np.full(len(gt), np.nan)
    nrest = np.zeros(len(gt), np.int64)
    crest = np.zeros(len(gt), np.int64)
    t0 = np.searchsorted(gts, ug, "left")
    t1 = np.searchsorted(gts, ug, "right")
    for gi in range(len(ug)):
        a, b = ini[gi], fim[gi]
        ta, tb = t0[gi], t1[gi]
        if ta == tb:
            continue
        lab = cd[a:b]
        vals = vd[a:b]
        n = b - a
        ucn, inv, cnt = np.unique(lab, return_inverse=True, return_counts=True)
        ncn = len(ucn)
        ordem = np.argsort(inv, kind="stable")
        ptr = np.concatenate([[0], np.cumsum(cnt)])
        for j in range(ta, tb):
            c = cts[j]
            k = np.searchsorted(ucn, c)
            if k < ncn and ucn[k] == c:
                pos = np.sort(ordem[ptr[k]:ptr[k + 1]])
                m, cr = n - len(pos), ncn - 1
            else:
                pos = None
                m, cr = n, ncn
            dest = ot[j]
            nrest[dest], crest[dest] = m, cr
            if m < minn or cr < mincnpj:
                continue
            r1, r2 = (m - 1) // 2, m // 2
            if pos is None:
                med[dest] = 0.5 * (vals[r1] + vals[r2])
            else:
                vv = []
                for r in {r1, r2}:
                    i = r
                    while True:
                        ni = r + int(np.searchsorted(pos, i, "right"))
                        if ni == i:
                            break
                        i = ni
                    vv.append(vals[i])
                med[dest] = 0.5 * (vv[0] + vv[-1])
    return med, nrest, crest


def loo_geomean(gd, cd, lv, gt, ct, minn=5, mincnpj=2):
    """Média de ln P dos doadores do grupo, excluído o cnpj do alvo (vetorizado por soma e contagem)."""
    dfd = pd.DataFrame({"g": gd, "c": cd, "l": lv})
    sg = dfd.groupby("g").l.agg(["sum", "size"])
    sgc = dfd.groupby(["g", "c"]).l.agg(["sum", "size"])
    ncn = dfd.groupby("g").c.nunique()
    alvo = pd.DataFrame({"g": gt, "c": ct})
    a = alvo.join(sg, on="g").rename(columns={"sum": "s", "size": "n"})
    prop = alvo.join(sgc, on=["g", "c"]).rename(columns={"sum": "sc", "size": "nc"})
    s = a["s"].to_numpy() - np.nan_to_num(prop["sc"].to_numpy())
    n = a["n"].to_numpy() - np.nan_to_num(prop["nc"].to_numpy())
    cr = alvo.join(ncn.rename("ncn"), on="g")["ncn"].to_numpy() - (prop["nc"].notna().to_numpy())
    with np.errstate(invalid="ignore", divide="ignore"):
        m = s / n
    ok = (n >= minn) & (cr >= mincnpj)
    return np.where(ok, m, np.nan)


# ------------------------------------------------------------------ quantis com bootstrap por cluster
def _qpond(v_ord, w_ord, qs):
    c = np.cumsum(w_ord)
    return np.interp(qs, c / c[-1], v_ord)


def quantis_boot(y, tr, cl, qs=(0.10, 0.25, 0.50, 0.75, 0.90), B=199, semente=20261214):
    y = np.asarray(y, float)
    tr = np.asarray(tr)
    cl = codif(cl)
    G = int(cl.max()) + 1
    rng = np.random.default_rng(semente)
    ordem = {}
    for g in (0, 1):
        i = np.flatnonzero(tr == g)
        o = i[np.argsort(y[i], kind="stable")]
        ordem[g] = (y[o], cl[o])

    def dif(mult):
        q = []
        for g in (0, 1):
            v, c = ordem[g]
            w = mult[c].astype(float) if mult is not None else np.ones(len(v))
            q.append(_qpond(v, w, qs) if w.sum() > 0 else np.full(len(qs), np.nan))
        return q[1] - q[0], q[0], q[1]

    d0, q0, q1 = dif(None)
    reps = np.empty((B, len(qs)))
    for b in range(B):
        mult = np.bincount(rng.integers(0, G, G), minlength=G)
        reps[b] = dif(mult)[0]
    se = np.nanstd(reps, axis=0, ddof=1)
    return pd.DataFrame({"quantil": qs, "q_tratado": q1, "q_controle": q0, "dif": d0, "ep_boot": se,
                         "ic_inf": np.nanpercentile(reps, 2.5, axis=0), "ic_sup": np.nanpercentile(reps, 97.5, axis=0)})
