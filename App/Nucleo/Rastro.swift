import Foundation

/// Matriz de rotação 3x3: o celular gira, então cada ponto da cena é uma direção.
struct Giro {
    var a = 1.0, b = 0.0, c = 0.0, d = 0.0, e = 1.0, f = 0.0, g = 0.0, h = 0.0, i = 1.0

    init() {}
    init(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double, _ g: Double, _ h: Double, _ i: Double) {
        self.a = a; self.b = b; self.c = c; self.d = d; self.e = e; self.f = f; self.g = g; self.h = h; self.i = i
    }
    /// Vetor de rotação: direção é o eixo, tamanho é o ângulo.
    init(eixo v: (Double, Double, Double)) {
        let t = (v.0 * v.0 + v.1 * v.1 + v.2 * v.2).squareRoot()
        self.init(); if t < 1e-9 { return }
        let x = v.0 / t, y = v.1 / t, z = v.2 / t, co = cos(t), s = sin(t), k = 1 - co
        a = co + x * x * k; b = x * y * k - z * s; c = x * z * k + y * s
        d = y * x * k + z * s; e = co + y * y * k; f = y * z * k - x * s
        g = z * x * k - y * s; h = z * y * k + x * s; i = co + z * z * k
    }
    var volta: Giro { Giro(a, d, g, b, e, h, c, f, i) }
    func de(_ x: Double, _ y: Double, _ z: Double) -> (Double, Double, Double) {
        let u = a * x + b * y + c * z, v = d * x + e * y + f * z, w = g * x + h * y + i * z
        return (u, v, w)
    }
    static func * (l: Giro, r: Giro) -> Giro {
        let p = l.de(r.a, r.d, r.g), q = l.de(r.b, r.e, r.h), s = l.de(r.c, r.f, r.i)
        return Giro(p.0, q.0, s.0, p.1, q.1, s.1, p.2, q.2, s.2)
    }
}

/// Segue a cena inteira e, com ela, qualquer quadro marcado nela. Pega cantos com textura pela imagem toda, acha cada um
/// na imagem nova e tira daí o movimento do celular. Parede lisa não tem canto, então não engana; se o quadro sai da
/// tela, a conta continua e ele volta pro lugar certo.
public final class Rastro {
    public static let largura = 120
    static let P = 4, NP = 81                                          // remendo de 9x9

    struct Remendo { var x: Int, y: Int, v: [Float], n: Float, m: Float }
    struct Mini { var o: [Float], w: Int, h: Int }
    struct Par { var a, b, r, t, x, y: Double }
    struct Chave { var R: Giro, p: [Remendo], m: Mini }
    struct Acordo { var w: (Double, Double, Double), bom: [Par] }

    let W: Int, H: Int, f: Double, mx: Double, my: Double
    var antes: (p: [Remendo], m: Mini), chaves: [Chave]
    var R = Giro(), alvo: (Double, Double)?, desvio = (0.0, 0.0), semRef = 0, embalo: (Double, Double)?, semente = 7
    public private(set) var perdido = 0

    /// `foco`: distância focal em pixels desta imagem; depende da lente.
    public init(_ g: [Float], _ W: Int, _ H: Int, foco: Double) {
        self.W = W; self.H = H; f = foco; mx = Double(W) / 2; my = Double(H) / 2
        let h = Rastro.realce(g, W, H, 5), p = Rastro.cantos(h, W, H), m = Rastro.metade(h, W, H)
        antes = (p, m); chaves = [Chave(R: Giro(), p: p, m: m)]          // a primeira referência é a cena original
    }

    // MARK: imagem

    /// Tira o degradê (sombra, brilho da parede): sobra só textura e contorno.
    static func realce(_ g: [Float], _ W: Int, _ H: Int, _ r: Int) -> [Float] {
        let S = Integral(g, W, H); var o = [Float](repeating: 0, count: W * H)
        for y in 0..<H {
            let y0 = max(0, y - r), y1 = min(H, y + r + 1)
            for x in 0..<W {
                let x0 = max(0, x - r), x1 = min(W, x + r + 1), n = Double((x1 - x0) * (y1 - y0))
                let v = g[y * W + x] - Float(S.soma(x0, y0, x1, y1) / n)
                o[y * W + x] = min(45, max(-45, v))
            }
        }
        return o
    }

    static func remendo(_ h: UnsafeBufferPointer<Float>, _ W: Int, _ x: Int, _ y: Int, _ m: Float) -> Remendo {
        var v = [Float](repeating: 0, count: NP), s: Float = 0, k = 0
        for j in -P...P { let q = (y + j) * W + x; for i in -P...P { let p = h[q + i]; v[k] = p; s += p; k += 1 } }
        s /= Float(NP); var n: Float = 0
        for k in 0..<NP { v[k] -= s; n += v[k] * v[k] }
        return Remendo(x: x, y: y, v: v, n: n.squareRoot() + 1e-3, m: m)
    }

    /// O melhor canto de cada célula, espalhados pela imagem.
    static func cantos(_ g: [Float], _ W: Int, _ H: Int) -> [Remendo] {
        let C = 12; var o: [Remendo] = []
        g.withUnsafeBufferPointer { h in
            var cy = 0
            while cy + C <= H {
                var cx = 0
                while cx + C <= W {
                    var m: Float = 0, bx = 0, by = 0, y = max(P + 2, cy)
                    while y < min(H - P - 2, cy + C) {
                        var x = max(P + 2, cx)
                        while x < min(W - P - 2, cx + C) {
                            var a: Float = 0, b: Float = 0, c: Float = 0
                            for j in -2...2 { for i in -2...2 {
                                let q = (y + j) * W + x + i, gx = h[q + 1] - h[q - 1], gy = h[q + W] - h[q - W]
                                a += gx * gx; b += gy * gy; c += gx * gy
                            } }
                            let d = (a - b) / 2, e = (a + b) / 2 - (d * d + c * c).squareRoot()
                            if e > m { m = e; bx = x; by = y }
                            x += 2
                        }
                        y += 2
                    }
                    if m > 260 { o.append(remendo(h, W, bx, by, m)) }
                    cx += C
                }
                cy += C
            }
        }
        o.sort { $0.m > $1.m }
        return Array(o.prefix(60))
    }

    /// Procura o remendo perto de (px, py), com precisão de fração de pixel.
    static func acha(_ t: Remendo, _ h: UnsafeBufferPointer<Float>, _ W: Int, _ H: Int, _ px: Double, _ py: Double, _ r: Int) -> (u: Double, v: Double)? {
        let ax = Int(px.rounded()), ay = Int(py.rounded())
        let x0 = max(P, ax - r), x1 = min(W - P - 1, ax + r), y0 = max(P, ay - r), y1 = min(H - P - 1, ay + r)
        guard x0 <= x1, y0 <= y1 else { return nil }
        let w = x1 - x0 + 1; var mapa = [Float](repeating: 0, count: w * (y1 - y0 + 1)), b: Float = -1, bx = 0, by = 0
        t.v.withUnsafeBufferPointer { tv in
            for y in y0...y1 { for x in x0...x1 {
                var s: Float = 0, ss: Float = 0, sv: Float = 0, k = 0
                for j in -P...P { var q = (y + j) * W + x - P; for _ in 0...(2 * P) { let p = h[q]; s += p; ss += p * p; sv += p * tv[k]; k += 1; q += 1 } }
                let va = ss - s * s / Float(NP), c: Float = va < 60 ? 0 : sv / (va.squareRoot() * t.n)
                mapa[(y - y0) * w + x - x0] = c
                if c > b { b = c; bx = x; by = y }
            } }
        }
        guard b >= 0.72 else { return nil }
        func c(_ x: Int, _ y: Int) -> Float { x < x0 || x > x1 || y < y0 || y > y1 ? b - 0.1 : mapa[(y - y0) * w + x - x0] }
        let u = Double(bx) + pico(c(bx - 1, by), b, c(bx + 1, by)), v = Double(by) + pico(c(bx, by - 1), b, c(bx, by + 1))
        return (u, v)
    }
    static func pico(_ l: Float, _ b: Float, _ r: Float) -> Double {
        let d = l + r - 2 * b; if d > -1e-4 { return 0 }
        return Double(min(0.5, max(-0.5, (l - r) / (2 * d))))
    }

    static func metade(_ h: [Float], _ W: Int, _ H: Int) -> Mini {
        let w = W >> 2, k = H >> 2; var o = [Float](repeating: 0, count: w * k)
        for y in 0..<k { for x in 0..<w {
            var s: Float = 0; for j in 0..<4 { let q = (y * 4 + j) * W + x * 4; s += h[q] + h[q + 1] + h[q + 2] + h[q + 3] }
            o[y * w + x] = s / 16
        } }
        return Mini(o: o, w: w, h: k)
    }

    /// Deslocamento grosso da imagem inteira, pra movimento rápido.
    static func geral(_ A: Mini, _ B: Mini, _ dx: Double, _ dy: Double, _ r: Int = 8) -> (x: Double, y: Double, s: Double)? {
        let w = A.w, h = A.h, cx = Int((dx / 4).rounded()), cy = Int((dy / 4).rounded()); var b = -1.0, bx = cx, by = cy
        A.o.withUnsafeBufferPointer { a in B.o.withUnsafeBufferPointer { c in
            for j in (cy - r)...(cy + r) { for i in (cx - r)...(cx + r) {
                let x0 = max(0, -i), x1 = min(w, w - i), y0 = max(0, -j), y1 = min(h, h - j)
                guard x1 > x0, y1 > y0, Double((x1 - x0) * (y1 - y0)) >= Double(w * h) * 0.35 else { continue }
                var ab: Float = 0, aa: Float = 0, bb: Float = 0
                for y in y0..<y1 { var p = y * w + x0, q = (y + j) * w + x0 + i; for _ in x0..<x1 { let u = a[p], v = c[q]; ab += u * v; aa += u * u; bb += v * v; p += 1; q += 1 } }
                let longe = Double((i - cx) * (i - cx) + (j - cy) * (j - cy)), n = Double(ab) / (Double(aa) * Double(bb) + 1).squareRoot() - 0.0012 * longe
                if n > b { b = n; bx = i; by = j }
            } }
        } }
        return b > 0.32 ? (Double(bx * 4), Double(by * 4), b) : nil
    }

    // MARK: movimento

    /// Giro pequeno que melhor explica os pares: a, b = onde era esperado (em tangente); r, t = quanto errou.
    static func ajuste(_ ms: [Par]) -> (Double, Double, Double)? {
        var xx = 1e-6, yy = 1e-6, zz = 1e-6, xy = 0.0, xz = 0.0, yz = 0.0, bx = 0.0, by = 0.0, bz = 0.0
        for m in ms {
            let u0 = -m.a * m.b, u1 = 1 + m.a * m.a, u2 = -m.b, v0 = -(1 + m.b * m.b), v1 = m.a * m.b, v2 = m.a
            xx += u0 * u0 + v0 * v0; yy += u1 * u1 + v1 * v1; zz += u2 * u2 + v2 * v2
            xy += u0 * u1 + v0 * v1; xz += u0 * u2 + v0 * v2; yz += u1 * u2 + v1 * v2
            bx += u0 * m.r + v0 * m.t; by += u1 * m.r + v1 * m.t; bz += u2 * m.r + v2 * m.t
        }
        let A = yy * zz - yz * yz, B = xz * yz - xy * zz, C = xy * yz - xz * yy, d = xx * A + xy * B + xz * C
        guard abs(d) > 1e-14 else { return nil }
        let E = xx * zz - xz * xz, G = xy * xz - xx * yz, I = xx * yy - xy * xy
        let x = (A * bx + B * by + C * bz) / d, y = (B * bx + E * by + G * bz) / d, z = (C * bx + G * by + I * bz) / d
        return (x, y, z)
    }
    static func sobra(_ w: (Double, Double, Double), _ m: Par) -> Double {
        let ab = m.a * m.b, u = -ab * w.0 + (1 + m.a * m.a) * w.1 - m.b * w.2, v = -(1 + m.b * m.b) * w.0 + ab * w.1 + m.a * w.2
        return hypot(m.r - u, m.t - v)
    }
    func sorte(_ n: Int) -> Int { semente = (semente * 16807) % 2147483647; return semente % n }

    /// Descarta pares errados: gente andando, reflexo, coisa parecida.
    func consenso(_ ms: [Par], _ tol: Double, _ minimo: Double = 5) -> Acordo? {
        guard ms.count >= 5 else { return nil }; var bom: [Par] = []
        let folga = ms.map { tol * (1 + $0.a * $0.a + $0.b * $0.b).squareRoot() }
        for _ in 0..<80 {
            let p = ms[sorte(ms.count)], q = ms[sorte(ms.count)]; if hypot(p.a - q.a, p.b - q.b) < 0.15 { continue }
            guard let w = Rastro.ajuste([p, q]), (w.0 * w.0 + w.1 * w.1 + w.2 * w.2).squareRoot() <= 0.5 else { continue }
            var d: [Par] = []; for (i, m) in ms.enumerated() where Rastro.sobra(w, m) < folga[i] { d.append(m) }
            if d.count > bom.count { bom = d }
        }
        guard Double(bom.count) >= minimo, Double(bom.count) >= Double(ms.count) * 0.34, let w = Rastro.ajuste(bom) else { return nil }
        return Acordo(w: w, bom: bom)
    }

    /// Procura os remendos onde a rotação K diz que eles estão.
    func pares(_ pts: [Remendo], _ K: Giro, _ h: UnsafeBufferPointer<Float>, _ r: Int) -> (ps: [Par], vistos: Int) {
        var o: [Par] = [], vistos = 0; let p = Double(Rastro.P)
        for t in pts {
            let g = K.de((Double(t.x) - mx) / f, (Double(t.y) - my) / f, 1); if g.2 < 0.2 { continue }
            let a = g.0 / g.2, b = g.1 / g.2, u = a * f + mx, v = b * f + my
            if u < p || v < p || u > Double(W) - p || v > Double(H) - p { continue }
            vistos += 1
            if let q = Rastro.acha(t, h, W, H, u, v, r) { o.append(Par(a: a, b: b, r: (q.u - u) / f, t: (q.v - v) / f, x: Double(t.x), y: Double(t.y))) }
        }
        return (o, vistos)
    }
    func projeta(_ K: Giro, _ x: Double, _ y: Double) -> (Double, Double) {
        let g = K.de((x - mx) / f, (y - my) / f, 1), z = max(g.2, 0.12)
        return (g.0 / z * f + mx, g.1 / z * f + my)
    }

    /// Alinha com uma referência; devolve a fração dos cantos que bateu.
    func encaixa(_ k: Chave, _ K: Giro, _ h: UnsafeBufferPointer<Float>, _ r: Int) -> Double {
        let l = pares(k.p, K, h, r); guard let c = consenso(l.ps, 2 / f, max(7, Double(l.vistos) * 0.2)) else { return 0 }
        var N = Giro(eixo: c.w) * K, bom = c.bom
        if let fino = consenso(pares(k.p, N, h, 2).ps, 1.3 / f), fino.bom.count >= 7 { N = Giro(eixo: fino.w) * N; bom = fino.bom }
        R = N * k.R
        if let al = alvo {                                              // coisa perto anda diferente do fundo: corrige pelo que está em volta do alvo
            let o = projeta(R, al.0, al.1); var s = 0.0, x = 0.0, y = 0.0
            for m in bom {
                let e = projeta(N, m.x, m.y), dx = e.0 - o.0, dy = e.1 - o.1, w = exp(-(dx * dx + dy * dy) / 900)
                s += w; x += w * ((m.a + m.r) * f + mx - e.0); y += w * ((m.b + m.t) * f + my - e.1)
            }
            if s > 1.2 { desvio = (desvio.0 * 0.7 + limita(x / s, -6, 6) * 0.3, desvio.1 * 0.7 + limita(y / s, -6, 6) * 0.3) }
        }
        return Double(bom.count) / Double(l.vistos)
    }

    // MARK: uso

    public func mira(_ q: Quadro) { alvo = (q.cx * Double(W), q.cy * Double(H)); desvio = (0, 0) }

    /// Onde está agora um quadro marcado na cena original.
    public func caixa(_ q: Quadro) -> Quadro {
        let x = q.cx * Double(W), y = q.cy * Double(H), l = q.w * Double(W) / 2
        let c = projeta(R, x, y), e = projeta(R, x - l, y), d = projeta(R, x + l, y)
        let w = limita(hypot(d.0 - e.0, d.1 - e.1) / Double(W), q.w * 0.5, q.w * 1.7), h = w * q.h / q.w
        let cx = (c.0 + desvio.0) / Double(W), cy = (c.1 + desvio.1) / Double(H)
        return Quadro(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2)
    }

    /// `anda`: quanto a cena deve ter andado segundo o giroscópio, em fração do quadro.
    @discardableResult public func passo(_ g: [Float], anda: (x: Double, y: Double)? = nil) -> Bool {
        let imagem = Rastro.realce(g, W, H, 5), m = Rastro.metade(imagem, W, H), dx = (anda?.x ?? 0) * Double(W), dy = (anda?.y ?? 0) * Double(H)
        return imagem.withUnsafeBufferPointer { h in
            // de onde pode ter vindo o movimento: giroscópio, imagem inteira ou o mesmo embalo de antes. Vale o que mais cantos confirmam.
            let gr = Rastro.geral(antes.m, m, dx, dy); var tentar = [(dx, dy)], c: Acordo?, F: Giro?
            if let r = gr { tentar.append((r.x, r.y)) }
            if let e = embalo { tentar.append(e) }
            for (i, t) in tentar.enumerated() {
                if let k = c, Double(k.bom.count) > Double(antes.p.count) * 0.6 { break }
                if tentar[..<i].contains(where: { hypot($0.0 - t.0, $0.1 - t.1) < 2.5 }) { continue }
                let G = Giro(eixo: (-t.1 / f, t.0 / f, 0)), l = pares(antes.p, G, h, 5)
                if let k = consenso(l.ps, 1.4 / f, max(6, Double(l.vistos) * 0.3)), k.bom.count > (c?.bom.count ?? 0) { c = k; F = Giro(eixo: k.w) * G }
            }
            if F == nil { let e = embalo ?? (gr?.x ?? 0, gr?.y ?? 0), t = anda != nil ? (dx, dy) : (e.0 * 0.6, e.1 * 0.6); F = Giro(eixo: (-t.1 / f, t.0 / f, 0)) }
            R = F! * R; let o = projeta(F!, mx, my); embalo = (o.0 - mx, o.1 - my)

            var ok = c != nil, bateu = false
            var perto: [(i: Int, K: Giro)] = []
            for (i, k) in chaves.enumerated() { let K = R * k.R.volta; if K.i > 0.87, abs(K.d) < 0.25 { perto.append((i, K)) } }
            perto.sort { a, b in a.i == 0 ? b.i != 0 : b.i == 0 ? false : a.K.i > b.K.i }
            for p in perto.prefix(3) where encaixa(chaves[p.i], p.K, h, c != nil ? 4 : 7) > 0 { ok = true; bateu = true; break }   // tira o erro que vai somando
            semRef = bateu || (perto.isEmpty && ok) ? 0 : semRef + 1
            // devia estar vendo a referência e não está: compara a imagem inteira com cada uma e se reencontra
            if semRef > 2, semRef % 2 == 1 {
                let de = R; var melhor = 0.0, fica = R
                for k in chaves {
                    guard let s = Rastro.geral(k.m, m, 0, 0, 9), s.s >= 0.34 else { continue }
                    let n = encaixa(k, Giro(eixo: (-s.y / f, s.x / f, 0)), h, 7); if n > melhor { melhor = n; fica = R }
                    R = de
                }
                if melhor > 0.34 { R = fica; ok = true; semRef = 0 }
            }
            perdido = ok ? 0 : perdido + 1
            if !ok { desvio = (desvio.0 * 0.9, desvio.1 * 0.9) }
            let p = Rastro.cantos(imagem, W, H); antes = (p, m)
            if c != nil, !bateu, semRef < 2, p.count > 9, chaves.count < 40 { chaves.append(Chave(R: R, p: p, m: m)); semRef = 0 }   // cena nova: vira referência também
            return ok
        }
    }

    /// Depois do zoom: acha onde o centro da imagem nova (`k` vezes mais perto) cai na antiga, medido a partir do centro.
    /// A mão anda enquanto a lente troca, e a lente nova enxerga de um ponto um pouco diferente.
    public static func salto(_ a: [Float], _ b: [Float], _ W: Int, _ H: Int, _ k: Double) -> (x: Double, y: Double)? {
        let w = Int((Double(W) / k).rounded()), h = Int((Double(H) / k).rounded()); guard w >= 20, k >= 1.15 else { return nil }
        var S = [Float](repeating: 0, count: w * h)
        for y in 0..<h { for x in 0..<w {
            let j0 = y * H / h, j1 = max(j0 + 1, (y + 1) * H / h), i0 = x * W / w, i1 = max(i0 + 1, (x + 1) * W / w); var s: Float = 0
            for j in j0..<j1 { for i in i0..<i1 { s += b[j * W + i] } }
            S[y * w + x] = s / Float((j1 - j0) * (i1 - i0))
        } }
        let A = realce(a, W, H, 4), B = realce(S, w, h, 4), tx = Int((Double(w) * 0.2).rounded()), ty = Int((Double(h) * 0.2).rounded()), tw = w - 2 * tx, th = h - 2 * ty, n = tw * th
        var t = [Float](repeating: 0, count: n), m: Float = 0, nt: Float = 0
        for y in 0..<th { for x in 0..<tw { let v = B[(y + ty) * w + x + tx]; t[y * tw + x] = v; m += v } }
        m /= Float(n); for i in 0..<n { t[i] -= m; nt += t[i] * t[i] }
        let ox = Int((Double(W - w) / 2).rounded()) + tx, oy = Int((Double(H - h) / 2).rounded()) + ty, r = Int((Double(w) * 0.3).rounded()), l = 2 * r + 1
        var mapa = [Float](repeating: -1, count: l * l), b0: Float = -1, bi = 0, bj = 0
        A.withUnsafeBufferPointer { A in t.withUnsafeBufferPointer { t in
            for j in -r...r { for i in -r...r {
                let X = ox + i, Y = oy + j; if X < 0 || Y < 0 || X + tw > W || Y + th > H { continue }
                var s: Float = 0, ss: Float = 0, sv: Float = 0, q = 0
                for y in 0..<th { var p = (Y + y) * W + X; for _ in 0..<tw { let v = A[p]; s += v; ss += v * v; sv += v * t[q]; p += 1; q += 1 } }
                let va: Float = ss - s * s / Float(n) + 1, c = sv / (va * (nt + 1)).squareRoot(); mapa[(j + r) * l + i + r] = c
                if c > b0 { b0 = c; bi = i; bj = j }
            } }
        } }
        guard b0 >= 0.5 else { return nil }
        func c(_ i: Int, _ j: Int) -> Float { abs(i) > r || abs(j) > r ? b0 - 0.1 : mapa[(j + r) * l + i + r] }
        let px = Double(ox - tx + bi) + Double(w) / 2 + pico(c(bi - 1, bj), b0, c(bi + 1, bj)), py = Double(oy - ty + bj) + Double(h) / 2 + pico(c(bi, bj - 1), b0, c(bi, bj + 1))
        return (px / Double(W) - 0.5, py / Double(H) - 0.5)
    }
}
