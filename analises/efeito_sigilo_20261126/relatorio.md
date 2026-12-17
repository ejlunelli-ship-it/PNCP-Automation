# Orçamento sigiloso × aberto e o resultado do pregão eletrônico

Análise de 26/11/2026 (Claude). Base: `D:/pncp_v2.db`, aberta em somente leitura; a impressão do banco antes e depois
está em `D:/efeito_sigilo_trabalho/extracao_meta.json`. O protocolo foi escrito antes das estimações:
[protocolo.md](protocolo.md). As tabelas estão em [resultados/](resultados/). Para reproduzir:
`python extrair.py`, `python extrair_parser.py`, `python preparar.py` e `python estimar.py [blocos]`, com o teste
sintético em `python testes/sintetico.py`.

Unidades:
- **lp** = log-pontos, 100·Δln; para valores pequenos, ≈ %.
- **p.p.** = pontos percentuais.
- **S1** = item com orçamento sigiloso; **S0** = item com orçamento aberto.

## 1. Resposta curta

1. **Preço pago.** Para o mesmo produto e ano, o sigilo **não muda o preço homologado** em relação ao que os outros
   órgãos pagam (D2, D3, D4).
   - O resultado se repete em todas as especificações principais: efeitos fixos de M1 a M4, CEM, IPW, duplamente
     robusto, Oster e variável instrumental.
   - **D2:** M3 −0,1 lp [−2,1; 1,9]; M4 +0,5 lp [−1,1; 2,0]; p de Holm = 1.
   - **Maiores efeitos negativos compatíveis com os dados:** cerca de −2 lp em M3 e −1 lp em M4.
   - **Indícios fracos de redução de 1 a 2,6 lp**, todos marginais (p entre 0,03 e 0,10):
     - dentro da compra (M5);
     - no CEM com efeito fixo de UASG;
     - nos produtos com ≥ 20 CNPJs doadores.
2. **Desconto sobre o estimado.** O desconto (D1) é **maior com sigilo**: +3,9 lp em M3, p de Holm < 0,001.
   - Mas isso **não é ganho de preço**: o placebo V1 mostra que o estimado dos sigilosos já é mais alto, em
     +2,4 a +5,3 lp.
   - O efeito desaparece quando a comparação é feita dentro da mesma UASG × produto: D1 em M4 dá +1,1 (p = 0,26) e
     V1 em M4 dá −0,3.
   - Ou seja, as UASGs que usam sigilo estimam mais alto, e o "desconto maior" é efeito do denominador.
3. **Desfecho do processo.** Aqui está o efeito robusto do sigilo:
   - **Mais itens fracassados:** +1,3 p.p. em M3, +3,7 p.p. em M4 e +3,2 p.p. na variável instrumental. A base é de
     9,6–10,2%.
   - **Menos itens desertos:** −1,1 a −1,6 p.p. (base de 3,5–3,9%).
   - **Menos homologações:** −2,6 p.p. em M4 (p de Holm = 0,005).
   - **Mais homologações acima do estimado:** +0,8 p.p. numa base de 0,18%, cerca de 5×.
   - **Leitura:** sem o teto à vista, mais fornecedores aparecem (menos desertos), mas mais propostas ficam acima do
     valor de referência secreto e o item fracassa.
4. **Ressalvas de identificação.** O uso do sigilo é muito concentrado:
   - dois CNPJs do mesmo ente (15126437000143 e …0305) têm 30% dos itens sigilosos;
   - os clusters efetivos são cerca de 40 em M3 e de 12 a 17 em M4;
   - as diferenças de composição são grandes: o benefício a ME/EPP é muito menos frequente com sigilo, com diferença
     padronizada de −0,6.

   **Nada aqui é um experimento.** A interpretação causal depende de a escolha do sigilo ser ignorável dentro de
   UASG × produto (M4) ou de compra (M5). O estudo de eventos não dá suporte independente a essa hipótese (seção 6.6).

## 2. Dados e amostras

Só Compras.gov.br (`fonte = 'dados_abertos'`). No PNCP das demais plataformas, a flag de sigilo é zerada quando o sigilo
cai, e os sigilosos aparecem com estimado 0 e raramente homologados; seria um viés de seleção grave.

| Etapa | Itens | Sigilosos |
|---|---:|---:|
| Itens Compras.gov.br (registro principal) | 6.353.185 | 1.378.682 |
| Com catálogo e flag de sigilo | 5.002.330 | 1.068.031 |
| Decididos (homologado, deserto ou fracassado) | 4.587.199 | 976.014 |
| Homologados, menor preço | 3.890.479 | 772.766 |
| Preços com benchmark D2 (suporte e corte) | 2.535.573 | 485.593 |
| Preços com D1 (estimado > 0 e corte) | 3.843.366 | 751.857 |

A análise principal usa só materiais; os serviços estão na seção 6.9.

**Produto** = material/serviço | CATMAT | unidade. **Período** = ano de publicação.

Dentro das compras, a mistura de sigilo é rara: 1.784 das 152.600 compras são mistas, com 127 mil itens. A variação
de M5 vem desses itens.

### Desfechos

| Código | Definição |
|---|---|
| D1 | 100·ln(estimado / homologado): desconto sobre o valor de referência |
| D2 | 100·ln(preço / mediana dos outros CNPJs), no mesmo produto × ano. Leave-out exato do próprio CNPJ; ≥ 5 doadores de ≥ 2 CNPJs |
| D3 | Igual a D2, com a média geométrica no lugar da mediana |
| D4 | Igual a D2, mas só com doadores S0 (benchmark não contaminado pelo tratamento) |
| D5 | 1 se homologado > estimado (sobrepreço) |
| V1 | Placebo: 100·ln(estimado / mediana dos outros). O sigilo não pode afetar o estimado, que é anterior à disputa |
| deserto, fracassado, homol | Situação final do item (amostra de decididos) |

Corte de plausibilidade: |ln| < ln 10, simétrico e aplicado por desfecho (`resultados/cortes.json`). A sensibilidade
com ln 4 está na seção 6.8.

### Composição S1 × S0

`A_balanco_bruto.csv` mostra a diferença padronizada entre os grupos:

| Característica | Diferença padronizada |
|---|---:|
| Benefício ME/EPP | −0,60 |
| Cota exclusiva | −0,62 |
| SRP | −0,18 |
| ln quantidade | +0,20 |
| ln valor da compra | −0,11 |

Concentração: um ente responde por 18,6% + 11,5% dos sigilosos e o terceiro CNPJ por 7,6%.

## 3. Estratégia

Escada de efeitos fixos (o sigilo varia na UASG, então M3 e M4 são as principais):

| Modelo | Efeitos fixos | Comparação |
|---|---|---|
| M1 | produto × ano | mesmo produto no mesmo ano |
| M2 | + UF × mês + controles | + choques locais de tempo |
| M3 | + UASG | mesma UASG, outros produtos |
| M4 | UASG × produto + mês | o mesmo produto comprado pela mesma UASG com e sem sigilo |
| M5 | compra + produto × ano | itens da mesma compra (só compras mistas) |

Controles:
- ln quantidade, ME/EPP, exclusiva, AF, FA e SRP;
- ln valor da compra, exceto em D1, D5 e V1, porque o valor total da compra é função do estimado.

**Inferência:**
- CR1 agrupado por CNPJ do órgão, com t de G − 1 graus de liberdade;
- *wild cluster bootstrap* restrito (pesos de Webb, B = 999) e intervalo WCU percentil-t;
- agrupamento em duas vias, CNPJ × produto;
- Holm sobre a família principal: D1, D2 e homol × M3, M4;
- número efetivo de clusters (1/Σ s²_g da variação identificadora).

**Outras abordagens:**
- testes brutos: Welch, Mann-Whitney, Kolmogorov-Smirnov e quantis com bootstrap por cluster;
- CEM ponderado;
- IPW (Hajek) e duplamente robusto (DR);
- limites de Oster (δ e β*);
- 2SLS com efeitos fixos, usando como instrumento a política da UASG no trimestre, sem a própria compra (*leave-out*);
- DiD empilhado em adoção e abandono de sigilo pela UASG;
- heterogeneidade e sensibilidades.

**Validação:** um mundo sintético com efeitos conhecidos (`testes/sintetico.py`) recupera as metas:
- D2 = −3 lp em M3, M4 e M5;
- D1 = +8 em M4;
- V1 = +5;
- deserto = +2 p.p.;
- e o D2 bruto sai confundido, como deveria.

## 4. Resultado principal (bloco C, `C_escada.csv`)

β = efeito do sigilo; CR1 por CNPJ. As colunas WCR e Holm só existem para os testes principais.

| Desfecho | M1 | M2 | M3 | M4 | M5 |
|---|---|---|---|---|---|
| D1 desconto s/ estimado (lp) | 3,63*** | 3,40** | **3,94***** | 1,10 (p 0,26) | 0,67 |
| D2 preço relativo, mediana (lp) | 1,13 | 1,58 | **−0,08** (p 0,93) | **0,52** (p 0,54) | −1,86 (p 0,10) |
| D3 preço relativo, média geométrica (lp) | 0,64 | 1,38 | −0,02 | 0,70 | −2,20 (p 0,053) |
| D4 preço relativo, doadores S0 (lp) | 1,26 | 1,63 | −0,34 | −0,05 | −1,45 |
| D5 sobrepreço (p.p.) | 0,76*** | 0,66*** | 0,84*** | 0,81* | 0,27 (p 0,07) |
| V1 placebo estimado (lp) | 4,25* | 3,18 | 2,40* | −0,34 | −1,93 |
| deserto (p.p.) | −1,88*** | −1,71*** | −1,27*** | −1,13*** | −0,55* |
| fracassado (p.p.) | 5,03*** | 3,89*** | 1,32** | 3,69*** | 2,72** |
| homologado (p.p.) | −3,15* | −2,19 | −0,06 | **−2,56**** | −2,17* |

\* p < 0,05; \*\* p < 0,01; \*\*\* p < 0,001.

**Família principal (p de Holm):**

| Teste | p CR1 | p WCR | p 2 vias | p de Holm |
|---|---:|---:|---:|---:|
| D1 M3 | < 0,001 | < 0,001 | < 0,001 | 0,0002 |
| D1 M4 | 0,26 | 0,26 | 0,27 | 1 |
| D2 M3 | 0,93 | 0,94 | 0,94 | 1 |
| D2 M4 | 0,54 | 0,55 | 0,55 | 1 |
| homol M3 | 0,92 | 0,93 | 0,93 | 1 |
| homol M4 | 0,001 | 0,002 | 0,001 | 0,005 |

Para os nulos de preço, a diferença mínima detectável (80% de poder, 5%) é 2,8·EP: cerca de 2,8 lp em M3 e 2,4 lp em
M4. Um efeito de 3 lp ou mais teria grande chance de aparecer.

**Clusters efetivos:** cerca de 40 em M3. Em M4 são de 12 a 17, e o maior CNPJ responde por 24 a 28% da variação
identificadora. Por isso o WCR é a referência para M4; ele coincide com o CR1.

## 5. Como ler o desconto sobre o estimado

No M3, o desconto maior com sigilo (+3,9) é compatível com um estimado mais alto (V1 +2,4) e um preço pago igual
(D2 −0,1): 3,9 ≈ 2,4 − (−0,1) + resíduo de amostra. Em M4, a comparação é o mesmo produto na mesma UASG, e o
estimado não difere mais (V1 −0,3), nem o desconto (D1 +1,1). Comparar "desconto sobre o estimado" entre sigilosos e
abertos mede sobretudo **como cada órgão faz o estimado**, não o resultado da disputa.

## 6. Abordagens complementares

### 6.1 Testes brutos (B)

| Desfecho | S1 − S0 | p (Welch) | p (CR1 por CNPJ) |
|---|---:|---:|---:|
| D1 | +1,9 lp | ≈ 0 | 0,16 |
| D2 | +1,0 lp | ≈ 0 | 0,59 |
| D4 | +0,9 lp | ≈ 0 | 0,63 |
| fracassado | +8,2 p.p. | ≈ 0 | < 0,001 |
| homologado | −8,3 p.p. | ≈ 0 | 0,002 |

- **Welch, Mann-Whitney e KS rejeitam tudo:** com n de milhões e observações correlacionadas dentro do órgão, esses
  testes não servem para inferência. O p agrupado por CNPJ é a referência.
- **Quantis com bootstrap por cluster:** nenhum quantil de D2 ou D4 difere.
- **Quantis dos resíduos de M3:** D1 é mais disperso com sigilo (cauda superior +4,2 lp no p90).

### 6.2 CEM (D)

Estratos de produto × ano × UF × modo × quintil de quantidade. Pareia 111 mil S1, apenas 16% do total.

| Desfecho | CEM (ATT) | CEM + FE UASG |
|---|---|---|
| D1 | +3,4*** | +4,7*** |
| D2 | −0,8 (p 0,34) | −1,3 (p 0,06) |
| D4 | −0,8 (p 0,30) | −1,3 (p 0,03) |
| D5 | +0,5 p.p.*** | +0,5 p.p.* |
| V1 | +2,4* | +3,3** |

- Com FE de UASG restam só 6 clusters efetivos.
- Balanço pós-CEM bom (diferença padronizada ≤ 0,22).

### 6.3 IPW e duplamente robusto (E)

O logit com 130 parâmetros tem AUC 0,82; 10% das observações ficam fora do aparo.

| Desfecho | IPW (ATT) | DR | DR + FE UASG |
|---|---|---|---|
| D1 | +3,1* | +4,4*** | +4,7*** |
| D2 | −1,4 (p 0,26) | +1,0 (p 0,40) | +1,3 (p 0,19) |
| D4 | −1,5 | +1,1 | +0,8 |
| D5 | +0,6 p.p.** | +0,6 p.p.*** | +0,8 p.p.*** |
| V1 | +1,3 | +5,3*** | +5,3*** |

### 6.4 Oster (F)

- **D1 M3:** o resultado é robusto. Adicionar controles aumenta o β, e o δ necessário para zerá-lo é negativo.
- **D1 M4:** com R²máx = 1,3·R², δ = 1,1 e β* = 0,13. Isso é frágil, coerente com o β não significativo.
- **D2:** β próximo de 0 com qualquer R²máx. O β* fica entre −1,1 e +1,1 nas especificações de R²máx = 1,3·R²; só
  com R²máx = 1 vai a −3,6 e −8,6 em M3. Não há como gerar um efeito de preço relevante sem seleção extrema.

### 6.5 Variável instrumental (G)

Instrumento: a fração de itens sigilosos nas **outras** compras da mesma UASG no trimestre (*leave-out*). O primeiro
estágio é forte, com F de 50 a 185 (CR1).

| Desfecho | 2SLS, FE UASG × produto + produto × trim. | 2SLS, FE UASG + produto × ano + UF × mês |
|---|---|---|
| D1 | +1,8 (p 0,14) | +2,3 (p 0,26) |
| D2 | +0,7 (p 0,55) | −2,8 (p 0,24) |
| D4 | +0,6 (p 0,60) | −2,6 (p 0,28) |
| deserto | −1,6 p.p. (p 0,050) | — |
| fracassado | +3,2 p.p. (p 0,053) | — |
| homologado | −1,5 p.p. (p 0,28) | — |

- O IV confirma o padrão: nulo no preço, menos desertos e mais fracassados.
- Exclusão: a política da UASG no trimestre só afetaria o item pelo sigilo do próprio item. Isso é plausível, mas não
  testável; uma mudança de gestão, por exemplo, poderia afetar as duas coisas.
- O primeiro estágio usa mais de 1.600 clusters, mas a forma reduzida tem só 4,6 clusters efetivos na especificação
  UASG × produto.

### 6.6 Estudo de eventos empilhado (H): inconclusivo

Definição dos eventos, por UASG e trimestre:
- **Adoção:** a UASG passa de ≤ 10% para ≥ 50% de sigilo e se mantém;
- **Abandono:** o inverso.

Janela de ±4 trimestres, com efeitos fixos de pilha × UASG × produto e de pilha × produto × trimestre. Controles: as
UASGs que nunca mudam.

- **Adoção:** só 7 UASGs tratadas (1,6 clusters efetivos). As pré-tendências são fortemente rejeitadas (p < 0,001),
  com coeficientes de −17 a −35 lp antes do evento. **Sem valor de identificação.**
- **Abandono:** 64 UASGs. D2 = −1,1 (p 0,52), D1 = −2,7 (p 0,18). As pré-tendências também são rejeitadas
  (p de 0,001 a 0,002), embora com coeficientes pequenos, de −2,5 a +1,9.
- **Conclusão:** mudanças persistentes de política na UASG são raras e coincidem com outras mudanças no órgão. O
  estudo de eventos não confirma nem refuta os resultados.

### 6.7 Heterogeneidade (I, M3)

**D2 (preço):**
- **Interação significativa só com SRP:** sigilo × SRP = +4,4 lp (p 0,004). Fora do SRP, −1,3 (p 0,14); no SRP, +0,1.
- **Cota exclusiva ME/EPP**, em regressões separadas:
  - nos itens exclusivos, −3,9 lp (p < 0,001);
  - nos não exclusivos, +3,4 (p 0,02);
  - mas na especificação com interação a diferença não é significativa (+1,6, p 0,34). A separação deixa os efeitos
    fixos variarem por grupo, então a diferença não é robusta.
- **Sem diferença** por modo de disputa (A −0,4; AF +0,7), por ano ou por faixa de quantidade.
- **Esfera estadual:** −1,2 (p 0,05), mas com só 5 clusters efetivos.

**D1 (desconto):**
- O desconto maior com sigilo concentra-se nas quantidades baixas e médias (+6,3 e +5,7; nas altas, +0,4), fora do
  SRP (+5,8 contra +2,0), nos itens exclusivos (+5,6 contra +1,5) e nas esferas estadual e federal.
- Na municipal, +0,2.

### 6.8 Sensibilidades (J, M3)

D1 se mantém entre +2,7 e +4,2 em todas as variações.

**D2 fica entre −0,7 e +0,1 em todas as variações abaixo:**
- corte ln 4;
- peso igual por compra;
- sem o maior CNPJ sigiloso;
- só 2025–2026 ou sem 2026;
- só Aberto ou só AF;
- winsorização 1/99;
- cluster por UASG (146 efetivos), por produto ou por UF (27 clusters).

**Exceção:** nos produtos com ≥ 20 CNPJs doadores, D2 = −2,6 lp (p 0,011; 35 clusters efetivos). É uma especificação
entre 12 sem correção múltipla, mas vai na mesma direção dos indícios marginais de M5 e do CEM + UASG. Pode ser um
efeito pequeno de redução de preço nos mercados mais disputados. É hipótese para teste confirmatório, não conclusão.

### 6.9 Serviços (L)

| Modelo | D1 | D2 |
|---|---|---|
| M1 | +2,6 (p 0,06) | +5,2 (p 0,09) |
| M3 | +4,9** | −11,7 (p 0,008) |
| M4 | +3,2 (p 0,51) | −5,0 (p 0,48) |

A amostra tem 288 mil itens com D2, dos quais 34 mil sigilosos. O código de serviço (CATSER) é muito menos homogêneo
que o CATMAT, então o benchmark por produto é ruidoso. O −11,7 de M3 muda de sinal em relação a M1 e não sobrevive a
M4. **Exploratório.**

## 7. Mecanismo pelos PDFs (K): Aberto-Fechado

### Cobertura

A fonte são os campos do parser em `extracao_parser`, só itens com `status_extracao = OK`. Dos 1.299.481 itens AF
com preço, 973.403 têm PDF lido e associado, sendo 199.322 sigilosos. É a maior parte do Aberto-Fechado, mas fica
restrita a esse modo.

### Resultados

| Desfecho | M1 | M3 | M4 |
|---|---|---|---|
| ln nº de fornecedores (média S0 = 1,88, ≈ 6,5 fornecedores) | **+0,19*** | **+0,20*** | +0,09 (p 0,09) |
| Ganho da etapa fechada sobre a aberta (lp; S0 = 27,2) | −0,5 | −0,7 | −0,2 |
| A etapa fechada melhora o lance (p.p.; S0 = 83,6%) | −2,2*** | −2,6** | +0,4 |
| Desconto do melhor lance aberto sobre o estimado (lp) | +6,3** | +6,5** | +4,9 (p 0,15) |

### Mediação (D2, M3, mesma amostra AF ligada)

| Especificação | Efeito do sigilo em D2 |
|---|---|
| Sem controlar o nº de fornecedores | −2,8 lp (p 0,08) |
| Controlando ln fornecedores | −0,6 lp (p 0,74) |

### Leitura

- **O sigilo está associado a cerca de 20% mais fornecedores no item** em M1 e M3. Dentro de UASG × produto (M4), a
  diferença cai para cerca de 9%. Isso é coerente com os menos desertos.
- **O ganho da etapa fechada não muda.** Com sigilo, a etapa fechada melhora o lance um pouco menos vezes (−2,6 p.p.
  em M3), mas não em M4.
- **O desconto do lance aberto sobre o estimado repete o padrão de D1:** é inflado pelo estimado mais alto.
- **Mediação.** Na amostra AF ligada, o preço relativo com sigilo é ~2,8 lp menor (marginal), e essa diferença
  praticamente desaparece ao controlar o número de fornecedores. O pequeno ganho de preço que existe passaria pela
  maior participação.
- **Cautela com a mediação:** o número de fornecedores é pós-tratamento, então a decomposição é descritiva e não uma
  mediação causal identificada.

## 8. Conclusão

- **Não há evidência de que o orçamento sigiloso reduza ou aumente o preço final pago**, comparado ao que outros
  órgãos pagam pelo mesmo produto no mesmo ano.
  - O resultado é consistente entre sete abordagens, com intervalos que excluem efeitos maiores que cerca de 2 lp.
  - Há sinais marginais de reduções de 1 a 2,6 lp em subamostras: compras mistas, mercados com muitos órgãos e cota
    exclusiva. Não passam por correção múltipla.
- **O "desconto sobre o estimado" maior nos sigilosos é artefato do estimado mais alto** e não deve ser usado como
  medida de eficiência do sigilo.
- **O sigilo muda o desfecho do processo:** mais itens fracassados, menos desertos e mais homologações acima do
  estimado.
  - É o resultado mais robusto: M3, M4, M5, IV e CEM.
  - Interpretação econômica: o teto oculto atrai participantes (cerca de 20% mais fornecedores no Aberto-Fechado,
    pelos PDFs), mas eles não conseguem calibrar as propostas ao valor de referência. O resultado é mais propostas
    inaceitáveis e repetição do processo, um custo administrativo que não aparece no preço.
  - O pequeno efeito de preço que aparece em algumas subamostras é explicado pela maior participação.
- **Limites:**
  - a escolha do sigilo não é aleatória;
  - a variação identificadora em M4 está concentrada em poucos órgãos;
  - o estudo de eventos não valida as tendências paralelas.

  As conclusões são de associação condicional muito controlada, com a interpretação causal valendo sob
  ignorabilidade dentro de UASG × produto.

## 9. Arquivos

- **Protocolo:** `protocolo.md`.
- **Scripts:** `extrair.py`, `extrair_parser.py`, `preparar.py`, `estimar.py` e o pacote `sig/`, que contém o
  benchmark leave-out, a inferência e os modelos.
- **Teste sintético:** `testes/sintetico.py`.
- **Tabelas:** `resultados/<bloco>_*.csv`.
- **Funil:** `resultados/funil.csv`.
- **Intermediários (não versionados):** `D:/efeito_sigilo_trabalho/`.
