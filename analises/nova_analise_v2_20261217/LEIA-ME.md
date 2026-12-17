# Nova análise — 2ª versão (17/12/2026)

Revisão da 1ª versão (`D:\nova analise\`) depois do parecer externo de 16/12/2026. Leia primeiro `relatorio_v2.md`.

## Conteúdo

| Pasta/arquivo | O que tem |
|---|---|
| `relatorio_v2.md` | Relatório com a leitura imparcial: faixas de efeitos compatíveis e hipóteses explícitas |
| `notas_metodologicas/00_resposta_ao_parecer.md` | Como cada item do parecer foi tratado |
| `notas_metodologicas/01_plano_v2.md` | Plano da 2ª versão |
| `notas_metodologicas/P1_P9_metodos.md` | Métodos de cada módulo, em detalhe |
| `notas_metodologicas/desvios_v2.md` | Erros da 1ª versão, decisões novas e ocorrências da execução |
| `notas_metodologicas/bibliografia.md` | Referências |
| `R/` | Scripts (R 4.6.2). `00_*` são funções; `X*` leem o banco; `P*` são as análises; `S2` faz a síntese. `R/v1_referencia/` é uma cópia dos scripts da 1ª versão |
| `resultados/<módulo>/` | Tabelas (CSV com BOM, JSON) |
| `resultados/S2_sintese/quadro_sintese_v2.csv` | Uma linha por resultado-chave |
| `trabalho/` | Extrações novas: `licitantes.fst` (30,8 mi linhas), `lances_item_etapa.fst` (4,5 mi), `descricoes_pdf.fst` |
| `logs/` | Log de cada módulo e da fila (`executar_tudo_v2.log`) |

## Módulos

| Módulo | Assunto |
|---|---|
| X1, X2 | Lances e licitantes; descrições detalhadas dos PDFs (leitura do banco, só leitura) |
| P1 | C1 com a dependência dos controles reutilizados, diagnósticos sem regra binária, Roth (2022), HonestDiD W=6/12, BJS com bootstrap da imputação, calibração |
| P2, P2b | WCR clássico com reestimação e placebos com dados reais (A2, A5); calibração pelos placebos |
| P3 | Validação do dCDH (contra `did`) e do DiD sintético (solver exato, Monte Carlo) |
| P4 | Homogeneidade da cesta pela descrição do PDF; amostra cega para auditoria externa |
| P5 | Endogeneidade da troca: risco, coordenação, calendário, efeito comprador |
| P6 | Viabilidade da identificação pela duração aleatória (descartada) |
| P7 | Heterogeneidade com Wald conjunto (A6, A7) |
| P8 | A1 com a mediana de referência recalculada no bootstrap |
| P9 | Painel comprador–fornecedor: composição, coordenação (Conley–Decarolis), incumbência |

## Como reproduzir

Pré-requisito: a 1ª versão com `trabalho/` completo e `D:\pncp_v3.db` (impressão digital conferida pelos scripts).

```
Rscript executar_tudo_v2.R            # tudo, na ordem
Rscript executar_tudo_v2.R P3 P2 X1   # só os módulos indicados, na ordem dada
```

Em máquina de 8 GB, use `rodar_fila_v2.cmd` (pode receber os módulos como argumentos), lançado fora do Claude Code: cada
módulo roda sozinho num processo. Os tempos medidos estão no cabeçalho de `executar_tudo_v2.R` (cerca de 6,5 h no total).
Variáveis de ambiente: `P1_B` (4999), `P1_B_BJS` (199), `P1_R_SIM` (200), `P2_R` (300), `P2_B_WCR` (399), `P3_R`, `P8_B`
(499 nesta execução), `X1_TESTE=1` (teste rápido). Semente: 20261217.
