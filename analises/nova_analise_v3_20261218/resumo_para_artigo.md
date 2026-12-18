# Resumo para artigo — Modo de disputa Aberto-Fechado e preço homologado (V3)

**Objetivo.** O estudo avalia se o modo Aberto-Fechado (AF) do pregão eletrônico (Lei 14.133/2021) altera o preço
unitário homologado em relação ao modo Aberto (A).

**Dados.**
- Itens de compras públicas do PNCP e do Compras.gov.br, de 2022 a 2026, na base `pncp_v3.db`.
- O preço é medido por um índice relativo: 100 × (ln P − média de ln P das outras UASGs no mesmo produto e trimestre).
  O índice está em pontos de log (lp, aproximadamente %).
- Toda a análise foi feita em R, com protocolo registrado antes dos resultados.

**Desenho.** O estudo usa duas famílias de estimativas, com interpretações diferentes.
1. **Associações entre unidades (A2, A5).** Regressões do preço sobre o indicador de AF, com efeitos fixos de comprador
   e de produto × período.
   - Comparam compras AF e A de compradores diferentes ou de produtos diferentes.
   - **Não identificam efeito causal.** O modo é escolhido pelo comprador, e essa escolha pode estar correlacionada com
     outras características que afetam o preço.
2. **Desenho de eventos (C1).** Diferenças em diferenças empilhadas em torno das trocas de modo de uma mesma UASG.
   - Usa 158 eventos: 77 adoções e 81 abandonos do AF.
   - Os controles são UASGs da mesma esfera que mantiveram o modo.
   - O estimando é causal sob tendências paralelas e ausência de antecipação. As trocas não foram tratadas como
     aleatórias.

**Resultados — associação.**
- **Efeitos fixos de UASG + produto×trimestre:** AF está associado a preços menores.
  - Cesta inteira: −5,59 lp, IC95 [−9,58; −1,61], p = 0,006.
  - Índice relativo (A5): −6,53 lp, IC95 [−8,71; −4,34].
- **Placebos.** Em 1.000 réplicas placebo por painel, os testes nominais de 5% rejeitaram 13% a 17% das vezes. Os erros
  padrão usuais são, portanto, otimistas.
  - Mesmo assim, nenhuma réplica alcançou a estatística observada de A5, o que dá p diagnóstico < 0,001.
  - Para A2, o p diagnóstico ficou entre 0,017 e 0,070, conforme a estatística.
- **A associação depende da amostra.**
  - Com efeito fixo de UASG × produto na cesta inteira, cai para −3,39 lp, IC95 [−11,72; 4,93], p = 0,42. Não é
    significativa.
  - Entre itens sem descrição em PDF, é −0,98 lp, p = 0,80. Também não é significativa.
- **Seleção.** A disponibilidade da descrição é maior nas compras AF (+5,0 p.p., p = 0,002), o que indica seleção.

**Resultados — desenho de eventos.**
- O efeito médio da troca para o AF é −2,43 lp, IC95 [−6,30; 1,44], p = 0,22. **Não é estatisticamente significativo.**
- Os componentes também não são significativos: adoções −1,57 lp (p = 0,56) e abandonos −3,17 lp (p = 0,31).
- **Inferência.** Seis métodos dão p entre 0,16 e 0,24: cluster por CNPJ, função de influência, bootstrap conjunto,
  cluster por mês e cluster duplo.
- **Calibração.** Em 500 conjuntos de eventos fictícios, a rejeição a 5% ficou entre 4,6% e 5,4%. Os testes têm tamanho
  correto.
- **Robustez.** Nenhum CNPJ isolado sustenta o resultado: retirando um de cada vez, as estimativas ficam entre −3,05 e
  −1,95.
- **Índice de preço.** Em 20 variações do índice, todas as estimativas são negativas, entre −1,6 e −9,1 lp. Apenas duas
  são significativas: um corte mais estrito de valores extremos e uma subamostra de 48 eventos com composição fixa de
  produtos.

**Validade do desenho.**
- **Pré-tendência:** não foi detectada (+0,25 lp, p = 0,94), mas o teste só detectaria, com 80% de poder, desvios de
  10 lp ou mais.
- **Equivalência:** o teste de equivalência com margem de ±5 lp não rejeita (p = 0,10). O resultado, portanto, não
  permite afirmar efeito nulo.
- **HonestDiD:** os intervalos robustos de Rambachan e Roth incluem o zero já sob violações pequenas de paralelismo.
- **Observabilidade:** a troca de modo não alterou a observabilidade do preço. Em oito desfechos, todos os p ≥ 0,05.

**Composição da participação.** Nenhum efeito sobre número de licitantes, incumbência ou concentração foi significativo
após a correção de Holm.

**Quem usa o AF.**
- A escolha do modo é quase inteiramente um traço do comprador.
- A UASG explica 84,8% da variação na escolha (R² ajustado), contra 1,7% da classe de material.
- A classe acrescenta um efeito estatisticamente detectável, mas de magnitude desprezível: 0,01 p.p. de R², p = 0,005.
- Esse padrão sugere que as comparações entre unidades refletem, em parte, características dos compradores.

**Conclusão.**
- O AF está associado a preços homologados menores na comparação entre unidades.
- Essa associação é sensível à amostra e às especificações mais exigentes.
- No desenho que explora trocas de modo dentro da mesma UASG, a estimativa é negativa e pequena, mas **não
  significativa**. O intervalo é compatível tanto com ausência de efeito quanto com reduções de até cerca de 6%.
- Os dados não sustentam a afirmação de que o AF reduz o preço de forma causal, nem a de que seu efeito é nulo.
