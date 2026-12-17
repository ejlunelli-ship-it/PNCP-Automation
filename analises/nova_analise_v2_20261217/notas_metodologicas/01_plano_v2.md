# Plano da 2ª versão (16–17/12/2026)

## Natureza deste plano

- A 1ª versão (`D:\nova analise\`, 16/12/2026) foi planejada e executada no mesmo dia, reaproveitando definições de
  protocolos anteriores do projeto. Seu plano é um **protocolo interno**, não um pré-registro externo, independente e
  temporalmente verificável.
- A 2ª versão foi escrita **depois** de conhecer todos os resultados da 1ª e o parecer externo. Ela não tem, portanto,
  valor confirmatório. É uma revisão de métodos e de leitura. As mudanças foram motivadas pelos problemas metodológicos
  apontados, não pelo sinal dos resultados; ainda assim, o leitor deve tratá-las como posteriores aos dados.
- Para limitar a liberdade do analista: os eventos, controles, pesos, amostras e estimadores pontuais da 1ª versão não
  são alterados. Muda a inferência, a leitura e o conjunto de diagnósticos. As regras novas (por exemplo, a margem de
  equivalência de ±5 lp e os limiares da auditoria da cesta) foram fixadas no código antes da execução completa dos
  módulos que as usam; os testes rápidos de código usaram poucas réplicas e não foram usados para escolher regras.

## Dados

- Banco: `D:\pncp_v3.db` (123.445.673.984 bytes; mtime 2026-12-13 17:20:56), só leitura. A impressão digital é conferida
  e comparada com a registrada pela 1ª versão.
- Arquivos de trabalho da 1ª versão (`D:\nova analise\trabalho\`), lidos sem alteração por `ler_trab()`/`ler_rds()`
  (`R/00_config.R`), que procuram primeiro em `trabalho/` da 2ª versão.
- Leituras novas: X1 (`licitantes_parser`, 30,8 milhões de linhas; `lances_parser`, 203,6 milhões, agregados por item e
  etapa) e X2 (`extracao_parser.descricao_item`).

## Módulos

| ID | Pergunta | Script |
|---|---|---|
| X1 | Extrair licitantes e lances | `R/X1_extrair_lances_licitantes.R` |
| X2 | Extrair descrições detalhadas dos PDFs | `R/X2_extrair_descricoes_pdf.R` |
| P1 | C1 sem regra binária; dependência de controles; Roth; HonestDiD W = 6; BJS com imputação; calibração | `R/P1_C1_diagnosticos.R` |
| P2 | Validação da inferência nos painéis (WCR clássico; placebos nos dados reais; G*) | `R/P2_validacao_inferencia.R` |
| P3 | Validação do dCDH e do DiD sintético próprios | `R/P3_validacao_dcdh_sdid.R` |
| P4 | Homogeneidade da cesta | `R/P4_cesta_auditoria.R` |
| P5 | Endogeneidade da troca de modo | `R/P5_endogeneidade_troca.R` |
| P6 | Viabilidade do desenho pela duração aleatória da etapa aberta | `R/P6_duracao_aleatoria.R` |
| P7 | Heterogeneidade formal no A6/A7 | `R/P7_heterogeneidade_formal.R` |
| P8 | A1 com a referência recalculada no bootstrap | `R/P8_A1_bootstrap_referencia.R` |
| P9 | Painel comprador–fornecedor; composição; coordenação; incumbência | `R/P9_fornecedores_redes.R` |
| S2 | Quadro síntese da 2ª versão | `R/S2_sintese.R` |

Funções comuns novas: `R/00_c1_dependencia.R` (contrastes com controles explícitos, variância pela função de
influência, bootstrap conjunto, matriz de reutilização), `R/00_sdid_v2.R` (DiD sintético com solver exato).
Cópias literais das funções da 1ª versão usadas nas validações: `R/00_dcdh_v1.R`, `R/00_sdid_v1.R`. Todo o código da 1ª
versão está em `R/v1_referencia/`.

## Inferência e leitura

- Semente: 20261217 (nova).
- Cada estimando principal: CR1 por CNPJ da tratada; bootstrap de escores (v1); função de influência (clusters = CNPJ de
  tratadas e controles); bootstrap conjunto de CNPJs (4.999 réplicas); aleatorização; CR1 e IF por UASG.
- A conclusão é dada como faixa de efeitos compatíveis, com as hipóteses explícitas. Nenhuma estimativa é chamada de
  "efeito causal" sem dizer sob quais hipóteses e com que sensibilidade a violações.
- "Robustez" deixa de ser G* ≥ 20 isolado: combina G*, concordância entre métodos de inferência, taxa de rejeição em
  placebos nos dados reais (P2) e influência de poucos clusters.
