<#
.SYNOPSIS
  Cadastra dados de demonstração (categorias, produtos, clientes e estabelecimentos).

.DESCRIPTION
  Usa a API pelo gateway, como o painel faria. Cria:
    - 3 categorias (Pizzaria, Sushi, Food Truck) com os planos BASIC, PLUS e PREMIUM de cada uma;
    - 3 clientes, com 6 estabelecimentos usando planos diferentes;
    - uma troca de plano (para o histórico ter mais de um período) e um estabelecimento inativo.

  Pode rodar mais de uma vez: se a categoria "Pizzaria" já existe, não faz nada.
  Para recomeçar do zero: docker compose down -v

  Uso:   .\scripts\seed-demo-data.ps1
         .\scripts\seed-demo-data.ps1 -Gateway http://localhost:8080 -Username admin -Password admin123
#>
param(
    [string]$Gateway = 'http://localhost:8080',
    [string]$Username = 'admin',
    [string]$Password = 'admin123'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$api = "$Gateway/api"

function Call($method, $url, $body = $null, $token = $null) {
    $params = @{ Method = $method; Uri = $url; UseBasicParsing = $true; Headers = @{} }
    if ($token) { $params.Headers['Authorization'] = "Bearer $token" }
    if ($null -ne $body) {
        $params.Body = [Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json -Compress))
        $params.ContentType = 'application/json; charset=utf-8'
    }
    try {
        $r = Invoke-WebRequest @params
        return [pscustomobject]@{ Status = [int]$r.StatusCode; Body = [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) }
    } catch {
        $resp = $_.Exception.Response
        if (-not $resp) { throw }
        $text = ''
        try { $text = (New-Object IO.StreamReader($resp.GetResponseStream(), [Text.Encoding]::UTF8)).ReadToEnd() } catch {}
        return [pscustomobject]@{ Status = [int]$resp.StatusCode; Body = $text }
    }
}

# No PowerShell 5.1, ConvertFrom-Json devolve uma lista como UM objeto; o ForEach-Object a "desembrulha".
function Json($r) { if ($r.Body) { ConvertFrom-Json $r.Body | ForEach-Object { $_ } } }

function Must($r, $what) {
    if ($r.Status -lt 200 -or $r.Status -ge 300) { throw "$what falhou (HTTP $($r.Status)): $($r.Body)" }
    $r
}

# Calcula os dois dígitos verificadores do CNPJ (módulo 11), como o serviço client valida.
function NewCnpj($base12) {
    $dv = { param($s) $sum = 0; $w = 2; for ($i = $s.Length - 1; $i -ge 0; $i--) { $sum += ([int][char]$s[$i] - 48) * $w; $w = if ($w -eq 9) { 2 } else { $w + 1 } }; $r = $sum % 11; if ($r -lt 2) { 0 } else { 11 - $r } }
    $d1 = & $dv $base12
    $d2 = & $dv "$base12$d1"
    "$base12$d1$d2"
}

$login = Call POST "$api/user/auth/login?username=$Username&password=$Password"
if ($login.Status -ne 200) { throw "Login falhou (HTTP $($login.Status)). Confira usuário e senha e se o sistema está no ar." }
$t = $login.Body.Trim()

$existing = @(Json (Call GET "$api/product/categories" $null $t))
if ($existing | Where-Object { $_.nome -eq 'Pizzaria' }) {
    'Os dados de demonstração já existem (categoria "Pizzaria" encontrada). Nada a fazer.'
    'Para recomeçar do zero: docker compose down -v'
    return
}

# ------------------------------------------------------- categorias e produtos
$planos = @(
    @{ id = 'BASIC';   preco = 49.90;  desc = 'Cardápio digital e pedidos básicos' },
    @{ id = 'PLUS';    preco = 99.90;  desc = 'Cardápio digital, pedidos e gestão de entregas' },
    @{ id = 'PREMIUM'; preco = 199.90; desc = 'Tudo do Plus, com relatórios e suporte prioritário' }
)
$categorias = @(
    @{ nome = 'Pizzaria';    descricao = 'Pizzarias e restaurantes italianos' },
    @{ nome = 'Sushi';       descricao = 'Restaurantes japoneses e sushi bars' },
    @{ nome = 'Food Truck';  descricao = 'Food trucks e operações móveis' }
)

$produto = @{}   # "Pizzaria/PLUS" -> id
foreach ($c in $categorias) {
    $cat = Json (Must (Call POST "$api/product/categories" $c $t) "Criar categoria $($c.nome)")
    foreach ($p in $planos) {
        $body = @{ productIdentifier = $p.id; nome = "$($c.nome) $($p.id)"; descricao = $p.desc; preco = $p.preco; categoriaId = $cat.id }
        $created = Json (Must (Call POST "$api/product/products" $body $t) "Criar produto $($c.nome) $($p.id)")
        $produto["$($c.nome)/$($p.id)"] = $created.id
    }
}
"Categorias e produtos: 3 categorias x 3 planos."

# ------------------------------------------------------ clientes e estabelecimentos
$clientes = @(
    @{ base = '112223330001'; razaoSocial = 'Bella Massa Alimentos LTDA'; nomeFantasia = 'Bella Massa'; email = 'contato@bellamassa.com.br'; telefone = '(48) 3622-0000'
       lojas = @(
           @{ nome = 'Bella Massa - Centro';    cidade = 'Florianópolis'; uf = 'SC'; telefone = '(48) 3622-0001'; produto = 'Pizzaria/PLUS' },
           @{ nome = 'Bella Massa - Norte';     cidade = 'Florianópolis'; uf = 'SC'; telefone = '(48) 3622-0002'; produto = 'Pizzaria/BASIC' },
           @{ nome = 'Bella Massa - Beira-Mar'; cidade = 'São José';      uf = 'SC'; telefone = '(48) 3622-0003'; produto = 'Pizzaria/PREMIUM' }
       ) },
    @{ base = '445556660001'; razaoSocial = 'Zen Gastronomia Oriental S.A.'; nomeFantasia = 'Sushi Zen'; email = 'ola@sushizen.com.br'; telefone = '(47) 3030-4000'
       lojas = @(
           @{ nome = 'Sushi Zen - Joinville'; cidade = 'Joinville'; uf = 'SC'; telefone = '(47) 3030-4001'; produto = 'Sushi/PREMIUM' },
           @{ nome = 'Sushi Zen - Blumenau';  cidade = 'Blumenau';  uf = 'SC'; telefone = '(47) 3030-4002'; produto = 'Sushi/PLUS' }
       ) },
    @{ base = '778889990001'; razaoSocial = 'Rolling Food Comércio de Alimentos ME'; nomeFantasia = 'Rolling Food'; email = 'oi@rollingfood.com.br'; telefone = '(41) 99999-1234'
       lojas = @(
           @{ nome = 'Rolling Food - Truck 1'; cidade = 'Curitiba'; uf = 'PR'; telefone = ''; produto = 'Food Truck/BASIC' }
       ) }
)

$lojasCriadas = @{}
foreach ($c in $clientes) {
    $cli = Json (Must (Call POST "$api/client/client" @{ razaoSocial = $c.razaoSocial; nomeFantasia = $c.nomeFantasia; cnpj = (NewCnpj $c.base); email = $c.email; telefone = $c.telefone } $t) "Criar cliente $($c.nomeFantasia)")
    foreach ($l in $c.lojas) {
        $body = @{ nome = $l.nome; cidade = $l.cidade; uf = $l.uf; telefone = $l.telefone; produtoId = $produto[$l.produto] }
        $loja = Json (Must (Call POST "$api/client/client/$($cli.id)/establishments" $body $t) "Criar estabelecimento $($l.nome)")
        $lojasCriadas[$l.nome] = @{ cliente = $cli.id; id = $loja.id; body = $body }
    }
}
"Clientes: 3, estabelecimentos: 6."

# Troca de plano: a loja Norte sobe de BASIC para PLUS (o histórico passa a ter 2 períodos).
$norte = $lojasCriadas['Bella Massa - Norte']
$norte.body.produtoId = $produto['Pizzaria/PLUS']
Must (Call PUT "$api/client/client/$($norte.cliente)/establishments/$($norte.id)" $norte.body $t) 'Trocar plano da loja Norte' | Out-Null
"Troca de plano: Bella Massa - Norte passou de BASIC para PLUS (veja o histórico)."

# Um estabelecimento inativo, para mostrar o estado e o histórico encerrado.
$blumenau = $lojasCriadas['Sushi Zen - Blumenau']
Must (Call DELETE "$api/client/client/$($blumenau.cliente)/establishments/$($blumenau.id)" $null $t) 'Inativar Sushi Zen - Blumenau' | Out-Null
"Estabelecimento inativo: Sushi Zen - Blumenau."

''
'Pronto. Abra o painel e entre para ver os dados.'
