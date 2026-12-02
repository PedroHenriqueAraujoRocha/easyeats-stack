<#
.SYNOPSIS
  Clona, ao lado desta pasta, os repositórios que o compose precisa.

.DESCRIPTION
  Roda uma vez, antes do primeiro "docker compose up --build". Se uma pasta já
  existe, ela é mantida como está (nada é sobrescrito nem atualizado). Se ela veio
  de outra origem ou está em outra branch, o script avisa e diz como trocar.

  Uso:   .\setup.ps1
#>
$ErrorActionPreference = 'Stop'

# Repositórios necessários. "Dir" é a pasta criada ao lado de easyeats-stack.
# Para trocar de fonte ou de branch, altere só esta lista.
$repos = @(
    @{ Dir = 'user';                Url = 'https://github.com/joao-vitor1007/user.git';                       Branch = 'main' },
    @{ Dir = 'api-product';         Url = 'https://github.com/PedroHenriqueAraujoRocha/api-product.git';      Branch = 'master' },
    @{ Dir = 'client';              Url = 'https://github.com/EasyEats-Project/client.git';                   Branch = 'main' },
    @{ Dir = 'base';                Url = 'https://github.com/joao-vitor1007/base.git';                       Branch = 'main' },
    @{ Dir = 'superadmin-frontend'; Url = 'https://github.com/PedroHenriqueAraujoRocha/superadmin-frontend.git'; Branch = 'main' }
)

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw 'O git não foi encontrado. Instale o Git e tente de novo.'
}

# O git escreve avisos normais em stderr; com $ErrorActionPreference = 'Stop' isso viraria
# erro. Por isso as consultas ao git rodam em 'Continue' e o resultado vem só do código de saída.
function Get-GitValue([string]$folder, [string[]]$gitArgs) {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & git -C $folder @gitArgs 2>$null
        if ($LASTEXITCODE -ne 0) { return $null }
        return ($out | Select-Object -First 1)
    } finally {
        $ErrorActionPreference = $previous
    }
}

# Compara endereços ignorando maiúsculas, "/" no fim e ".git".
function Normalize-Url([string]$url) {
    return ($url.Trim().TrimEnd('/') -replace '\.git$', '').ToLowerInvariant()
}

$parent = Split-Path -Parent $PSScriptRoot
$avisos = 0

foreach ($repo in $repos) {
    $target = Join-Path $parent $repo.Dir

    if (Test-Path $target) {
        $origin = Get-GitValue $target @('remote', 'get-url', 'origin')
        $branch = Get-GitValue $target @('branch', '--show-current')
        $igual = $origin -and $branch -and ((Normalize-Url $origin) -eq (Normalize-Url $repo.Url)) -and ($branch -eq $repo.Branch)

        if ($igual) {
            Write-Host "[ok]      $($repo.Dir) já existe, mantido como está."
        } else {
            $avisos++
            $atual = if ($origin) { "$origin (branch $(if ($branch) { $branch } else { 'nenhuma' }))" } else { 'a pasta não é um repositório git' }
            Write-Host "[atenção] $($repo.Dir) já existe, mas não bate com a origem oficial: $atual."
            Write-Host "          Esperado: $($repo.Url) (branch $($repo.Branch))."
            Write-Host "          Para trocar: Rename-Item '$target' '$($repo.Dir)-antigo'  e rode .\setup.ps1 de novo."
        }
        continue
    }

    Write-Host "[clonar]  $($repo.Dir) ($($repo.Branch))"
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    git clone --quiet --branch $repo.Branch --single-branch $repo.Url $target
    $exitCode = $LASTEXITCODE
    $ErrorActionPreference = $previous
    if ($exitCode -ne 0) { throw "Falha ao clonar $($repo.Url) (branch $($repo.Branch)). Confira a internet e tente de novo." }
}

Write-Host ''
if ($avisos -gt 0) {
    Write-Host "$avisos pasta(s) mantida(s) com origem diferente da oficial. O docker compose ainda funciona com elas,"
    Write-Host 'mas o código pode não ser o mesmo que os demais colegas estão usando.'
    Write-Host ''
}
if (Get-Command docker -ErrorAction SilentlyContinue) {
    Write-Host 'Tudo pronto. Agora rode:  docker compose up --build'
} else {
    Write-Host 'Repositórios prontos, mas o Docker não foi encontrado.'
    Write-Host 'Instale o Docker Desktop (https://www.docker.com/products/docker-desktop) e rode:  docker compose up --build'
}