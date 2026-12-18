**Testes de médias de preços por modo de disputa — 17/11/2026**

Resultados, protocolos, código executado e validações dos testes de Aberto versus Aberto-Fechado. As bases individuais, o SQLite e as matrizes volumosas do bootstrap permanecem fora do Git. Os scripts preservam a estrutura de execução do workspace, documentada abaixo.

| Análise | Relatório | Planilha | Protocolo |
|---|---|---|---|
| Comparação por produto/mês/UF | [Mensal](testes_medias_20261117/relatorio_completo.md) | [Excel mensal](testes_medias_20261117/resultados_completos.xlsx) | [Protocolo mensal](testes_medias_20261117/protocolo.md) |
| Separação por sigilo e comparação por produto/ano/UF | [Anual por sigilo](testes_medias_sigilo_anual_20261117/relatorio_completo.md) | [Excel anual](testes_medias_sigilo_anual_20261117/resultados_completos.xlsx) | [Protocolo anual](testes_medias_sigilo_anual_20261117/protocolo.md) |

São 15 especificações mensais e 30 anuais. A inferência principal usa CNPJ e CATMAT como agrupamentos e correção Holm. O bootstrap por órgão é complementar, com perdas de suporte documentadas. Os resultados são associativos; a referência é de compras públicas e não um preço externo certificado de mercado. Os índices em nível têm observações extremamente influentes, auditadas e mantidas.

Na análise anual principal, o grupo não sigiloso apresenta preço geométrico aproximadamente 8,72% menor e desconto 3,29 p.p. maior em AF, ambos com p Holm de 0,0158. A diferença de preço perde significância no bootstrap (p Holm=0,370); desconto permanece significativo (0,018). No grupo sigiloso, os testes principais são inconclusivos. Isso não é um teste formal de diferença de efeitos entre os grupos.

Os arquivos `registro_*.json` e `validacao_*.json` preservam a proveniência da execução original. Os caminhos absolutos nesses registros são históricos. `manifesto.json` permite conferir a integridade dos arquivos versionados, inclusive resultados/planilhas. O código de extração e o gerador de Excel de apoio estão em `painel_efeitos_fixos_20261116`; não são novos resultados de painel.

**Reprodução.** A estrutura esperada é uma pasta de trabalho contendo `PNCP-Automation/` e `analise/` como pastas irmãs. O SQLite deve estar em `PNCP-Automation/dados/pncp.db` e corresponde ao snapshot de 10/11/2026. Use Python com NumPy, pandas e SciPy (versões usadas em `ambiente_execucao.json`).

Na raiz do repositório:

```powershell
python analises/reproduzir.py --verificar
python analises/reproduzir.py --executar
```

`--verificar` confere manifesto e dependências, e confere o banco quando estiver disponível, sem rodar os testes. `--executar` exige o banco, copia somente scripts/protocolos para `../analise/`, recusando sobrescrever fontes diferentes, reconstrói a extração mensal e executa as duas análises e suas validações. Gera dados e relatórios fora da árvore versionada; a execução completa demanda vários minutos e espaço para os arquivos locais. Não modifica o SQLite. Resultados locais já existentes nessas pastas são reestimados quando `--executar` é solicitado.

Para repetir somente a análise anual com as bases mensais preservadas e verificadas por hash, use `--executar --somente-anual`. Os resultados detalhados, incluindo amostra por modo, médias, ICs, erros-padrão, estatísticas, significância e todas as sensibilidades, estão nas planilhas e nos CSVs versionados.

**Etapa aberta × etapa fechada nos PDFs Aberto-Fechado — 18/11/2026**

[`etapas_pdf_af_20261118/`](etapas_pdf_af_20261118/relatorio.md): desconto por etapa dentro do Aberto-Fechado, lido dos termos de homologação de 2026-02, 03, 04 e 08 (166.596 itens de Menor Preço, parser 1.7.1/1.7.2). Relatório em [`relatorio.md`](etapas_pdf_af_20261118/relatorio.md); números em `resultados.json`, `regressao_etapas.json` e `decomposicao_marcas.json`; tabelas nos `.xlsx`.

| Script | O que faz | Saídas |
|---|---|---|
| `analisar.py` | Descritivas, testes pareados, economia em R$, heterogeneidade, estratos | `resultados.json`, `tabelas.xlsx`, `por_item.csv.gz` |
| `ligar_pncp.py` | Material/serviço e orçamento sigiloso do `pncp.db` (só leitura) | `ligacao_pncp.csv.gz`, `ligacao_pncp_meta.json` |
| `testes_grupos.py` | Diferenças de médias entre grupos, ajustadas pelo nº de licitantes | `testes_grupos.{csv,xlsx}`, `estatisticas_grupos.csv` |
| `regressao_etapas.py` | Regressão empilhada (FE de item) com interações e 13 sensibilidades | `regressao_etapas.{json,xlsx}` |
| `decomposicao_marcas.py` | Decomposição aberta + fechada + pós-disputa; marcas dos casos com fechado acima do aberto | `decomposicao_marcas.{json,xlsx}`, `marcas_por_item.csv.gz` |
| `fevereiro_campos_novos.py` | 2026-02 com os campos do parser 1.8.0: marcas do parser e sensibilidade "só fornecedores válidos" | `fevereiro_campos_novos.{json,xlsx}` |

Os `.csv.gz` (dados por item) ficam fora do Git. Para reexecutar, copie a pasta para `../analise/etapas_pdf_af_20261118/` (irmã de `PNCP-Automation/`) e rode, nesta ordem, `ligar_pncp.py`, `analisar.py`, `testes_grupos.py`, `regressao_etapas.py` e `decomposicao_marcas.py` com o Python do `.venv` (precisa de `openpyxl`). Exige `PNCP-Automation/dados/extracao/aberto-fechado_2026-08.db` e `dados/pncp.db` na raiz do workspace. Resultados descritivos da dinâmica dentro do Aberto-Fechado, não efeito causal do modo de disputa.

**Desfecho dos itens e compras por modo de disputa — 21/11/2026**

[`desfecho_modos_20261121/`](desfecho_modos_20261121/relatorio.md): fracassados, desertos e não homologados (item) e compras sem item ou com todos os itens homologados, Aberto × Aberto-Fechado × Fechado-Aberto, no Compras.gov.br de 2023-01 a 2026-06 (5,08 milhões de itens decididos, 263 mil compras). Modelo linear de probabilidade em quatro especificações (bruta; mês × material/serviço com controles; + UASG, a principal; UASG × CATMAT × ano), erro-padrão agrupado por CNPJ e CATMAT, Holm sobre os 10 testes principais. Protocolo em [`protocolo.md`](desfecho_modos_20261121/protocolo.md).

Na família principal, só um teste é significativo: compras Fechado-Aberto têm 5,2 p.p. menos chance de homologar todos os itens decididos (IC95 −8,0 a −2,5; p Holm = 0,002). Nenhuma diferença Aberto-Fechado × Aberto é significativa; a diferença bruta vem da composição de órgãos. Para reexecutar: `python analises/desfecho_modos_20261121/testes_desfecho.py` (~50 min; a extração fica em `dados/analise_desfecho/`, fora do git). Saídas: `resultados.csv`, `descritivas_itens.csv`, `descritivas_compras.csv`.

**Uso dos modos Aberto-Fechado e Fechado-Aberto: tendência e associações — 21/11/2026**

[`uso_modos_20261121/`](uso_modos_20261121/relatorio.md): parcela das compras em Aberto-Fechado e Fechado-Aberto no Pregão Eletrônico, nov/2022 a out/2026, todas as plataformas (1,07 milhão de compras, 35 mil unidades). Tendência bruta e dentro da unidade (principal; Holm sobre 4 testes), por semestre e com decomposição entrada/saída; perfil por esfera, região, plataforma e características da compra; R² de unidade, órgão, categoria, item de catálogo e plataforma; efeitos de 148 categorias CATMAT/CATSER dentro da unidade; concentração nas unidades. Protocolo em [`protocolo.md`](uso_modos_20261121/protocolo.md).

Uso estável: o Aberto-Fechado fica em ~37% (Compras.gov.br) e ~21% (outras plataformas), sem tendência significativa depois de Holm; o Fechado-Aberto cai no Compras.gov.br (−0,25 p.p./ano dentro da unidade; p Holm 0,02) e sobe nas outras plataformas por causa da Agili Software em Mato Grosso (93–98% FA). A unidade explica 82–84% da escolha do Aberto-Fechado; a categoria do objeto, 2%, e quase nada além da unidade. Para reexecutar: `extracao.py` e depois `uso_modos.py` por partes (ver o relatório; a extração fica em `dados/analise_uso_modos/`, fora do git).

**Desconto por etapa nos PDFs: base completa, Aberto-Fechado e Fechado-Aberto — 22/11/2026**

[`etapas_completo_20261122/`](etapas_completo_20261122/relatorio.md) refaz todas as análises por etapa na base completa
`aberto-fechado_parser-1.9.1.db`:

- **Aberto-Fechado:** 43 meses (2023-04 a 2026-10), 1,34 milhão de itens, 73 mil compras.
- **Fechado-Aberto:** 20 mil itens, 1.149 compras.

O relatório traz:

- as duas medidas principais (todos os fornecedores; só válidos);
- a decomposição do desconto final, marcas e sensibilidades;
- a economia em R$;
- a série por ano e por mês;
- a heterogeneidade;
- os testes de médias por grupo;
- a regressão com efeito fixo de item e 13 sensibilidades;
- a comparação AF × FA, nova.

Resultado de referência: no AF, a etapa fechada acrescenta 15,4 p.p. (todos) ou 14,1 p.p. (válidos) ao desconto da aberta,
que é de 19,4%, com desconto final de 34,3%. É estável de 2023 a 2026. No FA, a etapa aberta acrescenta 9,9 p.p. Nas 168
UASGs que usam os dois modos, o desconto final do FA é 4,8 p.p. menor (associação).

Scripts:

- `complementares.py` e `economia.py`, que reutilizam a amostra do `analise_etapas.py`;
- resultados em `resultados/`;
- comandos de reexecução no fim do relatório.

**Compras do Aberto a baixar para controlar licitantes no matching — 23/11/2026**

[`aberto_licitantes_matching_20261123/`](aberto_licitantes_matching_20261123/README.md): `listar.py` reconstrói os itens dos
matchings A × AF (mensal de 13/11; anual com sigilo de 17/11, conferido com o `resultados.json`) e lista as compras do modo
Aberto cujos PDFs faltam para ter o número de licitantes: 45 (mensal), 2.747 (mensal + anual principal) ou 5.859 (com o anual
simples). Também mede quantos itens AF desses estratos já têm licitantes na base de extração.

**Parecer: desenho de inferência causal para o efeito do modo (A × AF) — 23/11/2026**

[`parecer_desenho_causal_20261123/`](parecer_desenho_causal_20261123/parecer.md) revisa todos os estudos do projeto e
recomenda os desenhos. Os diagnósticos são só de leitura (`diagnosticos.py`, `diagnosticos_d.py`, `diagnosticos_e.py`;
números em `diagnosticos.json`):

- como o modo varia dentro da unidade (sequências e mudanças de regime);
- o suporte de pareamentos alternativos;
- a etapa aberta do AF comparada ao Aberto nos mesmos estratos;
- a cobertura de preço por fonte;
- o poder de um estudo de eventos por unidade, calculado com placebos em unidades que não mudam de modo.

**Testes do desenho causal A × AF (pré-registrados) — 23/11/2026**

[`testes_desenho_causal_20261123/`](testes_desenho_causal_20261123/README.md) executa os testes recomendados no parecer.
O pré-registro (`protocolo.md`) foi commitado antes das estimativas. Principal: estudo de eventos na unidade compradora, 152
mudanças de regime, efeito do AF de −1,9 lp, IC95 [−5,7; +1,9], com todos os testes de falsificação aprovados. Inclui:

- imputação BJS, PanelMatch e DiD sintético;
- desfechos placebo e secundários, limites de Lee e heterogeneidade;
- matching de itens descritivo (AIPW, entropia, Γ de Rosenbaum, Cinelli–Hazlett);
- a lista do Aberto a baixar para o desenho intraleilão.

Resultados em `relatorio.md`; reexecução no fim do relatório.

**Robustez do corte de dispersão no estudo de eventos (exploratório) — 23/11/2026**

[`robustez_dispersao_20261123/`](robustez_dispersao_20261123/README.md): 15 testes, todos exploratórios, com protocolo
escrito antes e comando único (`executar_todos.py`):

- amostra comum, pesos fixos e controles idênticos;
- dispersão pré-tratamento, heterogeneidade, composição, ponderação contínua e homogeneidade sem preço;
- influência dos órgãos, sete métodos de inferência, sentidos, dinâmica e placebos;
- cascata até o BJS e preparação da validação.

Resultado: o −3,76 lp depende da dispersão medida no mesmo trimestre. Com dispersão anterior à janela, dá −1,40 lp
(p = 0,50). Tabelas em CSV, gráficos SVG e `relatorio.md`.

**Investigação complementar: BJS × estudo de eventos, dispersão histórica × contemporânea e composição (exploratória) — 23/11/2026**

[`investigacao_bjs_dispersao_composicao_20261123/`](investigacao_bjs_dispersao_composicao_20261123/README.md), com protocolo
prévio e comando único (`investigar.py`):

- **BJS e estudo de eventos com os mesmos insumos:** a troca de estimador não é significativa (A −1,8 lp; G +0,1 lp).
- **Filtros de dispersão na amostra comum:** contemporâneo −4,0 lp, histórico −1,6 lp, diferença −2,5 (p = 0,13). A falta
  de histórico se deve à raridade do produto, não ao modo.
- **Composição:** a parcela de medicamentos cai na adoção do AF e sobe no abandono, no trimestre da troca.

**Composição dos produtos e efeito do AF no preço (exploratório) — 23/11/2026**

[`composicao_precos_medicamentos_20261123/`](composicao_precos_medicamentos_20261123/README.md), com protocolo prévio e comando único (`executar.py`): medicamentos × demais, interação AF × medicamentos, índice de composição fixa e decomposição preço × composição. O efeito está nos demais materiais. A interação não é identificável. Na especificação filtrada, a maior parte da variação vem do preço de produtos comparáveis.

**Sensibilidade HonestDiD do estudo de eventos (exploratório) — 24/11/2026**

[`honestdid_sensibilidade_20261124/`](honestdid_sensibilidade_20261124/README.md), com protocolo prévio e comando único (`executar.py` + `executar.R`, pacote oficial `HonestDiD`): coeficientes por trimestre com matriz de covariância conjunta por órgão, magnitudes relativas e suavidade, direções, janelas, antecipação e influência. Nenhum conjunto robusto exclui zero. O único pré-período é impreciso, e a análise só amplia a incerteza.

**Cesta padronizada de produtos (CATMAT × unidade), sem preços — 24/11/2026**

[`cesta_padronizada_20261124/`](cesta_padronizada_20261124/relatorio.md) constrói e audita uma cesta de produtos frequentes
no Pregão Eletrônico do Compras.gov.br. A seleção usa só frequência, diversidade institucional, recorrência e qualidade
das descrições; nenhuma etapa lê preço ou modo de disputa, o que é garantido por teste estático e por teste metamórfico.
Protocolo em [`protocolo.md`](cesta_padronizada_20261124/protocolo.md).

O universo tem 4,47 milhões de itens de material com CATMAT, em 174.515 compras de 4.756 UASGs, de 2022-11 a 2026-04-17.
Depois dessa data a API deixou de informar o CATMAT (pendência 17 da docs/05). A cesta candidata tem 16.248 produtos
(A 10.424, B 5.824) e cobre 74% das compras do universo; a **cesta validada fica vazia até a revisão humana**. Saídas:

- 100% das variantes de descrição;
- auditoria de qualidade;
- sensibilidade com 1.440 combinações;
- recorrência temporal;
- diagnóstico não seletivo dos modos: 160 UASGs com evento potencial e 93% dos itens com referência interna.

Para reexecutar: `executar.py`, cerca de 1 h. O banco de trabalho fica fora do git, nesta rodada em `D:\cesta_padronizada_trabalho\`.
Os testes rodam com `python -m unittest discover -s testes`, num banco sintético.

**Replicação adaptada de Athey, Levin e Seira (2011), Fase 1 (exploratória) — 24/11/2026**

[`replicacao_athey_levin_seira_20261124/`](replicacao_athey_levin_seira_20261124/README.md), com protocolo prévio e comando único (`executar.py`): logit do modo, suporte comum, OLS, interações, matching pelo escore (eq. 7) e regressão mediana. A associação AF × preço aparece com peso por item (−4 a −6 lp) e some com peso por compra e nas compras com todos os itens homologados. Tudo é descritivo.

**Efeito do modo de disputa na cesta padronizada (exploratório) — 25/11/2026**

[`efeito_modos_cesta_padronizada_20261124/`](efeito_modos_cesta_padronizada_20261124/relatorio.md): estudo A × AF sobre a cesta
padronizada, com protocolo fixado antes da estimação, comando único (`executar.py`), 22 testes e conclusão em
[`conclusao.md`](efeito_modos_cesta_padronizada_20261124/conclusao.md). A cesta validada não tem produtos aprovados, então
**tudo é exploratório** e nada é confirmação causal.

- **Amostra:** 1,31 milhão de itens homologados da cesta candidata, com índice leave-one-UASG-out (A1).
- **Desfecho:** preço relativo ao das outras UASGs, em log-pontos (lp).
- **Associação:** diferença bruta de −5,0 lp; com UASG, produto × trimestre e quantidade (E3), −6,0 lp, IC95 [−8,4; −3,5].
  Dentro de UASG × produto (E7), −2,9 lp, com IC que inclui zero.
- **Estudo de eventos (dCDH, tratamento reversível):** 317 trocas. O agregado dá −4,6 lp, IC95 [−9,2; −0,0], mas os
  placebos falham: no trimestre anterior ao abandono do AF há +21 lp, com p < 0,001.
- **HonestDiD:** nenhum intervalo robusto exclui zero com M̄ ≥ 0,5.
- **Conclusão:** não há identificação causal convincente.

A amostra analítica fica fora do git (`D:\efeito_modos_trabalho\`). Os testes rodam num mundo sintético com efeito conhecido.

**Validação técnica da cesta padronizada — 25/11/2026**

[`validacao_tecnica_cesta_20261125/`](validacao_tecnica_cesta_20261125/relatorio.md) audita 100% das descrições dos produtos
candidatos e prepara a revisão humana. Protocolo em [`protocolo_validacao.md`](validacao_tecnica_cesta_20261125/protocolo_validacao.md);
o comando único é `scripts/executar.py` e há 39 testes. Nenhuma etapa lê preço, modo de disputa ou resultado econométrico.

- **P1 (classe A ∩ cenário rigoroso):** 4.122 produtos, 8.324 descrições, 6.282 variantes normalizadas.
- **Auditoria:** 96,5% sem divergência no texto do catálogo, 143 a examinar e 1 conflito objetivo (desmembrável).
- **Formulários:** prontos para o piloto (100) e para todo o P1.
- **Aprovação:** nenhum produto aprovado; a cesta validada só nasce de decisões humanas documentadas
  (`concluir --exigir-dupla-revisao`).

**Validação técnica automática da cesta P1 (validador 2.0.0) — 25/11/2026**

[`validacao_tecnica_cesta_20261125/saidas/auto_P1_20261125/`](validacao_tecnica_cesta_20261125/saidas/auto_P1_20261125/relatorio.md)
é um modo novo, sem revisores humanos. Método em
[`metodologia_automatica.md`](validacao_tecnica_cesta_20261125/metodologia_automatica.md); comando
`executar.py auto-executar --prioridade P1`.

- **Fontes:** confronta as 6.282 variantes com as características oficiais do CATMAT (API pública de dados abertos)
  e 400 termos de referência e editais do PNCP.
- **Família:** S1 `AUTO_VALIDADO_CATALOGO` 3.065; S2 com ressalva 107; inconclusivos 949; desmembrado 1 (CP1860).
- **Item:** `AUTO_VALIDADO_ITEM` 36 itens em 29 compras.
- **Alcance:** S1 valida o catálogo, não cada contratação.
- **Garantias:** sem preço nem modo de disputa; 78 testes.

**Rodada exploratória A × AF na cesta P1 validada automaticamente (S1) — 25/11/2026**

[`efeito_modos_cesta_auto_S1_20261125/`](efeito_modos_cesta_auto_S1_20261125/relatorio.md) reestima o estudo anterior
sem modificar o código.

- **Amostras:** S1 (3.065 produtos), S1+S2, P1 e a cesta.
- **Protocolo:** congelamento antes de acessar preços; protocolo próprio. **Não é** a execução confirmatória do protocolo
  anterior.
- **Resultados na S1:**
  - E3 −5,1 lp, contra −6,0 na cesta;
  - E7 −2,2 lp, sem significância;
  - dCDH −6,5 lp, IC95 [−14,9; 2,0], Holm 0,40;
  - os placebos pré-troca continuam positivos e significativos (+11,7 lp);
  - o HonestDiD inclui zero.
- **Leitura:** a homogeneidade de catálogo não muda o quadro e não há identificação causal. Conclusão em
  [`conclusao.md`](efeito_modos_cesta_auto_S1_20261125/conclusao.md).

**Risk-set matching + DiD na cesta S1 — 25/11/2026**

[`risk_set_matching_s1_20261125/`](risk_set_matching_s1_20261125/relatorio.md) pareia cada UASG que troca de modo com
UASGs do mesmo trimestre e do mesmo modo de origem, depois estima um DiD com peso igual por evento.

- **Comando:** `python executar.py`, com retomada por hashes.
- **Protocolo:** Fase I (desenho, pares e placebos reservados) congelada antes de qualquer desfecho pós-tratamento.
- **Resultado:** **sem suporte**. Dos 309 eventos inequívocos da janela, restam 4 pareados e 2 estimáveis, todos
  adoções. As estimativas são descritivas.
- **Leitura:** o matching não melhora a identificação. Conclusão em
  [`conclusao.md`](risk_set_matching_s1_20261125/conclusao.md); 40 testes.

**Associação A × AF na cesta S1 com efeitos fixos (M1–M5) — 25/11/2026**

[`associacao_modos_s1_fe_20261125/`](associacao_modos_s1_fe_20261125/relatorio.md) estima a associação em 485 mil
observações compra × produto S1, sem exigir referência A1.

- **M1** (UF × produto × trimestre + CNPJ): −4,65 lp.
- **M2** (+ CNPJ × produto): −4,96.
- **M3** (CNPJ × produto × trimestre): −6,25, com 3,4 órgãos efetivos.
- **M4** (+ UASG): −4,24, com p WCR = 0,19.
- **M5** (UASG × produto × trimestre): +1,5, mas com 301 compras; na mesma amostra, M1 também dá cerca de 0.
- **Inferência:** nenhum resultado é robusto pela regra predefinida (G* < 20).
- **Leitura:** associação condicional, não causal. Conclusão em
  [`conclusao.md`](associacao_modos_s1_fe_20261125/conclusao.md); 22 testes.

**Efeito do orçamento sigiloso × aberto no resultado do pregão — 26/11/2026**

[`efeito_sigilo_20261126/`](efeito_sigilo_20261126/relatorio.md) testa, em 3,9 milhões de itens homologados e 4,6 milhões
decididos do Compras.gov.br (2023–2026, materiais), se o sigilo do orçamento muda o desconto, o preço relativo e o
desfecho do item.

- **Abordagens:** escada de efeitos fixos (M1–M5), WCR, CEM, IPW/DR, Oster, IV *leave-out* e estudo de eventos.
- **Preço relativo (D2):** nulo; M3 −0,1 lp [−2,1; 1,9]; M4 +0,5 [−1,1; 2,0]; p de Holm = 1.
- **Desconto sobre o estimado (D1):** +3,9 lp em M3, mas é artefato do estimado mais alto (placebo V1 +2,4; some em M4).
- **Processo:** mais fracassados (+1,3 a +3,7 p.p.), menos desertos (≈ −1,2 p.p.), homol −2,6 p.p. em M4 (Holm
  0,005); cerca de 20% mais fornecedores no AF (PDFs).
- **Ressalvas:** concentração (um ente com 30% dos sigilosos; 12 a 17 clusters efetivos em M4); o estudo de eventos
  rejeita as pré-tendências.
- **Leitura:** associação condicional. Conclusão em [`conclusao.md`](efeito_sigilo_20261126/conclusao.md).


**Nova análise em R, 2ª versão, após o parecer externo — 17/12/2026**

[`nova_analise_v2_20261217/`](nova_analise_v2_20261217/relatorio_v2.md) revê a nova análise em R da 1ª versão
(16/12/2026, `D:\nova analise\`) conforme o parecer externo de 16/12/2026. Começar por
[`LEIA-ME.md`](nova_analise_v2_20261217/LEIA-ME.md); a resposta item a item está em
[`00_resposta_ao_parecer.md`](nova_analise_v2_20261217/notas_metodologicas/00_resposta_ao_parecer.md).

- **Leitura:** sem regra binária de causalidade; o resultado é uma faixa de efeitos compatíveis, com hipóteses
  explícitas.
- **C1 (troca de modo na UASG):** −2,4 lp; com a dependência dos controles tratada, IC até [−6,5; +2,1]. O pré-teste
  tem pouco poder (Roth 2022). HonestDiD W = 6, M̄ = 0,5: [−11,3; +3,9].
- **Painéis A2/A5:** placebos com dados reais rejeitam 10–20% a 5%. Calibrado, o A5 (−6,5 lp) continua fora da
  distribuição placebo; o A2 (−4,5) fica com p de 0,017 a 0,08.
- **Novos estudos:**
  - homogeneidade da cesta pela descrição do PDF;
  - endogeneidade da troca (calendário, órgão, efeito comprador);
  - duração aleatória (inviável);
  - painel comprador–fornecedor e sinais de coordenação (Conley–Decarolis), que não são prova de conluio.
- **Fora do Git:** os arquivos de trabalho (`trabalho/*.fst`, lances e licitantes extraídos de `D:\pncp_v3.db`).

**Nova análise em R, 3ª versão: auditoria econométrica — 18/12/2026**

[`nova_analise_v3_20261218/`](nova_analise_v3_20261218/relatorio_final_v3.md) audita e reanalisa a V2 só em R, com
protocolo escrito antes dos resultados (módulos M1–M8). Começar por
[`LEIA-ME_v3.md`](nova_analise_v3_20261218/LEIA-ME_v3.md); checklist em
[`parecer_de_auditoria_v3.md`](nova_analise_v3_20261218/parecer_de_auditoria_v3.md).

- **Reprodução:** 61 de 61 itens da V2 reproduzidos.
- **C1 (troca de modo na UASG):** −2,43 lp, IC95 [−6,30; 1,44], p 0,22, não significativo. Seis inferências com p de
  0,16 a 0,24; calibração com efeito zero rejeita 4,6% a 5,4%.
- **C1 por índice:** 20 variações, todas negativas; só 2 significativas (corte rígido de extremos; composição fixa com
  48 eventos).
- **A2/A5 (associação):** 1.000 placebos por desenho; os EP usuais rejeitam 13% a 17% a 5%. A5 (−6,53) se mantém, com
  p diagnóstico < 0,001; A2 (−4,53) fica no limite, p de 0,017 a 0,070.
- **Sensibilidade da associação:** some dentro de UASG × produto na cesta inteira (p 0,42) e nos itens sem descrição
  PDF (p 0,80). A descrição é mais frequente no AF (+5,0 p.p., p 0,002).
- **Observabilidade e mecanismos:** nada significativo (após Holm, no caso dos mecanismos).
- **Materiais × AF:** a UASG explica 84,8% da escolha do modo e a classe de material 1,7%. O material tem efeito
  significativo, mas desprezível.
- **Fora do Git:** `trabalho/` (intermediários e checkpoints).
