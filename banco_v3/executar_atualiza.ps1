$py='C:\Users\Absalão\Desktop\PNCP\PNCP(arquivos)\PNCP-Automation\.venv\Scripts\python.exe'
$cwd='C:\Users\Absalão\Desktop\PNCP\PNCP(arquivos)\PNCP-Automation'
$d='D:\extracao_af_fa_2.1.0'
Set-Location $cwd
Copy-Item D:\pncp.db D:\pncp_antes_decisoes_20261211.db
Set-Content "$d\atualiza_backup.ok" (Get-Item D:\pncp_antes_decisoes_20261211.db).Length
& $py -I "$d\atualizar_decisoes.py" --montar *> "$d\atualiza_montar.txt"
& $py -I "$d\atualizar_decisoes.py" --rodar --threads 3 *> "$d\atualiza_rodar.txt"
Set-Content "$d\FIM_atualiza" (Get-Date)
