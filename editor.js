// Editor: abre a foto já com filme e ajustes sugeridos, diz o que mudou e deixa mexer em tudo.
import { FILMES, ZERO, criaMotor, mistura } from './motor.js';
import { medeCor, sugereFilme, sugereEdicao } from './sugere.js';
const $ = id => document.getElementById(id);
const AJUSTES = [['auto', 'Automático'], ['luz', 'Luz'], ['somb', 'Sombras'], ['real', 'Claros'], ['con', 'Contraste'], ['temp', 'Calor'], ['sat', 'Cor'], ['clar', 'Definição'], ['nit', 'Nitidez'], ['gira', 'Girar'], ['grao', 'Grão'], ['vinh', 'Vinheta']];
const MOLDURAS = [['', 'Sem'], ['branca', 'Branca'], ['polaroid', 'Polaroid'], ['preta', 'Preta'], ['negativo', 'Negativo'], ['data', 'Data']];
const MAX = 8192, GRANDE = 17e6, PECA = 2048, GUARDA = 12;     // o canvas do iPhone vai até 8192 x 8192. Foto grande sai em pedaços, pra não estourar a memória

export function criaEditor({ aoFechar, aoMudar }) {
  let rolo = [], i = -1, img = null, motor = null, telaGL = null, aba = 'filmes', aj = 'luz', original = false, blob = null, fila = 0, vez = 0;
  const f = () => rolo[i], filme = id => FILMES.find(x => x.id === id);
  const estado = p => JSON.stringify([p.filme, p.forca, p.ed, p.auto, p.mold, p.data]);

  async function guarda(c, info) {
    const p = document.createElement('canvas'), k = 200 / Math.max(c.width, c.height); p.width = Math.max(8, Math.round(c.width * k)); p.height = Math.max(8, Math.round(c.height * k));
    const x = p.getContext('2d', { willReadFrequently: true }); x.imageSmoothingQuality = 'high'; x.drawImage(c, 0, 0, p.width, p.height);
    const cor = medeCor(x.getImageData(0, 0, p.width, p.height).data), sf = sugereFilme(cor, info), se = sugereEdicao(cor, { ...info, filme: info.filme || sf.id });
    const cru = info.cru || await new Promise(r => c.toBlob(r, 'image/jpeg', .96)), W = info.w || c.width, H = info.h || c.height;
    const bq = document.createElement('canvas'), bg = document.createElement('canvas'); bq.width = Math.max(4, Math.round(p.width / 6)); bq.height = Math.max(4, Math.round(p.height / 6)); bq.getContext('2d').drawImage(p, 0, 0, bq.width, bq.height);
    bg.width = p.width; bg.height = p.height; const bx = bg.getContext('2d'); bx.imageSmoothingQuality = 'high'; bx.drawImage(bq, 0, 0, p.width, p.height);     // versão borrada: serve pra realçar o contraste local
    rolo.push({ cru, mini: p, borrao: bg, w: W, h: H, fonte: info.fonte, quando: info.quando || new Date(), sf, se, filme: info.filme || sf.id, forca: 100, ed: { ...se.ed }, auto: true, data: false, mold: '', hist: [] });
    if (rolo.length > GUARDA) rolo.shift();
    i = rolo.length - 1; img = null; c.width = c.height = 0;
    capinha();
  }
  const mp = p => { const k = Math.min(1, (p.saiu || 1e9) / Math.max(p.w, p.h)); return (p.w * p.h * k * k / 1e6).toFixed(1).replace('.', ',').replace(',0', '') + ' MP' + (p.fonte ? ', ' + p.fonte : ''); };
  const capinha = () => aoMudar(rolo.length ? rolo.at(-1).mini.toDataURL('image/jpeg', .8) : null);
  async function importa(arqs) {
    let n = 0;
    for (const a of arqs.slice(0, GUARDA)) {
      const u = URL.createObjectURL(a);
      try {
        const m = new Image(); m.src = u; await m.decode();
        // guarda o arquivo como veio, em tamanho cheio: aqui só precisa de uma cópia pequena pra medir a cor
        const w = m.naturalWidth, h = m.naturalHeight, k = Math.min(1, 800 / Math.max(w, h)), g = Math.min(1, MAX / Math.max(w, h)), c = document.createElement('canvas');
        c.width = Math.round(w * k); c.height = Math.round(h * k); const x = c.getContext('2d'); x.imageSmoothingQuality = 'high'; x.drawImage(m, 0, 0, c.width, c.height);
        await guarda(c, { quando: new Date(a.lastModified || Date.now()), cru: a, w: Math.round(w * g), h: Math.round(h * g) }); n++;
      } catch (e) { console.error(e); } finally { URL.revokeObjectURL(u); }
    }
    return n;
  }

  // desenha a foto com moldura e data num canvas 2D cujo lado maior é "lado"
  async function compoe(alvo, lado, cru, cheia, vale) {
    const p = f(), k = Math.min(1, lado / Math.max(p.w, p.h)), w = Math.round(p.w * k), h = Math.round(p.h * k), m = Math.min(w, h), M = p.mold;
    const b = M === 'negativo' ? [m * .02, m * .1] : M ? [m * .05, m * (M === 'polaroid' ? .05 : .05)] : [0, 0], bx = Math.round(b[0]), by = Math.round(b[1]), pe = M === 'polaroid' ? Math.round(m * .17) : by;
    const rec = { borrao: p.borrao, filme: cru ? FILMES[0] : mistura(filme(p.filme), p.forca), ed: cru ? ZERO : { ...p.ed }, seed: 13 };
    if (!cheia) motor({ fonte: img, w, h, ...rec });
    alvo.width = w + bx * 2; alvo.height = h + by + pe;
    const x = alvo.getContext('2d'); if (M) { x.fillStyle = M === 'preta' || M === 'negativo' ? '#0c0c0b' : '#fbfaf5'; x.fillRect(0, 0, alvo.width, alvo.height); }
    if (!cheia) x.drawImage(telaGL, bx, by);
    else {
      const t = document.createElement('canvas'), tx = t.getContext('2d'), a = rec.ed.gira * Math.PI / 180, cs = Math.cos(a), sn = Math.sin(a), as = w / h, z = cs + Math.max(as, 1 / as) * Math.abs(sn), M = 4, sw = cheia.width || cheia.naturalWidth, sh = cheia.height || cheia.naturalHeight;
      const de = (u, v) => { const X = (u - .5) * as, Y = v - .5; return [(cs * X + sn * Y) / z / as + .5, (-sn * X + cs * Y) / z + .5]; };       // mesma conta do giro no motor
      for (let y = 0; y < h; y += PECA) for (let X = 0; X < w; X += PECA) {
        const pw = Math.min(PECA, w - X), ph = Math.min(PECA, h - y), q = [[X, y], [X + pw, y], [X, y + ph], [X + pw, y + ph]].map(([i, j]) => de(i / w, j / h));
        const l = Math.max(0, Math.floor(Math.min(...q.map(o => o[0])) * sw) - M), r = Math.min(sw, Math.ceil(Math.max(...q.map(o => o[0])) * sw) + M), c = Math.max(0, Math.floor(Math.min(...q.map(o => o[1])) * sh) - M), d = Math.min(sh, Math.ceil(Math.max(...q.map(o => o[1])) * sh) + M);
        t.width = r - l; t.height = d - c; tx.drawImage(cheia, l, c, r - l, d - c, 0, 0, r - l, d - c);
        motor({ fonte: t, sobe: true, w: pw, h: ph, W: w, H: h, peca: [X / w, y / h, pw / w, ph / h], fat: [l / sw, c / sh, (r - l) / sw, (d - c) / sh], ...rec });
        x.drawImage(telaGL, bx + X, by + y);
        if (!X && !y && !x.getImageData(bx + 1, by + 1, 1, 1).data[3]) throw new Error('tela grande demais pra este aparelho');
        await new Promise(r => setTimeout(r)); if (!vale()) { t.width = 0; return false; }     // mexeu de novo: larga e recomeça
      }
      t.width = 0;
    }
    if (M === 'negativo') { x.fillStyle = '#f1ede2'; const n = Math.round(alvo.width / (by * .75)), pa = alvo.width / n; for (let j = 0; j < n; j++) for (const y of [by * .28, by + h + by * .28]) { x.beginPath(); x.roundRect(j * pa + pa * .26, y, pa * .48, by * .44, by * .09); x.fill(); } }
    if (p.data && !cru) {
      const q = p.quando, z = n => String(n).padStart(2, '0'), t = Math.round(m * .036);
      x.font = `600 ${t}px ui-monospace,Menlo,monospace`; x.textAlign = 'right'; x.fillStyle = '#ff9a3d'; x.shadowColor = '#c23b00'; x.shadowBlur = t * .35;
      x.fillText(`${z(q.getDate())} ${z(q.getMonth() + 1)} '${z(q.getFullYear() % 100)}`, bx + w - t * 1.3, by + h - t * 1.3); x.shadowBlur = 0;
    }
    return true;
  }
  const desenha = () => { if (img) compoe($('edTela'), 1200, original); }, grande = p => p.w * p.h > GRANDE;
  // o arquivo final fica pronto antes do toque: o iPhone só abre o compartilhar logo depois do toque
  function prepara() { blob = null; clearTimeout(fila); const v = ++vez; fila = setTimeout(async () => { const b = await exporta(() => v === vez); if (b && v === vez) blob = b; }, f() && grande(f()) ? 1300 : 400); }
  async function exporta(vale = () => true) {
    const c = document.createElement('canvas'), p = f();
    if (grande(p)) {
      let m = null;
      try {
        m = await createImageBitmap(p.cru); if (!vale()) return null;
        for (const lado of p.saiu ? [p.saiu] : [MAX, 4032]) {       // aparelho que não aguenta o tamanho cheio sai em 12 MP, e o texto diz isso
          try {
            if (!await compoe(c, lado, false, m, vale)) return null;
            const b = await new Promise(r => c.toBlob(r, 'image/jpeg', .92)); if (b) { if (lado < Math.max(p.w, p.h) && !p.saiu) { p.saiu = lado; controles(); } return b; }
          } catch (e) { console.error(e); }
        }
      } catch (e) { console.error(e); } finally { m?.close?.(); c.width = c.height = 0; desenha(); }
      p.saiu = 2400; controles();
    }
    compoe(c, p.saiu || 4032);
    const b = new Promise(r => c.toBlob(r, 'image/jpeg', .93)); desenha();
    const res = await b; c.width = c.height = 0; return res;
  }
  function lembra() { const p = f(), e = estado(p); if (p.hist.at(-1) !== e) p.hist.push(e); }
  function mudou() { lembra(); desenha(); prepara(); controles(); }

  function controles() {
    const p = f(), cap = s => s[0].toUpperCase() + s.slice(1);
    [...$('abas').children].forEach(b => b.setAttribute('aria-pressed', b.dataset.a === aba));
    $('edFilmes').hidden = aba !== 'filmes'; $('edAjustes').hidden = aba !== 'ajustes'; $('edMolduras').hidden = aba !== 'moldura';
    [...$('edFilmes').children].forEach(b => { b.setAttribute('aria-pressed', b.dataset.id === p.filme); b.classList.toggle('sug', b.dataset.id === p.sf.id); });
    [...$('edAjustes').children].forEach(b => { const k = b.dataset.k; b.setAttribute('aria-pressed', k === aj); b.classList.toggle('mexido', k === 'auto' ? p.auto : !!p.ed[k]); });
    [...$('edMolduras').children].forEach(b => { const k = b.dataset.k; b.setAttribute('aria-pressed', k === 'data' ? p.data : k === p.mold); });
    const N = document.querySelector('.nivel'), r = $('edNivel'), g = aj === 'gira', so = ['grao', 'vinh', 'clar', 'nit'].includes(aj);
    N.style.visibility = aba === 'moldura' || (aba === 'filmes' && p.filme === 'normal') ? 'hidden' : 'visible';
    if (aba === 'filmes') { r.min = 0; r.max = 100; r.step = 1; r.value = p.forca; } else { r.min = g ? -12 : so ? 0 : -100; r.max = g ? 12 : 100; r.step = g ? .1 : 1; r.value = p.ed[aj]; }
    $('edValor').textContent = rotulo(+r.value);
    $('edTxt').textContent = p.auto ? `${p.se.feito.length ? cap(p.se.feito.slice(0, 3).join(', ')) + '.' : 'A luz já tava boa.'} ${filme(p.filme).nome}${p.filme === p.sf.id ? ': ' + p.sf.por : ''}. ${mp(p)}` : 'Segura a foto pra ver o original. ' + mp(p);
    $('edAnt').hidden = i < 1; $('edProx').hidden = i >= rolo.length - 1; $('edDesfaz').disabled = p.hist.length < 2;
  }
  const rotulo = v => aba === 'filmes' ? v + '%' : aj === 'gira' ? `${v.toFixed(1).replace('.', ',')}°` : (v > 0 ? '+' : '') + v;

  async function abre(k = i) {
    if (!motor) { telaGL = document.createElement('canvas'); motor = criaMotor(telaGL); }
    i = k; $('foto').hidden = false; img = null;
    const p = f(), u = URL.createObjectURL(p.cru), m = new Image(); m.src = u;
    try { await m.decode(); } finally { URL.revokeObjectURL(u); }
    if (i !== k || f() !== p) return;
    [...$('edFilmes').children].forEach(b => {                    // miniatura de cada filme com a própria foto
      const c = b.firstChild; motor({ fonte: p.mini, borrao: p.borrao, w: p.mini.width, h: p.mini.height, filme: filme(b.dataset.id), ed: p.ed, seed: 13 });
      const a = 62 / 74, w = Math.min(p.mini.width, p.mini.height * a), h = w / a; c.getContext('2d').drawImage(telaGL, (p.mini.width - w) / 2, (p.mini.height - h) / 2, w, h, 0, 0, c.width, c.height);
    });
    if (grande(p)) {                                              // prévia leve; o tamanho cheio só entra na hora de salvar
      const c = document.createElement('canvas'), k = 2400 / Math.max(p.w, p.h); c.width = Math.round(p.w * k); c.height = Math.round(p.h * k); const x = c.getContext('2d'); x.imageSmoothingQuality = 'high'; x.drawImage(m, 0, 0, c.width, c.height); img = c;
    } else img = m;
    mudou();
    const b = $('edFilmes').querySelector('[aria-pressed=true]'); if (b) $('edFilmes').scrollLeft = b.offsetLeft - innerWidth / 2 + 33;
  }
  const fecha = () => { $('foto').hidden = true; clearTimeout(fila); aoFechar(); };

  for (const x of FILMES) { const b = document.createElement('button'), c = document.createElement('canvas'); c.width = 124; c.height = 148; b.append(c, x.nome); b.dataset.id = x.id; b.onclick = () => { f().filme = x.id; f().forca = 100; mudou(); }; $('edFilmes').append(b); }
  for (const [k, n] of AJUSTES) { const b = document.createElement('button'); b.textContent = n; b.dataset.k = k; b.onclick = () => { if (k === 'auto') { const p = f(); p.auto = !p.auto; p.ed = p.auto ? { ...p.se.ed } : { ...ZERO }; mudou(); } else { aj = k; controles(); } }; $('edAjustes').append(b); }
  for (const [k, n] of MOLDURAS) { const b = document.createElement('button'); b.textContent = n; b.dataset.k = k; b.onclick = () => { if (k === 'data') f().data = !f().data; else f().mold = k; mudou(); }; $('edMolduras').append(b); }
  [...$('abas').children].forEach(b => b.onclick = () => { aba = b.dataset.a; controles(); });
  $('edNivel').oninput = e => { let v = +e.target.value; if (aba === 'filmes') f().forca = v; else { if (Math.abs(v) < (aj === 'gira' ? .25 : 4)) v = 0; f().ed[aj] = v; f().auto = false; } desenha(); prepara(); $('edValor').textContent = rotulo(v); };
  $('edNivel').onchange = () => { lembra(); controles(); };
  $('edDesfaz').onclick = () => { const p = f(); if (p.hist.length < 2) return; p.hist.pop();[p.filme, p.forca, p.ed, p.auto, p.mold, p.data] = JSON.parse(p.hist.at(-1)); mudou(); };
  $('edApaga').onclick = () => { rolo.splice(i, 1); i = Math.min(i, rolo.length - 1); capinha(); if (rolo.length) { fecha(); } else { i = -1; fecha(); } };
  $('edAnt').onclick = () => abre(i - 1); $('edProx').onclick = () => abre(i + 1);
  const T = $('edTela'), solta = () => { if (original) { original = false; desenha(); } };
  T.onpointerdown = () => { original = true; desenha(); }; T.onpointerup = T.onpointercancel = T.onpointerleave = solta;
  $('edVolta').onclick = fecha;
  $('edSalva').onclick = async () => {
    const b = blob || await exporta(), arq = new File([b], `enquadra-${Date.now()}.jpg`, { type: 'image/jpeg' });
    if (navigator.canShare?.({ files: [arq] })) { try { await navigator.share({ files: [arq] }); return; } catch (e) { if (e.name === 'AbortError') return; if (e.name === 'NotAllowedError') { blob = b; $('edTxt').textContent = 'Pronta. Toca em Salvar de novo.'; return; } } }
    const a = document.createElement('a'), u = URL.createObjectURL(b); a.href = u; a.download = arq.name; a.click(); setTimeout(() => URL.revokeObjectURL(u), 5000);
  };
  return { guarda, importa, abre: () => abre(), tem: () => rolo.length > 0 };
}
