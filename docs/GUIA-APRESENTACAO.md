# Guia da apresentação: rodar o Easy Eats com Docker em outra máquina

Este guia leva do computador "zerado" até o sistema rodando e a demonstração pronta. Está dividido em três momentos:

| Quando | O que fazer | Precisa de internet? |
|---|---|---|
| **1. Preparação** (1 a 2 dias antes) | Instalar, baixar, compilar e ensaiar | **Sim** |
| **2. No dia** (30 minutos antes) | Ligar o sistema e conferir | Não |
| **3. Plano B** | Rodar sem internet, a partir de um pendrive | Não |

> **Regra de ouro:** faça a preparação **na máquina da apresentação**, com antecedência, e ensaie por inteiro. A primeira subida baixa imagens e compila 4 serviços Java, e isso pode levar de 5 a 15 minutos. Depois que as imagens estão compiladas, subir de novo leva cerca de 1 minuto.

---

## 1. Preparação (1 a 2 dias antes, com internet)

### 1.1 Requisitos da máquina

| Item | Mínimo | Recomendado |
|---|---|---|
| Sistema | Windows 10 (22H2) ou Windows 11, 64 bits | Windows 11 |
| Memória (RAM) | 8 GB | 16 GB |
| Disco livre | 15 GB | 25 GB |
| Virtualização | Ativada na BIOS/UEFI | |

Para conferir a virtualização: abra o **Gerenciador de Tarefas > Desempenho > CPU** e veja "Virtualização: Habilitado". Se estiver desabilitada, ative na BIOS (procure por *Intel VT-x*, *SVM* ou *Virtualization Technology*).

### 1.2 Instalar os programas

Instale nesta ordem:

1. **Git para Windows:** https://git-scm.com/download/win (deixe as opções padrão).
2. **WSL 2.** Abra o PowerShell **como administrador** e rode:
   ```powershell
   wsl --install
   ```
   **Reinicie o computador** quando terminar.
3. **Docker Desktop:** https://www.docker.com/products/docker-desktop (marque "Use WSL 2"). Abra o programa, aceite os termos e espere o ícone da baleia ficar fixo. Não é obrigatório criar conta, mas se o Docker pedir login, use a sua.

Confira se funcionou. Num PowerShell comum:

```powershell
git --version
docker --version
docker compose version
docker run --rm hello-world
```

O último comando deve imprimir "Hello from Docker!".

### 1.3 Dar memória suficiente ao Docker

Cada serviço Java usa memória, e o Docker começa com pouca. Crie o arquivo `C:\Users\<seu-usuário>\.wslconfig` com este conteúdo (use `memory=6GB` se a máquina tiver 16 GB):

```powershell
Set-Content "$env:USERPROFILE\.wslconfig" "[wsl2]`nmemory=5GB"
wsl --shutdown
```

Abra o Docker Desktop de novo e espere a baleia ficar fixa. Sem isso, a compilação pode falhar com `Killed` ou código `137`.

### 1.4 Baixar o projeto

Escolha uma pasta simples, sem acentos nem espaços (por exemplo `C:\easyeats`) e rode:

```powershell
mkdir C:\easyeats
cd C:\easyeats
git clone https://github.com/PedroHenriqueAraujoRocha/easyeats-stack.git
cd easyeats-stack
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\setup.ps1
```

- O `Set-ExecutionPolicy ... -Scope Process` só vale para esta janela do PowerShell e não precisa de administrador. Sem ele, o Windows pode recusar rodar o `setup.ps1`.
- O `setup.ps1` clona, ao lado do `easyeats-stack`, os outros 5 repositórios: `user`, `api-product`, `client`, `base` e `superadmin-frontend`. No final, as pastas ficam assim:

```
C:\easyeats\
  easyeats-stack\        <- você trabalha aqui
  user\  api-product\  client\  base\  superadmin-frontend\
```

### 1.5 Primeira subida (a demorada)

Na pasta `easyeats-stack`:

```powershell
docker compose up --build -d
```

Isso baixa as imagens, compila os serviços e liga tudo em segundo plano. Acompanhe com:

```powershell
docker compose ps
```

Espere todos aparecerem como `running`. O `seed-admin` aparece como `exited (0)`, e isso é o esperado: ele só cria o usuário de login e termina. Os serviços Java levam de 20 a 60 segundos para ficarem prontos depois de iniciados.

### 1.6 Conferir que está tudo certo

```powershell
curl.exe http://localhost:8080/actuator/health
.\scripts\smoke-test.ps1
```

- O primeiro deve responder `{"groups":["liveness","readiness"],"status":"UP"}`.
- O `smoke-test.ps1` faz login e exercita as regras principais do sistema. No final deve aparecer **`Falhas: 0 de 41`**. Ele cria alguns dados de teste, então rode a próxima etapa depois dele.

### 1.7 Carregar os dados de demonstração

Uma demonstração com o sistema vazio mostra pouco. Este script cadastra 3 categorias, 9 produtos, 3 clientes e 6 estabelecimentos, com uma troca de plano e um estabelecimento inativo:

```powershell
.\scripts\seed-demo-data.ps1
```

Para limpar tudo e recomeçar (inclusive os dados do `smoke-test`):

```powershell
docker compose down -v
docker compose up -d
.\scripts\seed-demo-data.ps1
```

> Faça isso por último, perto do dia da apresentação, para a demonstração começar limpa.

### 1.8 Ensaiar a demonstração

Abra http://localhost:4200, entre com **`admin`** / **`admin123`** e passe pelo roteiro da seção 4. Ensaie pelo menos uma vez **na máquina da apresentação**, para pegar problemas de resolução de tela, projetor e velocidade.

### 1.9 Guardar o Plano B

Gere o arquivo de imagens (seção 3). Os slides estão em [`Easy-Eats-Microsservicos.pptx`](Easy-Eats-Microsservicos.pptx) (com notas do apresentador em cada slide) e em [`Easy-Eats-Microsservicos.pdf`](Easy-Eats-Microsservicos.pdf); leve os dois no pendrive. Leve também, se puder, um vídeo curto da demonstração (no Windows: `Win + G` abre a barra de jogos, que grava a tela).

---

## 2. No dia da apresentação (30 minutos antes)

Com a máquina já preparada, não precisa de internet. **Sempre `up -d`, sem `--build`**, que usa as imagens que já estão compiladas.

1. Ligue o computador na tomada e **abra o Docker Desktop**. Espere a baleia ficar fixa (1 a 2 minutos).
2. Abra o PowerShell e suba o sistema:
   ```powershell
   cd C:\easyeats\easyeats-stack
   docker compose up -d
   ```
3. Espere cerca de 1 minuto e confira:
   ```powershell
   docker compose ps
   curl.exe http://localhost:8080/actuator/health
   ```
   Todos `running` (menos o `seed-admin`, que mostra `exited (0)`), e o health `UP`.
4. Abra http://localhost:4200, entre com `admin` / `admin123` e confira que o Dashboard mostra números.
5. Deixe a janela do navegador já no Dashboard e o PowerShell aberto (será usado no roteiro).
6. **Feche programas pesados** (outros navegadores, Teams, Discord) para sobrar memória.

> Se o sistema foi desligado (computador reiniciado ou `docker compose down`), repita o passo 2. Os dados continuam, porque ficam no volume do Docker. Só `docker compose down -v` apaga os dados.

### Resetar para os dados de demonstração

Se mexeu nos dados durante os ensaios e quer começar limpo:

```powershell
docker compose down -v
docker compose up -d
```

Espere cerca de 1 minuto e rode `.\scripts\seed-demo-data.ps1`.

### Encerrar

```powershell
docker compose down
```

---

## 3. Plano B: sem internet

Use se o local da apresentação não tiver internet **e** a máquina ainda não tiver as imagens compiladas (por exemplo, outro computador), ou se algo der errado com a compilação.

### 3.1 Na máquina preparada, com internet

Depois que o `docker compose up --build` funcionou:

```powershell
cd C:\easyeats\easyeats-stack
.\scripts\export-images.ps1
```

Isso gera o arquivo `easyeats-images.tar` (cerca de 500 MB, em menos de 1 minuto) na pasta do stack, com as 6 imagens do sistema. Copie para um pendrive:
- o arquivo `easyeats-images.tar`;
- a pasta `easyeats-stack` inteira (ela é pequena; os outros repositórios **não** são necessários).

### 3.2 Na máquina da apresentação, sem internet

Precisa só do Docker Desktop instalado (seção 1.2 e 1.3). Copie a pasta `easyeats-stack` e o `.tar` do pendrive para o disco e rode:

```powershell
cd C:\easyeats\easyeats-stack
docker load -i easyeats-images.tar
docker compose up -d --no-build
```

- `docker load` importa as imagens (leva alguns segundos).
- `--no-build` diz ao compose para **não** compilar, e sim usar as imagens importadas.

Depois siga a seção 2 a partir do passo 3. Como é um banco novo, rode `.\scripts\seed-demo-data.ps1`.

### 3.3 Plano C

Se nada disso funcionar, apresente com os slides e o vídeo gravado, e mostre o código no GitHub (os links estão nos slides).

---

## 4. Roteiro da demonstração (cerca de 10 minutos)

Use os dados de demonstração. Sugestão de fala em cada passo.

| # | O que mostrar | O que dizer |
|---|---|---|
| 1 | **PowerShell:** `docker compose ps` | "O sistema inteiro roda em contêineres: banco, 3 microsserviços, o gateway e o painel. Subiu com um único comando." |
| 2 | **PowerShell:** `curl.exe -i http://localhost:8080/api/product/categories` | "Sem login, o gateway responde 401. Ele é a única porta de entrada e confere o token antes de qualquer serviço." |
| 3 | **Navegador:** tela de login (`admin` / `admin123`) | "O login é feito no serviço de usuários, que devolve um token JWT. O painel guarda o token e o envia em toda chamada." |
| 4 | **Dashboard** | "Os números vêm dos três serviços ao mesmo tempo: clientes (serviço client), produtos e categorias (serviço product) e estabelecimentos por plano, cruzando os dois." |
| 5 | **Categorias**, depois **Produtos/Planos** | "Cada categoria é um tipo de estabelecimento e tem os planos BASIC, PLUS e PREMIUM. Tente cadastrar o mesmo plano duas vezes na mesma categoria: o serviço recusa com conflito." |
| 6 | **Clientes:** busque `Bella`, abra o detalhe | "Cliente é a empresa. O CNPJ aceita letras e números, o formato novo da Receita, e é validado antes de enviar." |
| 7 | **Detalhe de Bella Massa > Estabelecimentos** | "Um cliente tem vários estabelecimentos, e cada um usa um plano, que pode ser diferente. O nome e o preço do plano vêm do serviço de produtos." |
| 8 | **Histórico** da loja `Bella Massa - Norte` | "Essa loja começou no BASIC e subiu para PLUS. Cada troca fecha um período e abre outro, e o histórico fica registrado." |
| 9 | **Editar** uma loja e trocar o plano, depois abrir o histórico | "Agora o histórico ganha mais uma linha." |
| 10 | **Novo cliente** (CNPJ `12.345.678/0001-95`) e **Novo estabelecimento** | "Cadastro ao vivo: com o CNPJ inválido o painel já recusa. Depois escolho o plano da nova loja." |
| 11 | **Produtos:** tente inativar um plano em uso | "O sistema avisa quantos estabelecimentos ainda usam o plano, mas deixa decidir." |
| 12 | **Tema escuro** e modo celular (`F12`, ícone de dispositivo) | "O painel é responsivo, tem tema claro e escuro e funciona só com o teclado." |
| 13 | **Slides:** arquitetura e testes | "Cada serviço tem seus testes automáticos, e o `smoke-test.ps1` verifica o sistema inteiro no Docker." |

> **Evite inativar o cliente "Bella Massa" ao vivo.** Inativar é definitivo no serviço de clientes (não existe reativar) e inativa as lojas dele. Se quiser mostrar a cascata, cadastre um cliente novo no passo 10 e inative esse.

---

## 5. Se algo der errado

| Sintoma | O que fazer |
|---|---|
| `docker : O termo 'docker' não é reconhecido` | O Docker não foi instalado ou o PowerShell foi aberto antes da instalação. Feche e abra o PowerShell. Se persistir, reinstale o Docker Desktop. |
| `Cannot connect to the Docker daemon` / `error during connect` | O Docker Desktop não está aberto ou ainda está iniciando. Abra e espere a baleia ficar fixa. |
| O Docker Desktop não inicia / pede WSL | Rode `wsl --install` como administrador e reinicie. Confira a virtualização na BIOS. |
| `.\setup.ps1 : ... não pode ser carregado porque a execução de scripts foi desabilitada` | Rode `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass` na mesma janela e tente de novo. |
| Erro `Killed` ou `exit code 137` na compilação | Pouca memória. Refaça a seção 1.3 (use 5 ou 6 GB) e rode `docker compose up --build -d` de novo. |
| `Bind for 0.0.0.0:4200 failed: port is already allocated` (ou 8080) | Outro programa usa a porta. Crie um arquivo `.env` com `PANEL_PORT=4300` e `GATEWAY_PORT=8081` (copie o `.env.example`) e suba de novo. Use então http://localhost:4300. |
| O painel abre, mas o login diz "Serviço de autenticação indisponível" | Os serviços ainda estão iniciando. Espere 1 minuto e confira `docker compose ps`. |
| Login diz "Usuário ou senha inválidos" | Rode `docker compose logs seed-admin`. Se o banco já existia de antes, `docker compose down -v` e suba de novo. |
| Telas sem dados | Rode `.\scripts\seed-demo-data.ps1`. |
| Um serviço fica reiniciando | `docker compose logs <serviço>` (`user`, `product`, `client`, `gateway`, `panel`, `db`). Se for memória, feche programas e refaça a seção 1.3. |
| `docker compose up --build` falha ao baixar (rede) | A rede da faculdade pode bloquear o Docker Hub ou o Maven Central. Use o Plano B (seção 3), preparado em casa. |
| Mudei algo e quero tudo do zero | `docker compose down -v` apaga **os dados**. Para recompilar as imagens sem cache: `docker compose build --no-cache`. |

---

## 6. Referência rápida

**Endereços**

| O quê | Endereço |
|---|---|
| Painel | http://localhost:4200 |
| Gateway (API) | http://localhost:8080 |
| Saúde do gateway | http://localhost:8080/actuator/health |

**Login:** usuário `admin`, senha `admin123`.

**Comandos**

| Para | Comando |
|---|---|
| Ligar (usando o que já foi compilado) | `docker compose up -d` |
| Ligar compilando de novo | `docker compose up --build -d` |
| Ver o estado | `docker compose ps` |
| Ver logs de um serviço | `docker compose logs -f gateway` |
| Desligar (mantém os dados) | `docker compose down` |
| Desligar e apagar os dados | `docker compose down -v` |
| Testar o sistema inteiro | `.\scripts\smoke-test.ps1` |
| Cadastrar dados de demonstração | `.\scripts\seed-demo-data.ps1` |
| Gerar o pacote para rodar sem internet | `.\scripts\export-images.ps1` |

## 7. Checklist final

Na véspera:
- [ ] Docker Desktop, WSL e Git instalados; `docker run --rm hello-world` funciona
- [ ] Memória do Docker em 5 GB ou mais (`.wslconfig`)
- [ ] `setup.ps1` rodou e a pasta tem os 6 repositórios
- [ ] `docker compose up --build -d` terminou sem erro
- [ ] `smoke-test.ps1` terminou com **Falhas: 0**
- [ ] `docker compose down -v`, `up -d` e `seed-demo-data.ps1` (dados limpos)
- [ ] Ensaiei o roteiro inteiro na máquina da apresentação
- [ ] `easyeats-images.tar` e a pasta `easyeats-stack` no pendrive (Plano B)
- [ ] Slides em PDF e vídeo da demonstração no pendrive
- [ ] Carregador, adaptador de vídeo (HDMI) e mouse

No dia:
- [ ] Computador na tomada, Docker Desktop aberto, baleia fixa
- [ ] `docker compose up -d`, `docker compose ps`, health `UP`
- [ ] Login funcionando e Dashboard com números
- [ ] Programas pesados fechados; notificações desligadas
