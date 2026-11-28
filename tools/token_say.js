// Bagimsiz token sayaci: Claude Code transcriptlerini (salt okur) akisla tarar.
// Kullanim: node tools/token_say.js [--kok <yol>] [--gun YYYY-MM-DD]
const fs = require('fs');
const path = require('path');
const os = require('os');
const readline = require('readline');

const args = process.argv.slice(2);
function arg(ad, vars) { const i = args.indexOf(ad); return i >= 0 && args[i + 1] ? args[i + 1] : vars; }
const KOK = arg('--kok', path.join(os.homedir(), '.claude', 'projects'));

function yerelTarih(d) {
  const p = (n) => String(n).padStart(2, '0');
  return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate());
}
const GUN = arg('--gun', yerelTarih(new Date()));

function haftaBasi(tarih) { // pazartesi
  const [y, m, g] = tarih.split('-').map(Number);
  const d = new Date(y, m - 1, g);
  const k = (d.getDay() + 6) % 7;
  d.setDate(d.getDate() - k);
  return yerelTarih(d);
}
function gunEkle(tarih, n) {
  const [y, m, g] = tarih.split('-').map(Number);
  return yerelTarih(new Date(y, m - 1, g + n));
}
function modelKisa(m) {
  const s = String(m || '').toLowerCase();
  for (const a of ['fable', 'opus', 'sonnet', 'haiku']) if (s.includes(a)) return a;
  return 'diger';
}
function dosyalar(dir, cikti) {
  let ogeler;
  try { ogeler = fs.readdirSync(dir, { withFileTypes: true }); } catch (e) { return; }
  for (const o of ogeler) {
    const p = path.join(dir, o.name);
    if (o.isDirectory()) dosyalar(p, cikti);
    else if (o.isFile() && o.name.endsWith('.jsonl')) cikti.push(p);
  }
}
const yeni = () => ({ token: 0, cr: 0, istek: 0 });
function ekle(h, k, t, cr) {
  if (!h[k]) h[k] = yeni();
  h[k].token += t; h[k].cr += cr; h[k].istek += 1;
}

async function main() {
  const t0 = Date.now();
  const liste = [];
  dosyalar(KOK, liste);
  const gorulen = new Map(); // anahtar -> {dosyalar:Set, token}
  const sonuc = {
    tum: yeni(), bugun: yeni(), son7: {}, hafta: {},
    model: { tum: {}, bugun: {} }, yonetici: { tum: yeni(), bugun: yeni() }, isci: { tum: yeni(), bugun: yeni() },
    oturum: {}, proje: {}, kopya: { anahtar_say: 0, token: 0 },
    dosya_ici_tekil: { istek: 0, token: 0 },
    sure_ms: 0, dosya_say: liste.length, satir_say: 0, hatali_satir: 0,
  };
  const dosyaIciSet = new Set(); // dosya + anahtar
  const bugunHafta = haftaBasi(GUN);
  const son7Gunler = []; for (let i = 6; i >= 0; i--) son7Gunler.push(gunEkle(GUN, -i));
  for (const g of son7Gunler) sonuc.son7[g] = yeni();

  for (const dosya of liste) {
    const rel = path.relative(KOK, dosya).split(path.sep);
    const proje = rel[0];
    const isci = rel.includes('subagents');
    let oturum;
    if (isci) { const i = rel.indexOf('subagents'); oturum = rel[i - 1]; }
    else oturum = path.basename(dosya, '.jsonl');
    const rl = readline.createInterface({ input: fs.createReadStream(dosya, { encoding: 'utf8' }), crlfDelay: Infinity });
    for await (const satir of rl) {
      if (!satir.trim()) continue;
      sonuc.satir_say++;
      let o;
      try { o = JSON.parse(satir); } catch (e) { sonuc.hatali_satir++; continue; }
      if (!o || o.type !== 'assistant' || !o.message || !o.message.usage) continue;
      const u = o.message.usage;
      const inp = u.input_tokens || 0, cc = u.cache_creation_input_tokens || 0,
        cr = u.cache_read_input_tokens || 0, out = u.output_tokens || 0;
      if ((inp + cc + cr + out) === 0 || o.message.model === '<synthetic>') continue;
      const anahtar = o.requestId || o.message.id;
      if (!anahtar) continue;
      const tok = inp + cc + out;
      // dosya-ici tekillestirme
      const dk = dosya + '\u0000' + anahtar;
      if (!dosyaIciSet.has(dk)) { dosyaIciSet.add(dk); sonuc.dosya_ici_tekil.istek++; sonuc.dosya_ici_tekil.token += tok; }
      let g = gorulen.get(anahtar);
      if (g) {
        if (!g.dosyalar.has(dosya)) { g.dosyalar.add(dosya); g.coklu = true; }
        continue;
      }
      gorulen.set(anahtar, { dosyalar: new Set([dosya]), token: tok, coklu: false });
      // say
      let gun = null;
      if (o.timestamp) { const d = new Date(o.timestamp); if (!isNaN(d)) gun = yerelTarih(d); }
      const m = modelKisa(o.message.model);
      const tur = isci ? 'isci' : 'yonetici';
      ekle({ x: sonuc.tum }, 'x', tok, cr);
      ekle(sonuc.model.tum, m, tok, cr);
      ekle(sonuc[tur], 'tum', tok, cr);
      ekle(sonuc.oturum, oturum, tok, cr);
      ekle(sonuc.proje, proje, tok, cr);
      if (gun) {
        if (gun === GUN) {
          ekle({ x: sonuc.bugun }, 'x', tok, cr);
          ekle(sonuc.model.bugun, m, tok, cr);
          ekle(sonuc[tur], 'bugun', tok, cr);
        }
        if (sonuc.son7[gun]) ekle(sonuc.son7, gun, tok, cr);
        ekle(sonuc.hafta, haftaBasi(gun), tok, cr);
      }
    }
  }
  // tum/bugun/yonetici/isci: ekle() yeni nesne yaratmadi; duzelt
  // (ekle({x:obj},'x') mevcut obj'yi degil yeni olusturmaz: x zaten var)
  for (const [, g] of gorulen) if (g.coklu) { sonuc.kopya.anahtar_say++; sonuc.kopya.token += g.token; }
  sonuc.oturum_ilk10 = Object.entries(sonuc.oturum)
    .sort((a, b) => b[1].token - a[1].token).slice(0, 10)
    .map(([ad, v]) => ({ oturum: ad, token: v.token, cr: v.cr, istek: v.istek }));
  delete sonuc.oturum;
  const proj = {};
  for (const [k, v] of Object.entries(sonuc.proje)) proj[k] = { token: v.token };
  sonuc.proje = proj;
  sonuc.gun = GUN; sonuc.hafta_basi = bugunHafta;
  sonuc.sure_ms = Date.now() - t0;
  const js = JSON.stringify(sonuc, null, 1);
  try { fs.writeFileSync(path.join(process.env.TEMP || os.tmpdir(), 'token_say.json'), js); } catch (e) { console.error('yazilamadi', e.message); }
  console.log(js);
}
main().catch((e) => { console.error(e); process.exit(1); });
