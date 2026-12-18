# Nova análise — 3ª versão (auditoria econométrica em R, 17/12/2026)

Auditoria e reanálise da 1ª versão (`D:\nova analise\`) e da 2ª (`D:\nova analise segunda versao\`), sem alterá-las.
Todo cálculo foi feito em R 4.6.2 com `Rscript`. O banco `D:\pncp_v3.db` foi aberto só com `mode=ro&immutable=1` e
`PRAGMA query_only=1`.

**Por onde começar:** `relatorio_final_v3.md`. Depois `parecer_de_auditoria_v3.md` e
`resultados/S3_sintese/quadro_sintese_v3.csv`.

## Conteúdo

| Arquivo/pasta | O que tem |
|---|---|
| `protocolo_v3.md` | Estimandos, prioridades e escolhas fixadas antes dos resultados novos |
| `desvios_v3.md` | Correções e decisões tomadas durante a execução (data, causa, consequência) |
| `relatorio_final_v3.md` | Relatório completo |
| `parecer_de_auditoria_v3.md` | Checklist do pedido (executado / parcial / impossível), erros, V2 × V3 |
| `resumo_para_artigo.md`, `tabelas_para_artigo.md` | Material para o artigo |
| `R/` | Scripts (ver a tabela abaixo) |
| `resultados/<módulo>/` | CSV/JSON de todos os modelos e diagnósticos |
| `resultados/S3_sintese/quadro_sintese_v3.csv` | Uma linha por modelo × inferência, com o caminho de origem |
| `figuras/` | PNG (200 dpi) |
| `logs/` | Log de cada módulo e da fila (`executar_tudo_v3.log`) |
| `sessionInfo.txt`, `manifesto_arquivos.csv` | Versões dos pacotes; SHA-256 de todos os arquivos (exceto `trabalho/`) |
| `trabalho/` | Intermediários e checkpoints (`ck_*.rds`), fora do manifesto |

## Módulos

| Script | Pedido | Conteúdo |
|---|---|---|
| `00_preflight.R` | §1 | Arquivos, pacotes, permissões, esquema do banco, chaves, unidades, SHA-256 dos insumos |
| `00t_testes_unitarios.R` | §4 | 25 testes: unidades, sinais, índices, bootstrap, seleção de controles, junções, benchmark da V2 |
| `01_reproducao.R` | M1.1 | Reestima C1 (CR1, escores, IF, bootstrap conjunto), BJS, A2, A5, P4 e 25 réplicas de cada placebo; conciliação com a V2 |
| `02_fluxo_auditoria.R` | M1.2–1.3, M4.1 | Fluxo do universo até C1/A2/A5/P4 por modo e ano; auditoria de valores e unidades; extremos |
| `03_amostra_fixa.R` | M2 | Conciliação C1 × P5; grade amostra × produto × efeitos fixos; seleção das descrições PDF |
| `04_mensuracao.R` | M3 | C1 com 11 índices alternativos; contaminação da referência |
| `05_selecao.R` | M4 | Funil; efeito da troca sobre a observabilidade; motivos da ausência |
| `06_inferencia.R` | M5 | Inferências lado a lado; leave-one-out; cluster por mês e duplo; calibração com 500 réplicas |
| `07_placebos.R` | M6 | Placebos D1/D2 com 1.000 réplicas, com cluster duplo; p empírico como diagnóstico |
| `08_tendencias.R` | M7 | Perfis em amostra constante com bandas sup-t; HonestDiD; F1/F3/F4; comparação de estimadores |
| `09_mecanismos.R` | M8 | Composição dos participantes (Holm); Jaccard; sinais do D3; distinções de leitura |
| `11_materiais_af.R` | extra | Materiais com mais AF (grupo, classe, PDM) e teste H1 material × H2 comprador (pedido do usuário) |
| `10_sintese.R` | §5 | Quadro síntese, validações automáticas, manifesto (roda por último) |

Funções comuns: `00_config.R`, `00_inferencia.R`, `00_motor_eventos.R`, `00_c1_dependencia.R`, `00_amostras.R`,
`00_fatores.R`, `00_sdid_v*.R` (cópias da V2); `00_indices.R`, `00_placebos.R`, `00_assinatura.R` (novas).

## Execução exata

```
cd "D:\nova analise terceira versao"
"C:\Program Files\R\R-4.6.2\bin\Rscript.exe" executar_tudo_v3.R            # todos os módulos, na ordem
"C:\Program Files\R\R-4.6.2\bin\Rscript.exe" executar_tudo_v3.R 04 10       # só os indicados
```

- Numa máquina de 8 GB, use `rodar_v3.cmd` (aceita os mesmos argumentos), lançado fora do Claude Code.
- A fila roda um módulo por processo. O código de saída é diferente de zero se algum módulo falhar. Uma falha crítica
  no preflight interrompe tudo.
- **Checkpoints** em `trabalho/ck_*.rds`: apague-os para recalcular do zero.
- **Sementes:** V3 = 20261218; reprodução da V2 = 20261217.
- **Variáveis de ambiente:** `V3_R_SIM` (calibração, padrão 500) e `V3_R_PLAC` (placebos, padrão 1.000).
- **Tempos medidos em 17/12/2026:**
  - 01: 28 min; 02: 2; 03: 4; 04: 67 (pico de 10 GB de memória virtual); 05: 3; 06: 18; 11: 3;
  - 07: 76 min com ids inteiros (A2 antes da otimização levou cerca de 2 h);
  - 08: 3; 09: 7.
- Sem argumentos, a fila roda em ordem numérica (10 antes de 11). Para o manifesto incluir tudo, rode `executar_tudo_v3.R 10` de novo no fim.

## Limitações principais

Detalhes em `relatorio_final_v3.md` §12.
- Não há mecanismo de atribuição conhecido das trocas de modo, e as tendências paralelas não são verificáveis.
- O banco não tem contratos nem aditivos.
- `numero_grupo` nunca é > 0, então itens em lote não são identificáveis.
- O CATMAT está censurado a partir de 2026-04.
- A auditoria humana da cesta não foi feita. A amostra cega da V2 continua disponível.
