# Desvios da 3ª versão

Cada entrada registra data e hora, causa, consequência e módulos refeitos. Nenhuma definição do `protocolo_v3.md` foi
mudada para recuperar ou retirar significância.

| Data e hora | Módulo | Desvio | Causa | Consequência | Refeito |
|---|---|---|---|---|---|
| 17/12/2026 17:05 | 02 (e 05 antes de rodar) | Correção do rótulo "base_preco" no fluxo: na 1ª execução marcava itens com `e_bruto` não ausente, ou seja, com referência suficiente, e não a presença em `preco.fst`. Acrescentada a etapa "com_referencia" | Erro de programação percebido ao conferir os totais | Só muda as contagens do fluxo e os motivos de ausência. Nenhuma estimativa muda | 02 reexecutado; 05 já rodou com a correção |
| 17/12/2026 17:05 | 02 | Constatação de auditoria, não um desvio: `numero_grupo` nunca é > 0 em `itens_base`, então o filtro "fora de lote" da V1 não exclui nada | Dado da fonte | Itens em lote não são identificáveis nesta fonte; fica registrado como limitação | — |
| 17/12/2026 17:22 | 04 | Erro de programação: `..i` dentro de um filtro de data.table interrompeu o módulo na referência pré-evento | Erro de escopo | Nenhuma estimativa publicada; os índices por item ficaram no checkpoint | 04 reexecutado inteiro |
| 17/12/2026 17:46 | 08 | Erro de formato no quadro comparativo de estimadores: a coluna `trocas` da V1 é texto | Erro de programação | Perfis, HonestDiD e falsificações já gravados não mudam | 08 reexecutado |
| 17/12/2026 19:48 | 07 | Otimização: os identificadores de cluster e de efeito fixo viraram inteiros calculados uma vez, em vez de texto recriado a cada réplica. A partição é a mesma, então os resultados são idênticos | A A5 levaria cerca de 10 h | A2 (2.000 réplicas) aproveitada do checkpoint; o 1º lote da A5 D1 (incompleto) foi refeito | 07 retomado na A5 |
| 17/12/2026 22:13 | 11 | Erro de programação: `fitstat()` devolve lista nomeada, e os nomes viraram `classe.ar2`, interrompendo a seção 4 (H1 × H2) | Erro de programação | Seções 1–3 já gravadas não mudam; troca por `unname(r2(..., "ar2"))` | 11 reexecutado inteiro |
| 17/12/2026 22:13 | 10 | Erro de programação: campo ausente virava coluna NULL no quadro síntese; depois, o manifesto tentou ler o log aberto pelo próprio módulo | Erro de programação | Nenhum número muda; NULL → NA e arquivo em uso marcado no manifesto | 10 reexecutado no fim, após os documentos |
| 18/12/2026 | 11 | Acréscimo pedido pelo usuário durante a execução (materiais com mais AF; teste H1 material × H2 comprador). Não estava no protocolo original | Pedido do usuário | Análise descritiva; não altera estimandos do protocolo | `R/11_materiais_af.R`, `resultados/11_materiais_af/` |
