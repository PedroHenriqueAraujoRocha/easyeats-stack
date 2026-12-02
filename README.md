# Easy Eats: stack completo com Docker

Sobe o sistema inteiro (banco, 3 serviços, gateway e painel) com **um comando**:

```powershell
docker compose up --build
```

Quando terminar de subir, acesse **http://localhost:4200** e entre com:

| Usuário | Senha |
|---|---|
| `admin` | `admin123` |

A primeira execução baixa as imagens e compila os serviços Java, então leva alguns minutos (cerca de 5 a 10, dependendo da internet). As seguintes são bem mais rápidas, porque o cache do Maven é reaproveitado.

> **Vai apresentar em outra máquina?** Veja o [guia da apresentação](docs/GUIA-APRESENTACAO.md): instalação, ensaio, roteiro da demonstração e plano B sem internet.

> **Slides da apresentação:** [PowerPoint](docs/Easy-Eats-Microsservicos.pptx) · [PDF](docs/Easy-Eats-Microsservicos.pdf)
## Passo a passo (primeira vez)

1. Instale o **Docker Desktop** e deixe-o aberto (ícone da baleia ativo).
2. Clone **este** repositório e, dentro dele, baixe os demais:

   ```powershell
   git clone <url-deste-repositorio> easyeats-stack
   cd easyeats-stack
   .\setup.ps1
   ```

   O `setup.ps1` clona, ao lado desta pasta, os repositórios que o compose precisa. O resultado fica assim:

   ```
   pasta-qualquer/
     easyeats-stack/        este repositório (compose.yaml)
     user/user/             serviço de usuários e login
     api-product/product-main/   serviço de categorias e produtos
     client/                serviço de clientes
     base/base/             gateway
     superadmin-frontend/   painel
   ```

3. Suba tudo:

   ```powershell
   docker compose up --build
   ```

4. Acesse http://localhost:4200 e faça login.

## O que sobe

```
 Navegador ──► panel :4200 (nginx + Angular)
                  │  /api/**
                  ▼
              gateway :8080  ── confere o token JWT
                  │
        ┌─────────┼───────────┐
        ▼         ▼           ▼
     user :8081  product :8082  client :8084
        └─────────┼───────────┘
                  ▼
              db (PostgreSQL)   user-easy-eats | product_db | client_db
```

| Serviço | O que é | Acessível de fora? |
|---|---|---|
| `panel` | Painel Super Admin | Sim, `http://localhost:4200` |
| `gateway` | Serviço `base`, porta de entrada da API | Sim, `http://localhost:8080` |
| `user` | Cadastro de usuários e login | Não (só pela rede interna) |
| `product` | Categorias e produtos/planos | Não |
| `client` | Clientes | Não |
| `db` | PostgreSQL com um banco por serviço | Não |
| `seed-admin` | Tarefa única que cria o usuário de login e termina | Não |

Só o painel e o gateway são publicados. Os demais ficam na rede interna do Docker, então toda chamada à API passa pela validação do token no gateway.

## Como o usuário `admin` é criado

O serviço `seed-admin` espera o serviço `user` criar a tabela `usuario` e insere o usuário com a senha em **BCrypt** (o mesmo formato que o serviço user usa no cadastro normal). O SQL está em `docker/seed-admin.sql`.

- Rodar várias vezes é seguro: se o usuário já existe, nada é inserido nem alterado.
- Para trocar o usuário ou a senha **antes da primeira execução**, defina `SEED_ADMIN_USERNAME` e `SEED_ADMIN_PASSWORD` (veja "Configuração").
- Para não criar usuário nenhum, use `SEED_ADMIN_ENABLED=false`.

## Scripts

| Script | Para que serve |
|---|---|
| `setup.ps1` | Clona, ao lado desta pasta, os 5 repositórios que o compose precisa |
| `scripts/smoke-test.ps1` | Teste de ponta a ponta do sistema no ar (41 verificações) |
| `scripts/seed-demo-data.ps1` | Cadastra categorias, produtos, clientes e estabelecimentos de demonstração |
| `scripts/export-images.ps1` | Salva as imagens Docker num `.tar` para rodar sem internet |

Se o PowerShell recusar rodar os scripts, use `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass` na mesma janela.

## Teste automático de ponta a ponta

Com o stack no ar, este script faz login pelo gateway e exercita as regras principais: segurança, categorias, produtos, clientes e estabelecimentos com troca de plano e histórico. Ele cria dados com sufixo único, não mexe nos que já existem e mostra uma tabela com esperado x obtido:

```powershell
.\scripts\smoke-test.ps1
```n
Termina com código 1 se algum teste falhar. Use `-Username` e `-Password` se você trocou o usuário inicial.

## Comandos do dia a dia

```powershell
docker compose up --build        # sobe tudo (mostra os logs na tela; Ctrl+C para)
docker compose up --build -d     # sobe em segundo plano
docker compose ps                # estado de cada serviço
docker compose logs -f gateway   # logs de um serviço (user, product, client, panel...)
docker compose down              # para e remove os contêineres (os dados continuam)
docker compose down -v           # para e APAGA os dados do banco (volta ao zero)
```

Depois de alterar o código de um serviço, rode `docker compose up --build` de novo: só o que mudou é recompilado.

## Configuração

Tudo funciona sem configurar nada. Para mudar valores, copie o modelo e edite:

```powershell
Copy-Item .env.example .env
```

| Variável | Padrão | Para que serve |
|---|---|---|
| `POSTGRES_USER` / `POSTGRES_PASSWORD` | `postgres` / `root` | Acesso ao banco |
| `JWT_SECRET` | segredo de desenvolvimento | Assina (user) e confere (gateway) os tokens. **Troque fora de sala de aula.** |
| `SEED_ADMIN_ENABLED` | `true` | Cria o usuário de login inicial |
| `SEED_ADMIN_USERNAME` / `SEED_ADMIN_PASSWORD` | `admin` / `admin123` | Credenciais desse usuário |
| `PANEL_PORT` | `4200` | Porta do painel no seu computador |
| `GATEWAY_PORT` | `8080` | Porta do gateway no seu computador |
| `USER_DIR`, `PRODUCT_DIR`, `CLIENT_DIR`, `BASE_DIR`, `PANEL_DIR` | caminhos ao lado desta pasta | Onde estão os repositórios |

> `POSTGRES_PASSWORD` e `SEED_ADMIN_*` só valem na **primeira** vez, quando o banco é criado. Depois de mudar, rode `docker compose down -v` para recriar o banco.

## Como as imagens são construídas

Os repositórios `user` e `client` não têm Dockerfile, então a receita comum dos 4 serviços Java fica no bloco `x-java-dockerfile` do `compose.yaml`, em dois estágios:

1. **build:** imagem com JDK 25, compila com `./mvnw package` (testes pulados);
2. **runtime:** imagem só com o JRE 25, roda o `.jar` com um usuário sem privilégios.

O painel usa o Dockerfile do próprio repositório (Node faz o build do Angular e o nginx serve os arquivos).

## Problemas comuns

| Sintoma | O que fazer |
|---|---|
| `docker: command not found` / "cannot connect to the Docker daemon" | Instale o Docker Desktop e abra-o antes de rodar. |
| `path "../user/user" not found` | Faltam os repositórios ao lado desta pasta. Rode `.\setup.ps1`. |
| `Bind for 0.0.0.0:4200 failed: port is already allocated` | Outra coisa usa a porta. Defina `PANEL_PORT=4300` (ou `GATEWAY_PORT`) no `.env`. |
| Login diz "Usuário ou senha inválidos" | Veja `docker compose logs seed-admin`. Se o banco já existia antes, rode `docker compose down -v` e suba de novo. |
| Painel mostra "Serviço ... indisponível" | O serviço ainda está iniciando (os Java levam de 20 a 60 s). Aguarde e veja `docker compose ps`. |
| Muito lento ou serviços reiniciando | Cada serviço Java usa memória. Dê ao Docker Desktop pelo menos 4 GB (Settings > Resources). |
| Mudei o `.env` e nada mudou | `docker compose up -d` recria só o que mudou; para o banco, use `down -v` (veja acima). |

## Limitações

- Os serviços Java compilam dentro do Docker com a versão de Java do `pom.xml` (25). Não é preciso ter Java instalado no computador.
- O `setup.ps1` baixa cada repositório da fonte oficial (branch `main`, e `master` no `api-product`). Se uma dessas pastas já existir, ele a mantém e avisa quando ela veio de outra origem.
- Este compose é pensado para desenvolvimento e demonstração. Para produção, troque `JWT_SECRET`, as senhas do banco e as do usuário inicial.
