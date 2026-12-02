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
    # Estabelecimentos e histórico de planos estão no pull request EasyEats-Project/client#1.
    # Enquanto ele não for aceito, o código vem do fork. Depois do merge, troque para:
    #   Url = https://github.com/EasyEats-Project/client.git   Branch = main
    @{ Dir = 'client';             Url = 'https://github.com/PedroHenriqueAraujoRocha/client.git';          Branch = 'feat/estabelecimentos' },
    # O gateway (serviço base) já foi aceito no repositório do João.
    @{ Dir = 'base';               Url = 'https://github.com/joao-vitor1007/base.git';                      Branch = 'main' },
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
    # O git escreve mensagens normais em stderr; com $ErrorActionPreference = 'Stop' isso viraria
    # erro. Por isso o erro é decidido só pelo código de saída.
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    git clone --quiet --branch $repo.Branch --single-branch $repo.Url $target
    $exitCode = $LASTEXITCODE
    $ErrorActionPreference = $previous
    if ($exitCode -ne 0) { throw "Falha ao clonar $($repo.Url) (branch $($repo.Branch)). Confira a internet e tente de novo." }
}

Write-Host ''
if (Get-Command docker -ErrorAction SilentlyContinue) {
    Write-Host 'Tudo pronto. Agora rode:  docker compose up --build'
} else {
    Write-Host 'Repositórios prontos, mas o Docker não foi encontrado.'
    Write-Host 'Instale o Docker Desktop (https://www.docker.com/products/docker-desktop) e rode:  docker compose up --build'
}
