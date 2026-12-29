-- Lista de produtos (sem preço: o dono preenche no painel, em Preços) e regras vazias (painel, em Ajustes).
-- Pode rodar de novo depois de incluir produto em dados.js: o que já existe não muda.
insert into public.precos (k, nome, op, u, d, ordem) values
  ('vassoura|Piso interno', 'Vassoura com cabo', 'Piso interno', null, null, 1),
  ('vassoura|Calçada', 'Vassoura com cabo', 'Calçada', null, null, 2),
  ('pa', 'Pá coletora com cabo e vassourinha', '', null, null, 3),
  ('escovao', 'Escovão com cabo', '', null, null, 4),
  ('pazinha', 'Pá de mão com escova', '', null, null, 5),
  ('rodo|Pequeno', 'Rodo com cabo', 'Pequeno', null, null, 6),
  ('rodo|Grande', 'Rodo com cabo', 'Grande', null, null, 7),
  ('mop', 'Mop de algodão com cabo', '', null, null, 8),
  ('balde', 'Balde plástico', '', null, null, 9),
  ('placa', 'Placa piso molhado', '', null, null, 10),
  ('esponja', 'Esponja dupla face', '', null, null, 11),
  ('luva|P', 'Luva de borracha', 'P', null, null, 12),
  ('luva|M', 'Luva de borracha', 'M', null, null, 13),
  ('luva|G', 'Luva de borracha', 'G', null, null, 14),
  ('escovacabo', 'Escova com cabo longo', '', null, null, 15),
  ('escova', 'Escova de mão', '', null, null, 16),
  ('desinfetante', 'Desinfetante', '', null, null, 17),
  ('detergente', 'Detergente', '', null, null, 18),
  ('sanitario', 'Limpador sanitário', '', null, null, 19),
  ('sabonete', 'Sabonete líquido', '', null, null, 20),
  ('borrifador', 'Borrifador', '', null, null, 21),
  ('saco|Pequeno', 'Saco de lixo', 'Pequeno', null, null, 22),
  ('saco|Médio', 'Saco de lixo', 'Médio', null, null, 23),
  ('saco|Grande', 'Saco de lixo', 'Grande', null, null, 24),
  ('cesto', 'Cesto telado', '', null, null, 25),
  ('higienico', 'Papel higiênico', '', null, null, 26),
  ('copo', 'Copo de papel com tampa', '', null, null, 27)
on conflict (k) do nothing;
insert into public.regras (id, dados) values (1, '{"minimo":200,"cidades":{"Guarulhos":{"dias":[],"frete":null,"gratis":null},"Itaquaquecetuba":{"dias":[],"frete":null,"gratis":null},"Arujá":{"dias":[],"frete":null,"gratis":null},"Mogi das Cruzes":{"dias":[],"frete":null,"gratis":null},"Suzano":{"dias":[],"frete":null,"gratis":null},"Poá":{"dias":[],"frete":null,"gratis":null}},"clube":{"janela":90,"faixas":[]},"retirada":0,"sinal":0,"antecedencia":1,"folgas":[],"pagamentos":["Pix","Dinheiro"],"pix":{"chave":"","nome":"Distribuidora Casa Nova","cidade":"Itaquaquecetuba"},"whatsapp":""}') on conflict (id) do nothing;
