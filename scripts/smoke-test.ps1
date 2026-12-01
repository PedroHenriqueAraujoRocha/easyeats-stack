<#
.SYNOPSIS
  Teste de ponta a ponta do sistema rodando (por padrão, o stack do Docker).

.DESCRIPTION
  Faz login pelo gateway e exercita as regras principais: segurança, categorias, produtos,
  clientes e, principalmente, estabelecimentos vinculados a produtos com histórico de planos.
  Cria dados com sufixo único (não mexe nos existentes) e imprime uma tabela com
  esperado x obtido. Termina com código 1 se algum teste falhar.

  Uso:   .\scripts\smoke-test.ps1
         .\scripts\smoke-test.ps1 -Gateway http://localhost:8080 -Username admin -Password admin123
#>
param(
    [string]$Gateway = 'http://localhost:8080',
    [string]$Username = 'admin',
    [string]$Password = 'admin123'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$api = "$Gateway/api"
$script:results = @()

function Call($method, $url, $body = $null, $token = $null) {
    $params = @{ Method = $method; Uri = $url; UseBasicParsing = $true; Headers = @{} }
    if ($token) { $params.Headers['Authorization'] = "Bearer $token" }
    if ($null -ne $body) {
        $params.Body = [Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json -Compress))
        $params.ContentType = 'application/json; charset=utf-8'
    }
    try {
        $r = Invoke-WebRequest @params
        $text = [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray())
        return [pscustomobject]@{ Status = [int]$r.StatusCode; Body = $text }
    } catch {
        $resp = $_.Exception.Response
        if (-not $resp) { throw }
        $text = ''
        try { $text = (New-Object IO.StreamReader($resp.GetResponseStream(), [Text.Encoding]::UTF8)).ReadToEnd() } catch {}
        return [pscustomobject]@{ Status = [int]$resp.StatusCode; Body = $text }
    }
}

function Check($name, $actual, $expected) {
    $ok = "$actual" -eq "$expected"
    $script:results += [pscustomobject]@{ Teste = $name; Esperado = $expected; Obtido = $actual; OK = $(if ($ok) { 'sim' } else { 'NAO' }) }
}

# No PowerShell 5.1, ConvertFrom-Json devolve uma lista como UM objeto; o ForEach-Object a "desembrulha".
function Json($r) { if ($r.Body) { ConvertFrom-Json $r.Body | ForEach-Object { $_ } } }

# Calcula os dois dígitos verificadores do CNPJ (módulo 11), como o serviço client valida.
function NewCnpj($base12) {
    $dv = { param($s) $sum = 0; $w = 2; for ($i = $s.Length - 1; $i -ge 0; $i--) { $sum += ([int][char]$s[$i] - 48) * $w; $w = if ($w -eq 9) { 2 } else { $w + 1 } }; $r = $sum % 11; if ($r -lt 2) { 0 } else { 11 - $r } }
    $d1 = & $dv $base12
    $d2 = & $dv "$base12$d1"
    "$base12$d1$d2"
}

$stamp = Get-Date -Format 'HHmmss'

# ------------------------------------------------------------------ segurança
$login = Call POST "$api/user/auth/login?username=$Username&password=$Password"
Check 'Login pelo gateway' $login.Status 200
if ($login.Status -ne 200) { $script:results | Format-Table -AutoSize | Out-String -Width 200; throw "Login falhou: confira usuário e senha." }
$t = $login.Body.Trim()
Check 'Sem token -> 401' (Call GET "$api/client/client").Status 401
Check 'Estabelecimentos sem token -> 401' (Call GET "$api/client/client/establishments/by-product").Status 401

# ----------------------------------------- categoria e dois produtos (BASIC e PLUS)
$cat = Json (Call POST "$api/product/categories" @{ nome = "Smoke $stamp"; descricao = 'Teste' } $t)
$basic = Json (Call POST "$api/product/products" @{ productIdentifier = 'BASIC'; nome = "Basic $stamp"; descricao = 'b'; preco = 49.9; categoriaId = $cat.id } $t)
$plus = Json (Call POST "$api/product/products" @{ productIdentifier = 'PLUS'; nome = "Plus $stamp"; descricao = 'p'; preco = 99.9; categoriaId = $cat.id } $t)
Check 'Produtos criados' (($basic.id -gt 0) -and ($plus.id -gt 0)) $true

# --------------------------------------------------------------------- cliente
$cnpj = NewCnpj ('{0:D8}0001' -f ([int]$stamp * 7))
$r = Call POST "$api/client/client" @{ razaoSocial = "Smoke $stamp LTDA"; cnpj = $cnpj; email = "smoke$stamp@acme.com" } $t
Check 'Criar cliente' $r.Status 201
$client = Json $r
$base = "$api/client/client/$($client.id)/establishments"

# --------------------------------------------------------- estabelecimentos: criar
$r = Call POST $base @{ nome = "Loja A $stamp"; cidade = 'Florianópolis'; uf = 'sc'; telefone = '(48) 3622-0000'; produtoId = $basic.id } $t
Check 'Criar estabelecimento A (BASIC)' $r.Status 201
$a = Json $r
Check 'UF vai em maiúsculas' $a.uf 'SC'
Check 'Acentos preservados' $a.cidade 'Florianópolis'
Check 'Estabelecimento nasce ATIVO' $a.status 'ATIVO'
$b = Json (Call POST $base @{ nome = "Loja B $stamp"; produtoId = $plus.id } $t)
# O mesmo produto em dois estabelecimentos do mesmo cliente é permitido.
$c = Json (Call POST $base @{ nome = "Loja C $stamp"; produtoId = $basic.id } $t)
Check 'Mesmo produto em dois estabelecimentos do cliente' $c.produtoId $basic.id
Check 'Listar estabelecimentos do cliente' @(Json (Call GET $base $null $t)).Count 3
Check 'Filtrar por status ATIVO' @(Json (Call GET "$base`?status=ATIVO" $null $t)).Count 3

# ------------------------------------------------ estabelecimentos: validações (400)
$r = Call POST $base @{ nome = 'Sem produto' } $t
Check 'Sem produto -> 400' $r.Status 400
Check '400 traz errors.produtoId' ((Json $r).errors.produtoId) 'Produto é obrigatório'
$r = Call POST $base @{ nome = ''; uf = 'SCX'; telefone = 'abc'; produtoId = 1 } $t
Check 'Dados inválidos -> 400' $r.Status 400
$errs = (Json $r).errors
Check '400 traz errors por campo (nome, uf, telefone)' (($null -ne $errs.nome) -and ($null -ne $errs.uf) -and ($null -ne $errs.telefone)) $true
Check 'Cliente inexistente -> 404' (Call POST "$api/client/client/00000000-0000-0000-0000-000000000000/establishments" @{ nome = 'x'; produtoId = 1 } $t).Status 404
Check 'Estabelecimento de outro cliente -> 404' (Call GET "$api/client/client/00000000-0000-0000-0000-000000000000/establishments/$($a.id)" $null $t).Status 404

# ---------------------------------------------- histórico de planos (troca de produto)
$h = @(Json (Call GET "$base/$($a.id)/plan-history" $null $t))
Check 'Histórico inicial: 1 período' @($h).Count 1
Check 'Período inicial é o BASIC e está aberto' (($h[0].produtoId -eq $basic.id) -and ($null -eq $h[0].dataFim)) $true

$r = Call PUT "$base/$($a.id)" @{ nome = "Loja A $stamp"; cidade = 'Joinville'; uf = 'SC'; produtoId = $plus.id } $t
Check 'Trocar A de BASIC para PLUS' $r.Status 200
$h = @(Json (Call GET "$base/$($a.id)/plan-history" $null $t))
Check 'Histórico após a troca: 2 períodos' $h.Count 2
Check 'Mais recente: PLUS, aberto' (($h[0].produtoId -eq $plus.id) -and ($null -eq $h[0].dataFim)) $true
Check 'Anterior: BASIC, fechado' (($h[1].produtoId -eq $basic.id) -and ($null -ne $h[1].dataFim)) $true
Check 'O período novo começa quando o anterior termina' ($h[0].dataInicio -eq $h[1].dataFim) $true

Call PUT "$base/$($a.id)" @{ nome = "Loja A renomeada $stamp"; produtoId = $plus.id } $t | Out-Null
Check 'Editar sem trocar o produto não mexe no histórico' @(Json (Call GET "$base/$($a.id)/plan-history" $null $t)).Count 2

# --------------------------------------------------------- uso por produto (Dashboard)
function Usage($id) { $u = @(Json (Call GET "$api/client/client/establishments/by-product" $null $t)) | Where-Object { $_.produtoId -eq $id } | Select-Object -First 1; if ($u) { [int]$u.total } else { 0 } }
Check 'Uso do BASIC (só a loja C)' (Usage $basic.id) 1
Check 'Uso do PLUS (lojas A e B)' (Usage $plus.id) 2

# --------------------------------------------------- inativar estabelecimento (204)
Check 'Inativar B' (Call DELETE "$base/$($b.id)" $null $t).Status 204
Check 'B fica INATIVO' (Json (Call GET "$base/$($b.id)" $null $t)).status 'INATIVO'
Check 'Inativar de novo é idempotente' (Call DELETE "$base/$($b.id)" $null $t).Status 204
$hb = @(Json (Call GET "$base/$($b.id)/plan-history" $null $t))
Check 'Inativar encerra o período do plano' ($null -ne $hb[0].dataFim) $true
Check 'Uso do PLUS cai para 1' (Usage $plus.id) 1
Check 'Editar estabelecimento inativo -> 409' (Call PUT "$base/$($b.id)" @{ nome = 'x'; produtoId = $basic.id } $t).Status 409
Check 'Filtrar por INATIVO' @(Json (Call GET "$base`?status=INATIVO" $null $t)).Count 1

# ------------------------------------------- inativar o cliente inativa tudo (cascata)
Check 'Inativar o cliente' (Call DELETE "$api/client/client/$($client.id)" $null $t).Status 204
$all = @(Json (Call GET $base $null $t))
Check 'Todos os estabelecimentos ficam INATIVOS' (($all | Where-Object { $_.status -ne 'INATIVO' }).Count) 0
Check 'Planos em uso encerrados no histórico' (@(Json (Call GET "$base/$($a.id)/plan-history" $null $t)) | Where-Object { $null -eq $_.dataFim }).Count 0
Check 'Uso do BASIC zera' (Usage $basic.id) 0
Check 'Uso do PLUS zera' (Usage $plus.id) 0
Check 'Cadastrar estabelecimento em cliente inativo -> 409' (Call POST $base @{ nome = 'Nova'; produtoId = $basic.id } $t).Status 409

# ------------------------------------------------ limpeza: deixa os produtos inativos
Call DELETE "$api/product/products/$($basic.id)" $null $t | Out-Null
Call DELETE "$api/product/products/$($plus.id)" $null $t | Out-Null
Call DELETE "$api/product/categories/$($cat.id)" $null $t | Out-Null

$script:results | Format-Table -AutoSize | Out-String -Width 200
$failed = @($script:results | Where-Object OK -eq 'NAO').Count
"Falhas: $failed de $($script:results.Count)"
if ($failed -gt 0) { exit 1 }
