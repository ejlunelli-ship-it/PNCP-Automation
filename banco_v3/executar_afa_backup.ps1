# Extracao (parser 2.1.0) de todos os PDFs antigos de Aberto-Fechado e Fechado-Aberto em D:\PNCP - BACKUP,
# 2023-04 a 2026-10, no mesmo banco D:\af_fa_parser-2.1.0.db (que ja tem os PDFs novos de D:\PNCP_aberto\filtrados).
# Retomavel (extrair_afa.py pula PDFs ja gravados). ASCII apenas. Relanca reduzindo workers.
$proj = "C:\Users\Absal" + [char]0xE3 + "o\Desktop\PNCP\PNCP(arquivos)\PNCP-Automation"
$py = Join-Path $proj ".venv\Scripts\python.exe"
$out = "D:\extracao_af_fa_2.1.0"
$raiz = "D:\PNCP - BACKUP"
$env:AFA_RAIZ = $raiz
$env:AFA_TAG = "_bkp"
$env:TEMP = "D:\tmp_extracao"
$env:TMP = "D:\tmp_extracao"
Set-Location $proj
foreach ($modo in 'fechado-aberto', 'aberto-fechado') {
  foreach ($a in 2023..2026) {
    foreach ($m in 1..12) {
      $mes = "{0}-{1:00}" -f $a, $m
      if ($mes -lt '2023-04' -or $mes -gt '2026-10') { continue }
      $tag = "${modo}_$mes"
      if (Test-Path "$out\$tag.bkp.ok") { continue }
      $dir = "$raiz\$tag\relatorios"
      if (-not (Test-Path $dir)) { continue }
      if (-not (Get-ChildItem $dir -Recurse -Filter *.pdf -File | Select-Object -First 1)) { Set-Content "$out\$tag.bkp.sem_pdf" (Get-Date -f s); continue }
      foreach ($w in 4,3,2,1,1) {
        & $py -I "$out\extrair_afa.py" $modo $mes $w *> "$out\$tag.bkp.saida.txt"
        if ($LASTEXITCODE -eq 0) { Set-Content "$out\$tag.bkp.ok" (Get-Date -f s); break }
        Set-Content "$out\$tag.bkp.falhou_w$w" (Get-Date -f s)
      }
    }
  }
}
Set-Content "$out\FIM_afa_backup" (Get-Date -f s)
