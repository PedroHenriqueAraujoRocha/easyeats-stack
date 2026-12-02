<#
.SYNOPSIS
  Salva as imagens Docker do Easy Eats em UM arquivo, para rodar em outra máquina sem internet.

.DESCRIPTION
  Rode depois de "docker compose up --build" funcionar nesta máquina. Copie o arquivo gerado
  (e a pasta easyeats-stack) para um pendrive. Na outra máquina:

      docker load -i easyeats-images.tar
      docker compose up -d --no-build

  Uso:   .\scripts\export-images.ps1
         .\scripts\export-images.ps1 -Output D:\easyeats-images.tar
#>
param(
    [string]$Output = (Join-Path (Split-Path -Parent $PSScriptRoot) 'easyeats-images.tar')
)

$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw 'O Docker não foi encontrado.' }

# As imagens que o compose usa (as construídas aqui e as baixadas, como o PostgreSQL).
$images = @(docker compose config --images | Where-Object { $_ } | Sort-Object -Unique)
if ($images.Count -eq 0) { throw 'Nenhuma imagem encontrada. Rode antes: docker compose up --build' }

$missing = @($images | Where-Object { -not (docker image inspect $_ 2>$null) })
if ($missing.Count -gt 0) { throw "Faltam imagens: $($missing -join ', '). Rode antes: docker compose up --build" }

Write-Host "Salvando $($images.Count) imagens em $Output ..."
docker save -o $Output @images
if ($LASTEXITCODE -ne 0) { throw 'docker save falhou.' }

$size = [math]::Round((Get-Item $Output).Length / 1MB)
Write-Host "Pronto: $Output ($size MB)"
Write-Host 'Na outra máquina: docker load -i easyeats-images.tar ; docker compose up -d --no-build'
