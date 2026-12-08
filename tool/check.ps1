# Portão rápido de qualidade local (formatação, análise estática e testes).
# Uso: powershell -ExecutionPolicy Bypass -File tool/check.ps1

$ErrorActionPreference = 'Stop'

# Se flutter/dart não estiverem no PATH, tenta descobrir via android/local.properties.
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  $localProps = Join-Path $PSScriptRoot '..\android\local.properties'
  if (Test-Path $localProps) {
    $line = Get-Content $localProps | Where-Object { $_ -match '^flutter\.sdk=' } | Select-Object -First 1
    if ($line) {
      $sdk = ($line -replace '^flutter\.sdk=', '').Trim().Replace('\\', '\').Replace('\:', ':')
      $binDir = Join-Path $sdk 'bin'
      if (Test-Path $binDir) {
        $env:Path = "$binDir;$env:Path"
      }
    }
  }
}

function Invoke-Step {
  param(
    [Parameter(Mandatory = $true)][string]$Label,
    [Parameter(Mandatory = $true)][scriptblock]$Action
  )

  Write-Host "==> $Label" -ForegroundColor Cyan
  & $Action
  if ($LASTEXITCODE -ne 0) {
    Write-Host "FALHOU: $Label (código $LASTEXITCODE)" -ForegroundColor Red
    exit $LASTEXITCODE
  }
}

Invoke-Step 'Verificando formatação (dart format)' {
  dart format --output=none --set-exit-if-changed .
}

Invoke-Step 'Executando análise estática (flutter analyze)' {
  flutter analyze
}

Invoke-Step 'Executando testes unitários, de widget e banco (flutter test)' {
  flutter test
}

Write-Host 'OK: formatação, análise e testes aprovados.' -ForegroundColor Green
