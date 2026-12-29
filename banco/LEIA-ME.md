# Ligar o sistema de verdade

Hoje o site está em versão de teste: contas e pedidos ficam só no navegador de quem abre. Para valer, ele precisa de um banco no Supabase (o plano grátis serve para começar). Leva uns 15 minutos.

1. Crie um projeto em supabase.com. Região: São Paulo.
2. Em **SQL Editor**, cole e rode `1-estrutura.sql`. Depois, `2-produtos-e-regras.sql`.
3. Em **Authentication**, no provedor **Email**, desligue **Confirm email**. O acesso é por WhatsApp e senha, e nenhum e-mail é enviado.
4. Em **Project Settings > API Keys**, copie a URL do projeto e a chave **publishable**. Nunca use a `secret` nem a `service_role` no site.
5. Em `dados.js`, preencha `banco: { url, chave, dominio }` e troque `teste: true` por `false`.
   - `dominio` precisa ser um domínio seu. O sistema usa ele por dentro para montar o login. Não troque depois do primeiro cliente, senão ninguém mais entra.
6. Suba o site, crie a conta do dono pelo próprio site e rode no SQL Editor, com o número dele:

       update public.perfis set papel = 'dono' where whats = '11912345678';

7. O dono entra no painel e preenche **Preços** e **Ajustes** (dias da rota, frete, clube, sinal, chave Pix, WhatsApp).
8. Funcionário entra por convite: Ajustes > Equipe > Convidar funcionário.

## Bom saber

- **Já rodou uma versão anterior do `1-estrutura.sql`?** Esta tem a tabela de endereços. Se o banco ainda não tem cliente de verdade, crie um projeto novo e rode os dois arquivos do zero.
- **Projeto grátis dorme.** O Supabase pausa o projeto grátis depois de uma semana quase sem uso. É só religar no painel deles. Se o banco não responder, o site continua no ar e manda o pedido pelo WhatsApp.
- **Backup.** O plano grátis não tem backup diário. Baixe uma cópia de vez em quando.
- **Produto novo.** Inclua em `dados.js`, com a foto em `img/`, e acrescente a linha dele em `2-produtos-e-regras.sql`. Rodar de novo não mexe nos que já existem.
- **Pix.** O código sai com o valor certo e o número do pedido, mas quem confere se caiu é a equipe, no botão "Recebi o sinal".
- **Senha esquecida.** O cliente chama no WhatsApp e a equipe gera uma provisória em Clientes > Senha nova. Mande só para o número cadastrado.
