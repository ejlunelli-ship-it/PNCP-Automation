# Parecer de auditoria — V3

Este parecer verifica o que o prompt mestre da V3 pediu.
- **Status de cada item:** **executado**, **parcial** ou **impossível**.
- **Fonte dos números:** todos estão em `resultados/`. Detalhes no `relatorio_final_v3.md`.
- **O que mudou durante a execução:** está em `desvios_v3.md`.

## 1. Checklist

| # | Recomendação | Status | Evidência |
|---|---|---|---|
| 0 | Preflight: banco só leitura, insumos, chaves, unidades | Executado | `00_preflight/`, `sessionInfo.txt`; 25/25 testes unitários |
| M1.1 | Reproduzir a V2 | Executado | `01_reproducao/conciliacao.csv`: 61/61 itens |
| M1.2 | Fluxo de dados por modo e ano, monotônico | Executado | `02_fluxo_auditoria/1_*`: 17/17 TRUE |
| M1.3 | Auditoria de valores e extremos | Executado | `02_fluxo_auditoria/3_*`, `4_*` |
| M2.1 | Conciliação do universo C1 × P5 | Executado | `03_amostra_fixa/1_*` |
| M2.2 | Grade com amostra fixa | Executado | `03_amostra_fixa/2_grade_*`; validação (f) TRUE |
| M2.3 | Seleção da descrição em PDF | Executado | `03_amostra_fixa/3_*` |
| M3 | Índices alternativos e contaminação da referência | Executado | `04_mensuracao/`: 20 especificações |
| M4.1 | Funil e motivos de perda | Executado | `05_selecao/1_*` |
| M4.2 | Efeito da troca sobre a observabilidade (DiD) | Executado | `05_selecao/2_*` |
| M4.3 | IPW e limites de Lee | **Impossível** (não defensável) | Ver nota abaixo. `05_selecao/3_decisoes_selecao.json` |
| M5.1 | Inferências lado a lado | Executado | `06_inferencia/1_*` |
| M5.2 | Leave-one-out por CNPJ e por evento | Executado | `06_inferencia/2_*` |
| M5.3 | Dependência cruzada (por mês, duplo) | Executado | `06_inferencia/1_*`, `3_*` |
| M5.4 | Calibração com eventos fictícios | Executado | `06_inferencia/4_*`: 500 réplicas |
| M6.1 | Auditoria do P2/P2b | Executado | `01_reproducao` (25 réplicas idênticas) |
| M6.2 | ≥ 1.000 placebos | Executado | `07_placebos/`: 4 × 1.000 réplicas |
| M6.3 | p diagnóstico separado do p formal | Executado | `07_placebos/3_*`, coluna `leitura` |
| M7.1 | Perfis em amostra constante com bandas simultâneas | Executado | `08_tendencias/1_*` |
| M7.1b | Perfil com W = 12 | **Parcial** | Só 5 eventos têm o perfil completo |
| M7.2 | F1, F3, F4 como diagnósticos (MDE, TOST) | Executado | `08_tendencias/3_*` |
| M7.3 | HonestDiD (RM e SD) | Executado | `08_tendencias/2_*` |
| M7.4 | Comparação de estimadores por estimando | **Parcial** | Ver nota abaixo. `08_tendencias/4_*` |
| M8.1 | Mecanismos com Holm | Executado | `09_mecanismos/1_*` |
| M8.2 | Relevância do Jaccard | Executado | `09_mecanismos/1_*`; 0,35 DP dos controles |
| M8.3 | Checagem de sinais do D3 | Executado | `09_mecanismos/2_D3_*` |
| M8.4 | R$ 11 bi tratado como não causal | Executado | `09_mecanismos/3_distincoes_de_leitura.json` |
| Extra | Materiais com mais AF; H1 × H2 (pedido do usuário) | Executado | `11_materiais_af/` |
| §5 | Quadro síntese com as colunas pedidas | Executado | `S3_sintese/quadro_sintese_v3.csv` |
| §5 | Manifesto com SHA-256 | Executado | `manifesto_arquivos.csv` |

Notas sobre os itens não executados por inteiro:
- **M4.3:** não há seleção diferencial detectada (os 8 desfechos de observabilidade têm p ≥ 0,05) nem variável de
  exclusão defensável. Os limites de Lee exigiriam monotonicidade não justificada.
- **M7.1b:** com 5 eventos, o perfil W = 12 não é informativo. O HonestDiD W = 12 foi reportado, mas não serve para
  inferência.
- **M7.4:** SDID, dCDH e Callaway–Sant'Anna vêm de arquivos da V1, com populações diferentes, e não foram reestimados
  na amostra do C1.

## 2. Validações finais

| Validação | Resultado | Como foi verificada |
|---|---|---|
| (a) Nenhuma tabela cita arquivo ausente | **OK** | `S3_sintese/validacoes_automaticas.json` (`a_origens_existem`) e varredura dos caminhos citados nos documentos (`S3_sintese/validacao_documentos.csv`) |
| (b) Todo resultado tem arquivo de origem | **OK** | `b_todas_linhas_com_origem` = TRUE |
| (c) Gráficos conferem com os CSV | **OK, com ressalva** | Cada figura é gerada pelo mesmo script e a partir da mesma tabela que grava o CSV; a existência é checada (`c_figuras_existem`). Não houve leitura independente dos pixels |
| (d) Nada sem identificação descrito como causal | **OK** | Revisão manual. A2/A5, a grade M2, o D3 e os materiais são chamados de associação; só o C1 e o BJS têm estimando causal, sob hipóteses declaradas |
| (e) Totais e subtotais fecham | **OK** | `e_fluxo_fecha` = TRUE; 158 = 77 + 81 eventos |
| (f) Especificações aninhadas usam a mesma amostra | **OK** | `f_amostra_fixa_mesmo_N` = TRUE (622.491 itens em todas as linhas FIXA) |
| (g) A conclusão não passa da evidência | **OK** | A conclusão não afirma efeito causal nem equivalência a zero (o TOST não rejeita); as duas variações significativas do M3 são apresentadas como sensibilidade |

## 3. Falhas críticas e erros corrigidos

**Na base de dados:**
- `numero_grupo` nunca é maior que zero, então o filtro de lote dos scripts V1/V2 é inativo.
- Isso não muda resultados, mas a descrição "itens em lote excluídos" na V2 não tem efeito prático.

**Nos scripts da V3:**
1. Rótulo da etapa "base de preço" (02). A correção acrescentou a etapa "com referência".
2. Escopo `..i` (04).
3. `sprintf` sobre texto (08).
4. Otimização com ids inteiros (07). O resultado é idêntico e o tempo caiu de cerca de 27 para 4 minutos a cada 100
   réplicas.
5. Nomes do `fitstat` (11).
6. Coluna NULL no quadro síntese e arquivo de log bloqueado no manifesto (10).

Todos estão registrados em `desvios_v3.md`.

**Falhas nos documentos da V2, encontradas pela V3:**
- Os EP usuais de A2/A5 superestimam a precisão: os testes de 5% rejeitam 13% a 17% das vezes nos placebos.
- A V2 apresentava esses p como formais. **Isso é o principal reparo da V3.**

## 4. V2 × V3

| Resultado | V2 | V3 | Mudou? |
|---|---|---|---|
| C1 τ_AF | −2,43 [−6,54; 2,05], p 0,24 | −2,43, IF [−6,30; 1,44], p 0,22; 6 métodos com p entre 0,16 e 0,24 | Não. O p muda só pelo método de inferência |
| Calibração do C1 | Não feita | Rejeição de 4,6% a 5,4% sob o nulo | Novo: os testes são confiáveis |
| C1 por índice | Só o e | 20 variações, todas negativas; 2 significativas | Novo: a significância depende de extremos e da amostra |
| A2 | −4,53, p 0,0003 | Mesmo β; p diagnóstico placebo 0,017 (t), 0,025 a 0,070 (β) | **Enfraquece**: no limite |
| A5 | −6,53, p 5×10⁻⁹ | Mesmo β; p placebo < 0,001 | Mantém |
| Associação dentro de UASG × produto (cesta) | Não reportada | −3,39, p 0,42 | Novo: não significativa |
| Itens sem descrição | Não reportado | −0,98, p 0,80 | Novo: não significativa |
| Seleção da descrição | Não testada | AF +5,0 p.p., p 0,002 | Novo: há seleção |
| Observabilidade | Não testada | 8 desfechos, todos não significativos | Novo |
| Pré-tendência F1 | +0,25 | +0,25, efeito mínimo detectável 10,4, TOST p 0,10 | Igual; agora com poder declarado |
| Mecanismos | Jaccard p 0,03 | Jaccard Holm 0,13 | Não significativo após Holm |

## 5. Parecer

A V3 reproduz a V2 exatamente e corrige a principal fragilidade, que era a inferência das associações A2/A5.

1. **Associação entre unidades:** há evidência sólida apenas para A5. A2 fica no limite, e a associação some em
   comparações mais exigentes e entre os itens sem descrição.
2. **Efeito causal das trocas:** não é significativo, com testes bem calibrados.
3. **Materiais:** a análise mostra que o uso do AF é um traço do comprador. Isso torna as comparações entre unidades
   vulneráveis a confundimento pelo comprador.
