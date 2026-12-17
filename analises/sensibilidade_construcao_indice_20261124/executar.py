"""Sensibilidade do índice de preço na amostra original da base PNCP.

Uso: .venv/Scripts/python.exe analises/sensibilidade_construcao_indice_20261124/executar.py
"""
from __future__ import annotations

import hashlib
import json
import math
import os
import platform
import sqlite3
import sys
import time
from pathlib import Path

import numpy as np
import pandas as pd
from scipy import stats

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OLD = ROOT / "analises" / "testes_desenho_causal_20261123"
ROB = ROOT / "analises" / "robustez_dispersao_20261123"
sys.dont_write_bytecode = True
sys.path.insert(0, str(OLD))
import comum as C  # noqa: E402
import motor as Mo  # noqa: E402
import preparar as Prep  # noqa: E402

DB = ROOT.parent / "dados" / "pncp.db"
END = "2026-03-31"  # itens com CATMAT; eventos com janela completa até 2025-10
MF = 51  # 2022-01 = 0; março 2026 = 50
W = 6
CMIN = 2
B = 9999
SEED = 20261123  # reproduz a inferência WCR original
VAR = json.loads((OLD / "poder.json").read_text(encoding="utf-8"))["W6_cmin2"]["var_modelo"]
VARS = [f"A{i}" for i in range(1, 6)] + [f"B{i}" for i in range(1, 10)]
T0 = time.time()


def log(*args):
    print(f"[{time.time()-T0:8.1f}s]", *args, flush=True)


def save_csv(df, name):
    df.to_csv(HERE / name, index=False, encoding="utf-8-sig")


def ro():
    uri = "file:" + DB.resolve().as_posix() + "?mode=ro"
    cn = sqlite3.connect(uri, uri=True)
    cn.execute("pragma query_only=on")
    return cn


def extract():
    """Lê os intermediários originais gerados por preparar.py a partir de pncp.db."""
    sig = (DB.stat().st_size, DB.stat().st_mtime_ns)
    cache=C.DADOS
    comp=pd.read_pickle(cache/"compras.pkl")
    units=pd.read_pickle(cache/"unidades.pkl")
    it=pd.read_pickle(cache/"itens.pkl")[["compra","item","u","m","tri","prod","catmat","un_n","classe",
                                         "logp","logr","e_ok","sigilo","med"]]
    it=it[it.logp.notna()].copy()
    it["p"]=np.exp(it.logp)
    it["estimado"]=np.exp(it.logr)
    it["e_old"]=it.e_ok
    assert it.m.max()<=50 and comp.m.max()<=56
    assert (DB.stat().st_size,DB.stat().st_mtime_ns)==sig
    log("cache de pncp.db",len(comp),"compras de modo;",len(it),"itens elegíveis")
    return comp,it,units,sig


def references(it, period="tri"):
    """14 referências em escala log para cada célula × UASG, com remoção integral da UASG.

    Apara floor(0.1*n) por cauda depois de retirar a UASG; n<10 implica nenhuma apara.
    """
    x = it[["prod", period, "u", "p", "logp"]].sort_values(["prod", period, "u"], kind="stable")
    keys = x[["prod", period]].to_numpy(np.int64)
    uu = x.u.to_numpy(np.int32)
    pp = x.p.to_numpy(float)
    lp = x.logp.to_numpy(float)
    starts = np.r_[0, np.flatnonzero(np.any(keys[1:] != keys[:-1], axis=1)) + 1]
    ends = np.r_[starts[1:], len(x)]
    rows = []
    for j, (a, b) in enumerate(zip(starts, ends)):
        u = uu[a:b]; p = pp[a:b]; l = lp[a:b]
        units, idx, counts = np.unique(u, return_index=True, return_counts=True)
        if len(units) < 4 or b-a < 6:
            continue
        ar = np.add.reduceat(p, idx) / counts
        gm = np.exp(np.add.reduceat(l, idx) / counts)
        md = np.array([np.median(p[s:s+n]) for s, n in zip(idx, counts)])
        order = np.argsort(p, kind="stable")
        ps = p[order]; us = u[order]
        sum_p = p.sum(); sum_l = l.sum()
        for z, focal in enumerate(units):
            n = len(p)-counts[z]; k = len(units)-1
            if n < 5 or k < 3:
                continue
            other = ps[us != focal]  # already ordered; focal absent even from trimming thresholds
            trim = int(math.floor(.1*n))
            mid = other[trim:n-trim] if trim else other
            a1 = (sum_l-l[idx[z]:idx[z]+counts[z]].sum())/n
            a2 = math.log((sum_p-p[idx[z]:idx[z]+counts[z]].sum())/n)
            a3 = math.log(float(np.median(other)))
            a4 = math.log(float(mid.mean()))
            a5 = float(np.log(mid).mean())
            ar_o = np.delete(ar,z); gm_o = np.delete(gm,z); md_o = np.delete(md,z)
            vals = [a1,a2,a3,a4,a5,
                    math.log(ar_o.mean()),float(np.log(ar_o).mean()),math.log(float(np.median(ar_o))),
                    math.log(gm_o.mean()),float(np.log(gm_o).mean()),math.log(float(np.median(gm_o))),
                    math.log(md_o.mean()),float(np.log(md_o).mean()),math.log(float(np.median(md_o)))]
            # dispersion of log arithmetic UASG means, original G diagnostic
            sd = float(np.std(np.log(ar_o), ddof=1))
            rows.append((int(keys[a,0]),int(keys[a,1]),int(focal),n,k,sd,*vals))
        if j and j % 40_000 == 0:
            log("células", j, "referências UASG", len(rows))
    cols=["prod",period,"u","n_out","k_out","sd_g"]+["ref_"+v for v in VARS]
    return pd.DataFrame(rows, columns=cols)


def build_events(comp,units):
    P=dict(np.load(C.DADOS/"paineis.npz"))
    N,A=P["N"],P["A"]
    ev=pd.read_csv(OLD/"eventos.csv",dtype={"unidade":str,"cnpj":str})
    info=units[["cnpj","esfera"]]
    assert N.shape[0]==len(units) and N.shape==A.shape
    return N,A,ev,info


def main():
    HERE.mkdir(parents=True,exist_ok=True)
    (HERE/"tabelas").mkdir(exist_ok=True)
    (HERE/"graficos").mkdir(exist_ok=True)
    protocol_sha=hashlib.sha256((HERE/"protocolo.md").read_bytes()).hexdigest()
    comp,it,uni,db_sig=extract()
    N,A,ev,info=build_events(comp,uni)
    log("eventos candidatos com janela completa",len(ev))
    refs=references(it)
    log("tabela de referências",len(refs))
    cache_out=ROOT/"dados"/"sensibilidade_construcao_indice_20261124"
    cache_out.mkdir(parents=True,exist_ok=True)
    refs.to_pickle(cache_out/"referencias_por_celula_uasg.pkl")
    it=it.merge(refs,on=["prod","tri","u"],how="left",validate="many_to_one")
    for v in VARS:
        it[v]=it.logp-it["ref_"+v]
    orig=it.A1.notna() & (it.A1.abs()<=C.LN10)
    common=orig & it[VARS].notna().all(axis=1)
    cached=it.e_old.notna()
    mismatch=int((orig!=cached).sum())
    assert mismatch==0,f"A1 não reproduz máscara original: {mismatch} itens"
    maxerr=float((it.loc[orig,"A1"]-it.loc[orig,"e_old"]).abs().max())
    assert maxerr<1e-8,f"A1 divergiu do índice original: {maxerr}"
    log("A1 reproduzido",int(orig.sum()),"interseção",int(common.sum()),"erro máximo",maxerr)
    main_it=it.loc[common].copy()
    main_it[["compra","item","u","m","tri","prod","catmat","un_n","classe","med","p","estimado",
             "sd_g","n_out","k_out",*VARS]].to_pickle(cache_out/"indices_itens_comuns.pkl")
    if "--cache-only" in sys.argv:
        log("cache de índices salvo; estimativas existentes preservadas")
        return
    # Numerical formula checks independent of the fast aggregate formulas.
    assert np.allclose(main_it.A1.to_numpy(), main_it.logp.to_numpy()-main_it.ref_A1.to_numpy(),rtol=0,atol=1e-10)
    assert np.all(np.isfinite(main_it[VARS].to_numpy()))
    assert main_it.m.max()<=50
    panel=Mo.Paineis({"N":N,"A":A},MF)
    # Same items and purchases for all fourteen columns.
    purchase=main_it.groupby("compra",observed=True)[VARS].mean().join(comp.set_index("compra")[["u","m"]],how="left")
    for v in VARS:
        S=np.zeros_like(N); Cn=np.zeros_like(N)
        z=purchase[purchase[v].notna()]
        np.add.at(S,(z.u.to_numpy(int),z.m.to_numpy(int)),z[v].to_numpy(float))
        np.add.at(Cn,(z.u.to_numpy(int),z.m.to_numpy(int)),1)
        panel.P["S_"+v],panel.P["C_"+v]=S,Cn
    results={}
    for v in VARS:
        d=Mo.did_eventos(panel,ev,y=v,W=W,cmin=CMIN,unid=info,ev_todos=ev,perfil=False)
        d["cnpj"]=info.cnpj.reindex(d.u).astype(str).to_numpy()
        d["w"]=1/np.maximum(VAR["a"]+VAR["b"]*d.h.to_numpy(float),1e-6)
        results[v]=d
        log("eventos",v,len(d))
    base_ks=results["A1"].k.to_numpy()
    assert len(base_ks)==152,f"A1 não reproduziu 152 eventos: {len(base_ks)}"
    for v,d in results.items():
        assert np.array_equal(d.k.to_numpy(),base_ks),f"eventos mudaram: {v}"
        assert np.array_equal(d[["c_pre","c_pos","n_controles"]].to_numpy(),results["A1"][["c_pre","c_pos","n_controles"]].to_numpy()),f"controles/compras mudaram: {v}"
        assert np.allclose(d.w,results["A1"].w)
    # Persist event estimates; they allow a separate audit of the paired inference.
    for v,d in results.items():
        save_csv(d.drop(columns=[],errors="ignore"),f"tabelas/eventos_{v}.csv")
    summary=[]; diffs=[]
    for v,d in results.items():
        y=d.sinal.to_numpy(float)*d.did.to_numpy(float)
        q=C.media_inferencia(y,d.cnpj.to_numpy(),d.w.to_numpy(),B,seed=SEED,ic=True)
        sh=d.groupby("cnpj").w.sum();sh=sh/sh.sum()
        summary.append({"variante":v,"coef_lp":100*q["est"],"ep_lp":100*q["ep"],
            "ic95_inf":100*q["ic95_wild"][0],"ic95_sup":100*q["ic95_wild"][1],"p_nominal":q["p_wild"],
            "orgaos":q["G"],"orgaos_efetivos":1/(sh**2).sum(),"eventos":len(d),
            "compras_base":len(purchase),"itens_base":len(main_it),"pesos":"precisao"})
        if v!="A1":
            # Exactly paired event difference. Same weights ensure beta_k-beta_A1 is the
            # weighted mean of the eventwise differences; WCR clusters the joint residual.
            db=d.sinal.to_numpy(float)*(d.did.to_numpy(float)-results["A1"].did.to_numpy(float))
            z=C.media_inferencia(db,d.cnpj.to_numpy(),d.w.to_numpy(),B,seed=SEED,ic=True)
            diffs.append({"variante":v,"dif_lp":100*z["est"],"ic95_inf":100*z["ic95_wild"][0],
                          "ic95_sup":100*z["ic95_wild"][1],"p_nominal":z["p_wild"],"eventos":len(d),"orgaos":z["G"]})
        log("estimado",v,round(summary[-1]["coef_lp"],3))
    # Holm family of thirteen predeclared paired tests.
    ix=sorted(range(len(diffs)),key=lambda j:diffs[j]["p_nominal"])
    adj=0
    for rank,j in enumerate(ix):
        adj=max(adj,min(1,(len(diffs)-rank)*diffs[j]["p_nominal"]))
        diffs[j]["p_holm"]=adj
    save_csv(pd.DataFrame(summary),"resultados_variantes.csv")
    save_csv(pd.DataFrame(diffs),"diferencas_pareadas.csv")
    # Distribution of item indices under exactly common sample.
    dist=[]
    for v in VARS:
        y=main_it[v];delta=y-main_it.A1
        qs=y.quantile([.01,.05,.25,.5,.75,.95,.99])
        dist.append({"variante":v,"media":y.mean(),"mediana":y.median(),"dp":y.std(),"iqr":qs.loc[.75]-qs.loc[.25],
            **{f"p{int(100*p):02d}":qs.loc[p] for p in qs.index},"correlacao_A1":y.corr(main_it.A1),
            "dif_media_A1":delta.mean(),"dif_mediana_A1":delta.median(),
            "mudou_sinal":float(((y>0)!=(main_it.A1>0)).mean()),
            "extremo_proprio":int((y.abs()>C.LN10).sum()),
            "produtos":main_it["prod"].nunique(),"trimestres":main_it["tri"].nunique(),
            "uasgs":main_it["u"].nunique(),"itens":len(main_it)})
    save_csv(pd.DataFrame(dist),"tabelas/distribuicoes_indices.csv")
    # Own-sample eligibility with own ±ln10 rule, separate selection sensitivity.
    own=[]
    own_results=[]
    for v in VARS:
        mask=it[v].notna() & (it[v].abs()<=C.LN10)
        own.append({"variante":v,"itens":int(mask.sum()),"compras":int(it.loc[mask,"compra"].nunique()),
                    "dif_itens_vs_comum":int(mask.sum()-len(main_it))})
        op=it.loc[mask].groupby("compra",observed=True)[v].mean().to_frame().join(comp.set_index("compra")[["u","m"]],how="left")
        S=np.zeros_like(N);Cn=np.zeros_like(N)
        np.add.at(S,(op.u.to_numpy(int),op.m.to_numpy(int)),op[v].to_numpy(float))
        np.add.at(Cn,(op.u.to_numpy(int),op.m.to_numpy(int)),1)
        panel.P["S_own_"+v],panel.P["C_own_"+v]=S,Cn
        od=Mo.did_eventos(panel,ev,y="own_"+v,W=W,cmin=CMIN,unid=info,ev_todos=ev,perfil=False)
        od["cnpj"]=info.cnpj.reindex(od.u).astype(str).to_numpy()
        od["w_own"]=1/np.maximum(VAR["a"]+VAR["b"]*od.h.to_numpy(float),1e-6)
        oq=C.media_inferencia(od.sinal.to_numpy(float)*od.did.to_numpy(float),od.cnpj.to_numpy(),od.w_own.to_numpy(),B,seed=SEED,ic=False)
        ks=results["A1"].k[results["A1"].k.isin(od.k)]
        osub=od.set_index("k").loc[ks].reset_index()
        msub=results[v].set_index("k").loc[ks].reset_index()
        fixed_w=msub.w.to_numpy(float)
        qown=C.media_inferencia(osub.sinal.to_numpy(float)*osub.did.to_numpy(float),osub.cnpj.to_numpy(),fixed_w,B,seed=SEED,ic=False)
        qmain=C.media_inferencia(msub.sinal.to_numpy(float)*msub.did.to_numpy(float),msub.cnpj.to_numpy(),fixed_w,B,seed=SEED,ic=False)
        own_results.append({"variante":v,"eventos_proprios":len(od),"eventos_comuns":len(ks),
                            "coef_proprio_lp":100*oq["est"],"coef_mesmos_eventos_pesos_fixos_lp":100*qown["est"],
                            "coef_principal_nesses_eventos_lp":100*qmain["est"],
                            "efeito_selecao_mesmos_eventos_lp":100*(qown["est"]-qmain["est"]),
                            "p_proprio":oq["p_wild"]})
        log("amostra própria",v,len(od))
    save_csv(pd.DataFrame(own),"comparacao_amostras.csv")
    save_csv(pd.DataFrame(own_results),"tabelas/estimativas_amostras_proprias.csv")
    # Event-weight contrasts on exactly the same event data.
    pw=[]
    for v,d in results.items():
        for name,w in [("precisao",d.w.to_numpy(float)),("igual_evento",np.ones(len(d))),
                       ("compras_tratadas",(d.c_pre+d.c_pos).to_numpy(float))]:
            z=C.media_inferencia(d.sinal.to_numpy(float)*d.did.to_numpy(float),d.cnpj.to_numpy(),w,B,seed=SEED,ic=False)
            pw.append({"variante":v,"ponderacao":name,"coef_lp":100*z["est"],"ep_lp":100*z["ep"],
                       "p_nominal":z["p_wild"],"ic95_t_inf":100*z["ic95_t"][0],"ic95_t_sup":100*z["ic95_t"][1],
                       "eventos":len(d),"orgaos":z["G"]})
    save_csv(pd.DataFrame(pw),"comparacao_ponderacoes.csv")
    # Sensitivity to excluding the final complete quarter (2026-T1), retaining same references.
    complete=[]
    for v,d in results.items():
        z=d[d.m+6<=48]
        q=C.media_inferencia(z.sinal.to_numpy(float)*z.did.to_numpy(float),z.cnpj.to_numpy(),z.w.to_numpy(),B,seed=SEED,ic=False)
        complete.append({"variante":v,"coef_lp":100*q["est"],"eventos":len(z),"orgaos":q["G"],
                         "p_nominal":q["p_wild"],"amostra":"janela ate dezembro de 2025; exclui trimestre final 2026-T1"})
    save_csv(pd.DataFrame(complete),"tabelas/trimestres_completos.csv")
    meta={"protocolo_sha256":protocol_sha,"db":{"path":str(DB),"size":db_sig[0],"mtime_ns":db_sig[1]},
          "cutoff_abertura":END,"max_m_itens":int(it.m.max()),"max_m_eventos":int(ev.m.max()),
          "seed":SEED,"bootstrap_B":B,"python":platform.python_version(),"numpy":np.__version__,
          "pandas":pd.__version__,"scipy":__import__("scipy").__version__,
          "compras_fonte":len(comp),"itens_pre_cobertura":len(it),"itens_A1":int(orig.sum()),
          "itens_comum":len(main_it),"compras_comum":len(purchase),"eventos_candidatos":len(ev),
          "eventos_principais":len(results["A1"]),"cache_derivado":str(cache_out),"completo":False}
    (HERE/"registro_execucao.json").write_text(json.dumps(meta,ensure_ascii=False,indent=2),encoding="utf-8")
    log("FIM fase principal",len(results["A1"]),"eventos")


if __name__=="__main__":
    main()
