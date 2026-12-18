# Protocolo da 3ª versão (fixado em 17/12/2026, 16h40, antes de qualquer resultado novo)

## Natureza

- A V3 é **pós-exame** da V1 e da V2: todos os resultados das duas versões anteriores eram conhecidos quando este
  protocolo foi escrito. É análise de **robustez e auditoria**, exploratória; nenhum resultado tem valor confirmatório
  independente.
- **Premissa do pesquisador:** não há mudança institucional a considerar como explicação das trocas de modo. A V3 não
  busca atas, normas ou eventos institucionais e não atribui resultados a eles. A premissa **não** torna a escolha do
  modo aleatória nem garante tendências paralelas. Composição das compras, demanda, preços dos fornecedores,
  calendário, seleção dos itens e choques de mercado continuam sendo ameaças, examinadas por diagnósticos.
- V1 (`D:\nova analise\`) e V2 (`D:\nova analise segunda versao\`) são lidas e nunca alteradas. O banco
  `D:\pncp_v3.db` é aberto só com `mode=ro&immutable=1` e `PRAGMA query_only=1`.
- Todo cálculo é feito em R (`Rscript`).

## Estimandos

| Nível | Estimando | Definição |
|---|---|---|
| **Primário** | τ_C1 | Efeito médio, com sinal, da troca de regime de modo da UASG sobre o índice de preço homologado `e` (média por compra; cada compra pesa igual dentro da meia janela). Eventos A→AF entram com s = +1 e AF→A com s = −1; τ > 0 significa AF mais caro. Janela de 6 meses antes e 6 depois; eventos, controles limpos (mesma esfera, estáveis no modo de partida, ≥ 2 compras com índice por meia janela, sem evento próprio a < 6 meses), pesos de precisão (a, b) e cmin **idênticos à V2** |
| Primário, componentes | τ_in, τ_out | Adoções (A→AF) e abandonos (AF→A) em separado, ambos como efeito do AF. A diferença é um estimando (assimetria), não um teste de validade |
| Secundário | Mensuração | τ_C1 com índices alternativos (M3), mesma população de eventos sempre que possível |
| Secundário | Seleção | Efeito da troca sobre a observabilidade do preço (homologação, P > 0, produto, índice), mesmo desenho C1 (M4) |
| Secundário | A2, A5 | Associações entre unidades da V1/V2 (não são o estimando do C1) |
| Secundário | P4 | Sensibilidade da associação à definição de produto, em amostra fixa |
| Secundário | P9 | Composição de participantes como desfechos (mecanismos), nunca como controles |

**População e unidades.**
- **População de itens:** material, critério menor preço, homologados, P > 0, produto = CATMAT × unidade de
  fornecimento normalizada, fora de lote, Compras.gov.br, modos A/AF/FA. O índice existe se houver ≥ 5 itens de
  ≥ 3 outras UASGs no produto × trimestre e |e| ≤ 100·ln 10.
- **Tratamento:** a UASG e o seu regime de modo.
- **Unidade de preço:** a compra (média de `e` nos itens).
- **Unidade de inferência:** o CNPJ do órgão (cluster conservador), com alternativas por UASG e IF/bootstrap conjunto
  (tratadas e controles).
- **Estimando:** ATT médio ponderado dos eventos detectados (projeção nos eventos com dados), não efeito populacional.
- **Variação usada:** o momento da troca dentro da UASG, contra UASGs estáveis no mesmo mês.
- **Hipóteses:**
  - tendências paralelas condicionais entre a tratada e os controles limpos;
  - sem antecipação a mais de 6 meses;
  - SUTVA. A interferência via referência leave-one-out e mercado comum é diagnosticada em M3.2.

**O que cada método não identifica.**
- O C1 não identifica o efeito sob violações de paralelismo além das bandas do HonestDiD.
- A2, A5 e P4 não identificam efeito causal: são associações entre unidades.
- Seleção (M4) e mecanismos (M8) não decompõem o efeito total.

**Não se ajusta** por licitantes efetivos, vencedor, homologação ou negociação na estimação do efeito total.

## Ordem de prioridade e regras de apresentação

1. **M1 Reprodução.** Tolerância para reprodução "exata": |Δ| ≤ 1e−6 no estimador pontual. Para intervalos de
   bootstrap com a mesma semente e o mesmo B, igualdade a 1e−6. Com outro B, diferença ≤ 10% do EP.
2. **M2 Amostra fixa**, M3 mensuração, M4 seleção, M5 inferência, M6 placebos, M7 tendências, M8 mecanismos.
3. Cada modelo é reportado com estimativa, IC95 de todos os métodos calculados, p, N (itens, compras, UASGs, CNPJs),
   G*, B, semente e caminho do arquivo. **Nenhuma** inferência é escolhida pelo p.
4. Sem regra binária de causalidade. "Não significativo" nunca é lido como "zero". Equivalência só por TOST com a
   margem fixada na V2 (±5 lp), reportando a menor margem rejeitável.
5. G* é reportado, mas G* ≥ 20 não é critério automático de validade.

## Escolhas fixadas antes da execução

- **Semente:** 20261218. Réplicas:
  - bootstrap conjunto C1: 4.999;
  - leave-one-out: exato;
  - eventos fictícios (calibração C1): 500;
  - placebos D1/D2 de A2 e A5: 1.000 por desenho (B = 199 no bootstrap de escores interno), em lotes com checkpoint;
  - bootstrap das bandas simultâneas: 4.999.
- **M3, índices alternativos** (mesmos eventos; cada um com a amostra que o índice permite, informada):
  1. `e` da V2 (base);
  2. `e_mes`: referência em produto × **mês** (comparação mais estrita no tempo), leave-one-UASG-out;
  3. `e_pre`: referência **fixada antes do evento**, por evento: média de ln P do produto no semestre pré [m−6, m−1]
     nas UASGs que não são a tratada nem os controles do evento e que não têm evento detectado a ±6 meses; mesma
     referência para tratada e controles (a inflação comum se cancela no DiD). Exige o produto com ≥ 5 itens de
     ≥ 3 UASGs doadoras no pré;
  4. `e_cnpj`: referência leave-one-**CNPJ**-out (produto × trimestre);
  5. `e_med`: referência pela **mediana** das médias de ln P das outras UASGs no produto × trimestre;
  6. extremos: sem corte (`e_bruto`); corte em |e| ≤ 100·ln 5; truncamento em ±300 (V1); winsorização em p1/p99;
  7. `e_semev`: referência sem as UASGs com qualquer evento detectado (contaminação);
  8. composição fixa: Δ da unidade só com produtos comprados nas duas meias janelas (item a item, peso por item).
- **M4:** desfechos por compra com o mesmo desenho C1:
  - parcela de itens decididos, homologados, com P > 0, com produto válido e com índice;
  - motivo da ausência (CATMAT, unidade, lote, critério, situação).
  - **Limites de Lee:** só se houver efeito sobre a observabilidade e uma regra de aparo aplicável ao DiD com
    controles. Caso contrário, são declarados inviáveis.
- **M5:**
  - leave-one-CNPJ-out e leave-one-evento-out;
  - IF com cluster duplo CNPJ × mês do evento (Cameron–Gelbach–Miller), **como sensibilidade**, porque o número de
    meses é pequeno.
- **M6:** o p "calibrado" é diagnóstico de tamanho sob os mundos simulados, não p de aleatorização formal. Não existe
  mecanismo de atribuição conhecido.
- **M7:**
  - perfil trimestral em amostra constante (eventos com todos os ℓ);
  - bandas simultâneas sup-t pelo bootstrap conjunto;
  - HonestDiD com M̄ ∈ {0; 0,5; 1; 1,5; 2} e M ∈ {0; 0,5; 1; 2; 4} (lp por trimestre²).
- **M8:** Holm nos 5 desfechos de composição do P9; relevância do Jaccard relativa ao DP entre controles.
- **Margem de equivalência:** ±5 lp (V2). Nível 5%.

## Registro de mudanças

Toda alteração de implementação vai para `desvios_v3.md` com data e hora, causa, consequência e módulos refeitos.
Nenhuma definição acima é mudada para recuperar ou retirar significância.
