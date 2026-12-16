$ErrorActionPreference = 'Stop'
$pastaEstudo = $PSScriptRoot
$pythonEstudo = Join-Path $pastaEstudo '../../.venv/Scripts/python.exe'
$env:PYTHONIOENCODING = 'utf-8'
$limiteEstudo = (Get-Date).AddHours(12)
while ((Get-Date) -lt $limiteEstudo) {
    $jPronto = Test-Path (Join-Path $pastaEstudo 'resultados/L_J_sensibilidade.csv')
    $mPronto = Test-Path (Join-Path $pastaEstudo 'resultados/L_K_pdf.csv')
    if ($jPronto -and $mPronto) {
        Start-Sleep -Seconds 5
        & $pythonEstudo (Join-Path $pastaEstudo 'consolidar.py') *> (Join-Path $pastaEstudo 'consolidacao.log')
        exit $LASTEXITCODE
    }
    Start-Sleep -Seconds 30
}
'Prazo de espera esgotado; verificar execução. Estudo não concluído.' | Set-Content -Encoding UTF8 (Join-Path $pastaEstudo 'consolidacao.log')
exit 2
