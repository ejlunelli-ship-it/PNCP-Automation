# Desvios do protocolo

## 1. Algoritmo de absorção dos efeitos fixos (14/12/2026, antes de qualquer resultado final)

**O que mudou:** `fe.absorver` usava projeções alternadas. Com M3 (produto × ano + UF × mês + UASG) em 3,2 milhões de itens,
o M3 do primeiro desfecho (D1, SRP) ficou cerca de 55 minutos sem convergir, e o processo chegou a 3 GB de memória. Foi
interrompido por mim às 15:02. Trocado por mínimos quadrados esparsos (LSMR, `scipy.sparse.linalg.lsmr`) nas dummies dos
efeitos fixos. Com um só FE continua a subtração exata das médias.

**Por que não muda o estimando:** é o mesmo problema de mínimos quadrados, resolvido por outro algoritmo. O teste
`teste_sintetico.py` mostra diferença máxima de 1,2e-9 (sem pesos) e 4,2e-9 (com pesos) contra as projeções alternadas
com três FE, e igualdade com as dummies explícitas.

**Resultados descartados:** o parcial `R_C_parcial.csv` (M1 e M2 do D1) foi apagado e refeito. Os blocos A e B do teste R não
usam FE e foram mantidos.

**Nenhuma estimativa final foi vista antes da troca.** A decisão não dependeu de nenhum valor de coeficiente.

## 2. Retomada e consolidação (16/12/2026)

Consolidação iniciada após as estimativas principais estarem disponíveis. `consolidar.py` gera relatório e registro
reconstruído da execução, sem alegar que o registro foi criado antes das estimativas. Recusa declarar conclusão enquanto
faltarem os blocos J e M de licitantes (M é salvo pelo estimador como `L_K_pdf.csv`).

`estimar.py` recebeu apenas opções de diretório de resultados e logs por variáveis de ambiente. Uma tentativa de executar
J/M em pasta separada, com uma thread BLAS, foi interrompida pela reinicialização da sessão antes de salvar resultados.
A execução original foi preservada. Os testes sintéticos passaram com saída UTF-8 e uma thread BLAS.

As limitações encontradas na revisão do código (controles, rótulo DR, amostras de Oster, bootstrap residualizado,
graus de liberdade e ausência de diagnóstico LSMR) estão explicitadas no relatório. Não foram corrigidas retroativamente
nas estimativas já produzidas. O relatório distingue conclusão operacional de validação integral da inferência.
