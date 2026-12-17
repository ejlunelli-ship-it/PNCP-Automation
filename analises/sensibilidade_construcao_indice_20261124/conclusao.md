# Conclusão metodológica

**A forma de construir o preço externo altera materialmente algumas estimativas, mas não altera a leitura causal geral.** Com os mesmos 1.519.972 itens, 106.051 compras, 152 eventos, 70 órgãos, controles e pesos, a A1 reproduz −1,91 lp (IC95% [−5,67; +1,93]). Todas as 14 fórmulas geram coeficientes negativos, entre −0,57 e −5,08 lp, e todos os IC95% incluem zero.

1. **Mediana entre itens (A3):** −2,74 lp; sinal preservado, magnitude 0,83 lp mais negativa que A1.
2. **Média aritmética entre itens (A2):** −5,08 lp; sinal preservado, magnitude 3,18 lp mais negativa. A referência aritmética reage fortemente à cauda alta da distribuição de preços.
3. **Geométrica entre UASGs (B2/G):** −1,48 lp; 0,43 lp menos negativa que A1. A fórmula é a G anterior, com a cobertura mínima de cinco itens desta análise.
4. **Peso igual por UASG comparadora:** B5 = −1,34 lp. As nove fórmulas B variam de −0,57 a −4,79 lp conforme o resumo interno e externo escolhido; peso igual por UASG sozinho não determina um resultado único.
5. **Apara:** A5 = −1,97 lp, praticamente A1; A4 = −4,29 lp, entre A1 e A2. A transformação logarítmica e a cauda alta são mais influentes que aparar 10% em todos os casos.
6. **Relevância econômica:** A2−A1 = −3,18 lp na mesma amostra, diferença que pode importar economicamente. A diferença pareada é incerta, IC95% [−8,83; +2,06]. Nenhuma das 13 diferenças pareadas tem IC95% que exclua zero; Holm ajustado = 1,000 em todas. Isso não demonstra equivalência entre fórmulas.
7. **Seleção:** reaplicar a cada variante o filtro `|Y|≤ln(10)` altera a população. A2 perde 67.849 itens e um evento e passa de −5,08 lp na amostra fixa para −0,65 lp na amostra própria; a comparação com mesmos eventos e pesos atribui +4,31 lp aos itens/compras selecionados. A análise principal conserva a amostra A1 e não faz essa reaplicação.
8. **Ponderação:** A1 passa de −1,91 lp com precisão para −3,10 lp com peso igual por evento e −2,62 lp com peso proporcional às compras tratadas. Os pesos mudam o estimando.
9. **HonestDiD:** não foi possível executar a extensão para as cinco fórmulas porque o pacote `HonestDiD` não está instalado no R local. Não há intervalos robustos novos; a dependência do HonestDiD em relação à referência permanece sem resposta. A versão anterior contava com um único trimestre pré-tratamento, o que limita o diagnóstico de tendências paralelas.
10. **Escolha econômica:** A1 é apropriada para um preço relativo multiplicativo e preserva o alvo original; B5 é atraente quando se deseja que cada UASG comparadora contribua igualmente. A3 representa preço típico resistente a caudas, e A2 representa média de preço por item mas pode ser dominada por valores altos. Essa escolha deve refletir o alvo econômico, não o valor-p.

A **estabilidade de sinal** é alta. A **estabilidade de magnitude** é limitada, sobretudo para médias aritméticas. A **estabilidade de precisão** é limitada, com intervalos maiores nessas medidas. A **interpretação causal** continua frágil: a concordância entre índices não valida tendências paralelas nem elimina choques institucionais concomitantes. A evidência não sustenta afirmar uma redução causal precisa dos preços pelo modo AF. Resultados anteriores de novembro de 2025 a março de 2026 já foram examinados em 29 eventos e não devem ser chamados de validação independente intocada.

Detalhes, arquivos de auditoria e gráficos: [relatorio.md](relatorio.md).
