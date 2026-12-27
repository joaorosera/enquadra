// Filmes e ajustes. O mesmo shader desenha a prévia ao vivo, o editor e a foto final.
// temp: quente/frio, con: contraste, sat: cor, lava: levanta os pretos, som/luz: tinta nas sombras/luzes
export const FILMES = [
  { id: 'normal', nome: 'Normal', temp: 0, con: 1, sat: 1, lava: 0, som: [0, 0, 0], luz: [0, 0, 0], grao: 0, vinh: 0 },
  { id: 'tarde', nome: 'Fim de tarde', temp: 0.07, con: 1.1, sat: 1.1, lava: 0.015, som: [.01, 0, .03], luz: [.05, .02, -.04], grao: 0.02, vinh: 0.2 },
  { id: 'praia', nome: 'Praia', temp: 0.025, con: 1.02, sat: 1, lava: 0.025, som: [-.02, .02, .04], luz: [.03, .02, -.01], grao: 0.012, vinh: 0.04 },
  { id: 'rolo', nome: 'Rolo 400', temp: 0.02, con: 1.12, sat: 0.93, lava: 0.02, som: [-.01, .025, .01], luz: [.03, .01, -.03], grao: 0.035, vinh: 0.16 },
  { id: 'mesa', nome: 'Mesa', temp: 0.035, con: 1.09, sat: 1.16, lava: 0.005, som: [.015, .005, 0], luz: [.02, .015, -.01], grao: 0.006, vinh: 0.1 },
  { id: 'mato', nome: 'Mato', temp: 0.015, con: 1.12, sat: 0.98, lava: 0.01, som: [-.02, .02, .02], luz: [.035, .025, -.02], grao: 0.014, vinh: 0.14 },
  { id: 'noite', nome: 'Noite', temp: -0.05, con: 1.14, sat: 0.95, lava: 0.015, som: [-.02, .01, .05], luz: [.04, 0, -.02], grao: 0.04, vinh: 0.26 },
  { id: 'pb', nome: 'P&B', temp: 0, con: 1.22, sat: 0, lava: 0.01, som: [0, 0, 0], luz: [0, 0, 0], grao: 0.045, vinh: 0.2 },
  { id: 'desbotado', nome: 'Desbotado', temp: .02, con: .82, sat: .7, lava: .1, som: [.01, .01, .04], luz: [.02, .01, -.02], grao: .04, vinh: 0 },
  { id: 'cobre', nome: 'Cobre', temp: 0.05, con: 1.13, sat: 0.88, lava: 0.018, som: [-.025, .015, .02], luz: [.05, .015, -.05], grao: 0.022, vinh: 0.2 },
  { id: 'cinema', nome: 'Cinema', temp: .005, con: 1.17, sat: .84, lava: .005, som: [-.018, .004, .024], luz: [.022, .01, -.014], grao: .012, vinh: .16 },
  { id: 'nevoa', nome: 'Névoa', temp: -.02, con: .86, sat: .82, lava: .08, som: [.01, .02, .04], luz: [.01, .015, .02], grao: .02, vinh: 0 },
];
const mix = (a, b, k) => a + (b - a) * k;
// filme com força de 0 a 100
export function mistura(f, forca = 100) {
  const n = FILMES[0], k = forca / 100, o = { id: f.id };
  for (const c of ['temp', 'con', 'sat', 'lava', 'grao', 'vinh']) o[c] = mix(n[c], f[c], k);
  for (const c of ['som', 'luz']) o[c] = f[c].map(v => v * k);
  return o;
}
export const ZERO = { luz: 0, somb: 0, real: 0, con: 0, temp: 0, sat: 0, clar: 0, nit: 0, grao: 0, vinh: 0, gira: 0 };       // -100..100; gira em graus

const VERT = `attribute vec2 p;varying vec2 v;void main(){v=vec2(p.x*.5+.5,.5-p.y*.5);gl_Position=vec4(p,0.,1.);}`;
const FRAG = `precision highp float;varying vec2 v;uniform sampler2D t;uniform vec4 crop,peca,fat;uniform sampler2D tb;uniform vec2 px;uniform float clar,nit;uniform float esp,temp,con,sat,lava,grao,vinh,seed,asp,gira,eLuz,eSomb,eReal;uniform vec3 som,luz;
float h(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
vec3 T(vec2 u){return texture2D(t,(u-fat.xy)/fat.zw).rgb;}
void main(){
  vec2 V=peca.xy+v*peca.zw,q=(V-.5)*vec2(asp,1.);float cs=cos(gira),sn=sin(gira),z=cs+max(asp,1./asp)*abs(sn);
  q=vec2(cs*q.x+sn*q.y,-sn*q.x+cs*q.y)/z;vec2 u=q/vec2(asp,1.)+.5;
  if(esp>.5)u.x=1.-u.x;vec2 uv=crop.xy+u*crop.zw;vec3 c=T(uv);
  if(nit>0.){vec3 b=(T(uv+vec2(px.x,0.))+T(uv-vec2(px.x,0.))+T(uv+vec2(0.,px.y))+T(uv-vec2(0.,px.y)))*.25;float dn=dot(c-b,vec3(.299,.587,.114));c+=clamp(dn*nit*2.6,-.06,.06);}
  if(clar>0.){float lc=dot(c,vec3(.299,.587,.114)),lb=dot(texture2D(tb,uv).rgb,vec3(.299,.587,.114));float df=lc-lb;df=df>0.?min(df,.25):max(df,-.25)*smoothstep(.04,.42,lc);c*=1.+clar*.75*df*(1.-smoothstep(.75,1.,lc))/max(lc,.2);}
  float g=exp2(abs(eLuz));c=eLuz>0.?1.-pow(max(1.-c,0.),vec3(g)):pow(c,vec3(g));
  float l=dot(c,vec3(.299,.587,.114));
  c*=1.+eSomb*(1.-smoothstep(0.,.55,l));c+=eReal*.28*smoothstep(.55,1.,l);
  c.r+=temp*c.r;c.b-=temp*c.b;c=(c-.5)*con+.5;l=dot(c,vec3(.299,.587,.114));c=mix(vec3(l),c,sat);
  c+=som*(1.-smoothstep(0.,.55,l))+luz*smoothstep(.45,1.,l);c=lava+c*(1.-lava);
  vec2 d=(V-.5)*vec2(min(asp,1.),min(1./asp,1.));c*=1.-vinh*smoothstep(.22,.72,length(d));
  vec2 r=V*vec2(620.*asp,620.)+seed;c+=(n(r)*.65+n(r*2.1)*.35-.5)*grao*2.*(1.-.6*l);
  gl_FragColor=vec4(clamp(c,0.,1.),1.);}`;

export function criaMotor(tela) {
  const gl = tela.getContext('webgl', { preserveDrawingBuffer: true, antialias: false });
  if (!gl) return null;
  const pr = gl.createProgram(), U = {};
  for (const [tipo, src] of [[gl.VERTEX_SHADER, VERT], [gl.FRAGMENT_SHADER, FRAG]]) {
    const s = gl.createShader(tipo); gl.shaderSource(s, src); gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) console.error(gl.getShaderInfoLog(s));
    gl.attachShader(pr, s);
  }
  gl.bindAttribLocation(pr, 0, 'p'); gl.linkProgram(pr); gl.useProgram(pr);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
  for (const n of ['crop', 'peca', 'fat', 'esp', 'temp', 'con', 'sat', 'lava', 'grao', 'vinh', 'seed', 'asp', 'som', 'luz', 'px', 'clar', 'nit', 'tb', 'gira', 'eLuz', 'eSomb', 'eReal']) U[n] = gl.getUniformLocation(pr, n);
  gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
  for (const [k, v] of [[gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE], [gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
  gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
  for (const [k, v] of [[gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE], [gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, 1, 1, 0, gl.RGB, gl.UNSIGNED_BYTE, new Uint8Array(3)); gl.activeTexture(gl.TEXTURE0);
  let carregada = null, borrada = null;
  // fonte: vídeo (sobe a cada quadro) ou imagem/canvas (sobe só quando troca)
  return function pinta({ fonte, w, h, crop = [0, 0, 1, 1], esp = false, filme = FILMES[0], ed = ZERO, seed = 0, borrao = null, peca = [0, 0, 1, 1], fat = [0, 0, 1, 1], W = w, H = h, sobe = false }) {   // peca: que parte da foto final desenhar; fat: que parte da original está na textura
    if (tela.width !== w || tela.height !== h) { tela.width = w; tela.height = h; }
    gl.viewport(0, 0, w, h);
    const video = fonte.tagName === 'VIDEO';
    if (video || sobe || carregada !== fonte) { gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, fonte); carregada = video || sobe ? null : fonte; }
    if (borrao && borrada !== borrao) { gl.activeTexture(gl.TEXTURE1); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, borrao); gl.activeTexture(gl.TEXTURE0); borrada = borrao; }
    gl.uniform1i(U.tb, 1); gl.uniform1f(U.clar, borrao ? (ed.clar || 0) / 100 : 0); gl.uniform1f(U.nit, video ? 0 : (ed.nit || 0) / 100); gl.uniform2f(U.px, 1.1 / W, 1.1 / H); gl.uniform4f(U.peca, ...peca); gl.uniform4f(U.fat, ...fat);
    gl.uniform4f(U.crop, ...crop); gl.uniform1f(U.esp, esp ? 1 : 0); gl.uniform1f(U.asp, W / H); gl.uniform1f(U.seed, seed);
    gl.uniform1f(U.gira, ed.gira * Math.PI / 180); gl.uniform1f(U.eLuz, ed.luz / 100); gl.uniform1f(U.eSomb, ed.somb / 100 * .9); gl.uniform1f(U.eReal, ed.real / 100);
    gl.uniform1f(U.temp, filme.temp + ed.temp / 100 * .22); gl.uniform1f(U.con, filme.con * (1 + ed.con / 100 * .4)); gl.uniform1f(U.sat, filme.sat * (1 + ed.sat / 100 * .7));
    gl.uniform1f(U.lava, filme.lava); gl.uniform1f(U.grao, filme.grao + (ed.grao || 0) / 100 * .14); gl.uniform1f(U.vinh, filme.vinh + (ed.vinh || 0) / 100 * .5);
    gl.uniform3fv(U.som, filme.som); gl.uniform3fv(U.luz, filme.luz);
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  };
}
