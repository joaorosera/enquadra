// Acha a foto dentro da cena: testa centenas de quadros possíveis e devolve os melhores.
export const AW = 96;                                        // a cena é lida nesta largura
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));

// Assuntos do detector: peso > 0 rende foto, < 0 é coisa pra deixar de fora do quadro.
export const PESO = {
  person: -1, tv: -.9, laptop: -.5, 'cell phone': -.6, remote: -.6, toilet: -1, refrigerator: -.4, microwave: -.4, oven: -.3, keyboard: -.4, mouse: -.4,
  'dining table': 0, bed: 0, couch: 0, chair: .25, sink: 0, 'traffic light': 0, handbag: .1, backpack: .1,
  vase: 1, 'potted plant': 1, 'wine glass': .8, cup: .8, bowl: .6, bottle: .5, book: .4, clock: .8, 'teddy bear': .8, cat: 1.4, dog: 1.4, bird: 1.2, horse: 1.2,
  bicycle: 1, motorcycle: 1, car: .7, boat: 1, bench: .7, umbrella: .8, kite: .8, surfboard: .8, skateboard: .7,
  pizza: 1, cake: 1, sandwich: .9, donut: .9, 'hot dog': .7, banana: .6, apple: .7, orange: .7,
};

function integral(a, w, h) {
  const s = new Float64Array((w + 1) * (h + 1));
  for (let y = 0; y < h; y++) { let l = 0; for (let x = 0; x < w; x++) { l += a[y * w + x]; s[(y + 1) * (w + 1) + x + 1] = s[y * (w + 1) + x + 1] + l; } }
  return (x0, y0, x1, y1) => s[y1 * (w + 1) + x1] - s[y0 * (w + 1) + x1] - s[y1 * (w + 1) + x0] + s[y0 * (w + 1) + x0];
}

export function mapas(d, H, dets = []) {
  const W = AW, N = W * H, c = [new Float32Array(N), new Float32Array(N), new Float32Array(N)];
  const L = c[0], est = new Float32Array(N), esc = new Float32Array(N), ruim = new Float32Array(N), borda = new Float32Array(N), sal = new Float32Array(N);
  for (let i = 0; i < N; i++) {
    const r = d[i * 4], g = d[i * 4 + 1], b = d[i * 4 + 2]; L[i] = r * .299 + g * .587 + b * .114; c[1][i] = r - g; c[2][i] = (r + g) / 2 - b;
    if (L[i] > 244) est[i] = 1; if (L[i] < 16) esc[i] = 1;
  }
  const I = c.map(a => integral(a, W, H));
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = y * W + x; let v = 0;
    for (const [p, g] of [[1, 6], [2, 14]]) {                 // o que destoa da vizinhança, em duas escalas
      const med = (k, R) => { const x0 = Math.max(0, x - R), x1 = Math.min(W, x + R + 1), y0 = Math.max(0, y - R), y1 = Math.min(H, y + R + 1); return I[k](x0, y0, x1, y1) / ((x1 - x0) * (y1 - y0)); };
      v += Math.abs(med(0, p) - med(0, g)) * .7 + Math.abs(med(1, p) - med(1, g)) + Math.abs(med(2, p) - med(2, g)) * .8;
    }
    sal[i] = Math.min(v, 90);
    borda[i] = Math.min(80, Math.abs(L[y * W + Math.min(W - 1, x + 1)] - L[y * W + Math.max(0, x - 1)]) + Math.abs(L[Math.min(H - 1, y + 1) * W + x] - L[Math.max(0, y - 1) * W + x]));
  }
  for (const t of dets) {
    const p = PESO[t.nome] ?? 0; if (p >= 0 || t.score < .3) continue;
    for (let y = Math.max(0, Math.floor(t.y0 * H)); y < Math.min(H, t.y1 * H); y++) for (let x = Math.max(0, Math.floor(t.x0 * W)); x < Math.min(W, t.x1 * W); x++) ruim[y * W + x] = Math.max(ruim[y * W + x], -p);
  }
  for (let i = 0; i < N; i++) { sal[i] *= 1 - ruim[i]; borda[i] *= 1 - ruim[i] * .8; }
  return { W, H, L, sal, borda, ruim, est, esc };
}

export function achaFotos(m, dets = [], { min = .27, max = .56, quantas = 6 } = {}) {
  const { W, H } = m, S = integral(m.sal, W, H), B = integral(m.borda, W, H), R = integral(m.ruim, W, H), E = integral(m.est, W, H), D = integral(m.esc, W, H), Lu = integral(m.L, W, H);
  const Sx = integral(m.sal.map((v, i) => v * (i % W + .5)), W, H), Sy = integral(m.sal.map((v, i) => v * ((i / W | 0) + .5)), W, H);
  const mS = S(0, 0, W, H) / (W * H) + 1e-3, mB = B(0, 0, W, H) / (W * H) + 1e-3, lista = [];
  const avalia = (x0, y0, f, alvo) => {
    const w = Math.round(W * f), h = Math.round(H * f); x0 = Math.round(x0); y0 = Math.round(y0);
    if (x0 < 0 || y0 < 0 || x0 + w > W || y0 + h > H) return;
    const x1 = x0 + w, y1 = y0 + h, A = w * h, s = S(x0, y0, x1, y1), ruim = R(x0, y0, x1, y1) / A; if (ruim > .45) return;
    const inter = clamp((s / A / mS - .7) / 1.5), det = clamp((B(x0, y0, x1, y1) / A / mB - .5) / 1.4);
    const cx = (Sx(x0, y0, x1, y1) / (s + 1e-3) - x0) / w, cy = (Sy(x0, y0, x1, y1) / (s + 1e-3) - y0) / h;
    const lugar = 1 - clamp(Math.min(...[1 / 3, .5, 2 / 3].map(t => Math.abs(cx - t))) * .8 + Math.abs(cy - .52), 0, .3) / .3;
    // borda limpa: nada importante cortado na beirada
    const t = Math.max(1, Math.round(w * .06)), miolo = S(x0 + t, y0 + t, x1 - t, y1 - t), beira = (s - miolo) / (A - (w - 2 * t) * (h - 2 * t)), limpa = 1 - clamp((beira / (s / A + 1e-3) - .45) / .9);
    const lum = Lu(x0, y0, x1, y1) / A, luz = clamp(1 - Math.abs(lum - 112) / 100) * (1 - clamp(E(x0, y0, x1, y1) / A * 2.5)) * (1 - clamp(D(x0, y0, x1, y1) / A * 1.3 - .15, 0, .8));
    let assunto = 0, quem = null;
    for (const o of dets) {
      const p = PESO[o.nome] ?? .2; if (p <= 0) continue;
      const ox0 = o.x0 * W, ox1 = o.x1 * W, oy0 = o.y0 * H, oy1 = o.y1 * H, area = (ox1 - ox0) * (oy1 - oy0);
      const dentro = Math.max(0, Math.min(ox1, x1) - Math.max(ox0, x0)) * Math.max(0, Math.min(oy1, y1) - Math.max(oy0, y0)) / Math.max(1, area);
      if (dentro < .92) continue;
      const v = p * o.score * clamp(area / A / .1, .25, 1); if (v > assunto) { assunto = v; quem = o; }
    }
    const nota = .27 * inter + .13 * det + .14 * lugar + .16 * limpa + .16 * luz + .3 * Math.min(1, assunto) - .75 * ruim - (y1 > H * .95 ? .08 : 0) - Math.abs(f - .4) * .25 + (alvo ? .02 : 0);
    lista.push({ x0: x0 / W, y0: y0 / H, x1: x1 / W, y1: y1 / H, nota, f, quem, luz, inter, det, limpa, cx, cy, lum });
  };
  for (let f = min; f <= max + 1e-6; f += (max - min) / 4) { const p = Math.max(2, Math.round(W * .03)); for (let y = 0; y <= H * (1 - f); y += p) for (let x = 0; x <= W * (1 - f); x += p) avalia(x, y, f); }
  // quadros montados em volta de cada assunto conhecido, com ele no centro ou nos terços
  for (const o of dets) if ((PESO[o.nome] ?? .2) > 0) for (const enche of [.3, .42, .55]) {
    const f = clamp(Math.max((o.x1 - o.x0) / enche, (o.y1 - o.y0) / (enche + .12)), min, max), cx = (o.x0 + o.x1) / 2, cy = (o.y0 + o.y1) / 2;
    for (const px of [1 / 3, .5, 2 / 3]) for (const py of [.45, .55, .64]) avalia(clamp(cx - px * f, 0, 1 - f) * W, clamp(cy - py * f, 0, 1 - f) * H, f, o);
  }
  lista.sort((a, b) => b.nota - a.nota);
  const top = [];
  for (const c of lista) {
    if (top.length >= quantas) break;
    if (top.every(t => { const i = Math.max(0, Math.min(c.x1, t.x1) - Math.max(c.x0, t.x0)) * Math.max(0, Math.min(c.y1, t.y1) - Math.max(c.y0, t.y0)); return i / Math.min(c.f * c.f, t.f * t.f) < .4; })) top.push(c);
  }
  return top;
}

// Caixa do que mais chama atenção dentro de um quadro: é isso que vai pro classificador dar nome.
export function miolo(m, q) {
  if (q.quem) return q.quem;
  const { W, H, sal } = m, x0 = q.x0 * W | 0, y0 = q.y0 * H | 0, x1 = q.x1 * W | 0, y1 = q.y1 * H | 0, I = integral(sal, W, H), l = Math.max(6, Math.round((x1 - x0) * .55)); let b = null, v = -1;
  for (let y = y0; y + l <= y1; y++) for (let x = x0; x + l <= x1; x++) { const s = I(x, y, x + l, y + l); if (s > v) { v = s; b = { x0: x / W, y0: y / H, x1: (x + l) / W, y1: (y + l) / H }; } }
  return b || q;
}
