// node ci/worker_test.mjs <old worker.mjs> <new worker.mjs>
// 1. the old and the new server answer every old /ban route the same and keep the same things
// 2. /ban/approve: only what the owner ticked, only with a real login
// No network: fetch is replaced, KV lives in memory.
import { pathToFileURL } from 'url';
const load = async (f) => (await import(pathToFileURL(f).href)).default;
const O = await load(process.argv[2]), N = await load(process.argv[3]);
const KV = () => {
  const m = new Map(), md = new Map();
  return {
    m, get: async k => m.has(k) ? m.get(k) : null, put: async (k, v, o) => { m.set(k, String(v)); md.set(k, o && o.metadata); },
    delete: async k => { m.delete(k); }, getWithMetadata: async k => ({ value: m.get(k) ?? null, metadata: md.get(k) ?? null }),
    list: async ({ prefix = '' } = {}) => ({ keys: [...m.keys()].filter(k => k.startsWith(prefix)).sort().map(name => ({ name, metadata: md.get(name) })), list_complete: true }),
  };
};
globalThis.fetch = async (u, o) => {
  if (!String(u).includes('accounts:lookup')) throw Error('no network in this test');
  const t = JSON.parse(o.body).idToken;
  return Response.json(t.startsWith('good-') ? { users: [{ localId: t.slice(5) }] } : { error: { message: 'INVALID_ID_TOKEN' } });
};
const T = 1.8e12; Date.now = () => T; Math.random = () => 0.4;
const env = () => ({ KV: KV(), ADMIN_PASS: 'pw' });
const call = async (w, e, p, b) => {
  const r = await w.fetch(new Request('https://x.dev' + p, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ app: 'second', ...b }) }), e, { waitUntil() {} });
  const t = await r.text(); let j; try { j = JSON.parse(t); } catch { j = t; }
  return { s: r.status, j };
};
let ok = 0, bad = 0;
const is = (n, c, x) => { if (c) ok++; else { bad++; console.log('FAIL', n, JSON.stringify(x)); } };
const P = { pass: 'pw' }, dump = e => JSON.stringify([...e.KV.m]);
const seq = [
  ['/ban/seen', { dev: 'd1', id: 'u1', sid: '300400', name: 'A' }], ['/ban/seen', { dev: 'd2', id: 'u2', sid: '777' }], ['/ban/seen', { dev: 'o', id: 'own', sid: '143' }],
  ['/ban/role', { ...P, id: '300400', roles: ['CS', 'Host'] }], ['/ban/role', { ...P, id: '777', role: 'BD' }], ['/ban/role', { id: '777', role: 'CEO' }], ['/ban/seen', { dev: 'd2', id: 'u2', sid: '777' }],
  ['/ban/team', { dev: 'd1', id: 'u1', sid: '300400' }], ['/ban/team', { dev: 'd1', id: 'u1', sid: '300400', give: '777', role: 'Host' }], ['/ban/team', { dev: 'd1', id: 'u1', sid: '300400', give: '777', role: '' }],
  ['/ban/gold', { ...P, id: '777', gold: 500 }], ['/ban/seen', { dev: 'd2', id: 'u2', sid: '777' }], ['/ban/seen', { dev: 'd2', id: 'u2', sid: '777' }],
  ['/ban/vip', { ...P, id: '777', vip: 3, days: 5 }], ['/ban/seen', { dev: 'd2', id: 'u2', sid: '777' }],
  ['/ban/set', { ...P, id: '777', on: true, devices: true }], ['/ban/seen', { dev: 'd2', id: 'u2', sid: '777' }], ['/ban/set', { ...P, id: '777', on: false, devices: true }], ['/ban/seen', { dev: 'd2', id: 'u2', sid: '777' }],
  ['/ban/rstock', { ...P, rid: '777', add: 10000, pin: '1234', name: 'R' }], ['/ban/rpin', { ...P, rid: '777', pin: '1234' }], ['/ban/rme', { rid: '777', pin: '1234' }],
  ['/ban/rsend', { rid: '777', pin: '1234', to: '300400', gold: 100 }], ['/ban/seen', { dev: 'd1', id: 'u1', sid: '300400' }], ['/ban/rvstock', { ...P, rid: '777', kind: 'vip', lv: 1, n: 2, add: 2 }], ['/ban/rvsend', { rid: '777', pin: '1234', to: '300400', kind: 'vip', lv: 1 }],
  ['/ban/rgive', { rid: '777', pin: '1234', sub: '300400', gold: 10 }], ['/ban/rkick', { rid: '777', pin: '1234', to: '300400' }], ['/ban/rcheck', { rid: '777', pin: '1' }], ['/ban/rall', P],
  ['/ban/payout', { id: '777', name: 'x', acc: '1' }], ['/ban/hostapply', { id: '777', name: 'x' }], ['/ban/hostlist', P], ['/ban/payouts', P],
  ['/ban/myinfo', { uid: 'u1', id: 'u1', sid: '300400', name: 'A', city: 'L' }], ['/ban/myphone', { id: '300400', sid: '300400', phone: '1' }], ['/ban/phones', P], ['/ban/pinfo', P], ['/ban/salary', P], ['/ban/luck', P],
  ['/ban/allow', { ...P, dev: 'd1', n: 3 }], ['/ban/delreqs', P], ['/ban/staff', P], ['/ban/teamlog', P], ['/ban/list', P], ['/ban/list', { ...P, id: 'u1' }], ['/ban/iap', { token: 'x' }], ['/ban/wheel', { g: 'x' }],
  ['/ban/role', { ...P, id: '777', role: '' }], ['/ban/nothing', P], ['/ban/nothing', {}], ['/owner?pass=pw', {}],
];
const eo = env(), en = env();
for (const [p, b] of seq) { const a = await call(O, eo, p, b), c = await call(N, en, p, b); is('same ' + p, JSON.stringify(a) === JSON.stringify(c), [a, c]); }
is('coins really moved in this test', dump(eo).includes('goldlog') && JSON.parse(eo.KV.m.get('ban:second:rs:777') || '{}').gold !== 10000, eo.KV.m.get('ban:second:rs:777'));
for (const [p, b] of [['/ban/setconfig', { ...P, config: { x: 1, gamesOff: ['Q'] } }], ['/ban/config', {}]]) {
  const a = await call(O, eo, p, b), c = await call(N, en, p, b);
  is(p + ' says approve works', c.j.config.lentApprove === true, c); delete c.j.config.lentApprove;
  is('same ' + p, JSON.stringify(a) === JSON.stringify(c), [a, c]);
}
is('settings need the password', (await call(N, en, '/ban/setconfig', { config: { lent: {} } })).s === 403);
is('flag is not stored', !en.KV.m.get('ban:second:config').includes('lentApprove'));
is('same storage', dump(eo) === dump(en));

const e = env(), A = async b => (await call(N, e, '/ban/approve', b)).j;
await call(N, e, '/ban/setconfig', { ...P, config: { lent: { u1: { s: '300400', p: ['ban', 'ok:Host', 'ok:BD', 'ok:Manager'] }, u3: { s: '300500', p: ['ban'] } } } });
await call(N, e, '/ban/role', { ...P, id: '300400', roles: ['CS', 'Host'] });
const g = { tok: 'good-u1', give: '555', role: 'BD' };
let r = await A(g);
is('approve', r.ok && r.roles.join() === 'BD,Agency,Agent,Host', r);
is('the phone gets it', (await call(N, e, '/ban/seen', { dev: 'z', id: 'u5', sid: '555' })).j.roles[0] === 'BD');
is('owner sees it', (await call(N, e, '/ban/staff', P)).j.staff['555'] === 'BD, Agency, Agent, Host' && (await call(N, e, '/ban/teamlog', P)).j.log[0].by === '300400');
const refuse = async (n, b, w) => { const before = dump(e), r = await A(b); is(n, r.ok === false && String(r.error).includes(w) && before === dump(e), r); };
await refuse('no login', { ...g, tok: undefined }, 'Update');
await refuse('false login with the right phone and ID', { ...g, tok: 'bad', id: 'u1', sid: '300400', dev: 'd1' }, 'Login');
await refuse('post not ticked', { ...g, role: 'Reseller' }, 'did not give');
await refuse('only ban power', { ...g, tok: 'good-u3' }, 'did not give');
for (const u of ['u9', '__proto__', 'constructor']) await refuse('nobody ' + u, { ...g, tok: 'good-' + u }, 'did not give');
await refuse('unknown post', { ...g, role: 'King' }, 'Wrong');
await refuse('the owner', { ...g, give: '143' }, 'Wrong');
await refuse('himself', { ...g, give: '300400' }, 'Wrong');
await refuse('empty', {}, 'Wrong');
await refuse('another one with powers', { ...g, give: '300500' }, 'special powers');
await call(N, e, '/ban/role', { ...P, id: '600', roles: ['Admin'] }); await refuse('bigger', { ...g, give: '600' }, 'smaller power');
await call(N, e, '/ban/role', { ...P, id: '601', roles: ['CS'] }); await refuse('same', { ...g, give: '601' }, 'smaller power');
r = await A({ ...g, role: 'Manager', give: '556' }); is('Manager brings no Reseller', r.ok && r.roles[0] === 'Manager' && !r.roles.join().includes('Reseller'), r);
await call(N, e, '/ban/role', { ...P, id: '602', roles: ['Sub Reseller'] }); r = await A({ ...g, give: '602' }); is('keeps what was there', r.ok && r.roles.includes('Sub Reseller'), r);
await call(N, e, '/ban/setconfig', { ...P, config: { lent: {} } }); await refuse('power taken back', { ...g, give: '557' }, 'did not give');
console.log(ok + ' ok, ' + bad + ' failed');
process.exit(bad ? 1 : 0);
