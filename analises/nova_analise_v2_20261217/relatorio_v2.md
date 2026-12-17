# Relatório da 2ª versão — revisão metodológica após o parecer externo

17/12/2026. Pasta: `D:\nova analise segunda versao\`. A 1ª versão (`D:\nova analise\`) não foi alterada.

**O que esta versão é.** É uma revisão da 1ª versão orientada pelo parecer externo de 16/12/2026. Ela usa a mesma
extração do mesmo banco (`D:\pncp_v3.db`, impressão digital conferida) e faz duas leituras novas: os lances e licitantes
(X1) e as descrições detalhadas dos PDFs (X2). Os estimadores pontuais, eventos, controles e pesos da 1ª versão não
mudaram. O que muda é a **inferência**, os **diagnósticos**, a **leitura** e um conjunto de análises novas: a
endogeneidade da troca, a homogeneidade da cesta, a duração aleatória da etapa aberta e o painel comprador–fornecedor.

**Princípio de leitura.** O objetivo é estimar e descrever, não confirmar ou refutar hipótese.
- Não há regra binária de causalidade.
- Cada estimando vem com todos os intervalos calculados, lado a lado, e a conclusão é uma **faixa de efeitos
  compatíveis com os dados sob hipóteses explícitas**.
- Todas as decisões desta versão foram tomadas depois de conhecer a 1ª versão e o parecer. Nada aqui é confirmatório
  (`notas_metodologicas/desvios_v2.md`).

**Escalas.** lp = 100 × diferença de logaritmos (≈ %); p.p. = pontos percentuais.

**Onde está cada coisa.**
- Quadro síntese: `resultados/S2_sintese/quadro_sintese_v2.csv`.
- Resposta ao parecer, item a item: `notas_metodologicas/00_resposta_ao_parecer.md`.
- Métodos: `notas_metodologicas/P1_P9_metodos.md`.
- Desvios e erros encontrados: `notas_metodologicas/desvios_v2.md`.
- Bibliografia: `notas_metodologicas/bibliografia.md`.

---

## 1. Síntese

1. **Associação entre unidades.** Compras em Aberto-Fechado (AF) têm preços unitários menores que as em Aberto (A) entre
   unidades compradoras: de −4,5 a −8,6 lp, conforme o desenho (1ª versão). Essa associação é estável quando o produto é
   definido com mais rigor pela descrição técnica do PDF (P4: −7,1 a −7,3 lp). Mas a inferência nominal dos painéis está
   otimista: placebos com dados reais rejeitam de 10% a 20% das vezes a 5% nominal (P2). Calibrada pelos placebos, a
   associação do A5 (−6,5 lp) continua fora da distribuição placebo (p ≤ 0,003). A do A2 (−4,5 lp) fica entre p 0,017 e
   0,08, conforme o desenho e a estatística.
2. **Mudança de modo na mesma unidade (C1).** A estimativa pontual é **−2,4 lp**.
   - **Faixa compatível:** de cerca de −6,5 a +2 lp em todas as inferências, inclusive as que tratam a reutilização de
     controles. Nenhum IC exclui zero.
   - **BJS** com a incerteza da imputação: −2,7 [−6,5; +1,2].
   - **HonestDiD (W = 6):** permitindo violações de tendência paralela de até metade da maior violação pré-tratamento
     (M̄ = 0,5), o intervalo vai a [−11,3; +3,9].
   - **O que os dados não permitem:** nem afirmar um efeito nem descartar efeitos de 2 a 6 lp em qualquer direção dentro
     dessa faixa.
3. **O pré-teste de tendência tem pouco poder.** O F1 só detecta com 50% de probabilidade uma tendência linear que
   enviesaria τ em cerca de 14,6 lp. "Passar" no F1 informa pouco (Roth 2022).
4. **A troca de modo não parece responder a preços passados da unidade** (P5): as variáveis de preço não predizem
   adoção nem abandono.
   - **O que pesa contra a troca ser exógena:**
     - as trocas se concentram no calendário (p ≈ 3·10⁻⁸);
     - coincidem dentro do mesmo órgão um pouco mais que o acaso (44% vs 39%, p 0,04);
     - compradores com preços mais altos em 2023 adotaram mais o AF depois.
   - Isso é compatível com decisões institucionais ou normativas, não com escolha aleatória.
5. **Composição de participantes (P9).** Não há mudança detectável no número de licitantes, na parcela de incumbentes
   ou na concentração das vitórias em torno das trocas. Os indicadores de coordenação (Conley e Decarolis 2016) aparecem
   em cerca de 1,5% a 1,7% dos itens, sem diferença relevante entre A e AF. Esses indicadores **não são prova de
   conluio**.
6. **Dentro do AF, a etapa fechada reduz o preço** em relação à aberta: ganho médio de +15,3 p.p. sobre o estimado
   (1ª versão). A 1ª versão leu com o **sinal trocado** os coeficientes de licitantes e sigilo nessa etapa (parecer §7).
   O correto:
   - mais licitantes vêm com queda **maior** na fechada;
   - o sigilo, com queda **menor**, mas esse sinal depende da especificação.
7. **Validações de software** (P3):
   - o dCDH próprio coincide com o Callaway–Sant'Anna do pacote `did` até 10⁻¹⁵;
   - o solver do DiD sintético da 1ª versão difere do ótimo exato em 0,16% no objetivo (mediana; máximo 3,8% em 100
     problemas), sem alterar as estimativas;
   - com tendências paralelas e tratamento reversível, o dCDH tem viés desprezível e cobertura de 93% a 98%.
8. **Duas propostas novas não se sustentaram:**
   - a identificação pela duração aleatória da etapa aberta (P6), porque o banco não registra o encerramento;
   - o instrumento leave-out do sigilo (exclusão indefensável).

---

## 2. C1 — estudo de eventos por UASG, com a dependência tratada (P1)

**Estimando.** Efeito médio da troca de modo sobre o índice de preço da UASG, com sinal tal que valores negativos = AF
mais barato. São 158 eventos (77 adoções, 81 abandonos), em 87 CNPJs.

**Inferências lado a lado** (`resultados/P1_C1_diagnosticos/A_estimativas_inferencias.csv`)

| Inferência | EP | IC95 | p |
|---|---|---|---|
| CR1, cluster = CNPJ da tratada (1ª versão) | 1,90 | [−6,20; +1,34] | 0,20 |
| Bootstrap de escores (1ª versão) | — | [−6,11; +1,45] | 0,21 |
| Função de influência, clusters = CNPJ de tratadas **e** controles (G = 1.124) | 1,97 | [−6,30; +1,44] | 0,22 |
| Bootstrap conjunto de CNPJs (recalcula as médias dos controles), 4.999 réplicas | 2,13 | [−6,54; +2,05] | 0,24 |
| CR1 por UASG / IF por UASG | — | — | 0,23 / 0,24 |
| Aleatorização | — | — | 0,20 |

- **Reutilização de controles.** Os eventos usam 2.109 UASGs de controle, de 1.097 CNPJs, e 60 CNPJs aparecem nos dois
  papéis. A mediana é de 156 controles por evento. Um CNPJ de controle serve em média a 11 eventos, e no máximo a 71.
  Um terço dos pares de eventos (4.052 de 12.403) compartilha algum CNPJ de controle. Tratar isso aumenta o EP em 4% a
  12%, e a conclusão não muda.
- **Calibração com eventos fictícios** (200 réplicas, dados reais): os quatro métodos rejeitam cerca de 3% a 5% nominal,
  e a cobertura do bootstrap conjunto é de 96,5%. No C1, a inferência é conservadora, não otimista.
- **Adoção e abandono separados:**
  - τ_in (A → AF) = −1,6 [−7,0; +4,1];
  - τ_out (AF → A, com o sinal convertido para efeito do AF) = −3,2 [−9,8; +3,6];
  - a assimetria (+1,6 [−7,2; +10,7], p 0,72) é um estimando, não um teste de validade.

**Diagnósticos de falsificação** (`C_falsificacoes_diagnosticos.csv`, `D_roth2022_*`)

| Diagnóstico | Estimativa | IC95 (bootstrap conjunto) | MDE 80% | Menor margem de equivalência rejeitável |
|---|---|---|---|---|
| F1 pré-tendência | +0,25 | [−6,2; +8,0] | 10,2 | 6,2 |
| F3 índice do estimado | +5,5 | [−3,7; +18,7] | 15,9 | 14,9 |
| F4 placebo no tempo (15 eventos, G* 6) | −0,6 | — | 14,9 | 9,3 |

- **Leitura:** os diagnósticos são **compatíveis** com ausência de pré-tendência, mas também com pré-tendências de
  tamanho comparável ao próprio efeito estimado. A equivalência a ±5 lp não é demonstrada (TOST p 0,10 no F1).
- **Roth (2022):**
  - o F1 tem 50% de poder contra uma tendência linear de 7,3 lp por trimestre, que enviesaria τ em 14,6 lp;
  - tem 80% de poder só a 10,4 lp por trimestre (viés de 20,8);
  - condicionar a "passar" no F1 praticamente não reduz o viés nesse caso.
- **Desfechos placebo:** todos com Holm = 1.

**Sensibilidade a violações** (Rambachan e Roth 2023, `E_honestdid_W6_W12.csv`)

| Janela | Original | Δ^RM, M̄ = 0,5 | Δ^RM, M̄ = 1 | Δ^SD, M = 0 |
|---|---|---|---|---|
| W = 6 | [−9,0; +1,5] | [−11,3; +3,9] | [−15,0; +8,4] | [−17,3; +10,5] |
| W = 12 | [−14,7; +2,8] | [−37,9; +26,8] | [−68; +57] | [−23,7; +16,5] |

- O perfil W = 6 é ℓ = −2: +0,3; ℓ = 0: −3,2; ℓ = 1: −4,3.
- Nenhum intervalo exclui zero, nem o original.

**Estimadores complementares**
- **BJS com bootstrap que reestima a imputação** (199 réplicas): −2,66, EP 2,02, IC [−6,5; +1,2], p 0,23.
- **Wald:** apresentado só como reescala de τ pelo primeiro estágio, não como VI (`G_wald_reescala.json`).
- **DiD sintético com o solver exato:** −4,67 (W = 6) contra −4,68 do solver da 1ª versão. A diferença é desprezível.

**Leitura de C1.** Os dados são compatíveis com um efeito do AF entre cerca de −6,5 e +2 lp sob tendências paralelas.
Com violações moderadas dessas tendências, a faixa vai de cerca de −11 a +4. A estimativa pontual é negativa e próxima
das associações dentro da unidade (−2,7 a −3,6 lp da 1ª versão). A precisão não permite distinguir entre "sem efeito"
e "efeito de poucos lp".

## 3. Painéis associativos: validação da inferência (P2)

**WCR clássico com reestimação completa** (399 réplicas) contra o bootstrap de escores da 1ª versão:
- A2: β −4,5; p WCR 0,0075 vs escores 0,003; G* 6,9.
- A5 E3: β −6,5; p 0,0025 vs 0,0001; G* 24.

O bootstrap de escores da 1ª versão era um pouco otimista, mas a ordem de grandeza se mantém.

**Placebos com dados reais** (300 réplicas por desenho)

| | D1: permutação pelo escore | D2: adoção fictícia |
|---|---|---|
| A2, rejeição a 5% (CR1 / escores) | 18% / 10% | 15% / 14% |
| A5, rejeição a 5% (CR1 / escores) | 16% / 15% | 16% / 14% |

A rejeição excessiva aparece também com G* ≥ 40, então G* ≥ 20 não garante tamanho correto (parecer §5). A causa
provável é a dependência residual que os efeitos fixos não absorvem: preços correlacionados entre unidades de um mesmo
produto e período, e não só dentro do CNPJ.

**Calibração pelos placebos** (P2b, decidida depois de ver o P2; `3_calibracao_pelos_placebos.csv`)
- A2: p calibrado pelo |t| 0,027 (D1) e 0,017 (D2); pelo |β|, 0,080 e 0,033.
- A5: p ≤ 0,0033 em todos (o mínimo com 300 réplicas). O |β| observado (6,5) fica muito acima do percentil 95 placebo
  (1,5–1,8).

**Leitura.** A associação negativa entre unidades do A5 é muito maior que a variação gerada por atribuições placebo. A do
A2 é menos nítida. Isso não muda a natureza das associações: elas são entre unidades, e o C1 mostra que a parte dentro da
unidade é menor e imprecisa.

## 4. Homogeneidade da cesta (P4, X2)

- **A regra da 1ª versão quase não discrimina.** Com a descrição do banco (= nome do PDM), 97% das famílias têm parcela
  modal ≥ 90%, e 95% têm uma única descrição. A classificação "classe A" era quase automática (parecer §4).
- **Descrição detalhada do PDF.** 73% dos itens da cesta têm descrição (76% no A, 80% no AF). São 16.914 famílias com
  ≥ 10 itens descritos.
  - A parcela da assinatura técnica modal tem mediana 1, e o Jaccard mediano entre descrições é cerca de 0,81.
  - Pela regra base (parcela ≥ 0,8 e Jaccard ≥ 0,5), 87% das famílias das classes A e 95% da B são homogêneas; pela
    rigorosa, 85% e 94%.
- **Sensibilidade da associação AF × preço:**

| Especificação | β do AF | IC95 |
|---|---|---|
| Família da 1ª versão, itens com descrição PDF | −7,1 | [−10,3; −3,8] |
| Família × assinatura técnica | −7,2 | [−10,5; −3,9] |
| Só famílias homogêneas, regra base / rigorosa | −7,3 / −7,3 | [−10,7; −3,9] |
| UASG × família (dentro do comprador) | −6,5 | [−10,4; −2,6] |
| UASG × família × assinatura | −6,8 | [−10,7; −2,8] |

- **Leitura.** A associação não vem de misturar produtos diferentes na mesma família, pelo menos até onde a descrição do
  PDF consegue distinguir. A expressão "tecnicamente homogênea" deixa de ser usada. A homogeneidade só seria confirmada
  pela auditoria externa da amostra cega (`4_amostra_auditoria_externa_cega.csv`), que depende de revisores humanos.

## 5. Por que as unidades trocam de modo (P5)

**Risco de adoção e de abandono** (`1_risco_de_troca.csv`)
- **Adoção (99 eventos):**
  - índice de preço nos 6 meses anteriores: +0,006 p.p. por 10 lp (p 0,83);
  - queda recente de preço (Ashenfelter dip): −0,009 (p 0,34);
  - com efeito fixo de UASG, também nulos.
- **Abandono (66 eventos):**
  - preço anterior +0,08 p.p. por 10 lp (p 0,065), +0,10 com efeito fixo de UASG (p 0,06): unidades com preços
    relativos mais altos no AF tendem a abandoná-lo, sem significância a 5%;
  - porte −0,27 (p < 0,001, sem efeito fixo de UASG).

**Coordenação e calendário**
- 44% dos eventos têm outra UASG do mesmo CNPJ trocando em ±2 meses, contra 39% esperado por permutação (p 0,04).
- As trocas se concentram em poucos meses (χ² 100, p 3·10⁻⁸). Os picos são 2026-04, 2024-07, 2024-08, 2025-02 e 2026-03.

**Efeito comprador** (Best, Hjort e Szakonyi 2023)
- θ_u é estimado em 2023, só no A, com encolhimento bayesiano empírico. A confiabilidade split-half é 0,77, e o DP de θ,
  21,7 lp.
- Compradores com θ 10 lp mais alto têm +2,5 p.p. de parcela AF em 2024–26 (p 0,001).
- Entre unidades, o coeficiente do AF em 2024–26 vai de +1,1 (n.s.) para −2,5 (n.s.) ao controlar θ. Com efeito fixo de
  UASG, −1,8 (n.s.).

**Leitura.** Não há sinal de que as unidades troquem de modo por causa de choques recentes de preço, o que reduz a
preocupação com a regressão à média no C1. Há sinais de decisões institucionais (calendário, órgão) e de seleção por tipo
de comprador. Os compradores "caros" adotaram mais o AF, o que pode mascarar, na comparação bruta, um AF associado a
preço menor.

## 6. Duração aleatória da etapa aberta (P6): identificação descartada

A ideia (parecer §8.5) era usar o componente aleatório de 0 a 10 minutos do encerramento da etapa aberta do AF.
- O banco registra os horários dos lances, não o encerramento.
- Em 363 mil itens AF ativos, a duração observada após 15 min (L) não é uniforme em [0, 10] (KS D = 0,28; mediana
  2,4 min). Em 29% dos itens, L < 0.
- L é fortemente previsto pelo número de lances, de licitantes e pelo valor estimado (F = 1.240).

L mede atividade de lances, não o sorteio. A relação de L com o preço (−1,7 lp/min) é associação, sem leitura causal.

## 7. Heterogeneidade com testes formais (P7)

Wald conjunto de igualdade entre subgrupos, com a covariância dos escores por cluster e diferenças com Holm
(`heterogeneidade_testes_formais.csv`).

- **Sigilo (A6):**
  - igual entre modos (p 0,75–0,99) e esferas (p 0,12–0,91);
  - difere por tercil de quantidade: D1 de +6,5 a +1,4; D2 de −3,5 a +4,2 (p < 0,001);
  - por ano, fraco (D1 p 0,04; D2 0,23).
- **Licitantes (A7):** a associação varia por esfera, tercil e, em D2, por modo (A −13,2; AF −10,4; p < 10⁻⁷).

**Ressalva.** O P2 mostra que a inferência nominal desses modelos rejeita de 3 a 4 vezes mais que o nível. Por isso, só
diferenças com p muito pequeno (≲ 0,001) devem ser lidas como heterogeneidade. As de p 0,01 a 0,05 não são confiáveis.
O A7 continua com o placebo V1 contaminado (seleção), e nada aqui é efeito causal da competição.

## 8. A1 com a referência recalculada (P8)

- **Δ C = 178,7**, idêntico à 1ª versão; a mediana ponderada confere com a v1 em 2.654 células.
- **Referência fixa** (como na 1ª versão): EP 258, IC percentil [−9; +872].
- **Referência recalculada** em cada réplica (499): EP 480, IC [−379; +1.194], p 0,76.

Manter a referência fixa subestimava a incerteza quase pela metade. Com ela recalculada, o Δ C é indistinguível de zero.

## 9. Painel comprador–fornecedor e redes (P9)

- **Cobertura:** 30,0 milhões de linhas de licitantes, 3,8 milhões de itens e 144.785 empresas (Compras.gov.br).
- **Composição em torno das trocas** (mesmos 158 eventos do C1; bootstrap conjunto):

| Desfecho | Efeito do AF | IC95 | p |
|---|---|---|---|
| ln(licitantes por item) | +0,023 | [−0,047; +0,087] | 0,50 |
| % de licitantes incumbentes | −1,9 p.p. | [−3,9; +0,5] | 0,10 |
| % de vencedores incumbentes | −0,6 p.p. | [−1,4; +0,4] | 0,18 |
| Δ HHI das vitórias | −77 | [−224; +49] | 0,26 |
| Jaccard dos licitantes antes × depois (tratada − controles) | +0,023 | [+0,003; +0,043] | 0,03 |

  A troca não coincide com renovação do conjunto de participantes. Ele muda um pouco **menos** que nos controles.
- **Indicadores de coordenação** (amostra de 150 mil itens por modo, Conley e Decarolis 2016):
  - 162.309 pares de empresas com ≥ 10 itens em comum; lift mediano 3,9 (p90: 20).
  - 280 pares têm o sinal de atenção: lift ≥ 5, ≥ 80% das vitórias e alternância ≥ 0,2. O sinal aparece em 1,7% dos
    itens A e 1,5% dos AF.
  - Itens com par sinalizado têm preço relativo **menor**: −4,4 lp (n.s.) e −10,1 lp com efeito fixo de UASG
    (p < 0,001). Isso vai contra a leitura de conluio, e o resultado é descritivo.
  - Os sinais são triagem, não prova de conluio. A lista sai anonimizada.
- **Incumbência:** a parcela de vencedores incumbentes cresce de 4% (2023) para 7–8% (2026) nos dois modos. AF × A,
  com UASG + mês: −0,13 p.p. (n.s.).
- **Viés pós-tratamento.** Nenhuma dessas variáveis entra como controle na estimação do efeito total. São mecanismos ou
  composição.

## 10. Validação de software (P3)

- **dCDH × Callaway–Sant'Anna** (`did`), em 50 painéis com adoção absorvente e controles ainda não tratados: diferença
  máxima de 1,8·10⁻¹⁵.
- **dCDH com tratamento reversível** (200 réplicas):
  - sem tendência diferencial: viés do agregado −0,007 e cobertura de 98%;
  - com tendência diferencial de 0,4: viés +0,10, cobertura de 85% e placebos fora de zero. O estimador depende da
    tendência paralela, como esperado.
- **Solver do DiD sintético** (100 problemas simulados): o Frank–Wolfe da 1ª versão (5.000 iterações) difere do ótimo
  exato (programação quadrática) em 0,16% no objetivo (mediana; máximo 3,8%) e até 0,014 nos pesos. Com 20 mil
  iterações, a diferença cai para 0,04% (máximo 1,3%).
- **Monte Carlo com fatores latentes:**
  - REQM do DiD sintético de 2,14 (T0 = 2) e 1,61 (T0 = 4), contra 3,17 e 4,41 do DiD simples;
  - diferença máxima entre o solver da v1 e o exato: 0,02.

## 11. Correções da 1ª versão

Detalhes em `desvios_v2.md`.
- **D3, sinal:** com Δ = 100·[ln(após) − ln(aberta)], o coeficiente −5,1 de ln(licitantes) é queda **maior** com mais
  licitantes, e o +3,1 do sigilo é queda **menor**. Outras medidas do sigilo divergem (+0,3, p 0,48; +1,3 p.p. no A6 M3).
- **Regra "falsificações passam":** eliminada.
- **IV leave-out do sigilo:** rebaixado a descrição.
- **A6/A7 heterogeneidade:** o controle ln(estimado) sai de D1 e V1.
- **Quadro síntese da 1ª versão:** o C5 estava em ln, rotulado lp; no C3 faltavam os rótulos dos níveis.

## 12. Limitações

- **Endogeneidade das trocas.** Não há fonte de variação exógena para elas. O P5 afasta choques recentes de preço como
  causa, mas mostra decisões institucionais e seleção por tipo de comprador, que podem estar correlacionadas com
  tendências de preço não observadas.
- **Dependência residual.** Os painéis entre unidades a têm além dos clusters (P2). Os p nominais desses modelos não
  devem ser usados sem calibração.
- **Preço analisado.** É o de homologação. Não há contratos nem aditivos para avaliar a execução (Decarolis 2014).
- **Auditoria da cesta.** Não houve auditoria humana; a amostra está pronta.
- **Momento da decisão.** Todas as escolhas desta versão foram feitas depois de ver os resultados da 1ª, e o plano
  interno não é pré-registro externo.
- **Lances.** Estão extraídos (X1, 4,5 milhões de item × etapa), mas não foi feito modelo estrutural de leilão (Athey e
  Haile 2002).
