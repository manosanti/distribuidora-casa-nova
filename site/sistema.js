// Miolo do sistema: conta do pedido, dias de entrega, Pix e conversa com o banco. As telas ficam em telas.js.
const CN = {};
{
const r2 = (n) => Math.round(n * 100) / 100, cents = (n) => Math.round(n * 100), pctDe = (c, p) => Math.round(c * Math.round(p * 100) / 10000);
const REGRAS = LOJA.regras, PRECOS = {};
for (const p of PRODUTOS) for (const o of p.opcoes || ['']) { const n = (v) => v && typeof v === 'object' ? v[o] ?? null : v ?? null, ex = LOJA.teste && n(p.preco) == null ? p.ex : null; PRECOS[p.id + (o ? '|' + o : '')] = [ex ? ex[0] : n(p.preco), ex ? ex[1] : n(p.duzia), true]; }

const faixa = (v, R = REGRAS) => (R.clube?.faixas || []).reduce((m, [de, p]) => de <= v && p > m ? p : m, 0);
const proxima = (v, R = REGRAS) => (R.clube?.faixas || []).filter(([de]) => de > v).sort((a, b) => a[0] - b[0])[0] || null;
// Mesma conta de interno.conta() no banco. Aqui é para mostrar na hora; quem vale é a do banco
function conta({ itens, modo, cidade, gasto = 0, temConta = false, pct = null, frete }, R = REGRAS) {
  const tq = {}; for (const i of itens) { const id = i.k.split('|')[0]; tq[id] = (tq[id] || 0) + i.q; }
  let s = 0, falta = 0, cheio = 0;
  const l = itens.map((i) => { const preco = i.u == null ? null : i.d != null && tq[i.k.split('|')[0]] >= 12 ? i.d : i.u; if (preco == null) falta++; else { s += cents(preco) * i.q; cheio += cents(i.u) * i.q; } return { ...i, preco }; });
  const p = pct ?? (temConta ? faixa(gasto + s / 100, R) : 0), cl = pctDe(s, p), ret = modo === 'retirada' ? pctDe(s, R.retirada || 0) : 0, c = R.cidades[cidade];
  const fr = modo === 'retirada' ? 0 : frete !== undefined ? frete : c?.frete == null ? null : c.gratis != null && s >= cents(c.gratis) ? 0 : c.frete, t = s - cl - ret + cents(fr || 0);
  return { itens: l, subtotal: s / 100, falta, eco: (cheio - s) / 100, clubePct: p, clube: cl / 100, retirada: ret / 100, frete: fr, total: t / 100, sinal: modo === 'entrega' ? pctDe(t, R.sinal || 0) / 100 : 0 };
}

const FIXOS = ['01-01', '04-21', '05-01', '09-07', '10-12', '11-02', '11-15', '11-20', '12-25'];
const hoje = () => new Date().toLocaleDateString('sv-SE', { timeZone: 'America/Sao_Paulo' }), mais = (d, n) => { const x = new Date(d + 'T12:00:00Z'); x.setUTCDate(x.getUTCDate() + n); return x.toISOString().slice(0, 10); }, dow = (d) => new Date(d + 'T12:00:00Z').getUTCDay();
const diaOk = (c, d, R = REGRAS) => !!R.cidades[c]?.dias?.includes(dow(d)) && d >= mais(hoje(), R.antecedencia ?? 1) && d <= mais(hoje(), 60) && !FIXOS.includes(d.slice(5)) && !(R.folgas || []).includes(d);
const diasDe = (c, n = 4, R = REGRAS) => { const v = []; for (let i = 0; i <= 60 && v.length < n; i++) { const d = mais(hoje(), i); if (diaOk(c, d, R)) v.push(d); } return v; };
const SEM = ['domingo', 'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado'], junta = (a) => a.length > 1 ? a.slice(0, -1).join(', ') + ' e ' + a.at(-1) : a[0] || '';
const rotaDe = (c, R = REGRAS) => junta((R.cidades[c]?.dias || []).map((d) => SEM[d])), br = (d) => d.slice(8, 10) + '/' + d.slice(5, 7);

// Pix copia e cola (BR Code estático, manual do Banco Central)
function pix(valor, id, R = REGRAS) {
  const c = (i, v) => i + String(v.length).padStart(2, '0') + v, lim = (s, n) => s.normalize('NFD').replace(/[^\x20-\x7e]/g, '').slice(0, n).trim(), P = R.pix || {};
  let t = c('00', '01') + c('26', c('00', 'br.gov.bcb.pix') + c('01', P.chave)) + '52040000' + '5303986' + (valor ? c('54', valor.toFixed(2)) : '') + '5802BR' + c('59', lim(P.nome, 25)) + c('60', lim(P.cidade || 'Itaquaquecetuba', 15)) + c('62', c('05', id ? 'CASANOVA' + id : '***')) + '6304', k = 0xffff;
  for (const x of t) { k ^= x.charCodeAt(0) << 8; for (let i = 0; i < 8; i++) k = k & 0x8000 ? (k << 1 ^ 0x1021) & 0xffff : k << 1 & 0xffff; }
  return t + k.toString(16).toUpperCase().padStart(4, '0');
}

// ---------- conversa com o banco ----------
const B = LOJA.banco || {}, modo = B.url ? 'real' : LOJA.teste ? 'demo' : 'zap', SK = 'casanova-sessao';
const le = (k) => { try { return JSON.parse(localStorage.getItem(k)); } catch { return null; } }, grava = (k, v) => { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, JSON.stringify(v)); } catch {} };
let S = le(SK), renova = null;
const erro = (c) => Object.assign(new Error(c), { c });
async function web(cam, corpo, { metodo = 'POST', tk } = {}) {
  let r; try { r = await fetch(B.url.replace(/\/$/, '') + cam, { method: metodo, headers: { apikey: B.chave, 'Content-Type': 'application/json', ...(tk ? { Authorization: 'Bearer ' + tk } : {}) }, body: JSON.stringify(corpo || {}), signal: AbortSignal.timeout(15000) }); } catch { throw erro('fora'); }
  const j = await r.json().catch(() => null); if (r.ok) return j;
  if (r.status >= 500) throw erro('fora'); throw Object.assign(erro(j?.error_code || j?.message || j?.msg || 'fora'), { st: r.status });
}
const guarda = (j) => { S = { a: j.access_token, r: j.refresh_token, ate: Date.now() + (j.expires_in - 60) * 1000 }; grava(SK, S); }, larga = () => { S = null; grava(SK, null); };
async function token() {
  if (!S) return null; if (Date.now() < S.ate) return S.a;
  renova ||= web('/auth/v1/token?grant_type=refresh_token', { refresh_token: S.r }).then(guarda, (e) => { if (e.st) larga(); else throw e; }).finally(() => { renova = null; });
  await renova; return S?.a || null;
}
const email = (w) => w + '@' + (B.dominio || 'clientes.santicode.com.br');
const real = {
  chama: async (f, p) => { try { return await web('/rest/v1/rpc/' + f, { p: p || {} }, { tk: await token() }); } catch (e) { if (e.st === 401) { larga(); throw erro('entrar'); } throw e; } },
  entra: async (w, s) => guarda(await web('/auth/v1/token?grant_type=password', { email: email(w), password: s })),
  cadastra: async (w, s) => { const j = await web('/auth/v1/signup', { email: email(w), password: s }); if (!j.access_token) throw erro('user_already_exists'); guarda(j); },
  senha: async (s) => { await web('/auth/v1/user', { password: s }, { metodo: 'PUT', tk: await token() }); await real.chama('senha_trocada'); },
  sai: async () => { const t = S?.a; larga(); if (t) web('/auth/v1/logout?scope=local', {}, { tk: t }).catch(() => {}); }, logado: () => !!S
};
const nada = () => Promise.reject(erro('fora'));
Object.assign(CN, { modo, REGRAS, PRECOS, conta, faixa, proxima, hoje, mais, dow, diaOk, diasDe, rotaDe, junta, SEM, br, pix, erro, le, grava, r2 });
CN.api = modo === 'real' ? real : modo === 'demo' ? criaDemo(CN) : { chama: nada, entra: nada, cadastra: nada, senha: nada, sai: async () => {}, logado: () => false };
CN.poeRegras = (v) => { for (const k of Object.keys(REGRAS)) delete REGRAS[k]; Object.assign(REGRAS, v); };
}
