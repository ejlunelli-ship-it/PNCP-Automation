@echo off
rem Fila da 2a versao, um modulo por vez (lancado fora do Claude Code)
cd /d "D:\nova analise segunda versao"
set P8_B=499
"C:\Program Files\R\R-4.6.2\bin\Rscript.exe" executar_tudo_v2.R %* > logs\fila_v2.txt 2>&1
