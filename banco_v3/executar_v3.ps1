$env:TEMP='D:\tmp_extracao'; $env:TMP='D:\tmp_extracao'
$py='C:\Users\Absalão\Desktop\PNCP\PNCP(arquivos)\PNCP-Automation\.venv\Scripts\python.exe'
$d='D:\extracao_af_fa_2.1.0'
& $py -I "$d\criar_pncp_v3.py" *> "$d\criar_v3.txt"
Set-Content "$d\FIM_v3" (Get-Date)
