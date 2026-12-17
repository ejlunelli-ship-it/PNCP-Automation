"""Sensibilidades secundárias usando a amostra e os eventos originais.

Requer cache derivado pelo `executar.py --cache-only`. Não modifica os dados de origem.
"""
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
OLD=ROOT/"analises"/"testes_desenho_causal_20261123"
ROB=ROOT/"analises"/"robustez_dispersao_20261123"
CACHE=ROOT/"dados"/"sensibilidade_construcao_indice_20261124"
sys.dont_write_bytecode=True
sys.path.insert(0,str(OLD))
import comum as C  # noqa:E402
import motor as Mo  # noqa:E402
from preparar import norm_un  # noqa:E402

W=6;MF=51;B=9999;SEED=20261123
var=json.loads((OLD/"poder.json").read_text(encoding="utf8"))["W6_cmin2"]["var_modelo"]
P=dict(np.load(C.DADOS/"paineis.npz"));un=pd.read_pickle(C.DADOS/"unidades.pkl")
ev=pd.read_csv(OLD/"eventos.csv",dtype={"cnpj":str,"unidade":str})
base=pd.read_csv(HERE/"tabelas"/"eventos_A1.csv")
weights=base.set_index("k").w


def estimate(items, y, name):
    """Agregação por compra, controles e janela do motor original, com pesos M0 fixos."""
    cp=items.groupby("compra",observed=True).agg(u=("u","first"),m=("m","first"),y=(y,"mean"))
    S=np.zeros_like(P["N"]);N=np.zeros_like(P["N"])
    np.add.at(S,(cp.u.to_numpy(int),cp.m.to_numpy(int)),cp.y.to_numpy(float))
    np.add.at(N,(cp.u.to_numpy(int),cp.m.to_numpy(int)),1)
    pn=Mo.Paineis({"N":P["N"],"A":P["A"],"S_y":S,"C_y":N},MF)
    d=Mo.did_eventos(pn,ev,y="y",W=W,cmin=2,unid=un,ev_todos=ev,perfil=False)
    d["cnpj"]=un.cnpj.reindex(d.u).astype(str).to_numpy()
    # For decompositions, use the original weights for surviving original events.
    d=d[d.k.isin(weights.index)].copy()
    w=weights.reindex(d.k).to_numpy(float)
    r=C.media_inferencia((d.sinal*d.did).to_numpy(float),d.cnpj.to_numpy(),w,B,seed=SEED,ic=False)
    sh=pd.Series(w).groupby(d.cnpj.to_numpy()).sum();sh=sh/sh.sum()
    return {"amostra":name,"variante":y,"coef_lp":100*r["est"],"ep_lp":100*r["ep"],
            "ic95_t_inf":100*r["ic95_t"][0],"ic95_t_sup":100*r["ic95_t"][1],
            "p_wcr":r["p_wild"],"eventos":len(d),"orgaos":r["G"],
            "orgaos_efetivos":float(1/(sh**2).sum()),"compras_base":len(cp),"itens_base":len(items)}


def standardized(it):
    """H1 original, independente do resultado dos preços do estudo."""
    d=pd.read_pickle(ROOT/"dados"/"robustez_dispersao"/"descricoes_catmat.pkl")
    d["un_n"]=d.un.map({u:norm_un(u) for u in d.un.dropna().unique()})
    tot=d.groupby("catmat").n.sum()
    mu=(d.groupby(["catmat","un_n"]).n.sum().reset_index()
        .sort_values(["catmat","n"],ascending=[True,False])
        .drop_duplicates("catmat").set_index("catmat"))
    cat=pd.DataFrame({"itens":tot,"un_modal":mu.un_n,"share":mu.n/tot}).dropna()
    from importlib.util import spec_from_file_location,module_from_spec
    sp=spec_from_file_location("mrob",ROB/"motor_robustez.py")
    mod=module_from_spec(sp);sp.loader.exec_module(mod)
    zero=cat.un_modal.astype(str).str.contains(r"(?:^| )0 00(?: |$)")
    gen=cat.un_modal.astype(str).isin(mod.GENERICAS)
    h1=cat[(cat.itens>=20)&(cat.share>=.9)&~zero&~gen]
    key=pd.MultiIndex.from_arrays([it.catmat,it.un_n.astype(str)])
    keep=key.isin(pd.MultiIndex.from_arrays([h1.index.astype(float),h1.un_modal.astype(str)]))
    return keep,len(h1)


def dispersion():
    it=pd.read_pickle(CACHE/"indices_itens_comuns.pkl")
    lim=float(json.loads((OLD/"exploratorio_referencia.json").read_text(encoding="utf8"))["limiares_dispersao_sd_log"]["p75"])
    h1,ncat=standardized(it)
    rows=[]
    for name,mask in [("geral",np.ones(len(it),bool)),
                      ("dispersao_contemporanea_p75",(it.sd_g<=lim).to_numpy()),
                      ("apresentacao_padronizada_H1",h1)]:
        z=it.loc[mask]
        for y in ("A1","A3","B2","B5"):
            rows.append(estimate(z,y,name))
        print(name,len(z),flush=True)
    pd.DataFrame(rows).to_csv(HERE/"tabelas"/"dispersao.csv",index=False,encoding="utf-8-sig")
    return {"limiar_p75":lim,"catmats_H1":ncat}


def granularity():
    it=pd.read_pickle(C.DADOS/"itens.pkl")[["compra","u","m","prod","logp"]]
    it=it[it.logp.notna()].copy()
    rows=[]
    for name,period in [("mes","m"),("semestre","sem")]:
        if period=="sem":it["sem"]=it.m//6
        ref=C.loo(it,"logp",["prod",period])
        it["A1"]=(it.logp-ref).where((it.logp-ref).abs()<=C.LN10)
        z=it[it.A1.notna()]
        rows.append(estimate(z,"A1",name))
        print(name,len(z),flush=True)
    pd.DataFrame(rows).to_csv(HERE/"tabelas"/"granularidade_temporal.csv",index=False,encoding="utf-8-sig")


def discount():
    pn=Mo.Paineis(P,MF)
    d=Mo.did_eventos(pn,ev,y="desc",W=6,cmin=2,unid=un,ev_todos=ev,perfil=False)
    d["cnpj"]=un.cnpj.reindex(d.u).astype(str).to_numpy()
    d=d[d.k.isin(weights.index)].copy()
    w=weights.reindex(d.k).to_numpy(float)
    r=C.media_inferencia((d.sinal*d.did).to_numpy(float),d.cnpj.to_numpy(),w,B,seed=SEED,ic=False)
    out={"indicador":"100*(1-P/E)","coef_pontos_percentuais":100*r["est"],
         "ic95_t_inf":100*r["ic95_t"][0],"ic95_t_sup":100*r["ic95_t"][1],
         "p_wcr":r["p_wild"],"eventos":len(d),"orgaos":r["G"],
         "nota":"desconto original exclui sigilosos e valores fora de [-100%,99%]; não equivale a preço relativo"}
    pd.DataFrame([out]).to_csv(HERE/"tabelas"/"desconto_secundario.csv",index=False,encoding="utf-8-sig")


if __name__=="__main__":
    meta=dispersion()
    granularity()
    discount()
    (HERE/"tabelas"/"secundarias_meta.json").write_text(json.dumps(meta,indent=2),encoding="utf8")
