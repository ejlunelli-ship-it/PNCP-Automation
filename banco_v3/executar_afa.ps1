# Extracao (parser 2.1.0) dos PDFs novos de Aberto-Fechado e Fechado-Aberto, 2023-04 a 2026-10, em D:\af_fa_parser-2.1.0.db.
# Retomavel (extrair_afa.py pula PDFs ja gravados). ASCII apenas. Relanca reduzindo workers.
$proj = "C:\Users\Absal" + [char]0xE3 + "o\Desktop\PNCP\PNCP(arquivos)\PNCP-Automation"
$py = Join-Path $proj ".venv\Scripts\python.exe"
$out = "D:\extracao_af_fa_2.1.0"
Set-Location $proj
foreach ($modo in 'fechado-aberto', 'aberto-fechado') {
  foreach ($a in 2023..2026) {
    foreach ($m in 1..12) {
      $mes = "{0}-{1:00}" -f $a, $m
      if ($mes -lt '2023-04' -or $mes -gt '2026-10') { continue }
      $tag = "${modo}_$mes"
      if (Test-Path "$out\$tag.ok") { continue }
      $dir = "D:\PNCP_aberto\filtrados\$tag\relatorios"
      if (-not (Test-Path $dir)) { continue }
      if (-not (Get-ChildItem $dir -Recurse -Filter *.pdf -File | Select-Object -First 1)) { Set-Content "$out\$tag.sem_pdf" (Get-Date -f s); continue }
      foreach ($w in 4,3,2,1,1) {
        & $py -I "$out\extrair_afa.py" $modo $mes $w *> "$out\$tag.saida.txt"
        if ($LASTEXITCODE -eq 0) { Set-Content "$out\$tag.ok" (Get-Date -f s); break }
        Set-Content "$out\$tag.falhou_w$w" (Get-Date -f s)
      }
    }
  }
}
Set-Content "$out\FIM_afa" (Get-Date -f s)
