import { POSES, alvo, coach } from './coach.js';
import { AW, PESO, BICHO, mapas, achaFotos, pedacos, nomeia } from './acha.js';
import { RW, cinza, criaRastro, salto } from './rastro.js';
import { COCO, COMIDA, CONSTRUCAO, traduz, resume, bicho } from './nomes.js';
import { FILMES, criaMotor } from './motor.js';
import { criaEditor } from './editor.js';

const CDN = window.MP_CDN || 'https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.21';
const GCS = 'https://storage.googleapis.com/mediapipe-models/';
const MOD = {
  pose: window.MP_POSE || GCS + 'pose_landmarker/pose_landmarker_lite/float16/1/pose_landmarker_lite.task',
  objeto: window.MP_OBJ || GCS + 'object_detector/efficientdet_lite0/float16/1/efficientdet_lite0.tflite',
  nome: window.MP_NOME || GCS + 'image_classifier/efficientnet_lite0/float32/1/efficientnet_lite0.tflite',
};
const $ = id => document.getElementById(id), espera = ms => new Promise(r => setTimeout(r, ms)), clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const video = $('video'), vista = $('vista'), guia = $('guia');
const PROPS = [['3:4', 3 / 4], ['4:5', 4 / 5], ['1:1', 1], ['9:16', 9 / 16], ['4:3', 4 / 3], ['16:9', 16 / 9]], COR = '#c6f04d';

const S = { prop: 0, filme: -1, frente: false, poses: false, pose: 1, solo: false, timer: 0, ativo: false, grade: true, nivel: true, auto: false };
try { const g = JSON.parse(localStorage.enquadra3 || '{}'); if (PROPS[g.prop]) S.prop = g.prop; for (const k of ['grade', 'nivel', 'auto']) if (k in g) S[k] = !!g[k]; if (FILMES[g.filme]) S.filme = g.filme; } catch {}
const guardaPref = () => { try { localStorage.enquadra3 = JSON.stringify({ prop: S.prop, filme: S.filme, grade: S.grade, nivel: S.nivel, auto: S.auto }); } catch {} };
const asp = () => PROPS[S.prop][1];

/* ---------- câmera, lentes e zoom ----------
   F é o zoom que a pessoa vê (0,5 / 1 / 2). Ele sai de: zoom da própria câmera (nat) x recorte digital (dig).
   No iPhone a câmera "dupla" troca de lente sozinha pelo zoom. Se o navegador não deixar, abre a ultra-angular à parte. */
const cam = { track: null, nat: null, N: 1, dig: 1, ultra: false, idUltra: null, idDupla: null, olhou: false };
const F = () => cam.N * cam.dig, temMeio = () => !S.frente && (cam.nat ? cam.nat.min < 1 : !!cam.idUltra);
let trocando = false, congelado = false, iniciado = false;
// procurando: imagem média, pra rastrear liso. Na hora da foto (1x pra cima): o máximo que o navegador der.
const MEDIA = { width: { ideal: 2560 }, height: { ideal: 1920 }, frameRate: { ideal: 30 } }, ALTA = { width: { ideal: 4032 }, height: { ideal: 3024 }, frameRate: { ideal: 30 } };

async function abre(qual) {
  trocando = true;
  try {
    video.srcObject?.getTracks().forEach(t => t.stop());
    const id = qual === 'ultra' ? cam.idUltra : qual === 'tras' ? cam.idDupla : null;
    const s = await navigator.mediaDevices.getUserMedia({ audio: false, video: { ...(qual === 'ultra' ? MEDIA : ALTA), ...(id ? { deviceId: { exact: id } } : { facingMode: { ideal: qual === 'frente' ? 'user' : 'environment' } }) } });
    video.srcObject = s; await video.play();
    if (!video.videoWidth) await new Promise(r => video.addEventListener('loadedmetadata', r, { once: true }));
    cam.track = s.getVideoTracks()[0]; cam.ultra = qual === 'ultra'; cam.dig = 1;
    let z = null; try { z = cam.track.getCapabilities?.().zoom; } catch {}
    cam.nat = z && z.max > z.min && qual !== 'ultra' ? { min: z.min, max: z.max } : null;
    cam.N = cam.nat ? cam.track.getSettings().zoom || 1 : cam.ultra ? .5 : 1;
  } finally { trocando = false; }
}
async function abreCamera() {
  await abre(S.frente ? 'frente' : 'tras');
  if (!S.frente && !cam.olhou) {                               // com a permissão dada, o iOS mostra o nome de cada lente
    cam.olhou = true;
    const ds = (await navigator.mediaDevices.enumerateDevices()).filter(d => d.kind === 'videoinput' && !/front|frontal/i.test(d.label));
    cam.idUltra = ds.find(d => /ultra/i.test(d.label))?.deviceId || null;
    const dupla = ds.find(d => /dual|dupla|triple|tripla/i.test(d.label));
    if (!(cam.nat && cam.nat.min < 1) && dupla) { cam.idDupla = dupla.deviceId; try { await abre('tras'); } catch { cam.idDupla = null; await abre('tras'); } }
  }
  if (!S.frente && temMeio()) await zoom(.5, false);            // começa aberto: tem mais cena pra procurar
  lentes(); ajusta();
}
async function zoomNativo(f) {
  const T = f < .97 ? MEDIA : ALTA;
  for (const c of [{ ...T, advanced: [{ zoom: f }] }, { ...MEDIA, advanced: [{ zoom: f }] }, { ...T, zoom: { ideal: f } }, { ...T, zoom: f }]) {
    try { await cam.track.applyConstraints(c); } catch { continue; }
    const z = cam.track.getSettings().zoom; if (z != null && Math.abs(z - f) < .06) return true;
  }
  return false;
}
async function anima(ate, ms) { const de = cam.dig, t0 = performance.now(); if (matchMedia('(prefers-reduced-motion:reduce)').matches) ms = 1; for (;;) { const k = Math.min(1, (performance.now() - t0) / ms), e = 1 - (1 - k) ** 3; cam.dig = de * (ate / de) ** e; if (k >= 1) return; await new Promise(requestAnimationFrame); } }
let zoomando = false;
async function zoom(f, suave = true) {
  if (zoomando) return; zoomando = true;
  try {
    f = clamp(f, temMeio() ? .5 : 1, 4);
    if (suave && f > F()) await anima(f / cam.N, 420);          // aproxima no digital; depois a lente assume com nitidez
    if (cam.nat) {
      const alvo = clamp(f, cam.nat.min, cam.nat.max); congelado = true;
      if (Math.abs(alvo - cam.N) < .02 || await zoomNativo(alvo)) { if (Math.abs(alvo - cam.N) >= .02) await espera(180); cam.N = alvo; }
      cam.dig = Math.max(1, f / cam.N);
    } else {
      const quer = f < 1 && cam.idUltra && !S.frente;
      if (quer !== cam.ultra && !S.frente) { congelado = true; await abre(quer ? 'ultra' : 'tras'); await espera(120); }
      cam.dig = Math.max(1, f / cam.N);
    }
  } finally { congelado = false; zoomando = false; lentes(); }
}
function lentes() {
  const f = F(), bs = [...document.querySelectorAll('#lentes [data-f]')], at = f < .97 ? 0 : f < 1.9 ? 1 : 2;
  bs.forEach((b, i) => { const v = +b.dataset.f, on = i === at; b.hidden = (i === 0 && !temMeio()); b.setAttribute('aria-pressed', on); b.textContent = (on && Math.abs(f - v) > .06 ? f.toFixed(1) : v).toString().replace('0.', '.').replace('.', ',') + 'x'; });
}

function recorte() {                                            // pedaço do vídeo que está na tela
  const vw = video.videoWidth, vh = video.videoHeight, a = asp(), w = Math.min(vw, vh * a) / cam.dig, h = w / a;
  return { x: (vw - w) / 2, y: (vh - h) / 2, w, h, vw, vh };
}
const motor = criaMotor(vista);
function pinta() {
  const r = recorte();
  motor({ fonte: video, w: guia.width, h: guia.height, crop: [r.x / r.vw, r.y / r.vh, r.w / r.vw, r.h / r.vh], esp: S.frente, filme: FILMES[Math.max(0, S.filme)], seed: Math.floor(performance.now() / 90) % 97 * 13 });
}
function copia(c, w, h) {                                       // o que está na tela, num canvas de w x h
  if (c.width !== w || c.height !== h) { c.width = w; c.height = h; }
  const x = c.getContext('2d', { willReadFrequently: true }), r = recorte();
  x.setTransform(S.frente ? -1 : 1, 0, 0, 1, S.frente ? w : 0, 0); x.imageSmoothingQuality = 'high'; x.drawImage(video, r.x, r.y, r.w, r.h, 0, 0, w, h); x.setTransform(1, 0, 0, 1, 0, 0);
  return x;
}
function ajusta() {
  const p = $('palco').getBoundingClientRect(), a = asp(), w = Math.floor(Math.min(p.width, p.height * a)), h = Math.floor(w / a), d = Math.min(devicePixelRatio || 1, 3);
  Object.assign($('quadro').style, { width: w + 'px', height: h + 'px' });
  guia.width = w * d; guia.height = h * d;
  alvoAtual = S.poses ? alvo(POSES[S.pose], a) : null;
}
addEventListener('resize', ajusta);

/* ---------- modelos ---------- */
let mp = null; const mods = {};
async function modelo(qual) {
  return mods[qual] ||= (async () => {
    try {
      mp ||= (async () => { const lib = await import(`${CDN}/vision_bundle.mjs`); return { lib, arq: await lib.FilesetResolver.forVisionTasks(`${CDN}/wasm`) }; })();
      const { lib, arq } = await mp, r = await fetch(MOD[qual]); if (!r.ok) throw new Error(qual + ' ' + r.status);
      const buf = new Uint8Array(await r.arrayBuffer()), [Classe, op] = { pose: ['PoseLandmarker', { runningMode: 'VIDEO', numPoses: 1 }], objeto: ['ObjectDetector', { runningMode: 'IMAGE', scoreThreshold: .22, maxResults: 15 }], nome: ['ImageClassifier', { runningMode: 'IMAGE', maxResults: 8 }] }[qual];
      const faz = delegate => lib[Classe].createFromOptions(arq, { baseOptions: { modelAssetBuffer: buf.slice(), delegate }, ...op });
      try { return await faz('GPU'); } catch (e) { console.warn('GPU indisponível, usando CPU', e); return await faz('CPU'); }
    } catch (e) { console.error(e); setTimeout(() => { mods[qual] = null; }, 4000); return null; }
  })();
}

/* ---------- sensores ---------- */
let roll = null, pitch = null, dir = null;
const RAD = Math.PI / 180, volta = d => ((d + 540) % 360) - 180;
function direcao(al, be, ga) {                                  // pra onde a câmera de trás aponta: giro (+direita), alt (+cima)
  const a = al * RAD, b = be * RAD, g = ga * RAD;
  const x = -(Math.cos(a) * Math.sin(g) + Math.sin(a) * Math.sin(b) * Math.cos(g)), y = -(Math.sin(a) * Math.sin(g) - Math.cos(a) * Math.sin(b) * Math.cos(g)), z = -Math.cos(b) * Math.cos(g);
  return { giro: Math.atan2(x, y) / RAD, alt: Math.asin(clamp(z, -1, 1)) / RAD };
}
function ouveMovimento() {
  addEventListener('deviceorientation', e => { if (e.alpha != null && e.beta != null) dir = direcao(e.alpha, e.beta, e.gamma); });
  addEventListener('devicemotion', e => {
    const g = e.accelerationIncludingGravity; if (!g || g.x == null || g.y == null) return;
    const plano = Math.hypot(g.x, g.y), p = Math.atan2(Math.abs(g.z), plano) / RAD; pitch = pitch == null ? p : pitch + (p - pitch) * .15;
    if (plano < 3) { roll = null; return; }
    const r = Math.atan(g.x / (g.y || 1e-3)) / RAD; roll = roll == null ? r : roll + (r - roll) * .15;
  });
}

/* ---------- achar a foto ----------
   parado > busca > mira (leva a mira até o quadro) > zoom > pronto */
const A = { fase: 'parado', op: [], i: 0, R: null, q: null, cena: null, dirAnt: null, bom: 0, ini: 0, vez: 0 };
const cg = document.createElement('canvas'), H = () => Math.round(RW / asp());
const olha = () => cinza(copia(cg, RW, H()).getImageData(0, 0, RW, H()).data, RW * H());
const nomeDe = q => q.nome?.nome || (q.reta > .8 ? 'linhas fortes' : 'melhor ângulo');

function frase(t, cls = '') { const e = $('frase'); if (e.textContent !== t) e.textContent = t; if (e.className !== cls) e.className = cls; }
function fase(f) {
  A.fase = f; const x = f !== 'parado';
  $('achar').classList.toggle('x', x); $('achar').setAttribute('aria-label', f === 'pronto' ? 'Achar outra foto' : x ? 'Cancelar' : 'Achar a foto');
  $('acharIc').setAttribute('d', f === 'pronto' ? 'M20 11a8 8 0 1 0-2 6.500M20 5v6h-6' : x ? 'M6 6l12 12M18 6 6 18' : 'M4 8V6a2 2 0 0 1 2-2h2M16 4h2a2 2 0 0 1 2 2v2M20 16v2a2 2 0 0 1-2 2h-2M8 20H6a2 2 0 0 1-2-2v-2M12 8.500v7M8.500 12h7');
  if (f === 'parado' || f === 'busca') $('etiqueta').hidden = true;
  $('ideias').hidden = f !== 'mira'; $('lentes').style.visibility = f === 'mira' || f === 'busca' || f === 'zoom' ? 'hidden' : '';
  $('disparo').classList.toggle('ok', f === 'pronto');
  if (f === 'parado' && !S.poses) frase('Aponta pra cena e toca no botão verde');
}
function para() { A.vez++; A.R = A.q = A.marca = A.p = A.mexe = null; fase('parado'); }

async function procura() {
  const eu = ++A.vez; if (S.poses) alternaPoses(); fase('busca'); A.ini = performance.now(); frase('Procurando a foto…', 'viva');
  if (F() > (temMeio() ? .52 : 1.02)) await zoom(temMeio() ? .5 : 1, false);
  if (eu !== A.vez) return;
  let fim = false; const lento = setTimeout(() => { if (!fim && eu === A.vez) frase('Baixando o reconhecimento, só na primeira vez…', 'viva'); }, 2500);
  const det = await Promise.race([modelo('objeto'), espera(20000)]), temNome = await Promise.race([modelo('nome'), espera(9000)]); let cls = temNome; olheiro = det;
  fim = true; clearTimeout(lento); if (eu !== A.vez) return;
  // foto da cena: tudo abaixo olha pra este mesmo instante
  const a = asp(), W = 1100, h = Math.round(W / a), cena = document.createElement('canvas'); copia(cena, W, h); A.dirAnt = dir; A.marca = null; A.R = novoRastro(olha());     // já segue a cena enquanto procura: o celular não fica parado
  await espera(30);
  const dets = []; const t = document.createElement('canvas'), tx = t.getContext('2d', { willReadFrequently: true });
  if (det) for (const [x, y, l] of [[0, 0, 1], [0, 0, .56], [.44, 0, .56], [0, .3, .56], [.44, .3, .56], [.22, .2, .4]]) {   // a cena inteira e pedaços, pra pegar coisa pequena
    t.width = 448; t.height = Math.round(448 / a); tx.drawImage(cena, x * W, y * h, l * W, l * h, 0, 0, t.width, t.height);
    try {
      for (const o of det.detect(t).detections) {
        const b = o.boundingBox, c = o.categories[0], q = { nome: c.categoryName, score: c.score, x0: x + b.originX / t.width * l, x1: x + (b.originX + b.width) / t.width * l, y0: y + b.originY / t.height * l, y1: y + (b.originY + b.height) / t.height * l };
        const ig = dets.find(p => { const i = Math.max(0, Math.min(p.x1, q.x1) - Math.max(p.x0, q.x0)) * Math.max(0, Math.min(p.y1, q.y1) - Math.max(p.y0, q.y0)); return p.nome === q.nome && i > .4 * Math.min((p.x1 - p.x0) * (p.y1 - p.y0), (q.x1 - q.x0) * (q.y1 - q.y0)); });
        if (!ig) dets.push(q); else if (q.score > ig.score) Object.assign(ig, q);
      }
    } catch (e) { console.error(e); }
    await espera(0); if (eu !== A.vez) return;                   // devolve a tela entre um pedaço e outro
  }
  if (window.DEPURA) console.log('achados ' + dets.map(d => `${d.nome} ${d.score.toFixed(2)} @${[d.x0,d.y0,d.x1,d.y1].map(v=>v.toFixed(2))}`).join(', '));
  const mh = Math.round(AW / a), bons = dets.filter(d => d.score > (PESO[d.nome] < 0 ? .3 : .42)); t.width = AW * 2; t.height = mh * 2; tx.imageSmoothingQuality = 'high'; tx.drawImage(cena, 0, 0, t.width, t.height);
  const m = mapas(tx.getImageData(0, 0, t.width, t.height).data, mh, bons), lim = temMeio() ? {} : { min: .4, max: .62 };   // sem a 0,5x o zoom é só digital: não fecha tanto
  // o classificador olha a cena em pedaços: é ele que sabe onde está a ponte, o café, a igreja
  const vistos = [], cats = [], LIMITE = window.MP_LIMITE || 3500; let ini = performance.now();   // celular lento: para no tempo e usa o que já viu
  const classifica = t => cls.classify(t).classifications[0].categories.map(k => ({ en: (k.categoryName || '').split(',')[0].trim(), score: k.score }));
  const olhaPedacos = async ps => {
    let t1 = performance.now();
    for (const p of ps) {
      if (!cls || performance.now() - ini > LIMITE) break;
      t.width = t.height = 240; tx.drawImage(cena, p.x0 * W, p.y0 * h, (p.x1 - p.x0) * W, (p.y1 - p.y0) * h, 0, 0, 240, 240);
      try { cats.push(classifica(t)); vistos.push({ ...p }); } catch (e) { console.error(e); cls = null; }
      if (performance.now() - t1 > 40) { await espera(0); if (eu !== A.vez) return false; t1 = performance.now(); }
    }
    resume(cats).forEach((r, i) => Object.assign(vistos[i], r)); return true;
  };
  if (!await olhaPedacos(pedacos(a))) return;
  let op = achaFotos(m, bons, { ...lim, vistos });
  // segunda passada: em volta das duas melhores, testa vizinhos e fica com o que mostra melhor o assunto
  const perto = op.filter(q => q.sem > .18).slice(0, 2).flatMap(q => [[0, 0, 1], [.06, 0, 1], [-.06, 0, 1], [0, .06, 1], [0, -.06, 1], [0, 0, .84], [0, 0, 1.18]].map(([dx, dy, k]) => { const f = clamp(q.f * k, lim.min || .24, lim.max || .5), x = clamp((q.x0 + q.x1) / 2 + dx - f / 2, 0, 1 - f), y = clamp((q.y0 + q.y1) / 2 + dy - f / 2, 0, 1 - f); return { x0: x, y0: y, x1: x + f, y1: y + f }; }));
  ini = performance.now() - 2000;
  if (perto.length) { if (!await olhaPedacos(perto)) return; op = achaFotos(m, bons, { ...lim, vistos }); }
  const pets = new Map(), pet = o => {                           // olha o bicho de perto antes de dizer o que é
    if (!pets.has(o)) {
      let cs = []; const l = Math.max((o.x1 - o.x0) * W, (o.y1 - o.y0) * h) * 1.12, x = (o.x0 + o.x1) / 2 * W - l / 2, y = (o.y0 + o.y1) / 2 * h - l / 2;
      if (cls) try { for (const k of [1, .8]) { t.width = t.height = 240; tx.drawImage(cena, x + l * (1 - k) / 2, y + l * (1 - k) / 2, l * k, l * k, 0, 0, 240, 240); cs = cs.concat(classifica(t)); } } catch (e) { console.error(e); }
      pets.set(o, bicho(cs, o));
    }
    return pets.get(o);
  };
  for (const q of op) q.nome = q.quem && /^(cat|dog)$/.test(q.quem.nome) ? pet(q.quem) : nomeia(q, vistos) || (q.quem && q.quem.score > .5 ? traduz(COCO, q.quem.nome) : null);
  if (window.DEPURA) console.log('achados vi ' + vistos.length + ' ' + vistos.filter(v => v.bom && v.bom.certeza > .25).map(v => `${v.bom.nome} ${v.bom.certeza.toFixed(2)} @${v.x0.toFixed(2)},${v.y0.toFixed(2)},${(v.x1 - v.x0).toFixed(2)}`).join(' | '));
  if (window.DEPURA) console.log('achados op ' + op.map(q => `${q.nome?.nome} ${q.nota.toFixed(2)} f${q.f.toFixed(2)} @${q.x0.toFixed(2)},${q.y0.toFixed(2)}`).join(', '));
  op.sort((x, y) => y.nota - x.nota);
  // ideia vazia (parede, chão) não é ideia
  op = op.filter(q => q.nota > .18 && (q.vivo > 8.5 || q.quem || q.sem > .65 || (q.sem > .2 && q.vivo > 7.5)));
  A.op = op.filter((q, i) => i === 0 || q.nota > op[0].nota - .3).slice(0, 3); A.i = 0; ideias(cena, W, h);
  const falta = 900 - (performance.now() - A.ini); if (falta > 0) await espera(falta);
  if (eu !== A.vez) return;
  if (!A.op.length) { para(); frase('Aqui não tem foto boa. Mostra mais do lugar ou chega perto de algo', 'viva'); return; }
  mira(A.op[0]);
}
// até 3 fotos diferentes da mesma cena, pra escolher
function ideias(cena, W, h) {
  $('ideias').replaceChildren(...(A.op.length > 1 ? A.op : []).map((q, i) => {
    const b = document.createElement('button'), c = document.createElement('canvas'), a = asp(); c.width = 132; c.height = Math.round(132 / a);
    c.getContext('2d').drawImage(cena, q.x0 * W, q.y0 * h, (q.x1 - q.x0) * W, (q.y1 - q.y0) * h, 0, 0, c.width, c.height);
    b.setAttribute('aria-label', 'Ideia ' + (i + 1) + ': ' + nomeDe(q)); b.append(c); b.onclick = () => { if (A.fase === 'mira') { A.i = i; mira(A.op[i]); } }; return b;
  }));
}
function mira(q) {
  A.jaTirou = false; A.firme = 0; [...$('ideias').children].forEach((b, i) => b.setAttribute('aria-pressed', i === A.i));
  A.q = A.marca = q; A.R.mira(q); A.p = A.R.caixa(q); A.bom = 0; A.des = A.mexe = null; fase('mira'); frase(dicaDe(q), 'viva');
}
function dicaDe(q) {
  const n = q.nome, o = n ? `${n.art} ${n.nome}` : 'esse canto', ox = q.quem ? ((q.quem.x0 + q.quem.x1) / 2 - q.x0) / q.f : q.cx;
  if (q.lum < 48) return `Luz baixa: chega n${o} e firma o celular`;
  if (n && CONSTRUCAO.has(n.nome)) return `Segue as linhas d${o} e fecha o quadro`;
  if (n) return ox < .42 ? `Deixa ${o} à esquerda e ignora o resto` : ox > .58 ? `Deixa ${o} à direita e ignora o resto` : `Centraliza ${o} e ignora o resto`;
  return q.reta > .8 ? 'Usa as linhas e fecha o quadro' : q.det > .75 ? 'Isola os detalhes e ignora o resto' : 'Fecha nesse canto e limpa a cena';
}
const focal = () => 26 * F() / (25.96 * Math.min(1, asp() / .75));   // distância focal em larguras de tela, pela lente em uso
const novoRastro = g => criaRastro(g, RW, H(), focal() * RW);
function passo() {
  let dx = null, dy = null;
  if (dir && A.dirAnt) { const f = focal(); dx = -Math.tan(clamp(volta(dir.giro - A.dirAnt.giro) * Math.cos(dir.alt * RAD), -35, 35) * RAD) * f; dy = Math.tan(clamp(dir.alt - A.dirAnt.alt, -35, 35) * RAD) * f * asp(); }
  A.dirAnt = dir; A.R.passo(A.g = olha(), dx, dy); A.p = A.R.caixa(A.marca || { x0: .3, x1: .7, y0: .3, y1: .7 }); seguiBicho();
  if (A.mexe) { A.mexe.x += (A.mexe.ax - A.mexe.x) * .25; A.mexe.y += (A.mexe.ay - A.mexe.y) * .25; A.p.cx += A.mexe.x; A.p.cy += A.mexe.y; }
  return A.p;
}
// bicho anda: de tempos em tempos acha ele de novo e leva o quadro junto
const tb = document.createElement('canvas'); let ultBicho = 0, custoB = 0;
let olheiro = null;                                             // o detector que a busca carregou
function seguiBicho() {
  const o = A.q?.quem, agora = performance.now(); if (!olheiro || !o || !BICHO.has(o.nome) || agora - ultBicho < (custoB > 120 ? 1300 : 450)) return; ultBicho = agora;
  try {
    copia(tb, 448, Math.round(448 / asp())); const W = tb.width, h = tb.height; let b = null, nota = 0;
    for (const d of olheiro.detect(tb).detections) {
      const c = d.categories[0], x = d.boundingBox; if (!BICHO.has(c.categoryName) || c.score < .33) continue;
      const q = { w: x.width / W, h: x.height / h, cx: (x.originX + x.width / 2) / W, cy: (x.originY + x.height / 2) / h }, n = c.score - Math.hypot(q.cx - A.p.cx, q.cy - A.p.cy) * .5; if (!b || n > nota) { b = q; nota = n; }
    }
    custoB = performance.now() - agora; if (!b) return;
    const w = o.x1 - o.x0, a = o.y1 - o.y0, rx = ((A.q.x0 + A.q.x1) / 2 - (o.x0 + o.x1) / 2) / w, ry = ((A.q.y0 + A.q.y1) / 2 - (o.y0 + o.y1) / 2) / a;
    A.mexe ||= { x: 0, y: 0 }; A.mexe.ax = clamp(b.cx + rx * b.w - A.p.cx, -.8, .8); A.mexe.ay = clamp(b.cy + ry * b.h - A.p.cy, -.8, .8);
  } catch (e) { console.error(e); }
}
async function segue() {
  const p = passo(), ex = p.cx - .5, ey = p.cy - .5, longe = Math.hypot(ex, ey);
  if (A.R.perdido > 150) { para(); frase('Perdi o ponto. Toca no botão de novo', 'viva'); return; }
  if (A.fase === 'mira') {
    A.bom = Math.abs(ex) < .05 && Math.abs(ey) < .05 && A.R.perdido < 3 ? A.bom + 1 : 0;
    if (A.R.perdido > 15) frase('Mais devagar, volta pro ponto', 'viva'); else if (Math.abs(ex) > .55 || Math.abs(ey) > .55) frase(Math.abs(ex) > Math.abs(ey) ? `Vira pra ${ex > 0 ? 'direita' : 'esquerda'}` : `Inclina pra ${ey > 0 ? 'baixo' : 'cima'}`, 'viva'); else frase(dicaDe(A.q), 'viva');
    if (A.bom > 3) {
      const eu = A.vez, de = F(), g = A.g; fase('zoom'); await zoom(Math.min(de / p.w, 3)); if (eu !== A.vez) return;
      await espera(60);
      // a mão anda durante o zoom: confere onde caiu e guia pro enquadramento que foi escolhido, não pro centro de agora
      const n = olha(), k = F() / de, s = salto(g, n, RW, H(), k), cx = clamp(.5 + (s ? (p.cx - .5 - s.x) * k : 0), .1, .9), cy = clamp(.5 + (s ? (p.cy - .5 - s.y) * k : 0), .1, .9);
      if (window.DEPURA) console.log('achados salto ' + JSON.stringify(s) + ` ${cx.toFixed(3)} ${cy.toFixed(3)}`);
      A.mexe = null; A.marca = { x0: cx - .34, x1: cx + .34, y0: cy - .34, y1: cy + .34 }; A.R = novoRastro(n); A.R.mira(A.marca); A.p = A.R.caixa(A.marca); A.dirAnt = dir; A.des = null; fase('pronto');
    }
  } else if (A.fase === 'pronto') {
    const torto = roll != null && Math.abs(roll) > 2.5 && Math.abs(roll) < 30;
    const cego = A.R.perdido > (dir ? 90 : 20);                  // sem textura pra conferir: não promete que tá certo
    A.ok = longe < .09 && !torto && !cego;
    A.firme = A.ok ? (A.firme || performance.now()) : 0;
    if (S.auto && A.ok && !A.jaTirou && !contando && performance.now() - A.firme > 1100) { A.jaTirou = true; tira(); return; }
    if (longe >= .09) frase(Math.abs(ex) > Math.abs(ey) ? `Volta um pouco pra ${ex > 0 ? 'direita' : 'esquerda'}` : `Volta um pouco pra ${ey > 0 ? 'baixo' : 'cima'}`, 'viva');
    else frase(torto ? 'Endireita o celular e tira' : cego ? 'Perdi a referência, confere na tela e tira' : 'Pronto, pode tirar', torto || cego ? 'viva' : 'boa');
    $('disparo').classList.toggle('ok', A.ok);
  }
}

/* ---------- poses: coach de pessoa ---------- */
let gente = [], luz = null, alvoAtual = null, numPoses = 1, ultimoTs = 0, result = null, atual = null, candidata = null, desde = 0, prontoDesde = 0, ultimaFala = 0, falado = '', contando = 0, folga = 0, detPose = null;
const det = document.createElement('canvas');
function medeLuz(ctx, w, h) {
  const d = ctx.getImageData(0, 0, w, h).data, lm = gente[0];
  let s = 0, n = 0, est = 0, fs = 0, fn = 0;
  let x0, x1, y0, y1;
  if (lm) { const r = Math.max(Math.abs(lm[7].x - lm[8].x), Math.abs(lm[11].x - lm[12].x) * .35) * .55; x0 = lm[0].x - r; x1 = lm[0].x + r; y0 = lm[0].y - r * asp() * 1.1; y1 = lm[0].y + r * asp(); }
  for (let y = 0; y < h; y += 4) for (let x = 0; x < w; x += 4) {
    const i = (y * w + x) * 4, l = d[i] * .299 + d[i + 1] * .587 + d[i + 2] * .114;
    s += l; n++; if (l > 248) est++;
  }
  if (lm) for (let y = Math.max(0, y0 * h | 0); y < Math.min(h, y1 * h); y += 2) for (let x = Math.max(0, x0 * w | 0); x < Math.min(w, x1 * w); x += 2) {
    const i = (y * w + x) * 4; fs += d[i] * .299 + d[i + 1] * .587 + d[i + 2] * .114; fn++;
  }
  return { media: s / n, estouro: est / n, rosto: fn > 6 ? fs / fn : null };
}

function fala(txt, forca) {
  if (!S.solo || !('speechSynthesis' in window)) return;
  const t = performance.now();
  if (!forca && (speechSynthesis.speaking || t - ultimaFala < (txt === falado ? 7000 : 2600))) return;
  if (forca) speechSynthesis.cancel();
  const u = new SpeechSynthesisUtterance(txt); u.lang = 'pt-BR'; u.rate = 1.08;
  speechSynthesis.speak(u); falado = txt; ultimaFala = t;
}


function coachPose(agora) {
  if (!detPose) { frase('Carregando o coach de pose…', 'viva'); return; }
  const h = asp() < 1 ? 384 : 320, w = Math.round(h * asp()), x = copia(det, w, h), ts = Math.max(ultimoTs + 1, Math.round(agora)); ultimoTs = ts;
  const res = detPose.detectForVideo(det, ts);
  gente = res.landmarks.filter(l => l[11] && Math.hypot(l[11].x - l[23].x, l[11].y - l[23].y) > .04).map(l => l.map(p => ({ x: p.x, y: p.y, visibility: p.visibility }))); res.close?.();
  luz = medeLuz(x, w, h);
  result = coach({ gente, asp: asp(), pose: POSES[S.pose], alvo: alvoAtual, luz, roll, pitch, paraPessoa: S.frente || S.solo, espelho: S.frente, ultra: F() < .8 });
  const id = result.pronto ? 'pronto' : result.dica?.id || 'quase';
  if (id !== candidata) { candidata = id; desde = agora; }
  if (candidata !== atual && agora - desde > 450) atual = candidata;          // evita dica piscando
  const ok = atual === 'pronto' && result.pronto;
  if (atual === candidata) { const t = result.pronto ? (S.solo ? 'Boa! Segura aí' : 'Boa! Pode tirar') : result.dica?.txt || 'Quase lá, segura firme'; frase(t, result.pronto ? 'boa' : 'viva'); if (!contando) fala(t); }
  if (!ok) prontoDesde = 0; else if (!prontoDesde) prontoDesde = agora;
  $('disparo').classList.toggle('ok', ok);
  if (S.solo && ok && !contando && agora > folga && agora - prontoDesde > 900) contagem(3, true);
}
async function acertaPessoas() { const n = POSES[S.pose].gente?.length || 1; if (detPose && n !== numPoses) { numPoses = n; await detPose.setOptions({ numPoses: n }); gente = []; } }
function alternaPoses() {
  S.poses = !S.poses; S.solo = false; paraContagem(); window.speechSynthesis?.cancel(); gente = []; result = atual = candidata = null;
  if (S.poses) { para(); modelo('pose').then(m => { detPose = m; acertaPessoas(); if (!m && S.poses) frase('O coach não carregou. Confere a internet', 'viva'); }); if (F() < .97) zoom(1); }
  controles(); ajusta(); if (!S.poses) fase('parado');
}

/* ---------- timer ---------- */
async function contagem(n, solo) {
  const eu = contando = performance.now(); $('conta').hidden = false;
  for (; n > 0; n--) {
    $('conta').textContent = n; if (n <= 3) fala(String(n), true); await espera(950);
    if (contando !== eu) return;
    if (solo && (!S.solo || !gente.length)) { paraContagem(); folga = performance.now() + 1500; return; }
  }
  paraContagem(); await tira(!solo); folga = performance.now() + 5000;
}
function paraContagem() { contando = 0; $('conta').hidden = true; }

/* ---------- desenho por cima da câmera ---------- */
const OSSOS = [['ea', 'sa'], ['eb', 'sb'], ['wa', 'ea'], ['wb', 'eb'], ['ha', 'ka'], ['hb', 'kb'], ['ka', 'na'], ['kb', 'nb']];
function desenhaBoneco(ctx, al, w, h, cor, ruim) {
  const u = al.k * h, X = p => [p[0] * w, p[1] * h];
  al.gente.forEach((g, i) => {
    ctx.lineCap = ctx.lineJoin = 'round'; ctx.fillStyle = ctx.strokeStyle = cor;
    const poli = (ps, lw) => { ctx.beginPath(); ps.forEach((p, j) => ctx[j ? 'lineTo' : 'moveTo'](...X(p))); ctx.closePath(); ctx.lineWidth = lw * u; ctx.stroke(); ctx.fill(); };
    const meio = [(g.sa[0] + g.sb[0]) / 2, (g.sa[1] + g.sb[1]) / 2];
    poli([g.sa, g.sb, g.hb, g.ha], .055);
    ctx.lineWidth = .055 * u; ctx.beginPath(); ctx.moveTo(...X(meio)); ctx.lineTo(...X(g.head)); ctx.stroke();
    const [cx, cy] = X(g.head); ctx.beginPath(); ctx.ellipse(cx, cy, .05 * u, .067 * u, 0, 0, 7); ctx.fill();
    for (const [de, ate] of OSSOS) {
      if (!g[de] || !g[ate]) continue;
      const perna = /[hkn]/.test(de), lado = de[1];
      ctx.strokeStyle = ruim && ruim.i === i && ruim.s === lado && (ruim.m === 'perna') === perna ? '#ff7759' : cor;
      ctx.lineWidth = (perna ? (de[0] === 'h' ? .078 : .058) : (de[0] === 'e' ? .047 : .04)) * u;
      ctx.beginPath(); ctx.moveTo(...X(g[de])); ctx.lineTo(...X(g[ate])); ctx.stroke();
    }
  });
}
const camada = document.createElement('canvas');
const LIG = [[11, 12], [11, 13], [13, 15], [12, 14], [14, 16], [11, 23], [12, 24], [23, 24], [23, 25], [25, 27], [24, 26], [26, 28]];
function cantos(c, x0, y0, x1, y1, q, lw) { c.lineWidth = lw; c.lineCap = c.lineJoin = 'round'; c.beginPath(); for (const [x, y, a, b] of [[x0, y0, 1, 1], [x1, y0, -1, 1], [x1, y1, -1, -1], [x0, y1, 1, -1]]) { c.moveTo(x + a * q, y); c.arcTo(x, y, x, y + b * q, q * .45); c.lineTo(x, y + b * q); } c.stroke(); }
function desenha(agora) {
  const c = guia.getContext('2d'), w = guia.width, h = guia.height, d = Math.min(devicePixelRatio || 1, 3), mx = w / 2, my = h / 2;
  c.clearRect(0, 0, w, h);
  c.strokeStyle = 'rgba(255,255,255,.28)'; c.lineWidth = d * .75; c.beginPath();
  if (S.grade) for (const t of [1 / 3, 2 / 3]) { c.moveTo(w * t, 0); c.lineTo(w * t, h); c.moveTo(0, h * t); c.lineTo(w, h * t); } c.stroke();
  const et = $('etiqueta');
  if (S.poses) {
    const ok = result?.pronto;
    if (alvoAtual) {
      if (camada.width !== w || camada.height !== h) { camada.width = w; camada.height = h; }
      const k = camada.getContext('2d'); k.clearRect(0, 0, w, h); desenhaBoneco(k, alvoAtual, w, h, ok ? COR : '#f4f6f0', gente.length ? result?.membro : null);
      c.globalAlpha = ok ? .3 : .42; c.drawImage(camada, 0, 0); c.globalAlpha = 1;
    }
    for (const lm of gente) { c.strokeStyle = ok ? COR : 'rgba(255,255,255,.9)'; c.lineWidth = 2 * d; c.lineCap = 'round'; c.beginPath(); for (const [a, b] of LIG) if (lm[a].visibility > .5 && lm[b].visibility > .5) { c.moveTo(lm[a].x * w, lm[a].y * h); c.lineTo(lm[b].x * w, lm[b].y * h); } c.stroke(); }
  }
  if (A.fase === 'busca') {                                     // quadro procurando pela cena
    const t = (agora - A.ini) / 1000, s = .3 + .07 * Math.sin(t * 2.3), x = .5 + .27 * Math.sin(t * 1.7), y = .45 + .2 * Math.sin(t * 2.6 + 1); c.strokeStyle = 'rgba(255,255,255,.9)';
    cantos(c, (x - s / 2) * w, (y - s / 2) * h, (x + s / 2) * w, (y + s / 2) * h, 20 * d, 2.5 * d);
  } else if ((A.fase === 'mira' || A.fase === 'zoom') && A.R) {
    const p = A.fase === 'zoom' ? { cx: .5, cy: .5, w: A.zw = Math.max(A.zw || 0, Math.min(1, A.des?.w * cam.dig / (A.dig0 || 1) || 1)), h: 0 } : { ...A.p }; if (A.fase === 'mira') { A.dig0 = cam.dig; A.zw = 0; } else p.h = p.w;
    const s = A.des ||= { ...p }; if (A.fase === 'mira') for (const k of ['cx', 'cy', 'w', 'h']) s[k] += (p[k] - s[k]) * .6;
    const q = A.fase === 'zoom' ? p : s, x0 = (q.cx - q.w / 2) * w, x1 = (q.cx + q.w / 2) * w, y0 = (q.cy - q.h / 2) * h, y1 = (q.cy + q.h / 2) * h, perto = Math.hypot(q.cx - .5, q.cy - .5) < .07;
    c.fillStyle = 'rgba(0,0,0,.34)'; c.beginPath(); c.rect(0, 0, w, h); c.roundRect(x0, y0, x1 - x0, y1 - y0, 10 * d); c.fill('evenodd');
    c.strokeStyle = COR; cantos(c, x0, y0, x1, y1, 22 * d, 3.5 * d);
    if (A.fase === 'mira') {
      const X = q.cx * w, Y = q.cy * h, L = Math.hypot(X - mx, Y - my), n = Math.floor(L / (11 * d)); c.fillStyle = COR;
      for (let k = 2; k < n; k++) { const t = (k + (agora / 260) % 1) / n; if (t < 1) { c.beginPath(); c.arc(mx + (X - mx) * t, my + (Y - my) * t, 1.9 * d, 0, 7); c.fill(); } }
      c.beginPath(); c.arc(X, Y, 4.5 * d, 0, 7); c.fill();
      c.strokeStyle = perto ? COR : '#fff'; c.lineWidth = 2.5 * d; c.beginPath(); c.arc(mx, my, 12 * d, 0, 7); c.stroke();
      const ex = q.cx - .5, ey = q.cy - .5; $('etNome').textContent = nomeDe(A.q); $('etEstado').textContent = perto ? 'segura' : Math.abs(ex) * asp() > Math.abs(ey) ? (ex > 0 ? '→' : '←') : (ey > 0 ? '↓' : '↑');
      et.hidden = false; const bw = et.offsetWidth, bx = clamp(q.cx * w / d - bw / 2, 6, w / d - bw - 6), abaixo = y1 / d + 10; et.style.transform = `translate(${bx}px,${clamp(abaixo > h / d - 96 ? y0 / d - 44 : abaixo, 6, h / d - 96)}px)`;
    } else et.hidden = true;
  } else if (A.fase === 'pronto' && A.R) {
    const p = A.p, s = A.des ||= { cx: .5, cy: .5 }; s.cx += (p.cx - s.cx) * .4; s.cy += (p.cy - s.cy) * .4;
    c.strokeStyle = A.ok ? COR : '#fff'; c.lineWidth = 2.5 * d; c.beginPath(); c.arc(mx, my, 12 * d, 0, 7); c.stroke(); c.fillStyle = COR; c.beginPath(); c.arc(s.cx * w, s.cy * h, 4.5 * d, 0, 7); c.fill();
    if (A.ok) cantos(c, 5 * d, 5 * d, w - 5 * d, h - 5 * d, 26 * d, 4 * d);
    $('etNome').textContent = nomeDe(A.q); $('etEstado').textContent = A.ok ? 'pronto' : 'ajusta'; et.hidden = false; et.style.transform = `translate(${w / d / 2 - et.offsetWidth / 2}px,14px)`;
  }
  if (S.nivel && roll != null && Math.abs(roll) < 30 && A.fase !== 'busca') {                    // nível
    const L = w * .13, bom = Math.abs(roll) < 1.2; c.save(); c.translate(mx, my); c.lineCap = 'round'; c.lineWidth = 1.6 * d; c.strokeStyle = 'rgba(255,255,255,.7)'; c.beginPath(); for (const s of [-1, 1]) { c.moveTo(s * L * 1.55, 0); c.lineTo(s * L * 1.2, 0); } c.stroke();
    c.rotate((bom ? 0 : roll) * RAD); c.strokeStyle = bom ? COR : '#fff'; c.beginPath(); for (const s of [-1, 1]) { c.moveTo(s * L * 1.12, 0); c.lineTo(s * L * .42, 0); } c.stroke(); c.restore();
  }
}

/* ---------- laço ---------- */
let ult = 0, custo = 0, ocupado = false;
function quadro(agora) {
  requestAnimationFrame(quadro);
  if (!S.ativo || trocando || document.hidden || !$('foto').hidden || video.readyState < 2 || !video.videoWidth) return;
  if (!congelado) {
    pinta();
    if (agora - ult > Math.max(S.poses ? 70 : 34, custo * 1.6) && !ocupado) {
      const t = performance.now(); ult = agora;
      try { if (S.poses) coachPose(agora); else if (zoomando || !A.R) ; else if (A.fase === 'busca') passo(); else if (A.fase === 'mira' || A.fase === 'pronto') segue(); } catch (e) { console.error(e); }
      custo = custo * .8 + (performance.now() - t) * .2;
    }
  }
  desenha(agora);
}

/* ---------- foto ---------- */
const editor = criaEditor({ aoFechar: () => { folga = performance.now() + 4000; if (!S.poses) para(); }, aoMudar: u => { $('mini').style.backgroundImage = u ? `url(${u})` : ''; $('mini').firstElementChild.style.display = u ? 'none' : ''; } });
function parecido(a, b) { let sa = 0, sb = 0, aa = 0, bb = 0, ab = 0; const n = a.length; for (let i = 0; i < n; i++) { sa += a[i]; sb += b[i]; aa += a[i] * a[i]; bb += b[i] * b[i]; ab += a[i] * b[i]; } return (ab / n - sa * sb / n / n) / Math.sqrt(Math.max(1e-3, (aa / n - (sa / n) ** 2) * (bb / n - (sb / n) ** 2))); }
async function fotoInteira(ref) {                               // foto de verdade do sensor, se o navegador der; confere se é a mesma cena
  if (!window.ImageCapture || S.frente) return null;
  try {
    // sem tamanho pedido o Safari escolhe a menor foto: pede a maior e, se ele recusar, aceita a que vier
    const ic = new ImageCapture(cam.track), foto = async () => { try { return await ic.takePhoto({ imageWidth: 8064, imageHeight: 6048 }); } catch { return await ic.takePhoto(); } };
    const b = await Promise.race([foto(), espera(4000)]); if (!b) return null;
    const m = await createImageBitmap(b), vw = video.videoWidth, vh = video.videoHeight;
    // mesmo do tamanho do vídeo a foto é melhor: passa pelo tratamento de foto do iPhone, o quadro de vídeo não
    if (m.width < vw * .98 || Math.abs(m.width / m.height - vw / vh) > .03) return null;
    const c = document.createElement('canvas'); c.width = 48; c.height = 64; const x = c.getContext('2d', { willReadFrequently: true }); x.drawImage(m, 0, 0, 48, 64);
    return parecido(cinza(x.getImageData(0, 0, 48, 64).data, 3072), ref) > .86 ? m : null;
  } catch (e) { console.warn(e); return null; }
}
let tirando = false;
async function tira(abreEditor = true) {
  if (!S.ativo || trocando || tirando || video.readyState < 2) return; tirando = true;
  try {
    const r = recorte(), c = document.createElement('canvas'); copia(c, Math.round(r.w), Math.round(r.h));
    const s = document.createElement('canvas'); s.width = 48; s.height = 64; const sx = s.getContext('2d', { willReadFrequently: true }); sx.drawImage(video, 0, 0, 48, 64); const ref = cinza(sx.getImageData(0, 0, 48, 64).data, 3072);
    $('flash').classList.remove('vai'); void $('flash').offsetWidth; $('flash').classList.add('vai'); fala('Foto tirada', true);
    const m = await fotoInteira(ref);
    if (m) { const k = m.width / r.vw; c.width = Math.round(r.w * k); c.height = Math.round(r.h * k); c.getContext('2d').drawImage(m, r.x * k, r.y * k, r.w * k, r.h * k, 0, 0, c.width, c.height); m.close?.(); }
    const n = A.q?.nome?.nome;
    await editor.guarda(c, { fonte: m ? 'o máximo que o Safari libera' : 'quadro do vídeo', modo: S.poses ? 0 : n ? 1 : 2, comida: COMIDA.has(n), construcao: CONSTRUCAO.has(n), rosto: S.poses ? luz?.rosto : null, roll: pitch > 60 ? null : roll, filme: S.filme < 0 ? null : FILMES[S.filme].id });
    if (abreEditor) await editor.abre();
  } finally { tirando = false; }
}

/* ---------- controles ---------- */
const marca = (id, v) => $(id).setAttribute('aria-pressed', !!v);
function controles() {
  marca('bPoses', S.poses); marca('bSolo', S.solo); marca('bTimer', S.timer); $('poses').hidden = !S.poses;
  $('bTimer').lastElementChild.textContent = S.timer ? S.timer + ' s' : 'Timer'; $('bProp').textContent = PROPS[S.prop][0]; $('bFilme').textContent = 'Filme: ' + (S.filme < 0 ? 'auto' : FILMES[S.filme].nome); marca('bFilme', !$('filmes').hidden);
  [...$('mProp').children].forEach((b, i) => b.setAttribute('aria-pressed', i === S.prop)); [...$('mOpc').children].forEach(b => b.setAttribute('aria-checked', S[b.dataset.k]));
  [...$('poses').querySelectorAll('[data-i]')].forEach(b => b.setAttribute('aria-pressed', +b.dataset.i === S.pose)); [...$('filmes').children].forEach((b, i) => b.setAttribute('aria-pressed', i === S.filme + 1));
  guardaPref();
}
$('achar').onclick = () => { paraContagem(); if (A.fase === 'parado') procura(); else if (A.fase === 'pronto') procura(); else para(); };
$('etiqueta').onclick = () => { if (A.fase === 'mira' && A.op.length > 1) { A.i = (A.i + 1) % A.op.length; mira(A.op[A.i]); } };
$('disparo').onclick = () => { if (contando) return paraContagem(); if (S.timer) contagem(S.timer, false); else tira(); };
$('bTimer').onclick = () => { S.timer = { 0: 3, 3: 10, 10: 0 }[S.timer]; paraContagem(); controles(); };
$('bPoses').onclick = alternaPoses;
$('bSolo').onclick = () => { S.solo = !S.solo; if (S.solo) { folga = performance.now() + 3000; fala('Apoia o celular e entra no quadro', true); } else { paraContagem(); window.speechSynthesis?.cancel(); } controles(); };
const fechaMenus = () => { $('mProp').hidden = $('mOpc').hidden = true; };
$('bProp').onclick = () => { const v = $('mProp').hidden; fechaMenus(); $('mProp').hidden = !v; };
$('bOpc').onclick = () => { const v = $('mOpc').hidden; fechaMenus(); $('mOpc').hidden = !v; };
$('guia').onclick = fechaMenus;
PROPS.forEach(([n, a], i) => { const b = document.createElement('button'), d = document.createElement('i'); d.style.cssText = `width:${a < 1 ? 20 * a : 20}px;height:${a < 1 ? 20 : 20 / a}px`; const c = document.createElement('span'); c.append(d); b.append(c, n); b.onclick = () => { S.prop = i; fechaMenus(); if (!S.poses) para(); controles(); ajusta(); }; $('mProp').append(b); });
for (const [k, n] of [['grade', 'Grade'], ['nivel', 'Nível'], ['auto', 'Tirar sozinho quando alinhar']]) { const b = document.createElement('button'); b.dataset.k = k; b.setAttribute('role', 'switch'); b.append(n, document.createElement('i')); b.onclick = () => { S[k] = !S[k]; controles(); }; $('mOpc').append(b); }
$('bFilme').onclick = () => { $('filmes').hidden = !$('filmes').hidden; controles(); ajusta(); };
$('vira').onclick = async () => { if (trocando || zoomando) return; paraContagem(); S.frente = !S.frente; if (!S.poses) para(); try { await abreCamera(); } catch (e) { falhou(e); } };
document.querySelectorAll('#lentes [data-f]').forEach(b => b.onclick = () => { if (!S.poses) para(); zoom(+b.dataset.f).catch(falhou); });
$('mini').onclick = () => { if (editor.tem()) { paraContagem(); editor.abre(); } else $('galeria').click(); };
$('galeria').onchange = async e => { const fs = [...e.target.files]; e.target.value = ''; if (fs.length && await editor.importa(fs)) { paraContagem(); editor.abre(); } };
POSES.forEach((p, i) => {
  if (!p.gente) return; const b = document.createElement('button'), c = document.createElement('canvas'); c.width = c.height = 174; desenhaBoneco(c.getContext('2d'), alvo(p, 1), 174, 174, '#f4f6f0');
  b.dataset.i = i; b.setAttribute('aria-label', p.nome); b.append(c); b.onclick = () => { S.pose = i; paraContagem(); ajusta(); acertaPessoas(); controles(); }; $('poses').append(b);
});
[{ nome: 'Automático' }, ...FILMES].forEach((f, i) => { const b = document.createElement('button'); b.textContent = f.nome; b.onclick = () => { S.filme = i - 1; controles(); }; $('filmes').append(b); });

/* ---------- início ---------- */
function capa() {                                               // uma cena simples com o quadro achado nela
  const c = $('capa'), r = c.getBoundingClientRect(), d = Math.min(devicePixelRatio || 1, 3); c.width = r.width * d; c.height = r.height * d;
  const x = c.getContext('2d'), w = c.width, h = c.height, R = (a, b, l, t, k, q = 0) => { x.fillStyle = k; x.beginPath(); x.roundRect(a * w, b * h, l * w, t * h, q * d); x.fill(); };
  x.save(); x.beginPath(); x.roundRect(0, 0, w, h, 20 * d); x.clip(); R(0, 0, 1, 1, '#d8674a'); R(0, .72, 1, .28, '#7d3527'); R(.62, .1, .27, .3, '#f3c9a0'); R(.635, .115, .24, .27, '#8fb9c9'); R(.75, .115, .012, .27, '#f3c9a0');
  R(.06, .6, .88, .035, '#4a1f17'); R(.12, .635, .025, .22, '#4a1f17'); R(.855, .635, .025, .22, '#4a1f17'); R(.62, .49, .035, .11, '#f0ede2', 2); R(.665, .46, .03, .14, '#2f5d62', 2); R(.7, .5, .04, .1, '#f0ede2', 2);
  R(.255, .475, .1, .125, '#f0ede2', 10); x.strokeStyle = '#24452f'; x.lineWidth = 3 * d; x.fillStyle = '#3f7a4d';
  for (const [a, b, g] of [[-.07, -.13, -.7], [-.03, -.2, -.25], [.03, -.21, .2], [.075, -.12, .75]]) { const X = .305 * w, Y = .48 * h, u = X + a * w, v = Y + b * h; x.beginPath(); x.moveTo(X, Y); x.quadraticCurveTo(X, (Y + v) / 2, u, v); x.stroke(); x.beginPath(); x.ellipse(u, v, w * .026, h * .05, g, 0, 7); x.fill(); }
  const q = [.15 * w, .2 * h, .47 * w, .66 * h]; x.fillStyle = 'rgba(10,11,10,.42)'; x.beginPath(); x.rect(0, 0, w, h); x.roundRect(q[0], q[1], q[2] - q[0], q[3] - q[1], 10 * d); x.fill('evenodd'); x.strokeStyle = COR; cantos(x, ...q, 24 * d, 4.5 * d); x.restore();
}
capa(); addEventListener('resize', () => { if (!$('inicio').hidden) capa(); });
function falhou(e) {
  console.error(e); $('inicio').hidden = false; S.ativo = false; capa();
  $('aviso').textContent = !navigator.mediaDevices ? 'A câmera só abre em endereço https. Hospeda o site e abre pelo link.' : e?.name === 'NotAllowedError' ? 'A câmera tá bloqueada. Libera nas permissões deste site no navegador e tenta de novo.' : e?.name === 'NotFoundError' ? 'Não achei nenhuma câmera neste aparelho.' : 'Não consegui abrir a câmera. Fecha outros apps que usam ela e tenta de novo.';
}
controles(); fase('parado');
$('comecar').onclick = async () => {
  if (!motor) { $('aviso').textContent = 'Este navegador não tem WebGL, que o app precisa.'; return; }
  try {                                                        // iOS exige pedir isso dentro do toque
    const pede = X => X?.requestPermission ? X.requestPermission().catch(() => 'denied') : Promise.resolve('granted');
    const perm = Promise.all([pede(window.DeviceMotionEvent), pede(window.DeviceOrientationEvent)]);
    if (!iniciado) perm.then(p => p.includes('granted') && ouveMovimento());
    await perm; await abreCamera();
    $('inicio').hidden = true; S.ativo = true; ajusta();
    if (!iniciado) { iniciado = true; requestAnimationFrame(quadro); modelo('objeto').then(() => modelo('nome')); }
    navigator.wakeLock?.request('screen').catch(() => {});
  } catch (e) { falhou(e); }
};
document.addEventListener('visibilitychange', () => { if (document.hidden) { paraContagem(); return; } if (S.ativo) { navigator.wakeLock?.request('screen').catch(() => {}); if (cam.track?.readyState === 'ended') abreCamera().catch(falhou); else video.play().catch(() => {}); } });
