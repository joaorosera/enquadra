// Rastreador: mantém o quadro grudado no assunto enquanto o celular se mexe.
// Compara um recorte guardado com cada quadro novo (correlação normalizada), com o giroscópio dando o palpite.
export const RW = 120;
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));

export function cinza(d, n) { const g = new Float32Array(n); for (let i = 0; i < n; i++) g[i] = d[i * 4] * .299 + d[i * 4 + 1] * .587 + d[i * 4 + 2] * .114; return g; }

function recorta(g, W, H, cx, cy, w, h, nx, ny) {              // amostra nx x ny da região, com média e norma prontas
  const v = new Float32Array(nx * ny); let s = 0, k = 0;
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
    const x = clamp((cx - w / 2 + (i + .5) / nx * w) * W - .5, 0, W - 1.001), y = clamp((cy - h / 2 + (j + .5) / ny * h) * H - .5, 0, H - 1.001), a = x | 0, b = y | 0, fx = x - a, fy = y - b, q = b * W + a;
    s += v[k++] = (g[q] * (1 - fx) + g[q + 1] * fx) * (1 - fy) + (g[q + W] * (1 - fx) + g[q + W + 1] * fx) * fy;
  }
  const m = s / v.length; let n = 0; for (let i = 0; i < v.length; i++) { v[i] -= m; n += v[i] * v[i]; }
  return { v, n: Math.sqrt(n) + 1e-3 };
}
function nota(t, g, W, H, cx, cy, w, h) {
  const { v, n } = t, nx = t.nx, ny = t.ny; let s = 0, ss = 0, sv = 0, k = 0, fora = 0;
  for (let j = 0; j < ny; j++) {
    const y = Math.round((cy - h / 2 + (j + .5) / ny * h) * H - .5);
    for (let i = 0; i < nx; i++, k++) { const x = Math.round((cx - w / 2 + (i + .5) / nx * w) * W - .5); if (x < 0 || y < 0 || x >= W || y >= H) { fora++; continue; } const p = g[y * W + x]; s += p; ss += p * p; sv += p * v[k]; }
  }
  const m = v.length - fora; if (m < v.length * .55) return -1;
  const va = ss - s * s / m; return va < 40 * m * .2 ? 0 : sv / (Math.sqrt(va) * n) * (m === v.length ? 1 : .97);
}

export function criaRastro(g, W, H, q) {
  const ini = { cx: (q.x0 + q.x1) / 2, cy: (q.y0 + q.y1) / 2, w: q.x1 - q.x0, h: q.y1 - q.y0 };
  const nx = 22, ny = Math.round(22 * ini.h * H / (ini.w * W)), faz = (gg, p) => Object.assign(recorta(gg, W, H, p.cx, p.cy, p.w, p.h, nx, ny), { nx, ny, w: p.w });
  const T0 = faz(g, ini); let T1 = T0, p = { ...ini, esc: 1, conf: 1 }, perdido = 0;
  const base = ini;
  return {
    get p() { return p; }, get perdido() { return perdido; },
    // dx, dy: palpite de quanto a cena andou (fração do quadro), vindo do giroscópio
    passo(g, dx = 0, dy = 0) {
      const varre = (c, r, ps, escs) => { let b = { v: -2 }; for (const e of escs) for (let j = -r; j <= r; j += ps) for (let i = -r; i <= r; i += ps) { const cx = c.cx + i / W, cy = c.cy + j / H; for (const t of T1 === T0 ? [T0] : [T0, T1]) { const v = nota(t, g, W, H, cx, cy, base.w * e, base.h * e) + (t === T0 ? .02 : 0); if (v > b.v) b = { v, cx, cy, e }; } } return b; };
      const pal = { cx: p.cx + dx, cy: p.cy + dy }, e = p.esc;
      let b = varre(pal, perdido > 4 ? 30 : 16, perdido > 4 ? 4 : 3, perdido > 4 ? [1, e] : [e * .94, e, e * 1.06]);
      b = varre(b, 3, 1, [b.e * .97, b.e, b.e * 1.03]);
      // perdeu de vista: só volta a grudar com certeza alta, senão cola em qualquer coisa parecida
      if (b.v < (perdido > 3 ? .72 : .52) || b.e < .68 || b.e > 1.6) { perdido++; p = { ...p, cx: pal.cx, cy: pal.cy, conf: Math.max(0, b.v) }; return p; }
      perdido = 0;
      p = { cx: b.cx, cy: b.cy, esc: clamp(b.e, .6, 1.8), w: base.w * b.e, h: base.h * b.e, conf: b.v };
      if (b.v > .72 && p.cx - p.w / 2 > 0 && p.cx + p.w / 2 < 1 && p.cy - p.h / 2 > 0 && p.cy + p.h / 2 < 1) T1 = faz(g, p);
      return p;
    },
  };
}
