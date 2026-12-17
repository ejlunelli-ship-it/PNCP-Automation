"""Gráficos SVG auditáveis, gerados dos CSVs desta investigação."""
from pathlib import Path
import html
import numpy as np
import pandas as pd

HERE=Path(__file__).resolve().parent
OUT=HERE/"graficos";OUT.mkdir(exist_ok=True)
BLUE="#2364aa";ORANGE="#d97732";DARK="#27364a";GRAY="#a5b0bc"


def svg(name,body,w=930,h=620,title=""):
    s=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">',
       '<rect width="100%" height="100%" fill="#fff"/>',
       f'<text x="26" y="35" font-family="Arial" font-size="20" fill="{DARK}">{html.escape(title)}</text>',
       *body,'</svg>']
    (OUT/name).write_text('\n'.join(s),encoding="utf8")


def scale(x,lo,hi,a=210,b=890):return a+(x-lo)*(b-a)/(hi-lo)


def forest():
    for file,name,label in [("resultados_variantes.csv","forest_coeficientes.svg","Coeficiente AF − Aberto (lp)"),
                            ("diferencas_pareadas.csv","forest_diferencas.svg","Diferença pareada frente a A1 (lp)")]:
        df=pd.read_csv(HERE/file);val="coef_lp" if "coef" in name else "dif_lp"
        lo=min(df.ic95_inf.min(),0)-1;hi=max(df.ic95_sup.max(),0)+1
        h=90+31*len(df);z=[f'<line x1="{scale(0,lo,hi):.1f}" x2="{scale(0,lo,hi):.1f}" y1="55" y2="{h-42}" stroke="{GRAY}" stroke-dasharray="4 4"/>']
        for j,r in df.iterrows():
            y=70+31*j;x=scale(r[val],lo,hi)
            color=ORANGE if r.variante=="A1" else BLUE
            z.extend([f'<text x="25" y="{y+4}" font-family="Arial" font-size="13" fill="{DARK}">{r.variante}</text>',
                      f'<line x1="{scale(r.ic95_inf,lo,hi):.1f}" x2="{scale(r.ic95_sup,lo,hi):.1f}" y1="{y}" y2="{y}" stroke="{BLUE}" stroke-width="2"/>',
                      f'<circle cx="{x:.1f}" cy="{y}" r="4" fill="{color}"/>',
                      f'<text x="135" y="{y+4}" font-family="Arial" font-size="11" fill="{DARK}">{r[val]:+.2f}</text>'])
        for tick in np.arange(np.floor(lo/5)*5,np.ceil(hi/5)*5+1,5):
            if lo<=tick<=hi:z.append(f'<text x="{scale(tick,lo,hi):.1f}" y="{h-16}" text-anchor="middle" font-family="Arial" font-size="11">{tick:g}</text>')
        svg(name,z,h=h,title=label)


def distributions():
    df=pd.read_csv(HERE/"tabelas"/"distribuicoes_indices.csv")
    lo=df.p01.min();hi=df.p99.max();h=90+30*len(df)
    z=[]
    for j,r in df.iterrows():
        y=70+30*j
        z.extend([f'<text x="25" y="{y+4}" font-family="Arial" font-size="12">{r.variante}</text>',
                  f'<line x1="{scale(r.p01,lo,hi):.1f}" x2="{scale(r.p99,lo,hi):.1f}" y1="{y}" y2="{y}" stroke="{GRAY}"/>',
                  f'<rect x="{scale(r.p25,lo,hi):.1f}" y="{y-6}" width="{scale(r.p75,lo,hi)-scale(r.p25,lo,hi):.1f}" height="12" fill="{BLUE}" opacity=".45"/>',
                  f'<circle cx="{scale(r.mediana,lo,hi):.1f}" cy="{y}" r="3" fill="{DARK}"/>'])
    svg("distribuicoes_indices.svg",z,h=h,title="Índices: p1–p99, intervalo interquartil e mediana")
    # Differences to A1 by their mean and median (both paired itemwise).
    lo=min(df.dif_media_A1.min(),df.dif_mediana_A1.min(),0)-.1
    hi=max(df.dif_media_A1.max(),df.dif_mediana_A1.max(),0)+.1
    z=[]
    for j,r in df.iterrows():
        y=70+30*j
        z.extend([f'<text x="25" y="{y+4}" font-family="Arial" font-size="12">{r.variante}</text>',
                  f'<line x1="{scale(r.dif_media_A1,lo,hi):.1f}" x2="{scale(r.dif_mediana_A1,lo,hi):.1f}" y1="{y}" y2="{y}" stroke="{GRAY}"/>',
                  f'<circle cx="{scale(r.dif_media_A1,lo,hi):.1f}" cy="{y}" r="4" fill="{BLUE}"/>',
                  f'<circle cx="{scale(r.dif_mediana_A1,lo,hi):.1f}" cy="{y}" r="4" fill="{ORANGE}"/>'])
    z.append('<text x="620" y="55" font-family="Arial" font-size="12" fill="#2364aa">● média</text><text x="715" y="55" font-family="Arial" font-size="12" fill="#d97732">● mediana</text>')
    svg("diferencas_indices.svg",z,h=h,title="Diferença do índice frente a A1")


def scatter():
    p=HERE.parents[1]/"dados"/"sensibilidade_construcao_indice_20261124"/"indices_itens_comuns.pkl"
    x=pd.read_pickle(p)[["p","A1","A2","A3","B2","B5"]]
    x=x.sample(min(3000,len(x)),random_state=20261123)
    a=np.log(x.p)-x.A1;v=np.log(x.p)-x.B2
    lo=float(min(a.quantile(.01),v.quantile(.01)));hi=float(max(a.quantile(.99),v.quantile(.99)))
    keep=a.between(lo,hi)&v.between(lo,hi)
    z=[f'<line x1="{scale(lo,lo,hi):.1f}" y1="{560-scale(lo,lo,hi)+210:.1f}" x2="{scale(hi,lo,hi):.1f}" y2="{560-scale(hi,lo,hi)+210:.1f}" stroke="{ORANGE}"/>']
    for av,bv in zip(a[keep],v[keep]):
        z.append(f'<circle cx="{scale(av,lo,hi):.1f}" cy="{560-(scale(bv,lo,hi)-210):.1f}" r="1.4" fill="{BLUE}" opacity=".20"/>')
    z.append('<text x="330" y="605" font-family="Arial" font-size="12">log da referência A1</text>')
    z.append('<text x="25" y="60" font-family="Arial" font-size="12">log da referência B2</text>')
    svg("referencias_vs_A1.svg",z,h=630,title="Referências externas A1 e B2 — amostra aleatória de itens")


def weights_coverage():
    d=pd.read_csv(HERE/"comparacao_ponderacoes.csv")
    vars=list(d.variante.unique());v=d.pivot(index="variante",columns="ponderacao",values="coef_lp").loc[vars]
    lo=float(v.min().min())-1;hi=float(v.max().max())+1;h=90+30*len(vars)
    z=[]
    for j,name in enumerate(vars):
        y=70+30*j;z.append(f'<text x="25" y="{y+4}" font-family="Arial" font-size="12">{name}</text>')
        for key,dy,color in [("precisao",-5,BLUE),("igual_evento",0,ORANGE),("compras_tratadas",5,"#638b51")]:
            z.append(f'<circle cx="{scale(v.loc[name,key],lo,hi):.1f}" cy="{y+dy}" r="4" fill="{color}"/>')
    svg("coeficientes_ponderacao.svg",z,h=h,title="Coeficientes por referência e ponderação")
    c=pd.read_csv(HERE/"comparacao_amostras.csv")
    maxv=c.itens.max();z=[]
    for j,r in c.iterrows():
        y=70+30*j
        z.extend([f'<text x="25" y="{y+4}" font-family="Arial" font-size="12">{r.variante}</text>',
                  f'<rect x="180" y="{y-6}" width="{620*r.itens/maxv:.1f}" height="12" fill="{BLUE}"/>',
                  f'<text x="{190+620*r.itens/maxv:.1f}" y="{y+4}" font-family="Arial" font-size="11">{r.itens:,}</text>'])
    svg("cobertura_variantes.svg",z,h=90+30*len(c),title="Cobertura de itens na amostra própria de cada referência")


if __name__=="__main__":
    forest();distributions();scatter();weights_coverage()
