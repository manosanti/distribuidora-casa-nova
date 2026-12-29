// Tudo que muda no dia a dia fica aqui. O que estiver vazio não aparece no site.
const LOJA = {
  teste: true,       // true: mostra os preços de exemplo (ex) e a faixa de aviso. Antes de pôr no ar, troque para false
  whatsapp: '',      // só números com DDD, ex.: '11912345678'
  dono: '',          // primeiro nome de quem responde
  cnpj: '',
  horario: '',       // ex.: 'Segunda a sexta, das 8h às 18h'
  oferta: '',        // faixa no topo, ex.: '5% no primeiro pedido acima de R$ 300'
  lote: 3,           // menor quantidade; digitando outra, arredonda para cima de 3 em 3. O + sobe de dúzia em dúzia

  // Banco do Supabase (passo a passo em banco/LEIA-ME.md). Vazio = versão de teste, tudo fica só neste navegador
  banco: { url: '', chave: '', dominio: 'clientes.santicode.com.br' },

  // Regras de EXEMPLO. Com o banco ligado, valem as que o dono salvar no painel, em Ajustes
  regras: {
    minimo: 200,                       // pedido mínimo para entrega, em produtos
    cidades: {                         // dias da rota: 0 domingo, 1 segunda... 6 sábado. gratis: frete sai de graça a partir deste valor
      'Guarulhos': { dias: [2, 5], frete: 30, gratis: 600 }, 'Itaquaquecetuba': { dias: [1, 4], frete: 15, gratis: 400 }, 'Arujá': { dias: [2], frete: 20, gratis: 500 },
      'Mogi das Cruzes': { dias: [4], frete: 30, gratis: 600 }, 'Suzano': { dias: [3], frete: 20, gratis: 500 }, 'Poá': { dias: [3], frete: 20, gratis: 500 }
    },
    clube: { janela: 90, faixas: [[500, 2], [1000, 3], [2500, 5], [5000, 7]] }, // [gasto em 90 dias, desconto em %]
    retirada: 3,                       // % a menos para quem busca
    sinal: 30,                         // % adiantado no Pix, depois de confirmar o estoque
    antecedencia: 1, folgas: [], pagamentos: ['Pix', 'Dinheiro', 'Cartão'],
    pix: { chave: '', nome: 'Distribuidora Casa Nova', cidade: 'Itaquaquecetuba' }, whatsapp: ''
  }
};

// foto: nome do arquivo em img/. Para usar a foto do seu pai, salve por cima com o mesmo nome (quadrada, fundo branco).
// preco: valor da unidade (12.9) ou null. duzia: valor da unidade levando 12 ou mais. Se muda por tamanho: { 'Pequeno': 10, 'Grande': 15 }
// ex: [unidade, 12 ou mais] são preços INVENTADOS, só aparecem com teste: true
const PRODUTOS = [
  { id: 'vassoura', nome: 'Vassoura com cabo', cat: 'Varrer', foto: 'vassoura', desc: 'Para varrer dentro de casa ou a calçada, conforme o modelo.', opcoes: ['Piso interno', 'Calçada'], em: ['Mercado', 'Mercearia', 'Loja de utilidades', 'Material de construção', 'Pet shop'], junto: ['pa', 'rodo', 'mop'], busca: 'vassouras varrer nylon', marca: '', medida: '', preco: null, duzia: null, ex: [18.9, 16.5] },
  { id: 'pa', nome: 'Pá coletora com cabo e vassourinha', cat: 'Varrer', foto: 'pa', desc: 'Recolhe a sujeira em pé, sem abaixar. A vassourinha encaixa na pá.', em: ['Mercado', 'Loja de utilidades', 'Material de construção', 'Pet shop'], junto: ['vassoura', 'saco', 'pazinha'], busca: 'pá de lixo pazinha', marca: '', medida: '', preco: null, duzia: null, ex: [34.9, 31] },
  { id: 'escovao', nome: 'Escovão com cabo', cat: 'Varrer', foto: 'escovao', desc: 'Cerda firme para esfregar piso áspero, área externa e rejunte.', em: ['Loja de utilidades', 'Material de construção', 'Pet shop'], junto: ['rodo', 'balde', 'desinfetante'], busca: 'vassourão esfregão escova chão', marca: '', medida: '', preco: null, duzia: null, ex: [24.9, 22] },
  { id: 'pazinha', nome: 'Pá de mão com escova', cat: 'Varrer', foto: 'pazinha', desc: 'Pá e escova que encaixam uma na outra. Ocupa pouco espaço no gancho.', em: ['Mercado', 'Loja de utilidades', 'Pet shop'], junto: ['vassoura', 'borrifador', 'escova'], busca: 'pá de lixo pequena', marca: '', medida: '', preco: null, duzia: null, ex: [22.9, 20] },
  { id: 'rodo', nome: 'Rodo com cabo', cat: 'Lavar o chão', foto: 'rodo', desc: 'Puxa a água da cozinha, do banheiro e do quintal.', opcoes: ['Pequeno', 'Grande'], em: ['Mercado', 'Mercearia', 'Loja de utilidades', 'Material de construção', 'Pet shop'], junto: ['balde', 'mop', 'placa'], busca: 'rodos puxar água', marca: '', medida: '', preco: null, duzia: null, ex: [21.9, 19] },
  { id: 'mop', nome: 'Mop de algodão com cabo', cat: 'Lavar o chão', foto: 'mop', desc: 'Lava e seca áreas grandes. O refil de algodão pode ser lavado.', em: ['Mercado', 'Loja de utilidades', 'Material de construção'], junto: ['balde', 'placa', 'desinfetante'], busca: 'esfregão pano de chão', marca: '', medida: '', preco: null, duzia: null, ex: [39.9, 36] },
  { id: 'balde', nome: 'Balde plástico', cat: 'Lavar o chão', foto: 'balde', desc: 'Com alça. Empilha um dentro do outro, na loja e no estoque.', em: ['Mercado', 'Mercearia', 'Loja de utilidades', 'Material de construção', 'Pet shop'], junto: ['rodo', 'mop', 'desinfetante'], busca: 'baldes', marca: '', medida: '', preco: null, duzia: null, ex: [14.9, 12.9] },
  { id: 'placa', nome: 'Placa piso molhado', cat: 'Lavar o chão', foto: 'placa', desc: 'Abre e fica em pé. Avisa o cliente enquanto o chão seca.', em: ['Loja de utilidades', 'Material de construção'], junto: ['mop', 'rodo', 'balde'], busca: 'sinalização cuidado aviso', marca: '', medida: '', preco: null, duzia: null, ex: [32.9, 29] },
  { id: 'esponja', nome: 'Esponja dupla face', cat: 'Esfregar', foto: 'esponja', desc: 'Um lado macio para a louça, outro para o que grudou.', em: ['Mercado', 'Mercearia', 'Loja de utilidades'], junto: ['detergente', 'luva', 'escovacabo'], busca: 'bucha louça', marca: '', medida: '', preco: null, duzia: null, ex: [1.9, 1.5] },
  { id: 'luva', nome: 'Luva de borracha', cat: 'Esfregar', foto: 'luva', desc: 'Cano longo e palma com textura, que não escorrega molhada.', opcoes: ['P', 'M', 'G'], em: ['Mercado', 'Mercearia', 'Loja de utilidades', 'Material de construção', 'Pet shop'], junto: ['sanitario', 'esponja', 'escova'], busca: 'luvas látex', marca: '', medida: '', preco: null, duzia: null, ex: [7.9, 6.5] },
  { id: 'escovacabo', nome: 'Escova com cabo longo', cat: 'Esfregar', foto: 'escovacabo', desc: 'Alcança canto, ralo e fundo de panela sem encostar a mão.', em: ['Mercado', 'Loja de utilidades'], junto: ['sanitario', 'luva', 'detergente'], busca: 'escovinha', marca: '', medida: '', preco: null, duzia: null, ex: [9.9, 8.5] },
  { id: 'escova', nome: 'Escova de mão', cat: 'Esfregar', foto: 'escova', desc: 'Base de madeira e cerda dura, para tirar crosta de bancada e piso.', em: ['Mercado', 'Mercearia', 'Loja de utilidades', 'Material de construção', 'Pet shop'], junto: ['luva', 'balde', 'detergente'], busca: 'escova madeira', marca: '', medida: '', preco: null, duzia: null, ex: [11.9, 9.9] },
  { id: 'desinfetante', nome: 'Desinfetante', cat: 'Produtos de limpeza', foto: 'desinfetante', desc: 'Para banheiro e piso.', em: ['Mercado', 'Mercearia', 'Loja de utilidades', 'Pet shop'], junto: ['balde', 'mop', 'sanitario'], busca: 'perfume chão banheiro', marca: '', medida: '', preco: null, duzia: null, ex: [12.9, 10.9] },
  { id: 'detergente', nome: 'Detergente', cat: 'Produtos de limpeza', foto: 'detergente', desc: 'Para louça e bancada.', em: ['Mercado', 'Mercearia', 'Loja de utilidades'], junto: ['esponja', 'luva', 'borrifador'], busca: 'sabão louça', marca: '', medida: '', preco: null, duzia: null, ex: [15.9, 13.9] },
  { id: 'sanitario', nome: 'Limpador sanitário', cat: 'Produtos de limpeza', foto: 'sanitario', desc: 'Bico curvo, que chega embaixo da borda do vaso.', em: ['Mercado', 'Mercearia', 'Loja de utilidades'], junto: ['luva', 'escovacabo', 'higienico'], busca: 'vaso banheiro privada', marca: '', medida: '', preco: null, duzia: null, ex: [9.9, 8.5] },
  { id: 'sabonete', nome: 'Sabonete líquido', cat: 'Produtos de limpeza', foto: 'sabonete', desc: 'Para lavatório de casa ou de comércio.', em: ['Mercado', 'Mercearia', 'Loja de utilidades'], junto: ['higienico', 'desinfetante', 'copo'], busca: 'mão lavatório', marca: '', medida: '', preco: null, duzia: null, ex: [13.9, 12] },
  { id: 'borrifador', nome: 'Borrifador', cat: 'Produtos de limpeza', foto: 'borrifador', desc: 'Vazio, para diluir e aplicar produto. Também sai para planta.', em: ['Loja de utilidades', 'Material de construção', 'Pet shop'], junto: ['detergente', 'pazinha', 'luva'], busca: 'spray pulverizador frasco', marca: '', medida: '', preco: null, duzia: null, ex: [8.9, 7.5] },
  { id: 'saco', nome: 'Saco de lixo', cat: 'Lixo e reposição', foto: 'saco', desc: 'Preto, para lixeira de cozinha, banheiro e quintal.', opcoes: ['Pequeno', 'Médio', 'Grande'], em: ['Mercado', 'Mercearia', 'Loja de utilidades', 'Material de construção', 'Pet shop'], junto: ['cesto', 'pa', 'luva'], busca: 'sacola lixeira', marca: '', medida: '', preco: null, duzia: null, ex: [24.9, 21.9] },
  { id: 'cesto', nome: 'Cesto telado', cat: 'Lixo e reposição', foto: 'cesto', desc: 'Para papel e lixo seco.', em: ['Mercado', 'Loja de utilidades'], junto: ['saco', 'higienico', 'pazinha'], busca: 'lixeira', marca: '', medida: '', preco: null, duzia: null, ex: [17.9, 15.5] },
  { id: 'higienico', nome: 'Papel higiênico', cat: 'Lixo e reposição', foto: 'higienico', desc: 'Reposição de banheiro.', em: ['Mercado', 'Mercearia'], junto: ['sabonete', 'sanitario', 'saco'], busca: 'papel banheiro rolo', marca: '', medida: '', preco: null, duzia: null, ex: [19.9, 17.9] },
  { id: 'copo', nome: 'Copo de papel com tampa', cat: 'Lixo e reposição', foto: 'copo', desc: 'Para café e bebida quente.', em: ['Mercado', 'Mercearia', 'Loja de utilidades'], junto: ['higienico', 'saco', 'sabonete'], busca: 'copos descartável café', marca: '', medida: '', preco: null, duzia: null, ex: [29.9, 26.9] }
];

// Listas prontas: primeiro pedido sugerido por tipo de loja, o cliente ajusta depois. foto: arquivo em img/
const LISTAS = {
  'Mercado': { foto: 'mercado', itens: { 'vassoura|Piso interno': 6, 'rodo|Grande': 6, 'pa': 6, 'esponja': 24, 'desinfetante': 12, 'luva|M': 6, 'saco|Grande': 6 } },
  'Mercearia': { foto: 'mercearia', itens: { 'vassoura|Piso interno': 6, 'rodo|Pequeno': 6, 'esponja': 12, 'detergente': 6, 'desinfetante': 6, 'saco|Médio': 6 } },
  'Loja de utilidades': { foto: 'utilidades', itens: { 'vassoura|Piso interno': 12, 'rodo|Grande': 6, 'mop': 6, 'pa': 6, 'balde': 12, 'escovacabo': 6, 'borrifador': 6 } },
  'Material de construção': { foto: 'construcao', itens: { 'vassoura|Calçada': 12, 'escovao': 6, 'rodo|Grande': 12, 'balde': 12, 'luva|G': 6, 'escova': 6 } },
  'Pet shop': { foto: 'petshop', itens: { 'vassoura|Calçada': 6, 'pa': 6, 'escovao': 6, 'balde': 6, 'luva|M': 6, 'desinfetante': 6 } }
};
