# Construção das referências externas

Esta análise é exploratória, posterior ao conhecimento da estimativa original. A unidade da referência é CATMAT × unidade de fornecimento normalizada × trimestre de abertura. Em cada célula, a UASG focal e **todos** os seus itens são removidos antes de calcular qualquer média, mediana ou apara. Exigem-se pelo menos cinco itens positivos de pelo menos três outras UASGs. `preparar.norm_un` fornece a mesma normalização de grafia do estudo original. A análise principal usa os itens mantidos por A1 após `|Y_A1| ≤ ln(10)`; as outras referências não aplicam novamente esse filtro.

| Variante | Dentro da UASG comparadora | Entre UASGs / itens | Peso implícito |
|---|---|---|---|
| A1 | — | exp(média de log P dos itens) | Igual por item; original |
| A2 | — | Média aritmética de P dos itens | Igual por item; sensível à cauda alta |
| A3 | — | Mediana de P dos itens | Igual por item na ordenação; robusta à cauda |
| A4 | — | Média aritmética após retirar `floor(0,1n)` itens por cauda | Igual entre itens restantes |
| A5 | — | exp(média de log P após a mesma apara) | Igual entre itens restantes |
| B1 | Aritmética | Aritmética | Igual por UASG |
| B2 | Aritmética | Geométrica | Igual por UASG; corresponde à G anterior, agora com mínimo de 5 itens |
| B3 | Aritmética | Mediana | Igual por UASG |
| B4 | Geométrica | Aritmética | Igual por UASG |
| B5 | Geométrica | Geométrica | Igual por UASG; difere de B2 |
| B6 | Geométrica | Mediana | Igual por UASG |
| B7 | Mediana | Aritmética | Igual por UASG |
| B8 | Mediana | Geométrica | Igual por UASG |
| B9 | Mediana | Mediana | Igual por UASG |

Para A4 e A5, a quantidade aparada é arredondada **para baixo**. Células com 5–9 itens comparadores não são aparadas. A distribuição ordenada é calculada depois de excluir a UASG focal. A5 apara os log-preços; como o log é monotônico, a ordem é a mesma dos preços em nível, mas a média final é geométrica.

O desfecho é `Y = log(P) − log(R)` em todas as variantes. Os CSVs de coeficientes multiplicam esse valor por 100, como no estudo original: um coeficiente de −1,91 log-pontos é `−0,0191` na escala log. Não se usa o preço estimado da Administração no cálculo de `R`. O desconto sobre o estimado é um desfecho secundário distinto.

O motor original agrega os índices igualmente por item **dentro** de cada compra; depois, igualmente por compra **dentro** de cada meia janela de uma UASG. Um evento é a diferença pós-pré da UASG que muda menos a média das diferenças dos controles estáveis da mesma esfera. A média de eventos usa os pesos de precisão já registrados em `poder.json`. A inferência principal usa WCR Webb com 9.999 repetições e cluster por CNPJ; as diferenças pareadas usam o desfecho da **diferença no mesmo evento**, preservando a covariância entre referências.

As amostras próprias em `comparacao_amostras.csv` aplicam `|Y_k| ≤ ln(10)` a cada variante e são **separadas** da comparação controlada. Pesos iguais por evento e proporcionais às compras da tratada mudam o estimando e aparecem apenas na decomposição de ponderação. Mês e semestre são sensibilidades secundárias de A1; CATMAT nunca é usado sem a unidade normalizada.

O cache derivado em `dados/sensibilidade_construcao_indice_20261124/` contém somente estatísticas e índices calculados nesta análise. As fontes originais e `pncp.db` não foram alterados.
