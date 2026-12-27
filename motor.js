// Filmes e ajustes. O mesmo shader desenha a prévia ao vivo, o editor e a foto final.
// temp: quente/frio, con: contraste, sat: cor, lava: levanta os pretos, som/luz: tinta nas sombras/luzes
export const FILMES = [
  { id: 'normal', nome: 'Normal', temp: 0, con: 1, sat: 1, lava: 0, som: [0, 0, 0], luz: [0, 0, 0], grao: 0, vinh: 0 },
  { id: 'tarde', nome: 'Fim de tarde', temp: .07, con: 1.04, sat: 1.1, lava: .03, som: [.01, 0, .03], luz: [.05, .02, -.04], grao: .035, vinh: .22 },
  { id: 'praia', nome: 'Praia', temp: .03, con: .94, sat: .94, lava: .05, som: [-.02, .02, .04], luz: [.03, .02, -.01], grao: .025, vinh: .05 },
  { id: 'rolo', nome: 'Rolo 400', temp: .02, con: 1.08, sat: .9, lava: .045, som: [-.01, .025, .01], luz: [.03, .01, -.03], grao: .06, vinh: .18 },
  { id: 'mesa', nome: 'Mesa', temp: .035, con: 1.05, sat: 1.16, lava: .01, som: [.015, .005, 0], luz: [.02, .015, -.01], grao: .012, vinh: .12 },
  { id: 'mato', nome: 'Mato', temp: .015, con: 1.03, sat: .92, lava: .035, som: [-.02, .02, .02], luz: [.035, .025, -.02], grao: .035, vinh: .16 },
  { id: 'noite', nome: 'Noite', temp: -.05, con: 1.12, sat: .95, lava: .03, som: [-.02, .01, .05], luz: [.04, 0, -.02], grao: .07, vinh: .3 },
  { id: 'pb', nome: 'P&B', temp: 0, con: 1.16, sat: 0, lava: .03, som: [0, 0, 0], luz: [0, 0, 0], grao: .07, vinh: .22 },
  { id: 'desbotado', nome: 'Desbotado', temp: .02, con: .82, sat: .7, lava: .1, som: [.01, .01, .04], luz: [.02, .01, -.02], grao: .04, vinh: 0 },
  { id: 'cobre', nome: 'Cobre', temp: .05, con: 1.06, sat: .88, lava: .04, som: [-.025, .015, .02], luz: [.05, .015, -.05], grao: .04, vinh: .24 },
  { id: 'cinema', nome: 'Cinema', temp: -.01, con: 1.1, sat: .92, lava: .02, som: [-.04, .01, .05], luz: [.055, .02, -.045], grao: .03, vinh: .2 },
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
export const ZERO = { luz: 0, somb: 0, real: 0, con: 0, temp: 0, sat: 0, grao: 0, vinh: 0, gira: 0 };       // -100..100; gira em graus

const VERT = `attribute vec2 p;varying vec2 v;void main(){v=vec2(p.x*.5+.5,.5-p.y*.5);gl_Position=vec4(p,0.,1.);}`;
const FRAG = `precision highp float;varying vec2 v;uniform sampler2D t;uniform vec4 crop;uniform float esp,temp,con,sat,lava,grao,vinh,seed,asp,gira,eLuz,eSomb,eReal;uniform vec3 som,luz;
float h(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
void main(){
  vec2 q=(v-.5)*vec2(asp,1.);float cs=cos(gira),sn=sin(gira),z=cs+max(asp,1./asp)*abs(sn);
  q=vec2(cs*q.x+sn*q.y,-sn*q.x+cs*q.y)/z;vec2 u=q/vec2(asp,1.)+.5;
  if(esp>.5)u.x=1.-u.x;vec3 c=texture2D(t,crop.xy+u*crop.zw).rgb;
  float g=exp2(abs(eLuz));c=eLuz>0.?1.-pow(max(1.-c,0.),vec3(g)):pow(c,vec3(g));
  float l=dot(c,vec3(.299,.587,.114));
  c*=1.+eSomb*(1.-smoothstep(0.,.55,l));c+=eReal*.28*smoothstep(.55,1.,l);
  c.r+=temp*c.r;c.b-=temp*c.b;c=(c-.5)*con+.5;l=dot(c,vec3(.299,.587,.114));c=mix(vec3(l),c,sat);
  c+=som*(1.-smoothstep(0.,.55,l))+luz*smoothstep(.45,1.,l);c=lava+c*(1.-lava);
  vec2 d=(v-.5)*vec2(min(asp,1.),min(1./asp,1.));c*=1.-vinh*smoothstep(.22,.72,length(d));
  vec2 r=v*vec2(620.*asp,620.)+seed;c+=(n(r)*.65+n(r*2.1)*.35-.5)*grao*2.*(1.-.6*l);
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
  for (const n of ['crop', 'esp', 'temp', 'con', 'sat', 'lava', 'grao', 'vinh', 'seed', 'asp', 'som', 'luz', 'gira', 'eLuz', 'eSomb', 'eReal']) U[n] = gl.getUniformLocation(pr, n);
  gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
  for (const [k, v] of [[gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE], [gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
  let carregada = null;
  // fonte: vídeo (sobe a cada quadro) ou imagem/canvas (sobe só quando troca)
  return function pinta({ fonte, w, h, crop = [0, 0, 1, 1], esp = false, filme = FILMES[0], ed = ZERO, seed = 0 }) {
    if (tela.width !== w || tela.height !== h) { tela.width = w; tela.height = h; }
    gl.viewport(0, 0, w, h);
    const video = fonte.tagName === 'VIDEO';
    if (video || carregada !== fonte) { gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, fonte); carregada = video ? null : fonte; }
    gl.uniform4f(U.crop, ...crop); gl.uniform1f(U.esp, esp ? 1 : 0); gl.uniform1f(U.asp, w / h); gl.uniform1f(U.seed, seed);
    gl.uniform1f(U.gira, ed.gira * Math.PI / 180); gl.uniform1f(U.eLuz, ed.luz / 100); gl.uniform1f(U.eSomb, ed.somb / 100 * .9); gl.uniform1f(U.eReal, ed.real / 100);
    gl.uniform1f(U.temp, filme.temp + ed.temp / 100 * .22); gl.uniform1f(U.con, filme.con * (1 + ed.con / 100 * .4)); gl.uniform1f(U.sat, filme.sat * (1 + ed.sat / 100 * .7));
    gl.uniform1f(U.lava, filme.lava); gl.uniform1f(U.grao, filme.grao + (ed.grao || 0) / 100 * .14); gl.uniform1f(U.vinh, filme.vinh + (ed.vinh || 0) / 100 * .5);
    gl.uniform3fv(U.som, filme.som); gl.uniform3fv(U.luz, filme.luz);
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  };
}
