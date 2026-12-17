"""Dispersão histórica pré-evento, usando exatamente o filtro D do motor anterior."""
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
sys.path.insert(0,str(ROB))
import motor_robustez as MR  # noqa:E402
import comum as C  # noqa:E402
import motor as Mo  # noqa:E402


def build():
    P=dict(np.load(C.DADOS/"paineis.npz"))
    base=object.__new__(MR.Base)
    base.pn=Mo.Paineis({"N":P["N"],"A":P["A"]},51)
    base.mf=51;base.U=P["N"].shape[0]
    base.un=pd.read_pickle(C.DADOS/"unidades.pkl")
    base.esf=base.un.esfera.reindex(range(base.U)).to_numpy()
    base.cnpj=base.un.cnpj.reindex(range(base.U)).astype(str).to_numpy()
    base.ev=pd.read_csv(OLD/"eventos.csv",dtype={"cnpj":str,"unidade":str})
    it=pd.read_pickle(CACHE/"indices_itens_comuns.pkl")
    it["cod"]=pd.Categorical(it.compra).codes.astype(np.int64)
    it=it.sort_values(["u","m"],kind="stable").reset_index(drop=True)
    base.it=it
    base.u_arr=it.u.to_numpy(int);base.m_arr=it.m.to_numpy(int)
    base.ini=np.searchsorted(base.u_arr,np.arange(base.U),"left")
    base.fim=np.searchsorted(base.u_arr,np.arange(base.U),"right")
    base._cand={};base._rows={};base._D={}
    raw=pd.read_pickle(C.DADOS/"itens.pkl")[["prod","tri","u","logp"]]
    raw=raw[raw.logp.notna()]
    base.gu,base.gc=MR.tabela_uasg(raw)
    del raw
    return base


def summarize(df, name, variant, weights):
    df=df[df.k.isin(weights.index)].copy()
    df["cnpj"]=pd.Series(df.cnpj).astype(str)
    w=weights.reindex(df.k).to_numpy(float)
    r=C.media_inferencia((df.sinal*df.did).to_numpy(float),df.cnpj.to_numpy(),w,9999,seed=20261123,ic=False)
    sh=pd.Series(w).groupby(df.cnpj.to_numpy()).sum();sh=sh/sh.sum()
    return {"amostra":name,"variante":variant,"coef_lp":100*r["est"],"ep_lp":100*r["ep"],
            "ic95_t_inf":100*r["ic95_t"][0],"ic95_t_sup":100*r["ic95_t"][1],"p_wcr":r["p_wild"],
            "eventos":len(df),"orgaos":r["G"],"orgaos_efetivos":float(1/(sh**2).sum())}


def main():
    base=build()
    ev=base.eventos(6)
    main=pd.read_csv(HERE/"tabelas"/"eventos_A1.csv")
    weights=main.set_index("k").w
    # Reproduction gate for the adapted item motor before selecting on D.
    m0=base.rodar(ev,"A1",bins=False)
    assert len(m0)==152 and set(m0.k)==set(weights.index),f"motor item divergiu: {len(m0)}"
    m0["cnpj"]=base.un.cnpj.reindex(m0.u).astype(str).to_numpy()
    v0=summarize(m0,"geral","A1",weights)
    assert abs(v0["coef_lp"]+1.9081497185)<1e-7,v0
    print("reproducao motor item",v0["coef_lp"],flush=True)
    def filt(B,k,rows,m,W):
        return np.nan_to_num(B.D(k,rows,m,W),nan=np.inf)<=MR.LIM
    rows=[]
    for y in ("A1","A3","B2","B5"):
        d=base.rodar(ev,y,filtro_evento=filt,bins=False)
        d["cnpj"]=base.un.cnpj.reindex(d.u).astype(str).to_numpy()
        rows.append(summarize(d,"dispersao_historica_pre_evento_p75",y,weights))
        print(y,len(d),rows[-1]["coef_lp"],flush=True)
    pd.DataFrame(rows).to_csv(HERE/"tabelas"/"dispersao_historica.csv",index=False,encoding="utf-8-sig")


if __name__=="__main__":main()
