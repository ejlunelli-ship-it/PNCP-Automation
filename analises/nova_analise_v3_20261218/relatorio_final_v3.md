# Relatório final — Análise econométrica V3 (auditoria em R)

**Pergunta:** o modo de disputa Aberto-Fechado (AF) muda o preço homologado em relação ao Aberto (A)?
**Base:** `D:\pncp_v3.db`, aberto só para leitura (`mode=ro&immutable=1`, `query_only`).
**Execução:** tudo em R 4.6.2 via Rscript, com semente 20261218. O protocolo foi escrito antes dos resultados
(`protocolo_v3.md`); toda mudança posterior está em `desvios_v3.md`.
**Premissa:** nenhuma mudança institucional explica as trocas de modo. Isso não equivale a dizer que as trocas são
aleatórias.

Convenções:
- Efeitos em **lp** (100 × diferença de log, aproximadamente %). **Negativo = AF mais barato.**
- "Significativo" quer dizer p < 0,05, com o IC95 sem o zero.
- "Não significativo" **não** quer dizer efeito zero.
- Cada número aponta para o arquivo de onde vem, em `resultados/`.

---

## 1. Resumo executivo

1. **Efeito causal (C1, trocas de modo dentro da mesma UASG).**
   - τ = **−2,43 lp**, IC95 [−6,30; 1,44] (função de influência), p = 0,22. **Não significativo.**
   - Seis formas de calcular o erro padrão dão p entre 0,16 e 0,24. Nenhuma é significativa.
   - A calibração com efeito verdadeiro zero rejeita perto de 5%, ou seja, os testes têm o tamanho certo.
   - Fonte: `06_inferencia/1_inferencias_lado_a_lado.csv` e `4_calibracao_resumo.csv`.
2. **Sensibilidade do C1 ao índice de preço.**
   - Em 20 variações, todas as estimativas são negativas, entre −1,6 e −9,1 lp.
   - Só duas são significativas: o corte mais rígido de extremos (−3,94, p 0,005) e a composição fixa de produtos (−9,13,
     p 0,005, com só 48 dos 158 eventos).
   - Fonte: `04_mensuracao/3_C1_indices_alternativos.csv`.
3. **Associação entre unidades (A2/A5).** Comparando unidades que usam AF com as que usam A, o AF aparece 4,5 a 8 lp
   mais barato, e isso é significativo.
   - Os placebos mostram que os erros padrão usuais desses painéis são otimistas: testes de 5% rejeitam 13% a 17% das
     vezes.
   - Mesmo assim, **A5 continua significativa** (nenhuma das 1.000 réplicas placebo chega ao t observado, p < 0,001).
   - **A2 fica no limite** (p diagnóstico 0,017 pelo t; 0,025 a 0,070 pelo β).
   - Isso é associação, não efeito causal.
4. **A associação depende da amostra.**
   - Comparando dentro da mesma UASG × produto, na cesta inteira, cai para −3,39 lp (p 0,42), **não significativo**.
   - Nos itens sem descrição em PDF, é −0,98 (p 0,80), também **não significativo**.
   - Ter descrição em PDF é mais comum no AF (+5,0 p.p., p 0,002). Há seleção.
5. **Observabilidade do preço.** A troca de modo não muda a chance de o preço ser observado. Os oito desfechos têm
   p ≥ 0,05, todos **não significativos** (`05_selecao`).
6. **Mecanismos (participação).** Nenhum desfecho é significativo depois da correção de Holm (`09_mecanismos`).
7. **Tendências pré-troca.**
   - Não há pré-tendência detectada (F1 +0,25, p 0,94).
   - O teste tem pouco poder (efeito mínimo detectável de 10,4 lp), e os intervalos do HonestDiD são largos.
8. **Materiais (pedido do usuário).**
   - O uso do AF depende quase só do comprador: a UASG explica 84,8% da variação; a classe de material, 1,7%.
   - O material tem efeito estatisticamente detectável, mas desprezível (`11_materiais_af`).

**Conclusão proporcional:**
- Os dados mostram associação negativa entre AF e preço entre unidades, mas ela é sensível à amostra.
- O desenho com trocas dentro da mesma unidade não rejeita efeito nulo nem efeitos negativos de até cerca de 6 lp.
- **Não há evidência causal de que o AF reduza o preço.**
- **Também não há evidência de que o efeito seja zero:** com margem de ±5 lp, o teste de equivalência (TOST) não é
  rejeitado.

---

## 2. Dados e fluxo (M1)

- **Preflight.** O banco tem 123.445.673.984 bytes, igual ao da V1. Os 12 insumos existem e as 8 checagens de chave e
  unidade passaram (`00_preflight/`). Os 25 testes unitários passaram (`00t_testes_unitarios`).
- **Reprodução da V2.** Os 61 itens conciliados reproduzem a V2 (`01_reproducao/conciliacao.csv`). Entre eles:
  - C1 −2,432 com 158 eventos;
  - BJS −2,66;
  - A2 −4,527;
  - A5 −6,528;
  - as seis linhas do P4;
  - as primeiras 25 réplicas de cada desenho P2.
- **Fluxo.** O fluxo compra → item → homologado → preço → índice só diminui, em todos os modos e anos
  (`02_fluxo_auditoria/1_conferencia_fluxo_monotonico.csv`, 17 de 17 TRUE).
- **Achado de auditoria.**
  - `numero_grupo` nunca passa de zero na base, então o filtro de lote que existe nos scripts não exclui nada.
  - Havia um rótulo errado na etapa "base de preço" do script 02 da V3, que foi corrigido (`desvios_v3.md`).
- **Extremos.**
  - Há 57.980 itens com índice extremo nas janelas do C1, em 17.856 compras. Eles tocam os 158 eventos, e 132 deles têm a
    tratada afetada.
  - Sem o corte de extremos, o C1 vai a −4,41 lp, IC95 [−12,36; 3,54], p 0,28. **Não significativo**, e o erro padrão
    dobra (`02_fluxo_auditoria/4_C1_com_sem_corte_extremos.csv`).

## 3. Estimando e especificação primária (C1)

**Definição de τ.** τ = Σ ω_k s_k (Δ_t − m̄_k).
- **Termos:**
  - s = +1 para A→AF e −1 para AF→A;
  - Δ_t é a mudança na média do índice e da tratada, 6 meses antes contra 6 depois;
  - m̄_k é a mudança média dos controles limpos da mesma esfera.
- **Índice e:** 100 × (ln P − média de ln P das outras UASGs no mesmo produto × trimestre).
- **Inferência:**
  - função de influência com clusters pelos CNPJs das tratadas e dos controles;
  - bootstrap conjunto de CNPJs, com B = 4999.
- **Eventos:** 158 no total, sendo 77 A→AF e 81 AF→A, de 87 CNPJs.

| Estimativa | τ (lp) | IC95 | p | Significativo? | Fonte |
|---|---|---|---|---|---|
| τ_AF (todos) | −2,43 | [−6,30; 1,44] | 0,218 | Não | `06_inferencia/1_inferencias_lado_a_lado.csv` |
| τ_in (A→AF, 77) | −1,57 | [−6,84; 3,70] | 0,560 | Não | idem |
| τ_out (AF→A, 81) | −3,17 | [−9,25; 2,92] | 0,307 | Não | idem |
| BJS (imputação) | −2,66 | [−6,53; 1,19] | 0,23 | Não | `01_reproducao/b_BJS_reestimado.csv` |

## 4. Inferência e dependência (M5)

**Erro padrão do τ_AF por método:**

| Método | EP | p | Significativo? |
|---|---|---|---|
| CR1 (CNPJ da tratada) | 1,90 | 0,203 | Não |
| Função de influência | 1,97 | 0,218 | Não |
| Bootstrap conjunto | 2,10 | 0,228 | Não |
| Influência por UASG | 2,08 | 0,241 | Não |
| CR1 por mês (27 meses) | 1,77 | 0,180 | Não |
| Duplo CNPJ × mês | 1,70 | 0,165 | Não |

Fonte: `06_inferencia/1_inferencias_lado_a_lado.csv`.

**Leave-one-out** (`06_inferencia/2_leave_one_out_resumo.json`):
- Tirando um CNPJ por vez, τ fica entre −3,05 e −1,95.
- Tirando um evento por vez, fica entre −2,82 e −1,73.
- Sem os 5 maiores CNPJs, dá −3,11. Nenhum CNPJ isolado sustenta o resultado.
- O maior CNPJ pesa 9,5% e os cinco maiores, 34,6% (`3_concentracao_dependencia.json`).

**Calibração** (500 conjuntos de eventos fictícios com efeito zero, `4_calibracao_resumo.csv`):
- A rejeição a 5% fica entre 4,6% e 5,4% em todos os métodos; o bootstrap rejeita 3,0%.
- A cobertura é de 96%. **Os testes do C1 têm o tamanho correto.**

Figuras: `figuras/m5_leave_one_cnpj_out.png`, `m5_leave_one_evento_out.png`, `m5_pesos_eventos.png`.

## 5. Mensuração e contaminação da referência (M3)

Fonte: `04_mensuracao/3_C1_indices_alternativos.csv`, com a amostra da V2 e o IC da função de influência.

| Índice | τ | IC95 | p | Significativo? |
|---|---|---|---|---|
| e da V2 | −2,43 | [−6,30; 1,44] | 0,218 | Não |
| Referência produto × mês | −3,54 | [−7,85; 0,77] | 0,107 | Não |
| Referência sem o próprio CNPJ | −1,60 | [−5,72; 2,52] | 0,445 | Não |
| Mediana das UASGs | −1,93 | [−5,87; 2,02] | 0,338 | Não |
| Referência sem UASGs com evento | −3,14 | [−6,92; 0,63] | 0,102 | Não |
| Referência fixada no semestre pré | −1,88 | [−5,34; 1,57] | 0,285 | Não |
| Sem corte de extremos | −4,41 | [−12,36; 3,54] | 0,277 | Não |
| Truncado ±300 | −4,47 | [−10,74; 1,80] | 0,162 | Não |
| Winsorizado p1/p99 | −4,41 | [−10,99; 2,17] | 0,189 | Não |
| Corte \|e\| ≤ 100 ln 5 | −3,94 | [−6,69; −1,19] | 0,005 | **Sim** |
| Composição fixa (48 eventos) | −9,13 | [−15,46; −2,80] | 0,005 | **Sim** |

**Contaminação** (`4_contaminacao_resumo.csv`):
- Na mediana, 10,7% da referência dos eventos vem de UASGs que também trocaram de modo, contra 10,1% nos controles.
- O próprio CNPJ pesa 0,5% na mediana, mas chega a 52% num caso.
- Tirar essas fontes da referência não muda a conclusão.

**Leitura:**
- O sinal é estável, e a significância depende de como se tratam os extremos e de qual amostra se usa.
- Com 20 variações, duas significativas são compatíveis com acaso.
- A composição fixa usa uma subamostra selecionada.

## 6. Amostra, produto e seleção da descrição (M2)

Fonte: `03_amostra_fixa/2_grade_amostra_produto_efeitos_fixos.csv` (desfecho 100 ln P, CR1 por CNPJ).

| Amostra | Efeitos fixos | β | IC95 | p | Significativo? |
|---|---|---|---|---|---|
| Cesta inteira | UASG + produto×trimestre | −5,59 | [−9,58; −1,61] | 0,006 | Sim |
| Cesta inteira | UASG×produto + produto×trimestre | −3,39 | [−11,72; 4,93] | 0,424 | **Não** |
| Com descrição PDF | UASG + produto×trimestre | −7,09 | [−10,34; −3,84] | <0,001 | Sim |
| Com descrição PDF | UASG×produto + produto×trimestre | −6,49 | [−12,13; −0,85] | 0,024 | Sim |
| **Fixa** (622.491 itens) | UASG + produto×trimestre | −6,99 | [−11,24; −2,74] | 0,001 | Sim |
| **Fixa** (622.491 itens) | UASG×produto + produto×trimestre | −6,67 | [−10,65; −2,70] | 0,001 | Sim |
| Cesta, A5 (índice e) | UASG + produto×trimestre | −6,53 | [−8,71; −4,34] | <0,001 | Sim |

**Seleção da descrição** (`3_selecao_descricao_regressoes.csv`, `3_associacao_com_sem_descricao.csv`):
- Compras AF têm descrição em PDF com mais frequência.
  - Com controles pré-tratamento: +4,98 p.p., p 0,002.
  - Com efeito fixo de UASG: +3,95 p.p., p 0,004.
  - **Os dois são significativos.**
- Nos itens sem descrição, a associação é −0,98, IC95 [−8,62; 6,66], p 0,80, **não significativa**.
- A diferença entre com e sem descrição é −4,14, p 0,026, **significativa**.

## 7. Seleção e observabilidade (M4)

Mesmo desenho do C1, com a observabilidade do preço como desfecho (`05_selecao/2_efeito_troca_observabilidade.csv`).
O efeito está em p.p.

| Desfecho | Efeito | IC95 | p | Significativo? |
|---|---|---|---|---|
| % decidido | −1,56 | [−3,57; 0,45] | 0,128 | Não |
| % homologado | −0,20 | [−3,15; 2,76] | 0,897 | Não |
| % com P > 0 | −0,06 | [−3,02; 2,90] | 0,968 | Não |
| % com produto | −0,31 | [−3,46; 2,83] | 0,845 | Não |
| % com índice | −1,14 | [−3,98; 1,70] | 0,431 | Não |
| % fracassado | −0,67 | [−2,52; 1,17] | 0,473 | Não |
| % deserto | −0,69 | [−1,40; 0,01] | 0,054 (Holm 0,43) | Não |
| Compra com índice | −1,60 | [−5,49; 2,30] | 0,421 | Não |

- IPW e limites de Lee não foram estimados, porque não há seleção diferencial detectada nem variável de exclusão
  defensável (`05_selecao/3_decisoes_selecao.json`).

## 8. Placebos dos painéis A2/A5 (M6)

1.000 réplicas por painel e desenho (`07_placebos/`).

**Taxa de rejeição a 5% sob o nulo** (`2_tamanho_por_metodo.csv`):

| Painel | Desenho | CR1 CNPJ | Escores (wcr) | Duplo | DP real ÷ EP |
|---|---|---|---|---|---|
| A2 | D1 | 17,3% | 9,2% | 16,3% | 1,52 |
| A2 | D2 | 15,0% | 12,3% | 14,0% | 1,33 |
| A5 | D1 | 14,8% | 12,5% | 13,2% | 1,37 |
| A5 | D2 | 14,3% | 12,4% | 13,6% | 1,30 |

**Posição do resultado observado** (`3_calibracao_estatistica_observada.csv`). É um diagnóstico, não um teste formal:
- **A2:** t = 3,65. 16 de 1.000 réplicas passam, o que dá p 0,017. Pelo |β|, p é 0,070 (D1) e 0,025 (D2).
- **A5:** t = 5,86. Nenhuma réplica passa, então p < 0,001 nos dois desenhos.

**Cluster duplo CNPJ × célula produto-trimestre** (`0_observado_cluster_duplo.csv`):
- A2: EP 1,12, p < 0,001.
- A5: EP 1,09, p < 0,001.
- A correlação entre CNPJs na mesma célula é negativa, então o cluster duplo não aumenta o EP.

**Leitura:**
- Os EP usuais desses painéis são 30% a 50% pequenos demais.
- A5 resiste à correção. A2 fica no limite.
- Figura: `figuras/m6_placebos_t.png`.

## 9. Tendências, HonestDiD e estimadores (M7)

**Perfil em amostra constante, W = 6, 84 eventos** (`08_tendencias/1_perfis_amostra_constante_bandas.csv`):

| Trimestre | Efeito | IC95 | Banda simultânea | Significativo? |
|---|---|---|---|---|
| ℓ = −2 | +0,21 | [−7,65; 8,06] | [−9,41; 9,82] | Não |
| ℓ = 0 | −2,97 | [−10,62; 4,67] | — | Não |
| ℓ = 1 | −3,38 | [−10,51; 3,74] | — | Não |

- Com W = 12, só 5 eventos têm o perfil completo, o que não é informativo.

**Diagnósticos** (`3_falsificacoes_diagnosticos.csv`):

| Teste | Estimativa | IC95 | p | Significativo? | Efeito mínimo detectável | TOST ±5 |
|---|---|---|---|---|---|---|
| F1 pré-tendência | +0,25 | [−6,44; 8,11] | 0,94 | Não | 10,4 | p 0,10 (não rejeita) |
| F3 índice do estimado | +5,52 | [−3,87; 18,80] | 0,32 | Não | 16,3 | — |
| F4 placebo −12 meses | −0,57 | [−10,06; 11,74] | 0,90 | Não | 15,1 | — |

**HonestDiD** (alvo −3,18, `2_honestdid_amostra_constante.csv`):

| Restrição | IC95 |
|---|---|
| Original | [−9,6; 3,2] |
| Magnitude relativa M̄ = 0,5 | [−11,8; 5,6] |
| M̄ = 1 | [−15,9; 10,3] |
| M̄ = 2 | [−25,3; 20,1] |
| Suavidade M = 0 | [−18,4; 12,7] |

Todos os intervalos incluem zero.

**Estimadores** (`4_comparacao_estimadores.csv`). Os estimandos e as populações diferem, então concordar não prova
paralelismo:

| Estimador | Estimativa | IC95 |
|---|---|---|
| C1 | −2,43 | [−6,54; 2,05] |
| BJS | −2,66 | [−6,53; 1,19] |
| SDID W6 | −4,68 | [−10,47; 1,12] |
| dCDH, cesta da V1 | −6,03 | [−9,93; −1,79] |
| Callaway–Sant'Anna | +0,18 | [−6,10; 6,47] |

- O dCDH teve placebo pré-tendência de +8,1 (p 0,02) na V1.

Figura: `figuras/m7_perfis_bandas.png`.

## 10. Mecanismos (M8)

Fonte: `09_mecanismos/1_composicao_desfechos.csv`; Holm aplicado sobre 5 desfechos.

| Desfecho | Efeito do AF | IC95 | p | p Holm | Significativo? |
|---|---|---|---|---|---|
| ln licitantes por item | +2,34 | [−4,30; 8,98] | 0,49 | 0,51 | Não |
| % licitantes incumbentes | −1,86 | [−4,03; 0,31] | 0,093 | 0,37 | Não |
| % vencedores incumbentes | −0,64 | [−1,51; 0,23] | 0,147 | 0,44 | Não |
| Δ HHI das vitórias | −77 | [−209; 55] | 0,25 | 0,51 | Não |
| Jaccard dos licitantes | +0,023 | [0,003; 0,043] | 0,025 | 0,13 | Não após Holm |

**Sinais do D3** (`09_mecanismos/2_D3_sinais_verificados.csv`):
- Mais licitantes estão associados a queda proporcional maior (−5,07, p < 10⁻⁸⁰).
- Sigilo está associado a queda menor (+3,11, p < 10⁻⁷).
- Ambos são associações dentro do PDF, não efeitos do modo.

**Os R$ 11 bi da V1** são uma extrapolação contábil, não uma estimativa causal
(`09_mecanismos/3_distincoes_de_leitura.json`).

## 11. Materiais com mais AF (pedido do usuário)

Fonte: `11_materiais_af/`. Unidade: compra × classe de material, com 174.529 compras e 37,6% AF
(`0_geral.csv`).

**Classes com mais AF** (`1_por_classe.csv`, 316 elegíveis com ≥ 200 compras e ≥ 20 UASGs):

| Classe | % AF | IC95 |
|---|---|---|
| Alvo de tiro | 56,0 | [43,9; 68,1] |
| Bússola de navegação | 55,8 | [42,0; 69,6] |
| Carvão vegetal | 53,7 | [47,5; 60,0] |
| Coletor de óleo | 50,5 | [38,1; 62,9] |
| Moto-esmeril | 50,4 | [39,9; 60,9] |

- O topo é dominado por ferramentas, solda e peças de manutenção.
- O menor uso está em cueca (13,8%), chinelo (19,3%), queijo (25,7%), condimento (26,4%) e óleo vegetal (26,5%).
- **Depois de Holm,** só o carvão vegetal difere da média geral. Nenhuma classe difere dentro da mesma UASG.

**Teste conjunto** (`2_testes_conjuntos.json`):
- As classes diferem entre si: F = 7,24, p < 10⁻¹⁹⁰.
- Dentro da UASG, também: F = 4,08, p < 10⁻⁸⁰.
- Os dois são significativos, mas o R² da classe é 0,8%, contra 85,6% da UASG.

**H1 (material) × H2 (comprador)** (`4_H1_material_vs_H2_comprador.json`, `4_permutacoes.csv`, 200 permutações): 160.616
compras, 134 classes, 4.709 UASGs, 2.603 CNPJs.

| Modelo | R² ajustado |
|---|---|
| Só classe | 1,7% |
| Só CNPJ | 54,2% |
| Só UASG | 84,8% |
| UASG + classe | 84,8% |

- **H1** (classe além da UASG):
  - ganho de 0,0095 p.p.;
  - permutação p = 0,005, o mínimo possível; Wald F = 1,82, p = 8×10⁻⁸.
  - **Significativo, mas desprezível.**
- **H2** (UASG além da classe): ganho de 83 p.p. (52 p.p. para o CNPJ), p = 0,005. **Significativo e grande.**
- **Polarização:**
  - 59% das UASGs usam AF em menos de 10% das compras, e 27% em mais de 90%.
  - Todas as classes ficam entre 10% e 90%.
- **Leitura:**
  - O modo é uma escolha do comprador, não do material. É uma descrição, não uma causa.
  - Isso reforça que comparações entre unidades (A2/A5) carregam características do comprador.

Figura: `figuras/m9_classes_maior_uso_af.png`.

## 12. Resultados divergentes e limites de identificação

**Divergências:**
- A associação entre unidades é significativa, enquanto o desenho dentro da unidade não é.
- Os dois apontam na mesma direção (AF mais barato), mas em magnitudes diferentes: cerca de 6 a 8 lp contra 2 a 4 lp.
- A diferença pode vir de seleção de compradores: o modo é quase um traço da UASG.
- Também pode vir da seleção da descrição e de efeitos heterogêneos. Os dados não separam essas explicações.

**Limites:**
- As pré-tendências são testadas com pouco poder.
- O HonestDiD perde informação já com M̄ = 0,5.
- O W = 12 não tem eventos suficientes.
- A premissa de que as trocas não respondem a choques de preço não é testável diretamente.

## 13. Conclusão

- O AF está **associado** a preços 4 a 8 lp menores entre unidades.
  - A5 resiste à correção dos placebos; A2 fica no limite.
  - A associação some dentro de UASG × produto na cesta inteira e nos itens sem descrição.
- O efeito **causal** das trocas de modo é estimado em −2,43 lp, IC95 [−6,30; 1,44], p = 0,22.
  - É **não significativo**, com inferência calibrada.
  - O sinal é estável em todos os índices, e a significância só aparece em duas variações.
- A evidência não autoriza afirmar que o AF reduz preços, nem que o efeito é zero.
