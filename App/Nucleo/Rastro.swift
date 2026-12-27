import Foundation

/// Mantém o quadro grudado no assunto enquanto o celular se mexe: compara um recorte guardado com cada
/// imagem nova (correlação normalizada). O giroscópio dá o palpite de onde procurar.
public final class Rastro {
    public static let largura = 120
    public struct Ponto: Sendable { public var cx, cy, w, h, escala, certeza: Double }
    struct Molde { var v: [Float], norma: Double, nx: Int, ny: Int }

    let W: Int, H: Int, base: Ponto, original: Molde
    var recente: Molde?
    public private(set) var p: Ponto
    public private(set) var perdido = 0

    /// `base` serve pra procurar o molde noutro lugar e tamanho (depois do zoom, ele ocupa o centro da tela).
    public init(_ g: [Float], _ W: Int, _ H: Int, _ q: Quadro, base b: Quadro? = nil) {
        self.W = W; self.H = H
        let o = b ?? q; base = Ponto(cx: o.cx, cy: o.cy, w: o.w, h: o.h, escala: 1, certeza: 1); p = base
        let ny = max(8, Int((22 * q.h * Double(H) / (q.w * Double(W))).rounded()))
        original = Rastro.recorta(g, W, H, q.cx, q.cy, q.w, q.h, 22, ny)
    }

    static func recorta(_ g: [Float], _ W: Int, _ H: Int, _ cx: Double, _ cy: Double, _ w: Double, _ h: Double, _ nx: Int, _ ny: Int) -> Molde {
        var v = [Float](repeating: 0, count: nx * ny), s: Float = 0
        let ox: Double = (cx - w / 2) * Double(W) - 0.5, px: Double = w * Double(W) / Double(nx)
        let oy: Double = (cy - h / 2) * Double(H) - 0.5, py: Double = h * Double(H) / Double(ny)
        for j in 0..<ny { for i in 0..<nx {
            let ux: Double = (ox + (Double(i) + 0.5) * px), uy: Double = (oy + (Double(j) + 0.5) * py)
            let x = min(Double(W) - 1.001, max(0, ux)), y = min(Double(H) - 1.001, max(0, uy))
            let a = Int(x), b = Int(y), fx = Float(x - Double(a)), fy = Float(y - Double(b)), q = b * W + a
            let r = (g[q] * (1 - fx) + g[q + 1] * fx) * (1 - fy) + (g[q + W] * (1 - fx) + g[q + W + 1] * fx) * fy
            v[j * nx + i] = r; s += r
        } }
        let m = s / Float(v.count); var n = 0.0
        for i in v.indices { v[i] -= m; n += Double(v[i] * v[i]) }
        return Molde(v: v, norma: n.squareRoot() + 1e-3, nx: nx, ny: ny)
    }

    func nota(_ t: Molde, _ g: UnsafeBufferPointer<Float>, _ cx: Double, _ cy: Double, _ w: Double, _ h: Double) -> Double {
        var xs = [Int](repeating: -1, count: t.nx)
        let ox: Double = (cx - w / 2) * Double(W) - 0.5, px: Double = w * Double(W) / Double(t.nx)
        let oy: Double = (cy - h / 2) * Double(H) - 0.5, py: Double = h * Double(H) / Double(t.ny)
        for i in 0..<t.nx { let x = Int((ox + (Double(i) + 0.5) * px).rounded()); xs[i] = (x < 0 || x >= W) ? -1 : x }
        var s: Float = 0, ss: Float = 0, sv: Float = 0, fora = 0
        t.v.withUnsafeBufferPointer { v in
            for j in 0..<t.ny {
                let y = Int((oy + (Double(j) + 0.5) * py).rounded())
                if y < 0 || y >= H { fora += t.nx; continue }
                for i in 0..<t.nx { let x = xs[i]; if x < 0 { fora += 1; continue }; let q = g[y * W + x]; s += q; ss += q * q; sv += q * v[j * t.nx + i] }
            }
        }
        let n = t.nx * t.ny - fora; if Double(n) < Double(t.nx * t.ny) * 0.55 { return -1 }
        let va = Double(ss) - Double(s) * Double(s) / Double(n); if va < 8 * Double(n) { return 0 }
        return Double(sv) / (va.squareRoot() * t.norma) * (fora == 0 ? 1 : 0.97)
    }

    /// dx, dy: quanto a cena deve ter andado, em fração do quadro.
    @discardableResult public func passo(_ g: [Float], dx: Double = 0, dy: Double = 0) -> Ponto {
        let pal = (p.cx + dx, p.cy + dy), e = p.escala
        let b: (v: Double, cx: Double, cy: Double, e: Double) = g.withUnsafeBufferPointer { gp in
            func varre(_ cx0: Double, _ cy0: Double, _ r: Int, _ ps: Int, _ escs: [Double]) -> (v: Double, cx: Double, cy: Double, e: Double) {
                var m = (v: -2.0, cx: cx0, cy: cy0, e: escs[0])
                for e in escs { var j = -r; while j <= r { var i = -r; while i <= r {
                    let cx = cx0 + Double(i) / Double(W), cy = cy0 + Double(j) / Double(H)
                    let a = nota(original, gp, cx, cy, base.w * e, base.h * e) + 0.02; if a > m.v { m = (a, cx, cy, e) }
                    if let t = recente { let c = nota(t, gp, cx, cy, base.w * e, base.h * e); if c > m.v { m = (c, cx, cy, e) } }
                    i += ps }; j += ps } }
                return m
            }
            let sumiu = perdido > 4
            let a = varre(pal.0, pal.1, sumiu ? 30 : 16, sumiu ? 4 : 3, sumiu ? [1, e] : [e * 0.94, e, e * 1.06])
            return varre(a.cx, a.cy, 3, 1, [a.e * 0.97, a.e, a.e * 1.03])
        }
        // perdeu de vista: só volta a grudar com certeza alta, senão cola em qualquer coisa parecida
        if b.v < (perdido > 3 ? 0.72 : 0.52) || b.e < 0.68 || b.e > 1.6 {
            perdido += 1; p.cx = pal.0; p.cy = pal.1; p.certeza = max(0, b.v); return p
        }
        perdido = 0
        p = Ponto(cx: b.cx, cy: b.cy, w: base.w * b.e, h: base.h * b.e, escala: min(1.8, max(0.6, b.e)), certeza: b.v)
        if b.v > 0.72, p.cx - p.w / 2 > 0, p.cx + p.w / 2 < 1, p.cy - p.h / 2 > 0, p.cy + p.h / 2 < 1 { recente = Rastro.recorta(g, W, H, p.cx, p.cy, p.w, p.h, original.nx, original.ny) }
        return p
    }
}
