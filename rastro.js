// Rastreador: segue a CENA inteira e, com ela, qualquer quadro marcado nela.
// Pega cantos com textura pela imagem toda, acha cada um na imagem nova e tira daí o movimento do celular.
// Parede lisa não tem canto, então não engana; se o quadro sai da tela, a conta continua e ele volta pro lugar certo.
export const RW = 120;
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
export function cinza(d, n) { const g = new Float32Array(n); for (let i = 0; i < n; i++) g[i] = d[i * 4] * .299 + d[i * 4 + 1] * .587 + d[i * 4 + 2] * .114; return g; }

// tira o degradê (sombra, brilho da parede): sobra só textura e contorno
function realce(g, W, H, R = 5) {
  const S = new Float64Array((W + 1) * (H + 1)), o = new Float32Array(W * H);
  for (let y = 0; y < H; y++) { let l = 0; for (let x = 0; x < W; x++) { l += g[y * W + x]; S[(y + 1) * (W + 1) + x + 1] = S[y * (W + 1) + x + 1] + l; } }
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const x0 = Math.max(0, x - R), x1 = Math.min(W, x + R + 1), y0 = Math.max(0, y - R), y1 = Math.min(H, y + R + 1); o[y * W + x] = clamp(g[y * W + x] - (S[y1 * (W + 1) + x1] - S[y0 * (W + 1) + x1] - S[y1 * (W + 1) + x0] + S[y0 * (W + 1) + x0]) / ((x1 - x0) * (y1 - y0)), -45, 45); }
  return o;
}
const P = 4, NP = (2 * P + 1) ** 2;                               // remendo de 9x9
function cantosDe(h, W, H) {                                      // o melhor canto de cada célula, espalhados pela imagem
  const C = 12, o = [];
  for (let cy = 0; cy + C <= H; cy += C) for (let cx = 0; cx + C <= W; cx += C) {
    let m = 0, mx = 0, my = 0;
    for (let y = Math.max(P + 2, cy); y < Math.min(H - P - 2, cy + C); y += 2) for (let x = Math.max(P + 2, cx); x < Math.min(W - P - 2, cx + C); x += 2) {
      let a = 0, b = 0, c = 0; for (let j = -2; j <= 2; j++) for (let i = -2; i <= 2; i++) { const q = (y + j) * W + x + i, gx = h[q + 1] - h[q - 1], gy = h[q + W] - h[q - W]; a += gx * gx; b += gy * gy; c += gx * gy; }
      const e = (a + b) / 2 - Math.sqrt(((a - b) / 2) ** 2 + c * c); if (e > m) { m = e; mx = x; my = y; }
    }
    if (m > 260) o.push(remendo(h, W, mx, my, m));
  }
  return o.sort((a, b) => b.m - a.m).slice(0, 60);
}
function remendo(h, W, x, y, m) { const v = new Float32Array(NP); let s = 0, k = 0; for (let j = -P; j <= P; j++) for (let i = -P; i <= P; i++) s += v[k++] = h[(y + j) * W + x + i]; s /= NP; let n = 0; for (k = 0; k < NP; k++) { v[k] -= s; n += v[k] * v[k]; } return { x, y, v, n: Math.sqrt(n) + 1e-3, m }; }
function acha(t, h, W, H, px, py, r) {                            // procura o remendo perto de (px, py)
  const x0 = Math.max(P, Math.round(px) - r), x1 = Math.min(W - P - 1, Math.round(px) + r), y0 = Math.max(P, Math.round(py) - r), y1 = Math.min(H - P - 1, Math.round(py) + r); if (x0 > x1 || y0 > y1) return null;
  const w = x1 - x0 + 1, mapa = new Float32Array(w * (y1 - y0 + 1)); let b = -1, bx = 0, by = 0;
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
    let s = 0, ss = 0, sv = 0, k = 0; for (let j = -P; j <= P; j++) { let q = (y + j) * W + x - P; for (let i = 0; i <= 2 * P; i++, k++, q++) { const p = h[q]; s += p; ss += p * p; sv += p * t.v[k]; } }
    const va = ss - s * s / NP, c = va < 60 ? 0 : sv / (Math.sqrt(va) * t.n); mapa[(y - y0) * w + x - x0] = c; if (c > b) { b = c; bx = x; by = y; }
  }
  if (b < .72) return null;
  const c = (x, y) => x < x0 || x > x1 || y < y0 || y > y1 ? b - .1 : mapa[(y - y0) * w + x - x0], sub = (l, r) => { const d = l + r - 2 * b; return d < -1e-4 ? clamp((l - r) / (2 * d), -.5, .5) : 0; };
  return { u: bx + sub(c(bx - 1, by), c(bx + 1, by)), v: by + sub(c(bx, by - 1), c(bx, by + 1)), s: b };
}

// ---- rotação: o celular gira, então cada ponto da cena é uma direção e o movimento é uma matriz 3x3
const EU = [1, 0, 0, 0, 1, 0, 0, 0, 1];
const vezes = (A, B) => { const o = new Array(9); for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) o[i * 3 + j] = A[i * 3] * B[j] + A[i * 3 + 1] * B[3 + j] + A[i * 3 + 2] * B[6 + j]; return o; };
const volta = A => [A[0], A[3], A[6], A[1], A[4], A[7], A[2], A[5], A[8]];
const gira = (R, p) => [R[0] * p[0] + R[1] * p[1] + R[2] * p[2], R[3] * p[0] + R[4] * p[1] + R[5] * p[2], R[6] * p[0] + R[7] * p[1] + R[8] * p[2]];
function rot([x, y, z]) { const t = Math.hypot(x, y, z); if (t < 1e-9) return EU; x /= t; y /= t; z /= t; const c = Math.cos(t), s = Math.sin(t), k = 1 - c; return [c + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, c + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, c + z * z * k]; }
// giro pequeno que melhor explica os pares: m.a, m.b = onde era esperado (em tangente); m.r, m.t = quanto errou
function ajuste(ms) {
  let xx = 1e-6, yy = 1e-6, zz = 1e-6, xy = 0, xz = 0, yz = 0, bx = 0, by = 0, bz = 0;
  for (const m of ms) {
    const { a, b, r, t, w = 1 } = m, u = [-a * b, 1 + a * a, -b], v = [-(1 + b * b), a * b, a];
    xx += w * (u[0] * u[0] + v[0] * v[0]); yy += w * (u[1] * u[1] + v[1] * v[1]); zz += w * (u[2] * u[2] + v[2] * v[2]); xy += w * (u[0] * u[1] + v[0] * v[1]); xz += w * (u[0] * u[2] + v[0] * v[2]); yz += w * (u[1] * u[2] + v[1] * v[2]);
    bx += w * (u[0] * r + v[0] * t); by += w * (u[1] * r + v[1] * t); bz += w * (u[2] * r + v[2] * t);
  }
  const A = yy * zz - yz * yz, B = xz * yz - xy * zz, C = xy * yz - xz * yy, d = xx * A + xy * B + xz * C; if (Math.abs(d) < 1e-14) return null;
  const E = xx * zz - xz * xz, G = xy * xz - xx * yz, I = xx * yy - xy * xy; return [(A * bx + B * by + C * bz) / d, (B * bx + E * by + G * bz) / d, (C * bx + G * by + I * bz) / d];
}
let semente = 7; const sorte = n => (semente = (semente * 16807) % 2147483647) % n;
const sobra = (w, m) => Math.hypot(m.r - (-m.a * m.b * w[0] + (1 + m.a * m.a) * w[1] - m.b * w[2]), m.t - (-(1 + m.b * m.b) * w[0] + m.a * m.b * w[1] + m.a * w[2]));
function consenso(ms, tol, minimo = 5) {                          // descarta pares errados (gente andando, reflexo, coisa parecida)
  if (ms.length < 5) return null; let bom = [];
  for (let k = 0; k < 80; k++) {
    const p = ms[sorte(ms.length)], q = ms[sorte(ms.length)]; if (Math.hypot(p.a - q.a, p.b - q.b) < .15) continue;
    const w = ajuste([p, q]); if (!w || Math.hypot(...w) > .5) continue; const d = ms.filter(m => sobra(w, m) < tol * (1 + m.a * m.a + m.b * m.b) ** .5); if (d.length > bom.length) bom = d;
  }
  if (bom.length < minimo || bom.length < ms.length * .34) return null;
  return { w: ajuste(bom), bom, n: bom.length };
}
function metade(h, W, H) { const w = W >> 2, k = H >> 2, o = new Float32Array(w * k); for (let y = 0; y < k; y++) for (let x = 0; x < w; x++) { let s = 0; for (let j = 0; j < 4; j++) for (let i = 0; i < 4; i++) s += h[(y * 4 + j) * W + x * 4 + i]; o[y * w + x] = s / 16; } return { o, w, h: k }; }
function geral(A, B, dx, dy, R = 8) {                                    // deslocamento grosso da imagem inteira, pra movimento rápido
  const { w, h } = A, cx = Math.round(dx / 4), cy = Math.round(dy / 4); let b = -1, bx = cx, by = cy;
  for (let j = cy - R; j <= cy + R; j++) for (let i = cx - R; i <= cx + R; i++) {
    const x0 = Math.max(0, -i), x1 = Math.min(w, w - i), y0 = Math.max(0, -j), y1 = Math.min(h, h - j); if ((x1 - x0) * (y1 - y0) < w * h * .35) continue;
    let ab = 0, aa = 0, bb = 0; for (let y = y0; y < y1; y++) { let p = y * w + x0, q = (y + j) * w + x0 + i; for (let x = x0; x < x1; x++, p++, q++) { const a = A.o[p], c = B.o[q]; ab += a * c; aa += a * a; bb += c * c; } }
    const c = ab / Math.sqrt(aa * bb + 1) - .0012 * ((i - cx) ** 2 + (j - cy) ** 2); if (c > b) { b = c; bx = i; by = j; }
  }
  return b > .32 ? [bx * 4, by * 4, b] : null;
}

// f: distância focal em pixels desta imagem (depende da lente)
export function criaRastro(g, W, H, f = W / 2) {
  const mx = W / 2, my = H / 2, raio = (x, y) => [(x - mx) / f, (y - my) / f, 1], base = realce(g, W, H);
  let ant = { h: base, p: cantosDe(base, W, H), m: metade(base, W, H) }, R = EU, perdido = 0, alvo = null, desvio = [0, 0], semRef = 0, embalo = null;
  const chaves = [{ R: EU, p: ant.p, m: ant.m }];                 // imagens de referência; a primeira é a cena original
  // procura os remendos onde a rotação K diz que eles estão
  const pares = (pts, K, h, r) => { const o = []; o.vistos = 0; for (const t of pts) { const [X, Y, Z] = gira(K, raio(t.x, t.y)); if (Z < .2) continue; const a = X / Z, b = Y / Z, u = a * f + mx, v = b * f + my; if (u < P || v < P || u > W - P || v > H - P) continue; o.vistos++; const q = acha(t, h, W, H, u, v, r); if (q) o.push({ a, b, r: (q.u - u) / f, t: (q.v - v) / f, x: t.x, y: t.y }); } return o; };
  const projeta = (K, x, y) => { const [X, Y, Z] = gira(K, raio(x, y)), z = Math.max(Z, .12); return [X / z * f + mx, Y / z * f + my]; };
  const eixo = w => rot(w);
  function encaixa(k, K, h, r) {                                  // alinha com uma referência; devolve a fração que bateu
    const ps = pares(k.p, K, h, r), c = consenso(ps, 2 / f, Math.max(7, ps.vistos * .2)); if (!c) return 0;
    let N = vezes(rot(c.w), K); const fino = consenso(pares(k.p, N, h, 2), 1.3 / f); if (fino && fino.n >= 7) N = vezes(rot(fino.w), N);
    R = vezes(N, k.R);
    if (alvo) {                                                   // coisa perto anda diferente do fundo: corrige pelo que está em volta do alvo
      const [u, v] = projeta(R, ...alvo); let s = 0, x = 0, y = 0;
      for (const m of (fino || c).bom) { const o = projeta(N, m.x, m.y), e = projeta(K, m.x, m.y); const w = Math.exp(-((o[0] - u) ** 2 + (o[1] - v) ** 2) / 900); s += w; x += w * ((fino ? m.a : m.a) * f + mx + m.r * f - o[0]); y += w * (m.b * f + my + m.t * f - o[1]); }
      if (s > 1.2) desvio = [desvio[0] * .7 + clamp(x / s, -6, 6) * .3, desvio[1] * .7 + clamp(y / s, -6, 6) * .3];
    }
    return (fino || c).n / ps.vistos;
  }
  return {
    get perdido() { return perdido; }, get conf() { return perdido ? Math.max(0, 1 - perdido / 20) : 1; },
    mira(q) { alvo = [(q.x0 + q.x1) / 2 * W, (q.y0 + q.y1) / 2 * H]; desvio = [0, 0]; },
    // onde está agora um quadro marcado na cena original
    caixa(q) {
      const x = (q.x0 + q.x1) / 2 * W, y = (q.y0 + q.y1) / 2 * H, l = (q.x1 - q.x0) * W / 2, a = (q.y1 - q.y0) * H / 2, c = projeta(R, x, y), e = projeta(R, x - l, y), d = projeta(R, x + l, y);
      const w = clamp(Math.hypot(d[0] - e[0], d[1] - e[1]) / W, (q.x1 - q.x0) * .5, (q.x1 - q.x0) * 1.7); return { cx: (c[0] + desvio[0]) / W, cy: (c[1] + desvio[1]) / H, w, h: w * (a / l) * W / H * 1, conf: this.conf };
    },
    // dx, dy: quanto a cena deve ter andado segundo o giroscópio, em fração do quadro
    passo(g, dx = null, dy = null) {
      const temGiro = dx != null; dx ||= 0; dy ||= 0;
      const h = realce(g, W, H), m = metade(h, W, H); dx *= W; dy *= H;
      // de onde pode ter vindo o movimento: giroscópio, imagem inteira ou o mesmo embalo de antes. Vale o que mais cantos confirmam.
      const gr = geral(ant.m, m, dx, dy), tentativas = [[dx, dy], gr, embalo].filter(Boolean); let c = null, F = null;
      tentativas.forEach(([x, y], i) => { if (c && c.n > ant.p.length * .6 || i && tentativas.slice(0, i).some(t => Math.hypot(t[0] - x, t[1] - y) < 2.5)) return; const G = eixo([-y / f, x / f, 0]), ps = pares(ant.p, G, h, 5), k = consenso(ps, 1.4 / f, Math.max(6, ps.vistos * .3)); if (k && (!c || k.n > c.n)) { c = k; F = vezes(rot(k.w), G); } });
      if (!F) { const [x, y] = temGiro ? [dx, dy] : (embalo || gr || [0, 0]).map(v => v * .6); F = eixo([-y / f, x / f, 0]); } R = vezes(F, R); { const [u, v] = projeta(F, mx, my); embalo = [u - mx, v - my]; }
      let ok = !!c, ref = false, bateu = false;
      const perto = chaves.map((k, i) => ({ k, i, K: vezes(R, volta(k.R)) })).filter(o => o.K[8] > .87 && Math.abs(o.K[3]) < .25).sort((a, b) => (b.i === 0) - (a.i === 0) || b.K[8] - a.K[8]).slice(0, 3);
      for (const { k, K } of perto) { ref = true; if (encaixa(k, K, h, c ? 4 : 7)) { ok = bateu = true; break; } }   // tira o erro que vai somando
      semRef = bateu || !ref && ok ? 0 : semRef + 1;
      // devia estar vendo a referência e não está: compara a imagem inteira com cada uma e se reencontra
      if (semRef > 2 && semRef % 2) {
        const de = R; let melhor = 0, fica = null;
        for (const k of chaves) { const s = geral(k.m, m, 0, 0, 9); if (!s || s[2] < .34) continue; const n = encaixa(k, rot([-s[1] / f, s[0] / f, 0]), h, 7); if (n > melhor) { melhor = n; fica = R; } R = de; }
        if (melhor > .34) { R = fica; ok = true; semRef = 0; }
      }
      perdido = ok ? 0 : perdido + 1; if (!ok) desvio = [desvio[0] * .9, desvio[1] * .9];
      const p = cantosDe(h, W, H); ant = { h, p, m };
      if (c && !bateu && semRef < 2 && p.length > 9 && chaves.length < 40) { chaves.push({ R, p, m }); semRef = 0; }          // cena nova: vira referência também
      return ok;
    },
  };
}

// Depois do zoom: acha onde o centro da imagem nova (k vezes mais perto) cai na antiga. A mão anda enquanto a lente troca.
export function salto(a, b, W, H, k) {
  const w = Math.round(W / k), h = Math.round(H / k); if (w < 20 || k < 1.15) return null;
  const S = new Float32Array(w * h);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    let s = 0, n = 0; for (let j = Math.floor(y * H / h); j < Math.max(Math.floor(y * H / h) + 1, Math.floor((y + 1) * H / h)); j++) for (let i = Math.floor(x * W / w); i < Math.max(Math.floor(x * W / w) + 1, Math.floor((x + 1) * W / w)); i++) { s += b[j * W + i]; n++; } S[y * w + x] = s / n;
  }
  const A = realce(a, W, H, 4), B = realce(S, w, h, 4), tx = Math.round(w * .2), ty = Math.round(h * .2), tw = w - 2 * tx, th = h - 2 * ty, n = tw * th, t = new Float32Array(n);
  let m = 0, nt = 0; for (let y = 0; y < th; y++) for (let x = 0; x < tw; x++) m += t[y * tw + x] = B[(y + ty) * w + x + tx]; m /= n; for (let i = 0; i < n; i++) { t[i] -= m; nt += t[i] * t[i]; }
  const ox = Math.round((W - w) / 2) + tx, oy = Math.round((H - h) / 2) + ty, r = Math.round(w * .3), l = 2 * r + 1, mapa = new Float32Array(l * l).fill(-1); let b0 = -1, bi = 0, bj = 0;
  for (let j = -r; j <= r; j++) for (let i = -r; i <= r; i++) {
    const X = ox + i, Y = oy + j; if (X < 0 || Y < 0 || X + tw > W || Y + th > H) continue; let s = 0, ss = 0, sv = 0, q = 0;
    for (let y = 0; y < th; y++) { let p = (Y + y) * W + X; for (let x = 0; x < tw; x++, p++, q++) { const v = A[p]; s += v; ss += v * v; sv += v * t[q]; } }
    const c = sv / Math.sqrt((ss - s * s / n + 1) * (nt + 1)); mapa[(j + r) * l + i + r] = c; if (c > b0) { b0 = c; bi = i; bj = j; }
  }
  if (b0 < .5) return null;
  const c = (i, j) => Math.abs(i) > r || Math.abs(j) > r ? b0 - .1 : mapa[(j + r) * l + i + r], sub = (e, d) => { const q = e + d - 2 * b0; return q < -1e-4 ? clamp((e - d) / (2 * q), -.5, .5) : 0; };
  return { x: (ox - tx + w / 2 + bi + sub(c(bi - 1, bj), c(bi + 1, bj))) / W - .5, y: (oy - ty + h / 2 + bj + sub(c(bi, bj - 1), c(bi, bj + 1))) / H - .5, s: b0 };
}
