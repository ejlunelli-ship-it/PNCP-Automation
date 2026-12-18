@echo off
rem Roda modulos da 3a versao fora do Claude Code (um por vez). Uso: rodar_v3.cmd 01 02 ...
cd /d "D:\nova analise terceira versao"
"C:\Program Files\R\R-4.6.2\bin\Rscript.exe" executar_tudo_v3.R %* > logs\fila_v3.txt 2>&1
