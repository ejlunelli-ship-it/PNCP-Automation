#!/bin/bash
# Roda os três testes em sequência (memória limitada). Cada bloco pula se o CSV já existe.
cd "$(dirname "$0")"
for T in R S L; do
  ../../.venv/Scripts/python.exe -u estimar.py $T > /d/isolados_v3_trabalho/saida_$T.txt 2>&1
  echo "FIM $T $(date)" >> /d/isolados_v3_trabalho/execucao.txt
done
echo "FIM_TUDO $(date)" >> /d/isolados_v3_trabalho/execucao.txt
