// Acha a foto dentro da cena: testa centenas de quadros possíveis e devolve os melhores.
export const AW = 96;                                        // a cena é lida nesta largura
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));

// Assuntos do detector: peso > 0 rende foto, < 0 é coisa pra deixar de fora do quadro.
export const PESO = {
  person: -1, tv: -.9, laptop: -.5, 'cell phone': -.6, remote: -.6, toilet: -1, refrigerator: -.4, microwave: -.4, oven: -.3, keyboard: -.4, mouse: -.4,
  'dining table': 0, bed: 0, couch: 0, chair: .25, sink: 0, 'traffic light': 0, handbag: .1, backpack: .1,
  vase: 1, 'potted plant': 1, 'wine glass': .8, cup: .8, bowl: .6, bottle: .5, book: .4, clock: .8, 'teddy bear': .8, cat: 1.4, dog: 1.4, bird: 1.2, horse: 1.2,
  bicycle: 1, motorcycle: 1, car: .7, boat: 1, bench: .3, umbrella: .8, kite: .8, surfboard: .8, skateboard: .7,
  pizza: 1, cake: 1, sandwich: .9, donut: .9, 'hot dog': .7, banana: .6, apple: .7, orange: .7,
};

export const BICHO = new Set(['cat', 'dog', 'bird', 'horse']);           // tem cabeça e se mexe: não pode sair cortado

function integral(a, w, h) {
  const s = new Float64Array((w + 1) * (h + 1));
  for (let y = 0; y < h; y++) { let l = 0; for (let x = 0; x < w; x++) { l += a[y * w + x]; s[(y + 1) * (w + 1) + x + 1] = s[y * (w + 1) + x + 1] + l; } }
  return (x0, y0, x1, y1) => s[y1 * (w + 1) + x1] - s[y0 * (w + 1) + x1] - s[y1 * (w + 1) + x0] + s[y0 * (w + 1) + x0];
}

// Linha reta e comprida (ponte, prédio, estante) tem gradiente numa direção só; folha e grama têm em todas.
function estrutura(g, verde, W2, H2) {
  const N = W2 * H2, xx = new Float32Array(N), yy = new Float32Array(N), xy = new Float32Array(N);
  for (let y = 1; y < H2 - 1; y++) for (let x = 1; x < W2 - 1; x++) {
    const i = y * W2 + x, a = g[i + 1 - W2] + 2 * g[i + 1] + g[i + 1 + W2] - g[i - 1 - W2] - 2 * g[i - 1] - g[i - 1 + W2], b = g[i + W2 - 1] + 2 * g[i + W2] + g[i + W2 + 1] - g[i - W2 - 1] - 2 * g[i - W2] - g[i - W2 + 1], q = Math.min(1, 160 / (Math.hypot(a, b) + 1));
    xx[i] = a * a * q * q; yy[i] = b * b * q * q; xy[i] = a * b * q * q;
  }
  const X = integral(xx, W2, H2), Y = integral(yy, W2, H2), Z = integral(xy, W2, H2), V = integral(verde, W2, H2), w = W2 >> 1, h = H2 >> 1, o = new Float32Array(w * h), R = 6;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const x0 = Math.max(0, 2 * x - R), x1 = Math.min(W2, 2 * x + R + 1), y0 = Math.max(0, 2 * y - R), y1 = Math.min(H2, 2 * y + R + 1), n = (x1 - x0) * (y1 - y0), a = X(x0, y0, x1, y1) / n, b = Y(x0, y0, x1, y1) / n, c = Z(x0, y0, x1, y1) / n;
    const co = Math.sqrt((a - b) ** 2 + 4 * c * c) / (a + b + 200); o[y * w + x] = clamp((co - .3) / .5) * Math.min(1, Math.sqrt(a + b) / 90) * clamp(1 - 1.6 * V(x0, y0, x1, y1) / n);
  }
  return o;
}

// d2: RGBA com o dobro da largura (AW * 2). A estrutura usa o tamanho cheio; o resto, a metade.
export function mapas(d2, H, dets = []) {
  const W = AW, N = W * H, W2 = W * 2, H2 = H * 2, d = new Uint8ClampedArray(N * 4), g2 = new Float32Array(W2 * H2), v2 = new Float32Array(W2 * H2);
  for (let i = 0; i < W2 * H2; i++) { const r = d2[i * 4], g = d2[i * 4 + 1], b = d2[i * 4 + 2]; g2[i] = r * .299 + g * .587 + b * .114; v2[i] = 2 * g - r - b > 16 + .1 * g2[i] ? 1 : 0; }
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) for (let k = 0; k < 3; k++) { const i = (2 * y * W2 + 2 * x) * 4 + k; d[(y * W + x) * 4 + k] = (d2[i] + d2[i + 4] + d2[i + W2 * 4] + d2[i + W2 * 4 + 4]) / 4; }
  const reta = estrutura(g2, v2, W2, H2), verde = new Float32Array(N), ceu = new Float32Array(N);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const i = 2 * y * W2 + 2 * x, k = (y * W + x) * 4; verde[y * W + x] = (v2[i] + v2[i + 1] + v2[i + W2] + v2[i + W2 + 1]) / 4; ceu[y * W + x] = d[k + 2] > 120 && d[k + 2] > d[k] * 1.12 && d[k + 2] >= d[k + 1] * 1.02 ? 1 : 0; }
  const c = [new Float32Array(N), new Float32Array(N), new Float32Array(N)];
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
  for (let i = 0; i < N; i++) reta[i] *= 1 - ruim[i];
  return { W, H, L, sal, borda, ruim, est, esc, reta, verde, ceu };
}

// Pedaços que o classificador vai olhar: três tamanhos, cobrindo a cena. Cada um também é um quadro possível.
export function pedacos(asp) {
  const o = [{ x0: 0, y0: 0, x1: 1, y1: 1 }];
  for (const [f, nx, ny] of [[.3, 6, 6], [.42, 4, 4], [.22, 7, 8]]) for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const x = i / (nx - 1) * (1 - f), y = .04 + j / (ny - 1) * (.92 - f); o.push({ x0: x, y0: y, x1: x + f, y1: y + f }); }
  return o;
}
const iou = (a, b) => { const i = Math.max(0, Math.min(a.x1, b.x1) - Math.max(a.x0, b.x0)) * Math.max(0, Math.min(a.y1, b.y1) - Math.max(a.y0, b.y0)); return i / ((a.x1 - a.x0) * (a.y1 - a.y0) + (b.x1 - b.x0) * (b.y1 - b.y0) - i); };

// vistos: [{x0,y0,x1,y1, bom: {nome, art, peso, certeza} | null, mau: 0..1}] vindo do classificador
// onde cada assunto está de verdade: centro dos pedaços em que ele aparece, pesado pela certeza
function lugares(vistos) {
  const o = {};
  for (const v of vistos) if (v.bom && v.x1 - v.x0 < .9) { const f = v.x1 - v.x0, k = v.bom.certeza ** 2 / (f * f), a = o[v.bom.nome] ||= { k: 0, x: 0, y: 0, n: 0 }; a.k += k; a.n++; a.x += k * (v.x0 + v.x1) / 2; a.y += k * (v.y0 + v.y1) / 2; }
  for (const a of Object.values(o)) { a.x /= a.k; a.y /= a.k; }
  return o;
}
export function achaFotos(m, dets = [], { vistos = [], min = .24, max = .5, quantas = 6 } = {}) {
  const { W, H } = m, S = integral(m.sal, W, H), B = integral(m.borda, W, H), R = integral(m.ruim, W, H), E = integral(m.est, W, H), D = integral(m.esc, W, H), Lu = integral(m.L, W, H), Re = integral(m.reta, W, H), Ve = integral(m.verde, W, H), Ce = integral(m.ceu, W, H);
  const onde = lugares(vistos), tR = Re(0, 0, W, H) / (W * H), tV = Ve(0, 0, W, H) / (W * H);
  const Sx = integral(m.sal.map((v, i) => v * (i % W + .5)), W, H), Sy = integral(m.sal.map((v, i) => v * ((i / W | 0) + .5)), W, H);
  const mS = S(0, 0, W, H) / (W * H) + 1e-3, mB = B(0, 0, W, H) / (W * H) + 1e-3, lista = [];
  const avalia = (x0, y0, f, alvo) => {
    const w = Math.round(W * f), h = Math.round(H * f); x0 = Math.round(x0); y0 = Math.round(y0);
    if (x0 < 0 || y0 < 0 || x0 + w > W || y0 + h > H) return;
    const x1 = x0 + w, y1 = y0 + h, A = w * h, s = S(x0, y0, x1, y1), ruim0 = R(x0, y0, x1, y1) / A;
    const q = { x0: x0 / W, y0: y0 / H, x1: x1 / W, y1: y1 / H }; let sem = 0, mau = 0, visto = null;
    for (const v of vistos) {                                    // assunto visto num pedaço só pode ser engano: vale menos
      const u = iou(q, v); if (u < .4) continue; const k = clamp((u - .3) / .55);
      if (v.bom) { const l = onde[v.bom.nome], longe = l ? Math.hypot(l.x - (q.x0 + q.x1) / 2, l.y - (q.y0 + q.y1) / 2) / f : 0, e = v.bom.peso * v.bom.certeza * k * (1 - clamp((longe - .3) * .9, 0, .55)) * (!l || l.n > 2 ? 1 : l.n > 1 ? .85 : .6); if (e > sem) { sem = e; visto = v.bom; } }
      mau = Math.max(mau, (v.mau || 0) * k);
    }
    // braço e perna ficam de fora, a não ser que tenha assunto ali (relógio no pulso, café na mão)
    if (ruim0 > .45 && sem < .3) return; const ruim = ruim0 * clamp(1 - sem * 2.2);
   
    const inter = clamp((s / A / mS - .7) / 1.5), det = clamp((B(x0, y0, x1, y1) / A / mB - .5) / 1.4);
    const cx = (Sx(x0, y0, x1, y1) / (s + 1e-3) - x0) / w, cy = (Sy(x0, y0, x1, y1) / (s + 1e-3) - y0) / h;
    const lugar = 1 - clamp(Math.min(...[1 / 3, .5, 2 / 3].map(t => Math.abs(cx - t))) * .8 + Math.abs(cy - .52), 0, .3) / .3;
    // borda limpa: nada importante cortado na beirada
    const t = Math.max(1, Math.round(w * .06)), miolo = S(x0 + t, y0 + t, x1 - t, y1 - t), beira = (s - miolo) / (A - (w - 2 * t) * (h - 2 * t)), limpa = 1 - clamp((beira / (s / A + 1e-3) - .45) / .9);
    const lum = Lu(x0, y0, x1, y1) / A, luz = clamp(1 - Math.abs(lum - 112) / 100) * (1 - clamp(E(x0, y0, x1, y1) / A * 2.5)) * (1 - clamp(D(x0, y0, x1, y1) / A * 1.3 - .15, 0, .8));
    let assunto = 0, quem = null, fere = 0;
    for (const o of dets) {
      const p = PESO[o.nome] ?? .2; if (p <= 0) continue;
      const ox0 = o.x0 * W, ox1 = o.x1 * W, oy0 = o.y0 * H, oy1 = o.y1 * H, area = (ox1 - ox0) * (oy1 - oy0);
      const dentro = Math.max(0, Math.min(ox1, x1) - Math.max(ox0, x0)) * Math.max(0, Math.min(oy1, y1) - Math.max(oy0, y0)) / Math.max(1, area);
      const vivo = BICHO.has(o.nome); if (vivo && dentro > .06 && dentro < .92) fere = Math.max(fere, 1 - dentro);
      if (dentro < .92) continue;
      let v = p * o.score * clamp(area / A / (vivo ? .22 : .1), .25, 1);
      if (vivo) {                                                // bicho grande no quadro, com folga na beirada e perto do meio
        const px = ((ox0 + ox1) / 2 - x0) / w, py = ((oy0 + oy1) / 2 - y0) / h, folga = Math.min((ox0 - x0) / w, (x1 - ox1) / w, (oy0 - y0) / h, (y1 - oy1) / h);
        v *= 1.3 * (1 - clamp((Math.abs(px - .5) - .18) * 2.5, 0, .7)) * (1 - clamp((Math.abs(py - .52) - .1) * 2.5, 0, .7)); fere = Math.max(fere, clamp((.05 - folga) * 5, 0, .3));
      } if (v > assunto) { assunto = v; quem = o; }
    }
    // construção no meio de natureza: linhas fortes puxam, mato e céu vazio empurram
    const re = Re(x0, y0, x1, y1) / A, reta = clamp(re / .16) * clamp(re / (tR * 1.5 + 1e-3)), mato = Math.max(0, Ve(x0, y0, x1, y1) / A - .25) * clamp((.85 - tV) / .3), vazio = Math.max(0, Ce(x0, y0, x1, y1) / A - .3);
    const base = .2 * inter + .08 * det + .14 * lugar + .12 * limpa + .14 * luz + (vistos.length ? .1 : .3) * reta + .3 * Math.min(1, assunto) - .3 * mato - .2 * vazio - .75 * ruim - (y1 > H * .95 ? .08 : 0) - (quem && BICHO.has(quem.nome) ? 0 : Math.abs(f - .3) * .35) + (alvo ? .02 : 0);
    // saber o que é vale mais que contraste: um relógio reconhecido ganha de um canto chamativo sem assunto
    // na beirada da cena o assunto quase sempre tá cortado
    const corta = (x0 <= 1 || x1 >= W - 1 ? 1 : 0) + (y0 <= 1 || y1 >= H - 1 ? 1 : 0), tema = Math.max(sem, assunto * .75) * (1 - .3 * corta), nota = .6 * (sem > .22 ? Math.max(base, .32) : base) + .95 * Math.min(1, tema) - .35 * mau - .07 * corta - Math.min(.6, fere * 1.1);
    // textura de verdade, descontada a luz: parede e chão lisos ficam bem abaixo de qualquer cena
    const vivo = B(x0, y0, x1, y1) / A * 120 / (lum + 20);
    lista.push({ visto, sem, vivo, x0: x0 / W, y0: y0 / H, x1: x1 / W, y1: y1 / H, nota, f, quem, luz, inter, det, limpa, cx, cy, lum, reta, mato });
  };
  for (let f = min; f <= max + 1e-6; f += (max - min) / 4) { const p = Math.max(2, Math.round(W * .03)); for (let y = 0; y <= H * (1 - f); y += p) for (let x = 0; x <= W * (1 - f); x += p) avalia(x, y, f); }
  // quadros montados em volta de cada assunto conhecido, com ele no centro ou nos terços
  for (const o of dets) if ((PESO[o.nome] ?? .2) > 0) for (const enche of BICHO.has(o.nome) ? [.42, .55, .68, .8] : [.3, .42, .55]) {
    const f = clamp(Math.max((o.x1 - o.x0) / enche, (o.y1 - o.y0) / (enche + .12)), min, BICHO.has(o.nome) ? .96 : max), cx = (o.x0 + o.x1) / 2, cy = (o.y0 + o.y1) / 2;
    for (const px of [1 / 3, .5, 2 / 3]) for (const py of [.45, .55, .64]) avalia(clamp(cx - px * f, 0, 1 - f) * W, clamp(cy - py * f, 0, 1 - f) * H, f, o);
  }
  for (const v of vistos) if (v.bom && v.x1 - v.x0 < .9) for (const [dx, dy, k] of [[0, 0, 1], [.05, 0, 1], [-.05, 0, 1], [0, .05, 1], [0, -.05, 1], [0, 0, .86], [0, 0, 1.15]]) { const f = clamp((v.x1 - v.x0) * k, min, max), cx = (v.x0 + v.x1) / 2 + dx, cy = (v.y0 + v.y1) / 2 + dy; avalia(clamp(cx - f / 2, 0, 1 - f) * W, clamp(cy - f / 2, 0, 1 - f) * H, f, null); }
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

// Nome do que está no quadro: vale o que mais pedaços vizinhos concordam, não o palpite de um só.
export function nomeia(q, vistos) {
  const o = {}; for (const v of vistos) if (v.bom) { const u = iou(q, v); if (u > .2) (o[v.bom.nome] ||= { t: v.bom, s: 0 }).s += v.bom.certeza * u; }
  const m = Object.values(o).sort((a, b) => b.s - a.s)[0]; return m && m.s > .28 ? m.t : null;
}
