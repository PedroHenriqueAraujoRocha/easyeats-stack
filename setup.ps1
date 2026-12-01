<#
.SYNOPSIS
  Clona, ao lado desta pasta, os repositórios que o compose precisa.

.DESCRIPTION
  Roda uma vez, antes do primeiro "docker compose up --build". Se uma pasta já
  existe, ela é mantida como está (nada é sobrescrito nem atualizado).

  Uso:   .\setup.ps1
#>
$ErrorActionPreference = 'Stop'

# Repositórios necessários. "Dir" é a pasta criada ao lado de easyeats-stack.
# Para trocar de fonte ou de branch, altere só esta lista.
$repos = @(
    @{ Dir = 'user';               Url = 'https://github.com/joao-vitor1007/user.git';                      Branch = 'main' },
    @{ Dir = 'api-product';        Url = 'https://github.com/PedroHenriqueAraujoRocha/api-product.git';     Branch = 'master' },
    @{ Dir = 'client';             Url = 'https://github.com/EasyEats-Project/client.git';                  Branch = 'main' },
    # O gateway (serviço base) ainda está num pull request. Enquanto ele não for aceito
    # em joao-vitor1007/base, o código vem da branch feat/api-gateway do fork.
    # Depois do merge, troque para: https://github.com/joao-vitor1007/base.git e a branch main.
    @{ Dir = 'base';               Url = 'https://github.com/PedroHenriqueAraujoRocha/base.git';            Branch = 'feat/api-gateway' },
    @{ Dir = 'superadmin-frontend'; Url = 'https://github.com/PedroHenriqueAraujoRocha/superadmin-frontend.git'; Branch = 'main' }
)

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw 'O git não foi encontrado. Instale o Git e tente de novo.'
}

$parent = Split-Path -Parent $PSScriptRoot
foreach ($repo in $repos) {
    $target = Join-Path $parent $repo.Dir
    if (Test-Path $target) {
        Write-Host "[ok]      $($repo.Dir) já existe, mantido como está."
        continue
    }
    Write-Host "[clonar]  $($repo.Dir) ($($repo.Branch))"
    git clone --branch $repo.Branch --single-branch $repo.Url $target
    if ($LASTEXITCODE -ne 0) { throw "Falha ao clonar $($repo.Url)" }
}

Write-Host ''
if (Get-Command docker -ErrorAction SilentlyContinue) {
    Write-Host 'Tudo pronto. Agora rode:  docker compose up --build'
} else {
    Write-Host 'Repositórios prontos, mas o Docker não foi encontrado.'
    Write-Host 'Instale o Docker Desktop (https://www.docker.com/products/docker-desktop) e rode:  docker compose up --build'
}
