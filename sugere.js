// Sugestão de filme e de edição, a partir dos pixels e do que o coach sabe da cena.
import { ZERO, FILMES } from './motor.js';
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));

export function medeCor(d) {
  const hist = new Uint32Array(256), n = d.length / 4;
  let r = 0, g = 0, b = 0, m = 0, sat = 0, verde = 0, azul = 0, quente = 0;
  for (let i = 0; i < d.length; i += 4) {
    const R = d[i], G = d[i + 1], B = d[i + 2], l = R * .299 + G * .587 + B * .114, mx = Math.max(R, G, B), mn = Math.min(R, G, B);
    hist[l | 0]++; sat += mx ? (mx - mn) / mx : 0;
    if (l > 30 && l < 235) { r += R; g += G; b += B; m++; }
    if (mx - mn > 22) { if (G === mx && G > B * 1.1) verde++; else if (B === mx) azul++; else if (R === mx && R > B * 1.35) quente++; }
  }
  const pct = q => { let a = 0; for (let i = 0; i < 256; i++) if ((a += hist[i]) >= q * n) return i; return 255; };
  m = m || 1; r /= m; g /= m; b /= m;
  return { hist: Array.from(hist, v => v / n), p2: pct(.02), p10: pct(.1), p50: pct(.5), p98: pct(.98), alto: hist.slice(249).reduce((s, v) => s + v, 0) / n, desvio: (r - b) / Math.max(1, (r + g + b) / 3), sat: sat / n, verde: verde / n, azul: azul / n, quente: quente / n };
}

// modo: 0 pessoa, 1 objeto, 2 ambiente
export function sugereFilme(c, { modo = 2, comida = false, construcao = false } = {}) {
  if (modo === 1 && comida) return { id: 'mesa', por: 'comida e bebida pedem cor viva' };
  if (c.p50 < 52) return { id: c.quente > .2 ? 'cobre' : 'noite', por: 'pouca luz' };
  if (construcao) return { id: 'cinema', por: 'contraste que marca as linhas' };
  if (c.sat < .1) return c.p98 - c.p2 > 150 ? { id: 'pb', por: 'quase sem cor, o contraste segura a foto' } : { id: 'rolo', por: 'cor apagada, ganha textura' };
  if (c.verde > .32) return { id: 'mato', por: 'muito verde na cena' };
  if (c.azul > .3 && c.p50 > 95) return { id: 'praia', por: 'azul e luz clara' };
  if (c.quente > .33 && c.desvio > .2) return { id: 'tarde', por: 'luz quente' };
  if (modo === 0) return { id: 'praia', por: 'deixa a pele suave' };
  return c.p98 - c.p2 > 190 ? { id: 'cinema', por: 'contraste de luz forte' } : { id: 'rolo', por: 'dá textura sem pesar' };
}

const suave = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
// o que acontece com um cinza de brilho l depois do filme e dos ajustes (mesma conta do motor)
function tom(l, f, ed) {
  const g = 2 ** Math.abs(ed.luz / 100); l = ed.luz > 0 ? 1 - (1 - l) ** g : l ** g;
  l *= 1 + ed.somb / 100 * .9 * (1 - suave(0, .55, l)); l += ed.real / 100 * .28 * suave(.55, 1, l); l = (l - .5) * f.con * (1 + ed.con / 100 * .4) + .5;
  l += (f.som[0] * .3 + f.som[1] * .59 + f.som[2] * .11) * (1 - suave(0, .55, l)); return f.lava + l * (1 - f.lava);
}
export function sugereEdicao(c, { modo = 2, rosto = null, roll = null, filme = null } = {}) {
  const ed = { ...ZERO }, feito = [];
  const noite = c.p50 < 45 && c.p98 > 170;                       // noite com luzes: não é pra virar dia
  // luz: leva o tom médio (ou o rosto) até o alvo, no máximo meio caminho e pouco
  const de = clamp(rosto != null ? rosto * .6 + c.p50 * .4 : c.p50, 6, 249) / 255, para = (noite ? 62 : [128, 128, 118][modo]) / 255;
  // neve, parede branca e céu claro são claros de verdade: só escurece se estourou, e pouco
  if (de < para - .06 || (de > .7 && c.alto > .04)) {
    const v = de < para ? Math.log2(Math.log(1 - para) / Math.log(1 - de)) : -Math.log2(Math.log(para) / Math.log(de));
    ed.luz = Math.round(clamp(v * 55, -22, noite ? 30 : 60));
  }
  if (Math.abs(ed.luz) < 5) ed.luz = 0;
  if (ed.luz) feito.push(ed.luz > 0 ? 'mais luz' : 'menos luz');
  if (c.p10 < 26 && !noite) { ed.somb = Math.round(clamp((30 - c.p10) * 1.7, 10, 45)); feito.push('sombras abertas'); }
  if (c.alto > .02) { ed.real = -Math.round(clamp(15 + c.alto * 160, 15, 50)); feito.push('claros mais suaves'); }
  ed.clar = modo === 0 ? 10 : 32; ed.nit = modo === 0 ? 12 : 20;     // a foto já vem afiada do iPhone: exagerar serrilha pelo e folha feito.push('mais definição');
  const faixa = c.p98 - c.p2;
  if (faixa < 165) { ed.con = Math.round(clamp((165 - faixa) * .5, 6, 40)); feito.push('mais contraste'); }
  // luz amarela de lâmpada em cena sem outra cor, ou azulado de sombra. Pôr do sol e comida ficam como estão.
  if (c.desvio > .42 && !['tarde', 'mesa'].includes(filme) && c.p50 < 130 && c.azul < .03 && c.verde < .1) { ed.temp = -Math.round(clamp((c.desvio - .3) * 70, 8, 32)); feito.push('tirei o amarelado'); }
  else if (c.desvio < -.16 && c.azul < .55) { ed.temp = Math.round(clamp((-c.desvio - .08) * 70, 6, 28)); feito.push('esquentei a cor'); }
  if (c.sat < .24 && c.sat > .07) { ed.sat = modo === 0 ? 8 : 12; feito.push('cor mais viva'); }
  else if (c.sat > .62) { ed.sat = -14; feito.push('cor mais calma'); }
  // bicho preto, roupa preta: se a edição fechar os pretos, abre as sombras até o detalhe voltar
  const fi = FILMES.find(x => x.id === filme) || FILMES[0], some = () => c.hist.reduce((s, v, i) => s + (i > 9 && tom(i / 255, fi, ed) < .04 ? v : 0), 0); let abriu = false;
  while (some() > .004 && ed.somb < 64) { ed.somb += 8; abriu = true; }
  if (abriu && !feito.includes('sombras abertas')) feito.unshift('sombras abertas');
  if (roll != null && Math.abs(roll) > .6 && Math.abs(roll) < 9) { ed.gira = Math.round(-roll * 10) / 10; feito.push(`endireitei ${Math.abs(ed.gira).toFixed(1).replace('.', ',')}°`); }
  return { ed, feito };
}
