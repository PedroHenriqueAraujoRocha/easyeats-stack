-- =============================================================================
-- Cria o usuário administrador inicial para você conseguir entrar no painel.
--
-- Executado pelo serviço "seed-admin" do compose (docker/seed-admin.sh), depois
-- que o serviço user criou a tabela "usuario".
--
-- Como funciona:
--   * crypt(senha, gen_salt('bf', 10)) gera um hash BCrypt ($2a$10$...).
--     O serviço user usa BCryptPasswordEncoder do Spring, que aceita esse formato,
--     então o login funciona normalmente.
--   * O INSERT só acontece se o usuário ainda não existir. Pode rodar quantas
--     vezes quiser: nunca duplica o usuário nem altera a senha de um que já existe.
--
-- :'u' e :'p' são variáveis do psql (usuário e senha), já com aspas e escape
-- corretos, então a senha não precisa ser escapada à mão e não vira injeção de SQL.
-- =============================================================================
CREATE EXTENSION IF NOT EXISTS pgcrypto;

INSERT INTO usuario (username, password)
SELECT :'u', crypt(:'p', gen_salt('bf', 10))
WHERE NOT EXISTS (SELECT 1 FROM usuario WHERE username = :'u');
