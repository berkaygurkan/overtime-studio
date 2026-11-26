// Puantaj test fikstürünü üretir: node tests/fixtures/puantaj/uret.js  (kok/ klasörünü yeniden yazar)
// Zaman: UTC (testler tz_sn=0 kullanır). D1 = 2026-11-24, D2 = 2026-11-25. Beklenen değerler tests/test_puantaj.gd içinde elle hesaplıdır.
const fs = require('fs'), path = require('path');
const KOK = path.join(__dirname, 'kok');
fs.rmSync(KOK, { recursive: true, force: true });
let n = 0;
const uuid = () => '00000000-0000-4000-8000-' + String(++n).padStart(12, '0');
const iso = (g, hh) => (g === 0 ? '2026-11-23T' : g === 1 ? '2026-11-24T' : '2026-11-25T') + hh + 'Z';
function yaz(yol, satirlar) { fs.mkdirSync(path.dirname(yol), { recursive: true }); fs.writeFileSync(yol, satirlar.join('\n') + '\n'); }
function oturum(sid, cwd, side) {
  let prev = null;
  const ek = (o, tip, ts, extra) => {
    const u = uuid();
    // gerçek anahtar sırası: kullanıcı satırında type message'dan ÖNCE; asistan/ek satırında SONRA (uzun satır sınıflaması buna dayanır)
    const bas = { parentUuid: prev, isSidechain: side };
    if (tip === 'user') { if (o.promptId) bas.promptId = o.promptId; bas.type = 'user'; }
    const s = JSON.stringify(Object.assign(bas, o, tip === 'user' ? {} : { type: tip }, { uuid: u, timestamp: ts }, extra || {}, { cwd, sessionId: sid }));
    prev = u; return s;
  };
  const insan = (ts, metin) => ek({ promptId: 'p', message: { role: 'user', content: metin } }, 'user', ts, { origin: { kind: 'human' } });
  const ilk = (ts, metin) => ek({ promptId: 'p', message: { role: 'user', content: metin } }, 'user', ts);          // işçi ilk istemi (origin yok)
  const arac = (ts, ad, girdi) => ek({ message: { model: 'claude-x', id: 'm' + n, type: 'message', role: 'assistant', content: [{ type: 'tool_use', id: 'tu' + n, name: ad, input: girdi || {} }], stop_reason: 'tool_use' } }, 'assistant', ts);
  const sonuc = (ts, uzun) => ek({ message: { role: 'user', content: [{ tool_use_id: 'tu', type: 'tool_result', content: [{ type: 'text', text: uzun ? 'x'.repeat(50000) : 'ok' }] }] } }, 'user', ts, { toolUseResult: [{ type: 'text', text: 'ok' }] });
  const metin = (ts, t, son) => ek({ message: { model: 'claude-x', id: 'm' + n, type: 'message', role: 'assistant', content: [{ type: 'text', text: t }], stop_reason: son ? 'end_turn' : null } }, 'assistant', ts);
  return { ek, insan, ilk, arac, sonuc, metin };
}
const PLAN = 'mcp__ccd_turn__update_plan', WRAP = 'mcp__ccd_turn__wrap_up';

// ---- S1: Alfa (başlık "alfa isi"), cwd C:\Test\alfa
{
  const sid = 's1111111-0000-4000-8000-000000000001', o = oturum(sid, 'C:\\Test\\alfa', false), L = [];
  L.push(JSON.stringify({ type: 'custom-title', customTitle: 'alfa isi', sessionId: sid }));
  L.push(JSON.stringify({ type: 'api-request', sessionId: sid, timestamp: iso(1, '20:59:00.000'), blob: 'x'.repeat(100) }));
  L.push(o.insan(iso(1, '21:00:00.000'), 'yap'));
  L.push(o.arac(iso(1, '21:00:30.000'), 'Bash'));
  L.push(o.sonuc(iso(1, '21:00:40.000')));
  L.push(o.arac(iso(1, '21:01:00.000'), PLAN, { items: [{ content: 'A', status: 'in_progress' }, { content: 'B', status: 'pending' }, { content: 'C', status: 'pending' }] }));
  L.push(o.sonuc(iso(1, '21:01:10.000'), true));   // uzun satır (>32 KB)
  L.push(o.arac(iso(1, '21:02:30.000'), 'Read'));
  L.push(o.sonuc(iso(1, '21:02:40.000')));
  L.push(o.arac(iso(1, '21:03:00.000'), PLAN, { advance: true }));
  L.push(o.sonuc(iso(1, '21:03:10.000')));
  L.push(o.metin(iso(1, '21:03:30.000'), 'calisiyorum', false));
  L.push(o.insan(iso(1, '21:04:00.000'), 'bir sey daha'));   // tur bitmeden yeni mesaj: T1 21:03:30'da kesilir
  L.push(o.ek({ attachment: { type: 'environment', snapshot: {} } }, 'attachment', iso(1, '21:04:10.000')));
  L.push(o.arac(iso(1, '21:06:00.000'), 'Bash'));
  L.push(o.sonuc(iso(1, '21:06:10.000')));
  L.push(o.arac(iso(1, '21:08:00.000'), PLAN, { done: [2, 3] }));
  L.push(o.sonuc(iso(1, '21:08:10.000')));
  L.push(o.arac(iso(1, '21:09:30.000'), WRAP, { recap: 'bitti', ask: '' }));
  L.push(o.sonuc(iso(1, '21:09:40.000')));
  L.push(o.metin(iso(1, '21:10:00.000'), 'tamam', true));  // T2 kapanır
  L.push(o.insan(iso(1, '23:59:00.000'), 'gece'));
  L.push(o.arac(iso(2, '00:01:00.000'), 'Bash'));
  L.push(o.sonuc(iso(2, '00:01:10.000')));
  L.push(o.metin(iso(2, '00:02:00.000'), 'tamam', true));  // T3 kapanır (gece yarısını geçti)
  L.push(o.ek({ message: { role: 'user', content: '<task-notification>\n<status>completed</status>\n</task-notification>' } }, 'user', iso(2, '00:30:00.000'), { origin: { kind: 'task-notification' } }));
  L.push(o.ek({ message: { role: 'user', content: 'Another Claude session sent a message' } }, 'user', iso(2, '00:30:30.000'), { origin: { kind: 'peer' }, isMeta: true }));
  L.push(o.arac(iso(2, '00:31:00.000'), PLAN, { items: [{ content: 'X', status: 'in_progress' }, { content: 'Y', status: 'pending' }] }));
  L.push(o.sonuc(iso(2, '00:31:10.000')));
  L.push(o.arac(iso(2, '00:35:00.000'), 'Grep'));
  L.push(o.sonuc(iso(2, '00:35:10.000')));
  L.push(o.arac(iso(2, '00:39:00.000'), WRAP, { recap: 'ok' }));
  L.push(o.sonuc(iso(2, '00:39:10.000')));
  L.push(o.metin(iso(2, '00:40:00.000'), 'tamam', true));  // T4 kapanır
  L.push(o.ek({ message: { role: 'user', content: '<command-name>/model</command-name>' } }, 'user', iso(2, '00:45:00.000')));
  L.push(o.ek({ message: { role: 'user', content: [{ type: 'text', text: '[Request interrupted by user]' }] } }, 'user', iso(2, '00:50:00.000')));
  yaz(path.join(KOK, 'C--Test-alfa', sid + '.jsonl'), L);
  // işçiler
  const isci = (ad, tip, desc, bitti, satirlar) => {
    const w = oturum(sid, 'C:\\Test\\alfa', true), WL = satirlar(w);
    yaz(path.join(KOK, 'C--Test-alfa', sid, 'subagents', 'agent-' + ad + '.jsonl'), WL);
    const meta = { agentType: tip, description: desc, isBuiltIn: false };
    if (bitti) meta.finished = true;
    fs.writeFileSync(path.join(KOK, 'C--Test-alfa', sid, 'subagents', 'agent-' + ad + '.meta.json'), JSON.stringify(meta));
  };
  isci('w1', 'uygulayici', 'Build thing', true, (w) => [
    w.ilk(iso(1, '21:02:00.000'), 'AMAC: yap'), w.arac(iso(1, '21:03:00.000'), 'Edit'), w.sonuc(iso(1, '21:03:10.000')),
    w.arac(iso(1, '21:05:00.000'), 'Edit'), w.sonuc(iso(1, '21:05:10.000')), w.arac(iso(1, '21:09:00.000'), 'Bash'),
    w.sonuc(iso(1, '21:10:00.000')), w.metin(iso(1, '21:12:00.000'), 'bitti', true)]);
  isci('w2', 'kidemli', 'Big job', true, (w) => [
    w.ilk(iso(1, '23:50:00.000'), 'AMAC: buyuk'), w.arac(iso(1, '23:55:00.000'), 'Bash'), w.sonuc(iso(1, '23:55:10.000')),
    w.arac(iso(2, '00:05:00.000'), 'Bash'), w.sonuc(iso(2, '00:05:10.000')), w.metin(iso(2, '00:10:00.000'), 'bitti', true)]);
}
// ---- S2: başlıksız, cwd C:\Test\gama (kat adı "gama")
{
  const sid = 's2222222-0000-4000-8000-000000000002', o = oturum(sid, 'C:\\Test\\gama', false), L = [];
  L.push(o.ek({ promptId: 'p', message: { role: 'user', content: [{ type: 'image', source: { type: 'base64', media_type: 'image/png', data: 'A'.repeat(40000) } }, { type: 'text', text: 'bak' }] } }, 'user', iso(1, '21:30:00.000'), { origin: { kind: 'human' } }));  // uzun insan satırı
  L.push(o.arac(iso(1, '21:35:00.000'), 'Grep'));
  L.push(o.sonuc(iso(1, '21:35:10.000')));
  L.push(o.metin(iso(1, '21:50:00.000'), 'u'.repeat(40000), true));   // uzun end_turn satırı
  L.push(o.insan(iso(2, '00:03:00.000'), 'yeni'));
  L.push(o.arac(iso(2, '00:08:00.000'), 'Bash'));
  L.push(o.sonuc(iso(2, '00:08:10.000')));
  L.push(o.metin(iso(2, '00:12:00.000'), 'bekle', false));
  L.push(o.insan(iso(2, '00:20:00.000'), 'devam'));            // T6 00:12'de kesilir
  L.push(o.arac(iso(2, '00:25:00.000'), 'Bash'));                 // son satır: T7 açık
  yaz(path.join(KOK, 'C--Test-gama', sid + '.jsonl'), L);
  const w = oturum(sid, 'C:\\Test\\gama', true);
  yaz(path.join(KOK, 'C--Test-gama', sid, 'subagents', 'agent-w3.jsonl'), [
    w.ilk(iso(2, '00:05:00.000'), 'AMAC: tara'), w.arac(iso(2, '00:06:00.000'), 'Read'), w.sonuc(iso(2, '00:06:10.000')),
    w.arac(iso(2, '00:07:00.000'), 'Read'), w.sonuc(iso(2, '00:07:10.000')), w.arac(iso(2, '00:08:00.000'), 'Read'),
    w.sonuc(iso(2, '00:08:10.000')), w.arac(iso(2, '00:09:00.000'), 'Glob'), w.sonuc(iso(2, '00:09:10.000')), w.metin(iso(2, '00:15:00.000'), 'sürüyor', false)]);
  fs.writeFileSync(path.join(KOK, 'C--Test-gama', sid, 'subagents', 'agent-w3.meta.json'), JSON.stringify({ agentType: 'tarayici', description: 'Scan' }));
}
// ---- S3: delta (cwd C:\Test\delta), D0 = 2026-11-23: uzun araç, boşluk kuralları, yeniden uyandırılan işçi
{
  const sid = 's3333333-0000-4000-8000-000000000003', o = oturum(sid, 'C:\\Test\\delta', false), L = [];
  L.push(o.insan(iso(0, '11:00:00.000'), 'uzun komut'));
  L.push(o.arac(iso(0, '11:00:30.000'), 'Bash'));
  L.push(o.sonuc(iso(0, '11:40:30.000')));      // 40 dk bekleyen araç: sayılır
  L.push(o.metin(iso(0, '11:41:00.000'), 'tamam', true));
  L.push(o.insan(iso(0, '12:00:00.000'), 'bosluk'));
  L.push(o.metin(iso(0, '12:01:00.000'), 'dusunuyorum', false));
  L.push(o.metin(iso(0, '12:30:00.000'), 'tamam', true));   // araç değil, 29 dk boşluk: 0
  L.push(o.insan(iso(0, '13:00:00.000'), 'cok uzun komut'));
  L.push(o.arac(iso(0, '13:00:10.000'), 'Bash'));
  L.push(o.sonuc(iso(0, '15:00:10.000')));      // 2 sa bekleyen araç: en çok 60 dk
  L.push(o.metin(iso(0, '15:00:20.000'), 'tamam', true));
  yaz(path.join(KOK, 'C--Test-delta', sid + '.jsonl'), L);
  const w = oturum(sid, 'C:\\Test\\delta', true);
  yaz(path.join(KOK, 'C--Test-delta', sid, 'subagents', 'agent-w4.jsonl'), [
    w.ilk(iso(0, '10:00:00.000'), 'AMAC: is'), w.metin(iso(0, '10:02:00.000'), 'calisiyor', false), w.metin(iso(0, '10:05:00.000'), 'bitti', true),
    w.ilk(iso(0, '15:00:00.000'), 'yeniden uyandirildi'), w.metin(iso(0, '15:03:00.000'), 'bitti', true)]);   // 5 sa uyku: 0
  fs.writeFileSync(path.join(KOK, 'C--Test-delta', sid, 'subagents', 'agent-w4.meta.json'), JSON.stringify({ agentType: 'uygulayici', description: 'Rewoke job', finished: true }));
}
console.log('fiksturler yazildi:', KOK);
