// Sağlık (veri biçimi uyarısı) fikstürlerini üretir: node tests/fixtures/saglik/uret.js  (s*/ klasörlerini yeniden yazar)
// 8 ANONİM senaryo: her biri kendi kök klasörü (Okuyucu.new(<kok>)): sN_ad/C--Anon-proje/<uuid>.jsonl. Gerçek ad/yol/başlık YOK.
// Zaman damgaları sabit (2026-11-25); testler "şimdi"yi dosya mtime'ından türetir. Beklenenler tests/test_saglik_fikstur.gd içinde.
const fs = require('fs'), path = require('path');
const KOK = __dirname;
for (const d of fs.readdirSync(KOK)) if (/^s\d_/.test(d)) fs.rmSync(path.join(KOK, d), { recursive: true, force: true });
const BS = String.fromCharCode(92), CWD = 'C:' + BS + 'Anon' + BS + 'proje';
let n = 0;
function oturum(ad, surum) {
  const sid = 'a' + String(++n).padStart(7, '0') + '-0000-4000-8000-000000000001';
  let prev = null, k = 0;
  const uuid = () => '00000000-0000-4000-8000-' + String(++k + n * 1000).padStart(12, '0');
  const ts = (i) => '2026-11-25T10:' + String(Math.floor(i / 60) % 60).padStart(2, '0') + ':' + String(i % 60).padStart(2, '0') + '.000Z';
  let i = 0;
  const ek = (tip, o, extra) => {
    const u = uuid();
    const bas = { parentUuid: prev, isSidechain: false };
    if (tip === 'user') { bas.promptId = 'p'; bas.type = 'user'; }
    const s = JSON.stringify(Object.assign(bas, o, tip === 'user' ? {} : { type: tip }, { uuid: u, timestamp: ts(i += 5) }, extra || {}, { cwd: CWD, sessionId: sid, version: surum || '2.1.330' }));
    prev = u; return s;
  };
  const insan = (t) => ek('user', { message: { role: 'user', content: t } }, { origin: { kind: 'human' } });
  const asist = (t, usage, son) => ek('assistant', { message: { model: 'claude-x', id: 'm' + k, type: 'message', role: 'assistant', content: [{ type: 'text', text: t }], stop_reason: son ? 'end_turn' : null, ...(usage === false ? {} : { usage: { input_tokens: 100, output_tokens: 50, cache_read_input_tokens: 1000, cache_creation_input_tokens: 200 } }) } });
  const arac = (ad2) => ek('assistant', { message: { model: 'claude-x', id: 'm' + k, type: 'message', role: 'assistant', content: [{ type: 'tool_use', id: 'tu' + k, name: ad2, input: {} }], stop_reason: 'tool_use', usage: { input_tokens: 100, output_tokens: 20, cache_read_input_tokens: 1000, cache_creation_input_tokens: 0 } } });
  const sonuc = (t) => ek('user', { message: { role: 'user', content: [{ tool_use_id: 'tu', type: 'tool_result', content: [{ type: 'text', text: t || 'ok' }] }] } }, { toolUseResult: [{ type: 'text', text: 'ok' }] });
  return { sid, ek, insan, asist, arac, sonuc };
}
function yaz(klasor, sid, satirlar, sonsuz_yeni_satir) {
  const dir = path.join(KOK, klasor, 'C--Anon-proje');
  fs.mkdirSync(dir, { recursive: true });
  const govde = satirlar.join('\n') + (sonsuz_yeni_satir === false ? '' : '\n');
  fs.writeFileSync(path.join(dir, sid + '.jsonl'), govde);
}
function tur(o, say, uretici) { const L = []; for (let j = 0; j < say; j++) L.push(uretici(j)); return L; }

// 1) sağlam küçük oturum
{ const o = oturum(); const L = [o.insan('anonim istek'), o.arac('Bash'), o.sonuc(), o.arac('Read'), o.sonuc(), o.asist('anonim yanit', true, true)]; yaz('s1_saglam', o.sid, L); }

// 2) %10 bozuk satır (300 satır, 29 bozuk: kesik JSON / çöp)
{ const o = oturum(); const L = [o.insan('anonim istek')];
  for (let j = 1; j < 300; j++) {
    const s = j % 2 ? o.arac('Bash') : o.sonuc();
    L.push(j % 10 === 0 ? (j % 20 === 0 ? s.slice(0, Math.floor(s.length / 2)) : 'bu satir json degil ' + j) : s);
  }
  L.push(o.asist('anonim yanit', true, true)); yaz('s2_bozuk', o.sid, L); }

// 3) bilinmeyen türler (%40): sağlam JSON ama tanınmayan "type"
{ const o = oturum(); const L = [o.insan('anonim istek')];
  for (let j = 1; j < 300; j++) {
    if (j % 5 < 2) L.push(JSON.stringify({ type: j % 2 ? 'zeta-olay' : 'kuark-sinyal', sessionId: o.sid, timestamp: '2026-11-25T10:30:00.000Z', veri: { j } }));
    else L.push(j % 2 ? o.arac('Bash') : o.sonuc());
  }
  L.push(o.asist('anonim yanit', true, true)); yaz('s3_bilinmeyen', o.sid, L); }

// 4) \u0000 kaçışlı satır (geçerli JSON; metin içinde kaçışlı NUL)
{ const o = oturum(); const L = [o.insan('anonim istek'), o.arac('Bash'), o.sonuc('onc\u0000esi sonrasi'), o.asist('nul\u0000lu yanit', true, false), o.arac('Read'), o.sonuc(), o.asist('anonim yanit', true, true)]; yaz('s4_nul', o.sid, L); }

// 5) boş dosya
{ const o = oturum(); yaz('s5_bos', o.sid, [], false); }

// 6) yarım yazılmış son satır (sonunda satır sonu yok, JSON kesik)
{ const o = oturum(); const son = o.asist('yarim kalacak yanit', true, true); const L = [o.insan('anonim istek'), o.arac('Bash'), o.sonuc(), son.slice(0, Math.floor(son.length * 0.6))]; yaz('s6_yarim', o.sid, L, false); }

// 7) 1,5 MB tek satır (KUYRUK_BAYT = 1 MB'ı aşar), dosyanın sonunda
{ const o = oturum(); const L = [o.insan('anonim istek'), o.arac('Bash'), o.sonuc('x'.repeat(1500000)), ]; yaz('s7_dev_satir', o.sid, L); }

// 8) gelecek sürüm: version 9.9.9 + yeni alanlar + assistant satırında usage yok (kanarya)
{ const o = oturum(undefined, '9.9.9'); const yeni = (s) => JSON.stringify(Object.assign(JSON.parse(s), { yeniAlan: { x: 1, y: [1, 2, 3] }, gelecekBayrak: true }));
  const L = [yeni(o.insan('anonim istek'))]; for (let j = 1; j < 60; j++) L.push(yeni(o.asist('yanit ' + j, false, false))); L.push(yeni(o.asist('anonim yanit', false, true))); yaz('s8_gelecek', o.sid, L); }
console.log('tamam');
