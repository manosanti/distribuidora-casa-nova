# Distribuidora Casa Nova

Loja e sistema de pedidos da Casa Nova, distribuidora de material de limpeza no Alto Tietê. Catálogo, checkout em etapas, conta com vários endereços, frete por cidade, clube de desconto e painel da equipe.

HTML, CSS e JavaScript sem build. Banco e login no Supabase, com todas as regras de preço e permissão em funções do Postgres.

| Pasta | O que tem |
| --- | --- |
| `site/` | O que vai ao ar. Produtos e configuração ficam em `dados.js` |
| `banco/` | SQL do Supabase e o passo a passo para ligar |

## Rodar

```bash
npx serve site
```

## Pôr no ar (Cloudflare Pages)

Workers & Pages > Create > Pages > conectar este repositório.

- Framework preset: None
- Build command: vazio
- Build output directory: `site`

## Antes de abrir para clientes

- [ ] Supabase ligado (`banco/LEIA-ME.md`) e `banco` preenchido em `site/dados.js`
- [ ] WhatsApp do dono, preços e regras no painel
- [ ] Fotos reais em `site/img`
- [ ] `teste: false` em `site/dados.js`
- [ ] Tirar a linha `X-Robots-Tag: noindex` de `site/_headers`, que esconde a versão de teste do Google

A versão anterior, em Next.js, está no histórico (commit `2e27199`).
