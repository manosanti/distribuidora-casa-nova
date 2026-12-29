-- Casa Nova: contas, pedidos, frete e clube. Cole tudo no SQL Editor do Supabase e rode uma vez.
-- As tabelas ficam trancadas (RLS sem nenhuma política). O site só entra pelas funções liberadas no fim do arquivo,
-- então preço, desconto, frete e permissão são sempre conferidos aqui, nunca no navegador.
create extension if not exists pgcrypto with schema extensions;
create schema if not exists interno;
revoke all on schema interno from public;

create table public.perfis (
  id uuid primary key references auth.users on delete cascade,
  papel text not null default 'cliente' check (papel in ('cliente','funcionario','dono')),
  whats text not null unique, nome text not null default '', loja text not null default '',
  troca_senha boolean not null default false, criado_em timestamptz not null default now());
-- Um cliente pode ter vários endereços (matriz, filiais). O pedido guarda uma cópia, então editar aqui não muda pedido antigo
create table public.enderecos (
  id uuid primary key default gen_random_uuid(), cliente uuid not null references public.perfis on delete cascade, nome text not null, cep text not null default '', rua text not null, numero text not null default '',
  bairro text not null default '', cidade text not null, outra text not null default '', ref text not null default '', recebe text not null default '', principal boolean not null default false, criado_em timestamptz not null default now());
create unique index enderecos_um_principal on public.enderecos (cliente) where principal; create index on public.enderecos (cliente, criado_em);
create table public.precos (k text primary key, nome text not null, op text not null default '', u numeric(10,2) check (u > 0), d numeric(10,2) check (d > 0), ativo boolean not null default true, ordem int not null default 0);
create table public.regras (id int primary key default 1 check (id = 1), dados jsonb not null);
create table public.convites (codigo text primary key, criado_por uuid not null references public.perfis on delete cascade, criado_em timestamptz not null default now(), usado_por uuid);
create table public.pedidos (
  id bigint generated always as identity (start with 101) primary key, chave uuid not null unique, cliente uuid references public.perfis on delete set null,
  loja text not null, nome text not null, whats text not null, cidade text not null, endereco jsonb not null default '{}',
  modo text not null check (modo in ('entrega','retirada')), dia date, itens jsonb not null,
  subtotal numeric(10,2) not null, clube_pct numeric(5,2) not null, clube numeric(10,2) not null, retirada numeric(10,2) not null, frete numeric(10,2), total numeric(10,2) not null, sinal numeric(10,2) not null,
  pagamento text not null, obs text not null default '', status text not null default 'novo' check (status in ('novo','confirmado','saiu','entregue','cancelado')),
  sinal_pago boolean not null default false, pago boolean not null default false, motivo text not null default '', historico jsonb not null default '[]',
  criado_em timestamptz not null default now(), entregue_em timestamptz);
create index on public.pedidos (cliente, status); create index on public.pedidos (whats, criado_em); create index on public.pedidos (criado_em);
alter table public.perfis enable row level security; alter table public.enderecos enable row level security; alter table public.precos enable row level security; alter table public.regras enable row level security;
alter table public.convites enable row level security; alter table public.pedidos enable row level security;
revoke all on public.perfis, public.enderecos, public.precos, public.regras, public.convites, public.pedidos from anon, authenticated;

-- ---------- peças internas ----------
create function interno.hoje() returns date language sql stable set search_path = '' as $$ select (now() at time zone 'America/Sao_Paulo')::date $$;
create function interno.r() returns jsonb language sql stable set search_path = '' as $$ select dados from public.regras where id = 1 $$;
create function interno.equipe(so_dono boolean default false) returns public.perfis language plpgsql stable set search_path = '' as $$
declare e public.perfis; begin
  select * into e from public.perfis where id = auth.uid();
  if e.id is null or e.papel = 'cliente' or (so_dono and e.papel <> 'dono') then raise exception 'permissao'; end if; return e; end $$;
create function interno.gasto(quem uuid) returns numeric language sql stable set search_path = '' as $$
  select coalesce(sum(total - coalesce(frete, 0)), 0) from public.pedidos
  where cliente = quem and status = 'entregue' and pago and entregue_em > now() - make_interval(days => coalesce((interno.r()->'clube'->>'janela')::int, 90)) $$;
create function interno.faixa(v numeric) returns numeric language sql stable set search_path = '' as $$
  select coalesce(max((f->>1)::numeric), 0) from jsonb_array_elements(coalesce(interno.r()->'clube'->'faixas', '[]')) f where (f->>0)::numeric <= v $$;
create function interno.dia_ok(c text, d date) returns boolean language sql stable set search_path = '' as $$
  select coalesce(interno.r()->'cidades'->c->'dias' @> to_jsonb(extract(dow from d)::int), false)
    and d >= interno.hoje() + coalesce((interno.r()->>'antecedencia')::int, 1) and d <= interno.hoje() + 60
    and to_char(d, 'MM-DD') not in ('01-01','04-21','05-01','09-07','10-12','11-02','11-15','11-20','12-25')
    and not coalesce(interno.r()->'folgas', '[]') ? to_char(d, 'YYYY-MM-DD') $$;
-- Fecha a conta. itens: [{k,nome,op,q,u,d}]. pct nulo = calcula pelo clube; fixo = pedido já feito, mantém o que foi prometido
create function interno.conta(itens jsonb, modo text, cidade text, gasto numeric, tem_conta boolean, pct numeric default null, frete_fixo jsonb default null) returns jsonb language plpgsql stable set search_path = '' as $$
declare r jsonb := interno.r(); s numeric; falta int; linhas jsonb; p numeric; cl numeric; ret numeric := 0; fr numeric; c jsonb := r->'cidades'->cidade; t numeric; begin
  with i as (select x, n, (x->>'q')::int q, (x->>'u')::numeric u, (x->>'d')::numeric d, sum((x->>'q')::int) over (partition by split_part(x->>'k', '|', 1)) tq from jsonb_array_elements(itens) with ordinality e(x, n)),
  l as (select x, n, q, case when u is null then null when d is not null and tq >= 12 then d else u end v from i)
  select coalesce(sum(round(v * q, 2)), 0), count(*) filter (where v is null), jsonb_agg(x || jsonb_build_object('preco', v) order by n) into s, falta, linhas from l;
  p := coalesce(pct, case when tem_conta then interno.faixa(gasto + s) else 0 end); cl := round(s * p / 100, 2);
  if modo = 'retirada' then ret := round(s * coalesce((r->>'retirada')::numeric, 0) / 100, 2); fr := 0;
  elsif frete_fixo is not null then fr := (frete_fixo->>0)::numeric;
  elsif (c->>'frete') is not null then fr := case when (c->>'gratis') is not null and s >= (c->>'gratis')::numeric then 0 else (c->>'frete')::numeric end; end if;
  t := s - cl - ret + coalesce(fr, 0);
  return jsonb_build_object('itens', linhas, 'subtotal', s, 'falta', falta, 'clubePct', p, 'clube', cl, 'retirada', ret, 'frete', fr, 'total', t,
    'sinal', case when modo = 'entrega' then round(t * coalesce((r->>'sinal')::numeric, 0) / 100, 2) else 0 end); end $$;
create function interno.ped(p public.pedidos) returns jsonb language sql stable set search_path = '' as $$ select jsonb_build_object('id', p.id, 'chave', p.chave, 'conta', p.cliente is not null, 'loja', p.loja, 'nome', p.nome, 'whats', p.whats, 'cidade', p.cidade,
  'endereco', p.endereco, 'modo', p.modo, 'dia', p.dia, 'itens', p.itens, 'subtotal', p.subtotal, 'clubePct', p.clube_pct, 'clube', p.clube, 'retirada', p.retirada, 'frete', p.frete, 'total', p.total, 'sinal', p.sinal, 'pagamento', p.pagamento,
  'obs', p.obs, 'status', p.status, 'sinalPago', p.sinal_pago, 'pago', p.pago, 'motivo', p.motivo, 'criado', p.criado_em, 'entregue', p.entregue_em) $$;
create function interno.txt(v text, n int) returns text language sql immutable set search_path = '' as $$ select left(btrim(regexp_replace(coalesce(v, ''), '[[:cntrl:]]+', ' ', 'g')), n) $$;
create function interno.ender(e jsonb) returns jsonb language sql immutable set search_path = '' as $$ select jsonb_build_object('nome', interno.txt(e->>'nome', 40), 'recebe', interno.txt(e->>'recebe', 80), 'cep', interno.txt(e->>'cep', 9), 'rua', interno.txt(e->>'rua', 140), 'bairro', interno.txt(e->>'bairro', 80), 'ref', interno.txt(e->>'ref', 120), 'outra', interno.txt(e->>'outra', 60)) $$;

create function interno.enderecos(quem uuid) returns jsonb language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'cep', cep, 'rua', rua, 'numero', numero, 'bairro', bairro, 'cidade', cidade, 'outra', outra, 'ref', ref, 'recebe', recebe, 'principal', principal) order by principal desc, criado_em), '[]') from public.enderecos where cliente = quem $$;

-- ---------- vitrine e conta do cliente ----------
create function public.vitrine(p jsonb default '{}') returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('precos', (select coalesce(jsonb_object_agg(k, jsonb_build_array(u, d, ativo)), '{}') from public.precos), 'regras', interno.r()) $$;
create function public.eu(p jsonb default '{}') returns jsonb language plpgsql security definer set search_path = '' as $$
declare e public.perfis; w text; g numeric; begin
  if auth.uid() is null then raise exception 'entrar'; end if;
  select * into e from public.perfis where id = auth.uid();
  if e.id is null then select split_part(email, '@', 1) into w from auth.users where id = auth.uid(); if w !~ '^\d{10,11}$' then raise exception 'whats'; end if;
    insert into public.perfis (id, whats) values (auth.uid(), w) returning * into e; end if;
  g := interno.gasto(e.id);
  return jsonb_build_object('papel', e.papel, 'whats', e.whats, 'nome', e.nome, 'loja', e.loja, 'enderecos', interno.enderecos(e.id), 'ultimo', (select jsonb_build_object('modo', modo, 'pagamento', pagamento) from public.pedidos where cliente = e.id and status <> 'cancelado' order by id desc limit 1), 'trocaSenha', e.troca_senha, 'gasto', g, 'pct', interno.faixa(g)); end $$;
create function public.salva_perfil(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
begin perform public.eu();
  update public.perfis set nome = interno.txt(coalesce(p->>'nome', nome), 80), loja = interno.txt(coalesce(p->>'loja', loja), 80) where id = auth.uid();
  if p ? 'chave' then update public.pedidos o set cliente = auth.uid() from public.perfis f where f.id = auth.uid() and o.chave = (p->>'chave')::uuid and o.cliente is null and o.whats = f.whats; end if;
  return public.eu(); end $$;
create function public.salva_endereco(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v uuid := (p->>'id')::uuid; u uuid := auth.uid(); n int; pr boolean := coalesce((p->>'principal')::boolean, false); begin
  perform public.eu(); perform 1 from public.perfis where id = u for update; select count(*) into n from public.enderecos where cliente = u;
  if interno.txt(p->>'rua', 120) = '' or interno.txt(p->>'cidade', 60) = '' or (p->>'cidade' = 'Outra cidade' and interno.txt(p->>'outra', 60) = '') then raise exception 'dados'; end if;
  if v is null then if n >= 30 then raise exception 'muitos'; end if; insert into public.enderecos (cliente, nome, rua, cidade) values (u, '-', '-', '-') returning id into v;
  elsif not exists (select 1 from public.enderecos where id = v and cliente = u) then raise exception 'sumiu'; end if;
  update public.enderecos set nome = coalesce(nullif(interno.txt(p->>'nome', 40), ''), 'Loja'), cep = interno.txt(p->>'cep', 9), rua = interno.txt(p->>'rua', 120), numero = interno.txt(p->>'numero', 15), bairro = interno.txt(p->>'bairro', 80),
    cidade = interno.txt(p->>'cidade', 60), outra = case when p->>'cidade' = 'Outra cidade' then interno.txt(p->>'outra', 60) else '' end, ref = interno.txt(p->>'ref', 120), recebe = interno.txt(p->>'recebe', 80) where id = v;
  if pr or n = 0 then update public.enderecos set principal = false where cliente = u and principal and id <> v; update public.enderecos set principal = true where id = v; end if;
  return public.eu() || jsonb_build_object('salvo', v); end $$;
create function public.tira_endereco(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
begin delete from public.enderecos where id = (p->>'id')::uuid and cliente = auth.uid();
  if not exists (select 1 from public.enderecos where cliente = auth.uid() and principal) then update public.enderecos set principal = true where id = (select id from public.enderecos where cliente = auth.uid() order by criado_em limit 1); end if;
  return public.eu(); end $$;
create function public.senha_trocada(p jsonb default '{}') returns jsonb language sql security definer set search_path = '' as $$ update public.perfis set troca_senha = false where id = auth.uid() returning 'true'::jsonb $$;

create function public.cria_pedido(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o public.pedidos; e public.perfis; r jsonb := interno.r(); c jsonb; it jsonb := '[]'; x record; pr public.precos; v_modo text := p->>'modo'; v_cid text := interno.txt(p->>'cidade', 60); v_dia date := (p->>'dia')::date; v_w text; v_loja text := interno.txt(p->>'loja', 80); v_nome text := interno.txt(p->>'nome', 80); begin
  select * into o from public.pedidos where chave = (p->>'chave')::uuid; if o.id is not null then return interno.ped(o); end if; -- toque duplo não vira pedido duplo
  if auth.uid() is not null then perform public.eu(); select * into e from public.perfis where id = auth.uid(); end if;
  v_w := coalesce(e.whats, regexp_replace(coalesce(p->>'whats', ''), '\D', '', 'g'));
  if v_modo is null or v_modo not in ('entrega','retirada') or v_loja = '' or v_nome = '' or v_w !~ '^\d{10,11}$' then raise exception 'dados'; end if;
  if (select count(*) from public.pedidos where case when e.id is null then cliente is null and whats = v_w else cliente = e.id end and criado_em > now() - interval '1 hour') >= 6 or (e.id is null and (select count(*) from public.pedidos where cliente is null and criado_em > now() - interval '1 hour') >= 60) then raise exception 'limite'; end if;
  if jsonb_typeof(p->'itens') is distinct from 'object' or (select count(*) from jsonb_object_keys(p->'itens')) not between 1 and 80 then raise exception 'itens'; end if;
  for x in select key k, value::text::numeric q from jsonb_each(p->'itens') order by key loop
    if x.k like 'livre|%' then it := it || jsonb_build_object('k', interno.txt(x.k, 90), 'nome', interno.txt(substr(x.k, 7), 80), 'op', '', 'q', 1, 'u', null, 'd', null); continue; end if;
    select * into pr from public.precos where k = x.k; if pr.k is null then raise exception 'itens'; end if; if not pr.ativo then raise exception 'esgotado|%', pr.nome; end if;
    if x.q <> trunc(x.q) or x.q % 3 <> 0 or x.q not between 3 and 999 then raise exception 'itens'; end if;
    it := it || jsonb_build_object('k', pr.k, 'nome', pr.nome, 'op', pr.op, 'q', x.q::int, 'u', pr.u, 'd', pr.d); end loop;
  if v_modo = 'entrega' then
    if v_cid <> 'Outra cidade' and not coalesce(r->'cidades', '{}') ? v_cid then raise exception 'cidade'; end if;
    if interno.txt(p->'endereco'->>'rua', 120) = '' or (v_cid = 'Outra cidade' and interno.txt(p->'endereco'->>'outra', 60) = '') then raise exception 'dados'; end if;
    if jsonb_array_length(coalesce(r->'cidades'->v_cid->'dias', '[]')) = 0 then v_dia := null; elsif v_dia is null or not interno.dia_ok(v_cid, v_dia) then raise exception 'dia'; end if;
  else v_dia := null; end if;
  if not coalesce(r->'pagamentos', '["Pix"]') ? coalesce(p->>'pagamento', '') then raise exception 'pagamento'; end if;
  c := interno.conta(it, v_modo, v_cid, case when e.id is null then 0 else interno.gasto(e.id) end, e.id is not null);
  if v_modo = 'entrega' and (c->>'falta')::int = 0 and (c->>'subtotal')::numeric < coalesce((r->>'minimo')::numeric, 0) then raise exception 'minimo'; end if;
  if p ? 'esperado' and abs((p->>'esperado')::numeric - (c->>'total')::numeric) > 0.009 then raise exception 'mudou'; end if;
  insert into public.pedidos (chave, cliente, loja, nome, whats, cidade, endereco, modo, dia, itens, subtotal, clube_pct, clube, retirada, frete, total, sinal, pagamento, obs)
    values ((p->>'chave')::uuid, e.id, v_loja, v_nome, v_w, v_cid, interno.ender(p->'endereco'), v_modo, v_dia, c->'itens', (c->>'subtotal')::numeric, (c->>'clubePct')::numeric, (c->>'clube')::numeric, (c->>'retirada')::numeric, (c->>'frete')::numeric, (c->>'total')::numeric, (c->>'sinal')::numeric, p->>'pagamento', interno.txt(p->>'obs', 400)) returning * into o;
  if e.id is not null then update public.perfis set loja = v_loja, nome = v_nome where id = e.id; end if;
  return interno.ped(o); end $$;
create function public.ver_pedido(p jsonb) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare o public.pedidos; begin select * into o from public.pedidos where chave = (p->>'chave')::uuid; if o.id is null then raise exception 'sumiu'; end if; return interno.ped(o); end $$;
create function public.meus_pedidos(p jsonb default '{}') returns jsonb language sql stable security definer set search_path = '' as $$ select coalesce(jsonb_agg(interno.ped(o) order by o.id desc), '[]') from (select * from public.pedidos where cliente = auth.uid() order by id desc limit 60) o $$;
create function public.cancela_meu(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o public.pedidos; begin update public.pedidos set status = 'cancelado', motivo = 'Cancelado pelo cliente' where chave = (p->>'chave')::uuid and status = 'novo' returning * into o; if o.id is null then raise exception 'estado'; end if; return interno.ped(o); end $$;

-- ---------- painel ----------
create function public.painel(p jsonb default '{}') returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin perform interno.equipe(); return (select coalesce(jsonb_agg(interno.ped(o) || jsonb_build_object('historico', o.historico) order by o.id desc), '[]') from (select * from public.pedidos where status in ('novo','confirmado','saiu') or not (pago or status = 'cancelado') or criado_em > now() - interval '62 days' order by id desc limit 600) o); end $$;
create function public.muda_pedido(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e public.perfis := interno.equipe(); o public.pedidos; a text := p->>'acao'; c jsonb; it jsonb; begin
  select * into o from public.pedidos where id = (p->>'id')::bigint for update; if o.id is null then raise exception 'sumiu'; end if;
  if a = 'confirma' and o.status = 'novo' then
    if o.frete is null or exists (select 1 from jsonb_array_elements(o.itens) i where i->>'preco' is null) then raise exception 'cotar'; end if; o.status := 'confirmado';
  elsif a = 'sinal' and o.status in ('confirmado','saiu') then o.sinal_pago := true;
  elsif a = 'saiu' and o.status = 'confirmado' then o.status := 'saiu';
  elsif a = 'entregue' and o.status in ('confirmado','saiu') then o.status := 'entregue'; o.entregue_em := now(); o.pago := coalesce((p->>'pago')::boolean, true);
  elsif a = 'pago' and o.status = 'entregue' then o.pago := true;
  elsif a = 'cancela' and o.status in ('novo','confirmado','saiu') then o.status := 'cancelado'; o.motivo := interno.txt(p->>'motivo', 200);
  elsif a = 'ajusta' and (o.status = 'novo' or (o.status = 'confirmado' and not o.sinal_pago)) then
    select jsonb_agg(case when i->>'k' like 'livre|%' then i || jsonb_build_object('q', coalesce((n->>'q')::int, (i->>'q')::int), 'u', coalesce((n->>'u')::numeric, (i->>'u')::numeric))
      else i || jsonb_build_object('q', coalesce((n->>'q')::int, (i->>'q')::int), 'u', coalesce((i->>'u')::numeric, (n->>'u')::numeric)) end order by w)
      into it from (select i, w, coalesce(p->'itens'->(i->>'k'), '{}') n from jsonb_array_elements(o.itens) with ordinality z(i, w)) y where coalesce((n->>'q')::int, (i->>'q')::int) > 0;
    if it is null or exists (select 1 from jsonb_array_elements(it) i where (i->>'q')::int > 999 or (i->>'u')::numeric <= 0) or (p->>'frete')::numeric < 0 then raise exception 'itens'; end if;
    if p ? 'dia' and o.modo = 'entrega' then o.dia := (p->>'dia')::date; end if;
    c := interno.conta(it, o.modo, o.cidade, 0, false, o.clube_pct, jsonb_build_array(coalesce((p->>'frete')::numeric, o.frete)));
    o.itens := c->'itens'; o.subtotal := (c->>'subtotal')::numeric; o.clube := (c->>'clube')::numeric; o.retirada := (c->>'retirada')::numeric; o.frete := (c->>'frete')::numeric; o.total := (c->>'total')::numeric; o.sinal := (c->>'sinal')::numeric;
  else raise exception 'estado'; end if;
  o.historico := o.historico || jsonb_build_object('acao', a, 'quem', e.nome, 'em', now());
  update public.pedidos set status = o.status, dia = o.dia, itens = o.itens, subtotal = o.subtotal, clube = o.clube, retirada = o.retirada, frete = o.frete, total = o.total, sinal = o.sinal, sinal_pago = o.sinal_pago, pago = o.pago, motivo = o.motivo, entregue_em = o.entregue_em, historico = o.historico where id = o.id;
  return interno.ped(o) || jsonb_build_object('historico', o.historico); end $$;
create function public.painel_clientes(p jsonb default '{}') returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin perform interno.equipe(); return (select coalesce(jsonb_agg(z order by z->>'ultimo' desc nulls last), '[]') from (
  select jsonb_build_object('id', f.id, 'loja', f.loja, 'nome', f.nome, 'whats', f.whats, 'cidade', (select coalesce(nullif(outra, ''), cidade) from public.enderecos d where d.cliente = f.id and principal), 'gasto', interno.gasto(f.id), 'pct', interno.faixa(interno.gasto(f.id)), 'pedidos', (select count(*) from public.pedidos o where o.cliente = f.id and status <> 'cancelado'), 'ultimo', (select max(criado_em) from public.pedidos o where o.cliente = f.id and status <> 'cancelado')) z from public.perfis f where papel = 'cliente'
  union all select jsonb_build_object('id', null, 'loja', max(loja), 'nome', max(nome), 'whats', whats, 'cidade', max(cidade), 'gasto', 0, 'pct', 0, 'pedidos', count(*), 'ultimo', max(criado_em)) from public.pedidos o where cliente is null and status <> 'cancelado' and not exists (select 1 from public.perfis f where f.whats = o.whats) group by whats) q); end $$;
create function public.salva_preco(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e public.perfis := interno.equipe(); r public.precos; begin
  if (p ? 'u' or p ? 'd') and e.papel <> 'dono' then raise exception 'permissao'; end if;
  update public.precos set u = case when p ? 'u' then (p->>'u')::numeric else u end, d = case when p ? 'd' then (p->>'d')::numeric else d end, ativo = coalesce((p->>'ativo')::boolean, ativo) where k = p->>'k' returning * into r;
  if r.k is null then raise exception 'itens'; end if; if r.d is not null and (r.u is null or r.d > r.u) then raise exception 'duzia'; end if; return jsonb_build_array(r.u, r.d, r.ativo); end $$;
create function public.salva_regras(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
begin perform interno.equipe(true);
  if exists (select 1 from jsonb_array_elements(coalesce(p->'clube'->'faixas', '[]')) f where (f->>0)::numeric < 0 or (f->>1)::numeric not between 0 and 50) or coalesce((p->>'retirada')::numeric, 0) not between 0 and 50 or coalesce((p->>'sinal')::numeric, 0) not between 0 and 100 or coalesce((p->>'minimo')::numeric, 0) < 0
    or exists (select 1 from jsonb_each(coalesce(p->'cidades', '{}')) c where (c.value->>'frete')::numeric < 0 or (c.value->>'gratis')::numeric < 0) or jsonb_array_length(coalesce(p->'pagamentos', '[]')) = 0 then raise exception 'regras'; end if;
  update public.regras set dados = p where id = 1; return p; end $$;
create function public.equipe(p jsonb default '{}') returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin perform interno.equipe(true); return (select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'whats', whats, 'papel', papel) order by papel, nome) from public.perfis where papel <> 'cliente'); end $$;
create function public.convite_cria(p jsonb default '{}') returns jsonb language plpgsql security definer set search_path = '' as $$
declare c text := encode(extensions.gen_random_bytes(9), 'hex'); begin perform interno.equipe(true); insert into public.convites (codigo, criado_por) values (c, auth.uid()); return to_jsonb(c); end $$;
create function public.convite_usa(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
begin perform public.eu(); update public.convites set usado_por = auth.uid() where codigo = p->>'codigo' and usado_por is null and criado_em > now() - interval '48 hours'; if not found then raise exception 'convite'; end if;
  update public.perfis set papel = 'funcionario' where id = auth.uid() and papel = 'cliente'; return public.eu(); end $$;
create function public.equipe_tira(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$ begin perform interno.equipe(true); update public.perfis set papel = 'cliente' where id = (p->>'id')::uuid and papel = 'funcionario'; return public.equipe(); end $$;
-- Senha esquecida: a equipe gera uma provisória e manda para o WhatsApp cadastrado. O cliente troca no primeiro acesso.
create function public.nova_senha(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e public.perfis := interno.equipe(); a public.perfis; s text := ''; b bytea := extensions.gen_random_bytes(8); l text := 'abcdefghjkmnpqrstuvwxyz23456789xy'; begin
  select * into a from public.perfis where id = (p->>'id')::uuid; if a.id is null or a.papel = 'dono' or (a.papel = 'funcionario' and e.papel <> 'dono') then raise exception 'permissao'; end if;
  for i in 0..7 loop s := s || substr(l, get_byte(b, i) % 32 + 1, 1); end loop;
  update auth.users set encrypted_password = extensions.crypt(s, extensions.gen_salt('bf')) where id = a.id; delete from auth.sessions where user_id = a.id; update public.perfis set troca_senha = true where id = a.id;
  return jsonb_build_object('senha', s, 'whats', a.whats, 'nome', a.nome); end $$;

-- ---------- quem pode chamar o quê ----------
revoke all on all functions in schema interno from public;
revoke all on function public.vitrine(jsonb), public.eu(jsonb), public.salva_perfil(jsonb), public.salva_endereco(jsonb), public.tira_endereco(jsonb), public.senha_trocada(jsonb), public.cria_pedido(jsonb), public.ver_pedido(jsonb), public.meus_pedidos(jsonb), public.cancela_meu(jsonb), public.painel(jsonb), public.muda_pedido(jsonb), public.painel_clientes(jsonb), public.salva_preco(jsonb), public.salva_regras(jsonb), public.equipe(jsonb), public.convite_cria(jsonb), public.convite_usa(jsonb), public.equipe_tira(jsonb), public.nova_senha(jsonb) from public, anon, authenticated;
grant execute on function public.vitrine(jsonb), public.cria_pedido(jsonb), public.ver_pedido(jsonb), public.cancela_meu(jsonb) to anon, authenticated;
grant execute on function public.eu(jsonb), public.salva_perfil(jsonb), public.salva_endereco(jsonb), public.tira_endereco(jsonb), public.senha_trocada(jsonb), public.meus_pedidos(jsonb), public.painel(jsonb), public.muda_pedido(jsonb), public.painel_clientes(jsonb), public.salva_preco(jsonb), public.salva_regras(jsonb), public.equipe(jsonb), public.convite_cria(jsonb), public.convite_usa(jsonb), public.equipe_tira(jsonb), public.nova_senha(jsonb) to authenticated;
