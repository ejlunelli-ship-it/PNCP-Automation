import re, html, sys
v1 = open(sys.argv[1], encoding="utf-8").read()
md = open(sys.argv[2], encoding="utf-8").read()
out = sys.argv[3]
head = v1[:v1.index("</head>")]
head = re.sub(r"<title>.*?</title>", "<title>Modos de disputa: 3ª versão</title>", head)
head = re.sub(r'<meta name="claude:search" content=".*?">',
  '<meta name="claude:search" content="Relatório da terceira versão de uma análise econométrica dos modos de disputa do pregão eletrônico (Aberto e Aberto-Fechado), uma auditoria feita inteiramente em R. Abre com a conclusão e um gráfico de estimativas com intervalos de confiança, seguido de seções sobre inferência, índices de preço, placebos, tendências, mecanismos e materiais que mais usam o Aberto-Fechado. Parecido com um relatório técnico ou working paper.">', head)

def inl(t):
    t = html.escape(t, quote=False)
    t = re.sub(r"`([^`]+)`", r"<code>\1</code>", t)
    t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?!\w)", r"<em>\1</em>", t)
    return t

def num(c): return bool(re.fullmatch(r"[−+\-]?[\d.,·⁻⁰-⁹ /%a-zçp.]*\d[\d.,·⁻⁰-⁹ /%]*(p\.p\.|lp)?", c.strip())) and len(c) < 24

def conv(lines):
    o=[]; i=0
    while i < len(lines):
        l = lines[i]
        if not l.strip() or l.strip()=="---": i+=1; continue
        if l.startswith("|"):
            rows=[]
            while i < len(lines) and lines[i].startswith("|"):
                rows.append([c.strip() for c in lines[i].strip().strip("|").split("|")]); i+=1
            h, body = rows[0], rows[2:]
            o.append('<div class="scroll"><table class="stack"><thead><tr>'+"".join(f"<th>{inl(c)}</th>" for c in h)+"</tr></thead><tbody>")
            for r in body: o.append("<tr>"+"".join(f'<td{" class=\"num\"" if k>0 and num(c) else ""}>{inl(c)}</td>' for k,c in enumerate(r))+"</tr>")
            o.append("</tbody></table></div>"); continue
        m = re.match(r"^(\s*)([-*]|\d+\.)\s+(.*)", l)
        if m:
            # collect list block with nesting by indentation
            items=[]
            while i < len(lines):
                m = re.match(r"^(\s*)([-*]|\d+\.)\s+(.*)", lines[i])
                if m: items.append([len(m.group(1)), m.group(2)[0].isdigit(), m.group(3)]); i+=1
                elif lines[i].startswith(" ") and lines[i].strip() and items: items[-1][2]+=" "+lines[i].strip(); i+=1
                else: break
            stack=[]; buf=[]
            for ind, ordered, txt in items:
                while stack and ind < stack[-1][0]: buf.append(f"</li></{stack.pop()[1]}>")
                if not stack or ind > stack[-1][0]:
                    tag="ol" if ordered else "ul"; stack.append((ind,tag)); buf.append(f"<{tag}><li>{inl(txt)}")
                else: buf.append(f"</li><li>{inl(txt)}")
            while stack: buf.append(f"</li></{stack.pop()[1]}>")
            o.append("".join(buf)); continue
        if l.startswith("**") and l.rstrip().endswith("**") and l.count("**")==2:
            o.append(f"<h3>{inl(l.strip()[2:-2])}</h3>"); i+=1; continue
        p=[l.strip()]; i+=1
        while i < len(lines) and lines[i].strip() and not re.match(r"^(\s*)([-*]|\d+\.)\s|^\||^#|^---", lines[i]):
            p.append(lines[i].strip()); i+=1
        o.append(f"<p>{inl(' '.join(p))}</p>")
    return "\n".join(o)

secs = re.split(r"^## ", md, flags=re.M)
intro = secs[0].split("\n",1)[1]   # sem o título
body=[]; navs=[]
body.append(f'<section class="band alt" id="sobre"><div class="in"><h2>Sobre esta versão</h2>{conv(intro.splitlines())}</div></section>')
navs.append(("sobre","Sobre"))
for k,s in enumerate(secs[1:]):
    tit, resto = s.split("\n",1)
    sid = "s"+tit.split(".")[0]
    curto = re.sub(r"^\d+\.\s*","",tit).split(" — ")[0].split(" (")[0].split(":")[0]
    navs.append((sid, curto))
    body.append(f'<section class="band{" alt" if k%2 else ""}" id="{sid}"><div class="in"><h2>{inl(tit)}</h2>{conv(resto.splitlines())}</div></section>')

hero = '''<header class="band hero"><div class="in">
<p style="margin:0 0 12px;font-weight:600">3ª versão · 18/12/2026 · auditoria econométrica em R sobre o <code style="background:#ffffff55">pncp_v3.db</code></p>
<h1>O AF aparece mais barato entre unidades, mas a troca de modo na mesma UASG não tem efeito significativo: −2,4 lp, p = 0,22</h1>
<p class="lead">A inferência do estudo de eventos está calibrada (rejeita cerca de 5% sob efeito zero). Nas associações, os erros padrão usuais rejeitam 13–17% nos placebos: A5 resiste, A2 fica no limite. O uso do AF é quase um traço do comprador.</p>
<div class="figs">
<div><b>−2,4 lp</b><span>troca de modo na mesma UASG (C1); IC95 [−6,3; +1,4]; não significativo</span></div>
<div><b>2 de 20</b><span>índices de preço alternativos com C1 significativo; todos com sinal negativo</span></div>
<div><b>13–17%</b><span>rejeição dos testes de 5% nos placebos dos painéis A2/A5</span></div>
<div><b>84,8% × 1,7%</b><span>variação do uso do AF explicada pela UASG × pela classe de material</span></div>
</div>
</div></header>'''

plot = '''<section class="band plot"><div class="in">
<h2>Os intervalos do estudo de eventos incluem zero; as associações entre unidades, em geral, não</h2>
<p class="note">Efeito do AF sobre o preço, em log-pontos, com IC95. Escala de −16 a +10 lp. Fontes: resultados/03, 04, 06 e 01 da V3.</p>
<div class="fp" id="fp"></div>
<div class="ax"><div></div><div><span>−15</span><span>−10</span><span>−5</span><span>0</span><span>+5</span><span>+10</span></div><div></div></div>
<div class="key"><span><i></i>associativo entre unidades</span><span><i class="w"></i>associativo dentro do comprador</span><span><i class="c"></i>estudo de eventos (C1)</span></div>
</div></section>'''

script = '''<script>
{
const L=-16,H=10,x=v=>((Math.max(L,Math.min(H,v))-L)/(H-L)*100).toFixed(2)+'%';
const d=[
['A5 cesta','UASG + produto × trimestre; p placebo < 0,001',-6.53,-8.71,-4.34,'a'],
['Amostra fixa','UASG + produto × trimestre; 622.491 itens',-6.99,-11.24,-2.74,'a'],
['Cesta inteira','UASG + produto × trimestre',-5.59,-9.58,-1.61,'a'],
['Cesta inteira, UASG × produto','dentro do comprador e do produto',-3.39,-11.72,4.93,'w'],
['C1, função de influência','158 eventos; p 0,22',-2.43,-6.30,1.44,'c'],
['C1, bootstrap conjunto','4.999 réplicas',-2.43,-6.27,2.01,'c'],
['C1, BJS','imputação produto × trimestre',-2.66,-6.53,1.19,'c'],
['C1 sem corte de extremos','índice bruto',-4.41,-12.36,3.54,'c'],
['C1, corte |e| ≤ 100 ln 5','uma das 2 variações significativas',-3.94,-6.69,-1.19,'c']
];
const f=n=>(n>0?'+':n<0?'−':'')+Math.abs(n).toLocaleString('pt-BR',{maximumFractionDigits:2});
document.getElementById('fp').innerHTML=d.map(([n,s,e,lo,hi,k])=>`<div class="row ${k}"><div class="n">${n}<small>${s}</small></div><div class="tr"><div class="z" style="left:${x(0)}"></div><div class="ci" style="left:${x(lo)};width:calc(${x(hi)} - ${x(lo)})"></div><div class="pt" style="left:${x(e)}"></div></div><div class="v">${f(e)} [${f(lo)}; ${f(hi)}]</div></div>`).join('');
}
</script>'''
nav = '<nav><div class="scroll">'+"".join(f'<a href="#{i}">{html.escape(t)}</a>' for i,t in navs)+"</div></nav>"
doc = head+"</head>\n<body>\n"+hero+"\n"+nav+"\n"+plot+"\n<main>\n"+"\n".join(body)+'\n</main>\n<footer class="band"><div class="in">Scripts, notas e tabelas: <code>D:\\nova analise terceira versao\\</code> e <code>analises/nova_analise_v3_20261218/</code> no repositório.</div></footer>\n'+script+"\n</body>\n</html>\n"
open(out,"w",encoding="utf-8").write(doc)
print(len(doc), [t for _,t in navs])
