// Ofis v4 bildirim sesleri: kodla uretilen ozgun WAV'lar -> ses/*.wav  (harici paket yok)
// Calistir: node tools/gen_ses.js
const fs = require('fs'), path = require('path');
const SR = 44100;
const out = path.join(__dirname, '..', 'ses');
fs.mkdirSync(out, { recursive: true });

// Yumusak can: temel + hafif harmonikler; ust harmonikler daha hizli soner
function can(buf, t0, f, sure, genlik) {
  const parcalar = [[1, 1.0, 1.0], [2, 0.32, 1.7], [3, 0.12, 2.6], [4.1, 0.06, 3.6]]; // oran, genlik, sonum carpani
  const n = Math.floor(sure * SR), basla = Math.floor(t0 * SR);
  for (let i = 0; i < n && basla + i < buf.length; i++) {
    const t = i / SR;
    const atak = Math.min(1, t / 0.006);
    let v = 0;
    for (const [oran, g, sc] of parcalar) v += g * Math.sin(2 * Math.PI * f * oran * t) * Math.exp(-t * (4.2 * sc) / sure * 1.6);
    buf[basla + i] += v * atak * genlik;
  }
}
function tik(buf, t0, f, sure, genlik) {
  const n = Math.floor(sure * SR), basla = Math.floor(t0 * SR);
  for (let i = 0; i < n && basla + i < buf.length; i++) {
    const t = i / SR;
    const ff = f * (1 - 0.25 * t / sure);
    buf[basla + i] += Math.sin(2 * Math.PI * ff * t) * Math.exp(-t * 38) * Math.min(1, t / 0.002) * genlik;
  }
}
function yaz(ad, buf) {
  // kuyruk kisaltma (tiklama olmasin) + normalize (tepe ~ -3 dBFS)
  const son = Math.min(buf.length, 400);
  for (let i = 0; i < son; i++) buf[buf.length - 1 - i] *= i / son;
  let tepe = 0; for (const v of buf) tepe = Math.max(tepe, Math.abs(v));
  const k = Math.pow(10, -3 / 20) / tepe;
  const data = Buffer.alloc(44 + buf.length * 2);
  data.write('RIFF', 0); data.writeUInt32LE(36 + buf.length * 2, 4); data.write('WAVE', 8);
  data.write('fmt ', 12); data.writeUInt32LE(16, 16); data.writeUInt16LE(1, 20); data.writeUInt16LE(1, 22);
  data.writeUInt32LE(SR, 24); data.writeUInt32LE(SR * 2, 28); data.writeUInt16LE(2, 32); data.writeUInt16LE(16, 34);
  data.write('data', 36); data.writeUInt32LE(buf.length * 2, 40);
  for (let i = 0; i < buf.length; i++) data.writeInt16LE(Math.round(Math.max(-1, Math.min(1, buf[i] * k)) * 32767), 44 + i * 2);
  fs.writeFileSync(path.join(out, ad + '.wav'), data);
  console.log(ad + '.wav', (buf.length / SR).toFixed(2) + ' sn', 'tepe -3 dBFS');
}
const yeni = (sn) => new Float64Array(Math.floor(sn * SR));

// bekliyor: sicak 3 notali can (G4 - C5 - E5), ~0.9 sn
let b = yeni(0.9);
can(b, 0.00, 392.0, 0.55, 0.8); can(b, 0.16, 523.25, 0.55, 0.85); can(b, 0.32, 659.25, 0.58, 1.0);
yaz('bekliyor', b);
// bitti: 2 nota (E5 - C5 asagi, "tamam"), ~0.6 sn
b = yeni(0.6);
can(b, 0.00, 659.25, 0.4, 0.85); can(b, 0.17, 523.25, 0.43, 1.0);
yaz('bitti', b);
// isci_bitti: yumusak tik, ~0.2 sn
b = yeni(0.2); tik(b, 0.0, 880, 0.2, 1.0);
yaz('isci_bitti', b);
// takildi: alcak tek nota, ~0.5 sn
b = yeni(0.5); can(b, 0.0, 196.0, 0.5, 1.0);
yaz('takildi', b);
