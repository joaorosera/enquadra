// Coach: regras puras, sem DOM. Coordenadas sempre em 0..1 do quadro que aparece na tela.
// Ângulos em graus: 0 = pra baixo, 90 = direita da tela, 180 = pra cima, -90 = esquerda.
// a = lado esquerdo da tela, b = lado direito. braço: [ombro-cotovelo, cotovelo-punho]; perna: [coxa, canela].
// k = encurtamento da perna (sentado de frente). half = pose de meio corpo.
export const POSES = [
  { id: 'livre', nome: 'Livre' },
  { id: 'natural', nome: 'Natural', gente: [{ a: [-10, -4], b: [10, 4], la: [-5, -2], lb: [6, 3] }] },
  { id: 'cintura', nome: 'Mão na cintura', gente: [{ a: [-48, 42], b: [10, 5], la: [-3, 0], lb: [12, 6], lean: 2 }] },
  { id: 'duas', nome: 'Mãos na cintura', gente: [{ a: [-48, 42], b: [48, -42], la: [-12, -8], lb: [12, 8] }] },
  { id: 'cabelo', nome: 'Mão no cabelo', gente: [{ a: [-12, 0], b: [128, 212], la: [-3, 1], lb: [13, 4], lean: -3 }] },
  { id: 'atras', nome: 'Mãos atrás da cabeça', gente: [{ a: [-125, 142], b: [125, -142], la: [-6, -3], lb: [6, 3] }] },
  { id: 'cruzado', nome: 'Pernas cruzadas', gente: [{ a: [-14, 14], b: [14, -14], la: [9, 9], lb: [-8, -10] }] },
  { id: 'comemora', nome: 'Braços pro alto', gente: [{ a: [-148, -165], b: [148, 165], la: [-13, -8], lb: [13, 8] }] },
  { id: 'aberto', nome: 'Braços abertos', gente: [{ a: [-82, -96], b: [82, 96], la: [-10, -6], lb: [10, 6] }] },
  { id: 'passo', nome: 'Andando', gente: [{ a: [-24, -8], b: [18, 30], la: [-20, -12], lb: [16, 2], lean: 3 }] },
  { id: 'encosta', nome: 'Encostado', gente: [{ a: [-10, 14], b: [16, -10], la: [4, 2], lb: [34, -30], lean: -7 }] },
  { id: 'aceno', nome: 'Um braço no alto', gente: [{ a: [-12, -4], b: [150, 168], la: [-4, -2], lb: [12, 5], lean: -3 }] },
  { id: 'sentado', nome: 'Sentado', gente: [{ a: [-16, 20], b: [16, -20], la: [-26, 4], lb: [26, -4], k: .45 }] },
  { id: 'queixo', nome: 'Mão no queixo', half: 1, gente: [{ a: [-14, 62], b: [22, 205] }] },
  { id: 'bracos', nome: 'Braços cruzados', half: 1, gente: [{ a: [-16, 82], b: [16, -82] }] },
  { id: 'ombro', nome: 'Mão no ombro', half: 1, gente: [{ a: [-14, -2], b: [38, 232] }] },
  { id: 'lado', nome: 'Lado a lado', gente: [{ x: -.13, a: [-14, -4], b: [14, 4], la: [-5, -2], lb: [5, 2] }, { x: .13, a: [-14, -4], b: [14, 4], la: [-5, -2], lb: [5, 2] }] },
  { id: 'maos', nome: 'Mãos dadas', gente: [{ x: -.2, a: [-12, -4], b: [22, 38], la: [-7, -4], lb: [5, 3] }, { x: .2, a: [-22, -38], b: [12, 4], la: [-5, -3], lb: [7, 4] }] },
  { id: 'festa', nome: 'Casal comemorando', gente: [{ x: -.17, a: [-145, -165], b: [16, 8], la: [-10, -6], lb: [6, 3] }, { x: .17, a: [-16, -8], b: [145, 165], la: [-6, -3], lb: [10, 6] }] },
];

const T = { torso: .30, sh: .095, hip: .055, ua: .165, fa: .15, th: .235, shin: .235 };
const R = Math.PI / 180;
const passo = (p, ang, len) => [p[0] + Math.sin(ang * R) * len, p[1] + Math.cos(ang * R) * len];

// Boneco em unidades de altura do corpo, quadril em (x,0), y pra baixo.
export function boneco(g, half) {
  const l = g.lean || 0, x = g.x || 0;
  const c = passo([x, 0], 180 - l, T.torso);
  const cos = Math.cos(l * R), sin = Math.sin(l * R);
  const o = {
    sa: [c[0] - T.sh * cos, c[1] - T.sh * sin], sb: [c[0] + T.sh * cos, c[1] + T.sh * sin],
    ha: [x - T.hip, 0], hb: [x + T.hip, 0],
  };
  o.head = passo(c, 180 - l, .125);
  for (const s of ['a', 'b']) {
    o['e' + s] = passo(o['s' + s], g[s][0], T.ua);
    o['w' + s] = passo(o['e' + s], g[s][1], T.fa);
    if (half) continue;
    o['k' + s] = passo(o['h' + s], g['l' + s][0], T.th * (g.k || 1));
    o['n' + s] = passo(o['k' + s], g['l' + s][1], T.shin);
  }
  return o;
}

// Posiciona a pose no quadro. asp = largura/altura do quadro.
export function alvo(pose, asp) {
  if (!pose.gente) return null;
  const bs = pose.gente.map(g => boneco(g, pose.half));
  const pts = bs.flatMap(b => [...Object.values(b), [b.head[0] - .06, b.head[1] - .08], [b.head[0] + .06, b.head[1] - .08]]);
  const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]);
  const x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys), y1 = Math.max(...ys);
  let k, oy;
  if (pose.half) { k = Math.min(1.4, .86 * asp / (x1 - x0)); oy = .18 - y0 * k; }
  else { k = Math.min(.76 / (y1 - y0), .9 * asp / (x1 - x0)); oy = .94 - y1 * k; }
  const cx = (x0 + x1) / 2;
  return {
    k, half: pose.half,
    gente: bs.map(b => Object.fromEntries(Object.entries(b).map(([n, p]) => [n, [.5 + (p[0] - cx) * k / asp, oy + p[1] * k]]))),
  };
}

// 33 pontos do MediaPipe -> lados da tela. O lado "a" é o do ombro mais à esquerda na tela.
export function pessoa(lm) {
  const esq = lm[11].x < lm[12].x;               // ombro esquerdo da pessoa está à esquerda da tela?
  const m = esq ? [11, 12] : [12, 11];
  const P = i => { const p = [lm[i].x, lm[i].y]; p.v = lm[i].visibility ?? 1; return p; };
  const o = { nariz: P(0), ladoA: esq ? 'esquerd' : 'direit', ladoB: esq ? 'direit' : 'esquerd' };
  [['a', m[0]], ['b', m[1]]].forEach(([s, i]) => {
    o['s' + s] = P(i); o['e' + s] = P(i + 2); o['w' + s] = P(i + 4);
    o['h' + s] = P(i + 12); o['k' + s] = P(i + 14); o['n' + s] = P(i + 16);
  });
  return o;
}

const med = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
const difAng = (a, b) => Math.abs(((a - b + 540) % 360) - 180);
const visivel = p => p.v > .5 && p[0] > -.02 && p[0] < 1.02 && p[1] > -.02 && p[1] < 1.02;

function medidas(p, asp) {
  const s = med(p.sa, p.sb), h = med(p.ha, p.hb);
  const larg = Math.hypot((p.sa[0] - p.sb[0]) * asp, p.sa[1] - p.sb[1]);
  const quadril = !p.ha.v || (visivel(p.ha) && visivel(p.hb));
  const torso = quadril ? Math.hypot((s[0] - h[0]) * asp, s[1] - h[1]) : larg * 1.6;
  const nariz = p.nariz || p.head;
  return { s, h, torso: Math.max(torso, .02), topo: nariz[1] - .62 * Math.max(s[1] - nariz[1], .02), quadril };
}

const SEGS = [
  ['s', 'e', 'braco', 1], ['e', 'w', 'braco', 1.2], ['h', 'k', 'perna', 1], ['k', 'n', 'perna', .7],
];

function comparaPose(p, t, asp, pose, g) {
  let soma = 0, peso = 0, pior = null, falta = false;
  const mp = medidas(p, asp), mt = medidas(t, asp);
  for (const s of ['a', 'b']) {
    const erro = { braco: 0, perna: 0 };
    for (const [de, ate, membro, w] of SEGS) {
      if (membro === 'perna' && (pose.half || g.k)) continue;
      const A = p[de + s], B = p[ate + s];
      if (!visivel(A) || !visivel(B)) { falta = true; peso += w; continue; }
      const ang = (q, r) => Math.atan2((r[0] - q[0]) * asp, r[1] - q[1]) / R;
      const d = difAng(ang(A, B), ang(t[de + s], t[ate + s]));
      const nota = clamp(1 - (d - 14) / 50);
      soma += nota * w; peso += w;
      erro[membro] += (1 - nota) * w;
    }
    for (const m of ['braco', 'perna']) if (erro[m] > .55 && (!pior || erro[m] > pior.e)) pior = { e: erro[m], m, s };
  }
  if (pior) {
    const { m, s } = pior, lado = s === 'a' ? p.ladoA : p.ladoB;
    const fim = m === 'braco' ? 'w' : 'n', ini = m === 'braco' ? 's' : 'h';
    const rel = (q, mm) => [(q[fim + s][0] - q[ini + s][0]) * asp / mm.torso, (q[fim + s][1] - q[ini + s][1]) / mm.torso];
    const r = rel(p, mp), a = rel(t, mt), fora = s === 'a' ? -1 : 1;
    const dy = a[1] - r[1], dx = (a[0] - r[0]) * fora;
    if (m === 'braco') {
      if (Math.abs(dy) > .22 && Math.abs(dy) >= Math.abs(dx)) pior.txt = `${dy < 0 ? 'sobe' : 'abaixa'} a mão ${lado}a`;
      else if (Math.abs(dx) > .15) pior.txt = `${dx > 0 ? 'afasta' : 'aproxima'} a mão ${lado}a ${dx > 0 ? 'do' : 'do'} corpo`;
      else pior.txt = `ajeita o cotovelo ${lado}o`;
    } else pior.txt = Math.abs(dx) > .12 ? `${dx > 0 ? 'abre' : 'fecha'} mais a perna ${lado}a` : `ajeita a perna ${lado}a`;
  }
  return { nota: peso ? soma / peso : 0, pior, falta };
}

/* e = { gente:[landmarks], asp, pose, alvo, luz:{media,rosto,estouro}, roll, pitch, paraPessoa, espelho }
   paraPessoa: a dica fala com quem está na foto (selfie/sozinho) e não com quem segura o celular. */
export function coach(e) {
  const dicas = [], notas = [];
  const dica = (id, prio, txt, extra) => dicas.push({ id, prio, txt, ...extra });
  const quantos = e.pose.gente?.length || 1;
  const L = e.luz;
  const escuro = L && L.media < 38;

  if (!e.gente.length) {
    dica(escuro ? 'escuro' : 'ninguem', 100, escuro ? 'Tá muito escuro, procura uma luz' : e.paraPessoa ? 'Não te achei, entra no quadro' : 'Aponta pra pessoa');
    return { score: 0, dicas, pronto: false, dica: dicas[0] };
  }
  const ps = e.gente.map(pessoa).sort((a, b) => med(a.sa, a.sb)[0] - med(b.sa, b.sb)[0]).slice(0, quantos);
  if (ps.length < quantos) {
    dica('dupla', 100, 'Essa pose é pra duas pessoas, só achei uma');
    return { score: 10, dicas, pronto: false, dica: dicas[0] };
  }
  const ms = ps.map(p => medidas(p, e.asp));
  const media = f => ms.reduce((s, m) => s + f(m), 0) / ms.length;
  const cx = media(m => m.quadril ? (m.s[0] + m.h[0]) / 2 : m.s[0]), topo = Math.min(...ms.map(m => m.topo)), torso = media(m => m.torso);

  const horizontal = (dx, prio) => {          // dx > 0: pessoa à direita de onde deveria
    const d = dx > 0 ? 1 : -1;
    if (!e.paraPessoa) return dica('x' + d, prio, `Vira a câmera pra ${d > 0 ? 'direita' : 'esquerda'}`, { seta: d > 0 ? 'dir' : 'esq' });
    // espelhado: esquerda da tela = esquerda da pessoa. Sem espelho, inverte.
    const tua = (d > 0) === !!e.espelho ? 'esquerda' : 'direita';
    dica('x' + d, prio, `Vai um pouco pra tua ${tua}`, { seta: d > 0 ? 'esq' : 'dir' });
  };
  const perto = prio => dica('perto', prio, e.paraPessoa ? 'Chega mais perto' : 'Chega mais perto da pessoa', { seta: 'mais' });
  const longe = prio => dica('longe', prio, e.paraPessoa ? 'Vai um pouco pra trás' : 'Dá um passo pra trás', { seta: 'menos' });
  const cimaBaixo = (sobe, prio) => dica(sobe ? 'sobe' : 'desce', prio, `Inclina a câmera ${sobe ? 'pra cima' : 'pra baixo'}`, { seta: sobe ? 'cima' : 'baixo' });

  let piorMembro = null;
  if (e.alvo) {
    const mt = e.alvo.gente.map(g => medidas(g, e.asp));
    const am = f => mt.reduce((s, m) => s + f(m), 0) / mt.length;
    const raz = torso / am(m => m.torso);
    const dx = cx - am(m => (m.s[0] + m.h[0]) / 2), dy = media(m => m.s[1]) - am(m => m.s[1]);
    notas.push([clamp(1 - (Math.abs(Math.log(raz)) - .12) / .5), 1.2], [clamp(1 - (Math.abs(dx) - .05) / .2), 1.2], [clamp(1 - (Math.abs(dy) - .06) / .2), .8]);
    if (raz < .8) perto(90); else if (raz > 1.25) longe(90);
    if (Math.abs(dx) > .08) horizontal(dx, 85);
    if (Math.abs(dy) > .1 && raz > .8 && raz < 1.25) cimaBaixo(dy < 0, 80);
    let n = 0;
    ps.forEach((p, i) => {
      const c = comparaPose(p, e.alvo.gente[i], e.asp, e.pose, e.pose.gente[i]);
      n += c.nota / ps.length;
      if (c.pior && (!piorMembro || c.pior.e > piorMembro.e)) piorMembro = { ...c.pior, i };
    });
    notas.push([n, 3]);
    if (piorMembro) {
      const t = piorMembro.txt, quem = ps.length > 1 ? `Quem tá à ${piorMembro.i ? 'direita' : 'esquerda'}: ` : e.paraPessoa ? '' : 'Pede: ';
      dica('pose' + piorMembro.m + piorMembro.s + t, 60, quem ? quem + t : t[0].toUpperCase() + t.slice(1), { membro: piorMembro });
    }
  } else {
    const p = ps[0], m = ms[0];
    // corte: a borda de baixo não pode cair em cima de tornozelo ou joelho
    const nY = Math.max(p.na[1], p.nb[1]), kY = Math.max(p.ka[1], p.kb[1]);
    const cheio = nY < .985, corteTorn = !cheio && nY < 1.07, corteJoelho = !cheio && !corteTorn && Math.abs(kY - 1) < .045;
    notas.push([corteTorn || corteJoelho ? .3 : 1, 1.2]);
    if (corteTorn) dica('pes', 88, 'Tá cortando os pés, inclui eles', { seta: 'menos' });
    if (corteJoelho) dica('joelho', 86, 'Corte bem no joelho, chega mais perto ou afasta');
    // sobra acima da cabeça
    const alturaRosto = Math.max(m.s[1] - m.topo, .02);
    const max = cheio ? .24 : Math.min(.2, alturaRosto * .9 + .04);
    notas.push([clamp(1 - Math.max(.03 - topo, topo - max, 0) / .15), 1.2]);
    if (topo < .015) (cheio && nY > .88) || (!cheio && nY < 1.1) ? longe(92) : cimaBaixo(true, 92);
    else if (topo > max) (cheio && nY > .93) ? longe(50) : cheio && nY - topo < .6 ? perto(84) : cimaBaixo(false, 82);
    // tamanho
    notas.push([clamp((torso - .06) / .08), 1], [clamp((.75 - torso) / .15), .5]);
    if (torso < .13 && topo <= max) perto(83);
    if (torso > .68) longe(83);
    // posição: centro ou terços, o que estiver mais perto
    const x = [1 / 3, .5, 2 / 3].reduce((a, b) => Math.abs(b - cx) < Math.abs(a - cx) ? b : a);
    const dx = cx - x;
    notas.push([clamp(1 - (Math.abs(dx) - .035) / .12), 1.4]);
    if (Math.abs(dx) > .055) horizontal(dx, 70);
    // ombros
    const inc = Math.abs(Math.atan2(p.sa[1] - p.sb[1], Math.abs(p.sa[0] - p.sb[0]) * e.asp + 1e-6) / R);
    if (m.quadril && inc < 1.5 && Math.abs(p.sa[0] - p.sb[0]) * e.asp > .62 * torso && cheio)
      dica('reto', 20, e.paraPessoa ? 'Joga o peso numa perna só' : 'Pede pra jogar o peso numa perna', { leve: 1 });
  }

  if (e.ultra && torso > .3) dica('lente', 65, '0,5x deforma o rosto de perto, usa a 1x');
  if (e.roll != null) {
    const r = Math.abs(e.roll);
    notas.push([clamp(1 - (r - 1.5) / 8), 1]);
    if (r > 3 && r < 35) dica('nivel', 75, 'Celular torto, alinha a linha do meio');
  }
  if (e.pitch != null && Math.abs(e.pitch) > 28) dica('pitch', 55, 'Deixa o celular mais em pé');
  if (L) {
    const contra = L.rosto != null && L.media - L.rosto > 45 && L.rosto < 95;
    notas.push([escuro ? .2 : contra ? .3 : L.estouro > .3 ? .6 : 1, 1.2]);
    if (escuro) dica('escuro', 95, 'Tá muito escuro, procura uma luz');
    else if (contra) dica('contra', 78, e.paraPessoa ? 'Contraluz: vira de frente pra luz' : 'Contraluz: troca de lado com a pessoa');
    else if (L.estouro > .3) dica('estouro', 40, 'Fundo estourado, tenta outro ângulo', { leve: 1 });
  }
  const tot = notas.reduce((s, n) => s + n[1], 0);
  const bruto = 100 * notas.reduce((s, n) => s + n[0] * n[1], 0) / tot;
  dicas.sort((a, b) => b.prio - a.prio);
  const graves = dicas.filter(d => !d.leve).length;
  // com algo pra corrigir, a nota nunca passa de 75: número e dica têm que contar a mesma história
  const score = Math.round(graves ? Math.max(5, Math.min(75, bruto - 10 * graves)) : bruto);
  const pronto = score >= 78;
  return { score, dicas, pronto, dica: dicas[0] || null, membro: piorMembro };
}
