import Foundation

/// Retângulo em fração do quadro (0...1), origem no canto de cima à esquerda.
public struct Quadro: Equatable, Sendable {
    public var x0, y0, x1, y1: Double
    public init(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) { self.x0 = x0; self.y0 = y0; self.x1 = x1; self.y1 = y1 }
    public var w: Double { x1 - x0 }
    public var h: Double { y1 - y0 }
    public var cx: Double { (x0 + x1) / 2 }
    public var cy: Double { (y0 + y1) / 2 }
    public func comum(_ o: Quadro) -> Double { max(0, min(x1, o.x1) - max(x0, o.x0)) * max(0, min(y1, o.y1) - max(y0, o.y0)) }
}

/// Algo que o reconhecimento achou na cena. peso > 0 rende foto; peso < 0 é pra ficar de fora.
public struct Achado: Sendable {
    public var quadro: Quadro, peso: Double, certeza: Double, nome: Nome?
    public init(quadro: Quadro, peso: Double, certeza: Double, nome: Nome? = nil) { self.quadro = quadro; self.peso = peso; self.certeza = certeza; self.nome = nome }
}

public struct Candidata: Sendable {
    public var quadro: Quadro, nota: Double, luz: Double, detalhe: Double, media: Double, centroX: Double
    public var assunto: Achado?, nome: Nome?
}

func limita(_ v: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(b, max(a, v)) }

struct Integral {
    let w: Int, h: Int; var s: [Double]
    init(_ a: [Float], _ w: Int, _ h: Int) {
        self.w = w; self.h = h; s = [Double](repeating: 0, count: (w + 1) * (h + 1))
        for y in 0..<h { var l = 0.0; for x in 0..<w { l += Double(a[y * w + x]); s[(y + 1) * (w + 1) + x + 1] = s[y * (w + 1) + x + 1] + l } }
    }
    @inline(__always) func soma(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) -> Double {
        s[y1 * (w + 1) + x1] - s[y0 * (w + 1) + x1] - s[y1 * (w + 1) + x0] + s[y0 * (w + 1) + x0]
    }
}

/// Lê a cena pequena (RGBA) e procura a melhor foto dentro dela.
public struct Cena: Sendable {
    public static let largura = 96
    let w: Int, h: Int
    var luz, saliencia, borda, ruim, estouro, escuro: [Float]

    public init(rgba d: [UInt8], w: Int, h: Int, achados: [Achado] = [], atencao: [Float]? = nil) {
        self.w = w; self.h = h
        let n = w * h, z = [Float](repeating: 0, count: n)
        luz = z; saliencia = z; borda = z; ruim = z; estouro = z; escuro = z
        var rg = z, yb = z
        for i in 0..<n {
            let r = Float(d[i * 4]), g = Float(d[i * 4 + 1]), b = Float(d[i * 4 + 2])
            luz[i] = r * 0.299 + g * 0.587 + b * 0.114; rg[i] = r - g; yb[i] = (r + g) / 2 - b
            if luz[i] > 244 { estouro[i] = 1 }
            if luz[i] < 16 { escuro[i] = 1 }
        }
        let canais = [Integral(luz, w, h), Integral(rg, w, h), Integral(yb, w, h)], pesos = [0.7, 1.0, 0.8]
        for y in 0..<h { for x in 0..<w {
            let i = y * w + x; var v = 0.0
            for (p, g) in [(1, 6), (2, 14)] {                       // o que destoa da vizinhança, em duas escalas
                let ax0 = max(0, x - p), ax1 = min(w, x + p + 1), ay0 = max(0, y - p), ay1 = min(h, y + p + 1)
                let bx0 = max(0, x - g), bx1 = min(w, x + g + 1), by0 = max(0, y - g), by1 = min(h, y + g + 1)
                let aa = Double((ax1 - ax0) * (ay1 - ay0)), ab = Double((bx1 - bx0) * (by1 - by0))
                for k in 0..<3 { v += abs(canais[k].soma(ax0, ay0, ax1, ay1) / aa - canais[k].soma(bx0, by0, bx1, by1) / ab) * pesos[k] }
            }
            saliencia[i] = Float(min(v, 90))
            let gx = abs(luz[y * w + min(w - 1, x + 1)] - luz[y * w + max(0, x - 1)]), gy = abs(luz[min(h - 1, y + 1) * w + x] - luz[max(0, y - 1) * w + x])
            borda[i] = min(80, gx + gy)
        } }
        if let a = atencao, a.count == n {                          // mapa de atenção da Apple, quando existe, manda mais que o contraste
            for i in 0..<n { saliencia[i] = saliencia[i] * 0.45 + a[i] * 60 }
        }
        for a in achados where a.peso < 0 && a.certeza >= 0.3 {
            let q = a.quadro
            for y in max(0, Int(q.y0 * Double(h)))..<max(max(0, Int(q.y0 * Double(h))), min(h, Int((q.y1 * Double(h)).rounded(.up)))) {
                for x in max(0, Int(q.x0 * Double(w)))..<max(max(0, Int(q.x0 * Double(w))), min(w, Int((q.x1 * Double(w)).rounded(.up)))) { ruim[y * w + x] = max(ruim[y * w + x], Float(-a.peso)) }
            }
        }
        for i in 0..<n { saliencia[i] *= 1 - ruim[i]; borda[i] *= 1 - ruim[i] * 0.8 }
    }

    public func fotos(_ achados: [Achado] = [], min menor: Double = 0.27, max maior: Double = 0.56, quantas: Int = 8) -> [Candidata] {
        let S = Integral(saliencia, w, h), B = Integral(borda, w, h), R = Integral(ruim, w, h), E = Integral(estouro, w, h), D = Integral(escuro, w, h), L = Integral(luz, w, h)
        var px = saliencia, py = saliencia
        for i in 0..<px.count { px[i] *= Float(i % w) + 0.5; py[i] *= Float(i / w) + 0.5 }
        let Sx = Integral(px, w, h), Sy = Integral(py, w, h), area = Double(w * h)
        let mS = S.soma(0, 0, w, h) / area + 1e-3, mB = B.soma(0, 0, w, h) / area + 1e-3
        let bons = achados.filter { $0.peso > 0 }
        var lista: [Candidata] = []

        func avalia(_ fx: Double, _ fy: Double, _ f: Double, _ bonus: Double) {
            let lw = Int((Double(w) * f).rounded()), lh = Int((Double(h) * f).rounded()), x0 = Int(fx.rounded()), y0 = Int(fy.rounded())
            guard x0 >= 0, y0 >= 0, x0 + lw <= w, y0 + lh <= h, lw > 6 else { return }
            let x1 = x0 + lw, y1 = y0 + lh, A = Double(lw * lh), mau = R.soma(x0, y0, x1, y1) / A
            guard mau <= 0.45 else { return }
            let s = S.soma(x0, y0, x1, y1), inter = limita((s / A / mS - 0.7) / 1.5), det = limita((B.soma(x0, y0, x1, y1) / A / mB - 0.5) / 1.4)
            let cx = (Sx.soma(x0, y0, x1, y1) / (s + 1e-3) - Double(x0)) / Double(lw), cy = (Sy.soma(x0, y0, x1, y1) / (s + 1e-3) - Double(y0)) / Double(lh)
            let lugar = 1 - limita(min(abs(cx - 1 / 3), abs(cx - 0.5), abs(cx - 2 / 3)) * 0.8 + abs(cy - 0.52), 0, 0.3) / 0.3
            let t = max(1, Int((Double(lw) * 0.06).rounded())), miolo = S.soma(x0 + t, y0 + t, x1 - t, y1 - t)   // nada importante cortado na beirada
            let beira = (s - miolo) / (A - Double((lw - 2 * t) * (lh - 2 * t))), limpa = 1 - limita((beira / (s / A + 1e-3) - 0.45) / 0.9)
            let lum = L.soma(x0, y0, x1, y1) / A
            let claro = limita(1 - abs(lum - 112) / 100) * (1 - limita(E.soma(x0, y0, x1, y1) / A * 2.5)) * (1 - limita(D.soma(x0, y0, x1, y1) / A * 1.3 - 0.15, 0, 0.8))
            let q = Quadro(Double(x0) / Double(w), Double(y0) / Double(h), Double(x1) / Double(w), Double(y1) / Double(h))
            var v = 0.0, quem: Achado?
            for o in bons {
                let ar = max(1e-6, o.quadro.w * o.quadro.h); guard o.quadro.comum(q) / ar > 0.92 else { continue }
                let p = o.peso * o.certeza * limita(ar / (q.w * q.h) / 0.1, 0.25, 1); if p > v { v = p; quem = o }
            }
            var nota = 0.27 * inter + 0.13 * det + 0.14 * lugar + 0.16 * limpa + 0.16 * claro
            nota += 0.3 * min(1, v) - 0.75 * mau - (Double(y1) > Double(h) * 0.95 ? 0.08 : 0) - abs(f - 0.4) * 0.25 + bonus
            lista.append(Candidata(quadro: q, nota: nota, luz: claro, detalhe: det, media: lum, centroX: cx, assunto: quem, nome: quem?.nome))
        }
        let passo = max(2, Int((Double(w) * 0.03).rounded()))
        for k in 0...4 {
            let f = menor + (maior - menor) * Double(k) / 4; var y = 0
            while Double(y) <= Double(h) * (1 - f) { var x = 0; while Double(x) <= Double(w) * (1 - f) { avalia(Double(x), Double(y), f, 0); x += passo }; y += passo }
        }
        // quadros montados em volta de cada assunto conhecido, com ele no centro ou nos terços
        for o in bons { for enche in [0.3, 0.42, 0.55] {
            let f = limita(max(o.quadro.w / enche, o.quadro.h / (enche + 0.12)), menor, maior)
            for ax in [1.0 / 3, 0.5, 2.0 / 3] { for ay in [0.45, 0.55, 0.64] { avalia(limita(o.quadro.cx - ax * f, 0, 1 - f) * Double(w), limita(o.quadro.cy - ay * f, 0, 1 - f) * Double(h), f, 0.02) } }
        } }
        lista.sort { $0.nota > $1.nota }
        var topo: [Candidata] = []
        for c in lista {
            if topo.count >= quantas { break }
            if topo.allSatisfy({ $0.quadro.comum(c.quadro) / min(c.quadro.w * c.quadro.h, $0.quadro.w * $0.quadro.h) < 0.4 }) { topo.append(c) }
        }
        return topo
    }

    /// O pedaço que mais chama atenção dentro de um quadro: é ele que recebe nome e foco.
    public func miolo(_ c: Candidata) -> Quadro {
        if let a = c.assunto { return a.quadro }
        let S = Integral(saliencia, w, h), q = c.quadro, x0 = Int(q.x0 * Double(w)), y0 = Int(q.y0 * Double(h)), x1 = min(w, Int(q.x1 * Double(w))), y1 = min(h, Int(q.y1 * Double(h)))
        let l = max(6, Int((Double(x1 - x0) * 0.55).rounded())); var m = q, v = -1.0
        guard y1 - l >= y0, x1 - l >= x0 else { return q }
        for y in y0...(y1 - l) { for x in x0...(x1 - l) { let s = S.soma(x, y, x + l, y + l); if s > v { v = s; m = Quadro(Double(x) / Double(w), Double(y) / Double(h), Double(x + l) / Double(w), Double(y + l) / Double(h)) } } }
        return m
    }
}
