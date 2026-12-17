"""Registra tabelas de auditoria, estado do HonestDiD e manifesto final."""
from pathlib import Path
import hashlib
import json
import sys
import pandas as pd

HERE=Path(__file__).resolve().parent
TAB=HERE/"tabelas"
variants=[f"A{i}" for i in range(1,6)]+[f"B{i}" for i in range(1,10)]
inner=["itens"]*5+["aritmetica"]*3+["geometrica"]*3+["mediana"]*3
outer=["geometrica", "aritmetica", "mediana", "aritmetica_aparada_10pct", "geometrica_aparada_10pct"]+["aritmetica","geometrica","mediana"]*3
forms={
 "A1":"exp(mean_j log(P_j))", "A2":"mean_j P_j", "A3":"median_j P_j",
 "A4":"mean_j P_j apos floor(0.1*n) por cauda", "A5":"exp(mean_j log(P_j) apos floor(0.1*n) por cauda)",
}
for i in range(1,10):
    forms[f"B{i}"]=f"{outer[i+4]} entre UASGs de {inner[i+4]} dentro da UASG"
definition=[]
for i,v in enumerate(variants):
    definition.append({"variante":v,"formula":forms[v],"peso_referencia":"igual por item" if v.startswith("A") else "igual por UASG comparadora",
                       "cobertura_minima":"5 itens; 3 outras UASGs; CATMAT x unidade normalizada x trimestre",
                       "propriedade":"cauda alta pesa muito" if v in ("A2","B1","B4","B7") else "robusta a caudas" if v in ("A3","B3","B6","B9") else "aparada" if v in ("A4","A5") else "multiplicativa"})
pd.DataFrame(definition).to_csv(TAB/"t1_definicoes.csv",index=False,encoding="utf-8-sig")
main=pd.read_csv(HERE/"resultados_variantes.csv")
a1=main.loc[main.variante.eq("A1")].iloc[0]
pd.DataFrame([
 {"fonte":"resultado anterior arredondado","coef_lp":-1.91,"ic95_inf":-5.67,"ic95_sup":1.93,"eventos":152,"orgaos":70},
 {"fonte":"reproducao numerica nesta analise","coef_lp":a1.coef_lp,"ic95_inf":a1.ic95_inf,"ic95_sup":a1.ic95_sup,"eventos":a1.eventos,"orgaos":a1.orgaos}
]).to_csv(TAB/"t2_reproducao.csv",index=False,encoding="utf-8-sig")
pd.DataFrame([{"variante":v,"status":"nao executado","intervalo_robusto_inf":None,"intervalo_robusto_sup":None,
               "restricao":"Relative Magnitudes Mbar=1","motivo":"pacote HonestDiD ausente no R local; requer covariancia propria por desfecho",
               "limitacao":"apenas um trimestre pre-tratamento"} for v in ("A1","A2","A3","B2","B5")]).to_csv(TAB/"t7_honestdid.csv",index=False,encoding="utf-8-sig")
reg=HERE/"registro_execucao.json"
d=json.loads(reg.read_text(encoding="utf-8"))
d["limite_fonte"]="dados elegiveis da base e desenho original; sem corte imposto em 31/10/2025"
d["limite_abertura_itens_analiticos"]="2026-03-31 (restricao CATMAT original)"
d["limite_compras_definidoras_modo"]="2026-09"
d["fim_eventos_com_janela_completa"]="2025-10"
d["janela_pre_pos_meses"]=6
d["observacoes_nov2025_mar2026_ja_vistas_em_eventos"]=29
d["honestdid"]={"status":"nao executado","motivo":"pacote HonestDiD nao instalado no R local; etapa secundaria prevista apenas se viavel"}
d["filtros"]={"produto":"CATMAT x unidade normalizada","periodo":"trimestre de abertura","min_itens_outros":5,
 "min_uasgs_outras":3,"preco_unitario":"positivo; material, Menor Preco, Homologado",
 "amostra_principal":"indice A1 valido e |Y_A1|<=ln(10); intersecao global das 14 referencias",
 "apara":"floor(0.1*n) em cada cauda apos exclusao integral da UASG focal"}
d["inferência"]={"cluster":"CNPJ","metodo":"WCR Webb, IC95 invertido","replicacoes":9999,
 "semente":20261123,"holm":"13 diferencas pareadas"}
d["fontes_anteriores_preservadas"]=True
d["completo"]=True
files=[p for p in HERE.rglob("*") if p.is_file() and "__pycache__" not in p.parts and p.name!="registro_execucao.json"]
d["arquivos_analise"]={str(p.relative_to(HERE)).replace("\\","/"):hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
reg.write_text(json.dumps(d,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
assert d["protocolo_sha256"]==hashlib.sha256((HERE/"protocolo.md").read_bytes()).hexdigest()
assert len(main)==14 and main.eventos.nunique()==1 and main.itens_base.nunique()==1
print("finalizado",len(files),"arquivos; protocolo inalterado")
