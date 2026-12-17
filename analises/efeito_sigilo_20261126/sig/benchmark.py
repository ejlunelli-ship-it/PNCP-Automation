"""Mediana e média geométrica leave-out (excluindo o próprio CNPJ) por grupo, exatas e vetorizadas.

Doadores: (grupo, cnpj, valor). Alvos: (grupo, cnpj). Para cada par (grupo, cnpj-alvo), a mediana dos valores
dos doadores do grupo que não pertencem ao CNPJ-alvo. Algoritmo: ordena os doadores por (grupo, valor); para o
par (g, u), as posições de u no bloco ordenado formam P_u; o r-ésimo elemento não-u está na posição j que
satisfaz j = r + #{P_u ≤ j} (ponto fixo monótono, convergência em ≤ |P_u| + 1 passos).
"""
import numpy as np
import pandas as pd


def loo(grupo_d, cnpj_d, val_d, grupo_t, cnpj_t):
    """Retorna DataFrame alinhado aos alvos: mediana, media_log, n_outros, cnpjs_outros."""
    grupo_d = np.asarray(grupo_d, np.int64)
    cnpj_d = np.asarray(cnpj_d, np.int64)
    val_d = np.asarray(val_d, float)
    ordem = np.lexsort((val_d, grupo_d))
    g, c, v = grupo_d[ordem], cnpj_d[ordem], val_d[ordem]
    n = len(g)
    G = int(max(g.max(), np.max(grupo_t)) + 1) if n else int(np.max(grupo_t) + 1)
    tam = np.bincount(g, minlength=G)
    ini = np.concatenate([[0], np.cumsum(tam)[:-1]])
    soma_log = np.bincount(g, weights=np.log(v), minlength=G)
    # CNPJs distintos por grupo
    gc = pd.DataFrame({"g": g, "c": c})
    ncnpj = np.bincount(gc.drop_duplicates().g.to_numpy(), minlength=G)

    # pares alvo únicos
    pares = pd.DataFrame({"g": np.asarray(grupo_t, np.int64), "c": np.asarray(cnpj_t, np.int64)})
    up = pares.drop_duplicates().reset_index(drop=True)
    up["pid"] = np.arange(len(up))
    # posições (relativas ao bloco) dos doadores de cada par
    pos_rel = np.arange(n) - ini[g]
    dd = pd.DataFrame({"g": g, "c": c, "pos": pos_rel, "lv": np.log(v)}).merge(up, on=["g", "c"], how="inner")
    k = np.bincount(dd.pid.to_numpy(), minlength=len(up))
    slog_own = np.bincount(dd.pid.to_numpy(), weights=dd.lv.to_numpy(), minlength=len(up))
    dd = dd.sort_values(["pid", "pos"])
    BIG = np.int64(n + 1)
    chave = dd.pid.to_numpy() * BIG + dd.pos.to_numpy()

    gp = up.g.to_numpy()
    m = tam[gp] - k                      # nº de doadores fora do CNPJ
    ok = m > 0

    def rank_pos(r):
        j = r.copy()
        for _ in range(int(k.max()) + 2 if len(k) else 1):
            cnt = np.searchsorted(chave, up.pid.to_numpy() * BIG + j, side="right") - \
                np.searchsorted(chave, up.pid.to_numpy() * BIG, side="left")
            jn = r + cnt
            if np.array_equal(jn, j):
                break
            j = jn
        return j

    r_lo = np.where(ok, (m - 1) // 2, 0)
    r_hi = np.where(ok, m // 2, 0)
    j_lo = rank_pos(r_lo)
    j_hi = rank_pos(r_hi)
    base = ini[gp]
    med = np.full(len(up), np.nan)
    med[ok] = 0.5 * (v[base[ok] + j_lo[ok]] + v[base[ok] + j_hi[ok]])
    mlog = np.full(len(up), np.nan)
    mlog[ok] = (soma_log[gp[ok]] - slog_own[ok]) / m[ok]
    up["mediana"] = med
    up["media_log"] = mlog
    up["n_outros"] = m
    up["cnpjs_outros"] = ncnpj[gp] - (k > 0).astype(int)
    out = pares.merge(up, on=["g", "c"], how="left")
    return out[["mediana", "media_log", "n_outros", "cnpjs_outros"]].reset_index(drop=True)


def _teste():
    rng = np.random.default_rng(1)
    n = 3000
    g = rng.integers(0, 40, n)
    c = rng.integers(0, 25, n)
    v = rng.lognormal(0, 1, n)
    gt = rng.integers(0, 40, 500)
    ct = rng.integers(0, 30, 500)
    r = loo(g, c, v, gt, ct)
    for i in range(500):
        s = v[(g == gt[i]) & (c != ct[i])]
        esp = np.median(s) if s.size else np.nan
        assert (np.isnan(esp) and np.isnan(r.mediana[i])) or abs(esp - r.mediana[i]) < 1e-12, (i, esp, r.mediana[i])
        if s.size:
            assert abs(np.mean(np.log(s)) - r.media_log[i]) < 1e-9
            assert r.cnpjs_outros[i] == np.unique(c[(g == gt[i]) & (c != ct[i])]).size
    print("teste loo ok")


if __name__ == "__main__":
    _teste()
