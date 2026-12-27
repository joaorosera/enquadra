import Foundation

public struct Filme: Identifiable, Equatable, Sendable {
    public var id: String, nome: String
    var temp, con, sat, lava: Double, som, luz: [Double]
    public var grao, vinheta: Double
    init(_ id: String, _ nome: String, _ temp: Double = 0, _ con: Double = 1, _ sat: Double = 1, _ lava: Double = 0, _ som: [Double] = [0, 0, 0], _ luz: [Double] = [0, 0, 0], _ grao: Double = 0, _ vinheta: Double = 0) {
        self.id = id; self.nome = nome; self.temp = temp; self.con = con; self.sat = sat; self.lava = lava; self.som = som; self.luz = luz; self.grao = grao; self.vinheta = vinheta
    }
    // filme novo = uma linha: calor, contraste, cor, pretos lavados, tinta nas sombras, tinta nas luzes, grão, vinheta
    public static let todos: [Filme] = [
        Filme("normal", "Normal"),
        Filme("tarde", "Fim de tarde", 0.07, 1.1, 1.1, 0.015, [0.01, 0, 0.03], [0.05, 0.02, -0.04], 0.02, 0.2),
        Filme("praia", "Praia", 0.025, 1.02, 1.0, 0.025, [-0.02, 0.02, 0.04], [0.03, 0.02, -0.01], 0.012, 0.04),
        Filme("rolo", "Rolo 400", 0.02, 1.12, 0.93, 0.02, [-0.01, 0.025, 0.01], [0.03, 0.01, -0.03], 0.035, 0.16),
        Filme("cobre", "Cobre", 0.05, 1.13, 0.88, 0.018, [-0.025, 0.015, 0.02], [0.05, 0.015, -0.05], 0.022, 0.2),
        Filme("cinema", "Cinema", 0.005, 1.17, 0.84, 0.005, [-0.018, 0.004, 0.024], [0.022, 0.01, -0.014], 0.012, 0.16),
        Filme("mesa", "Mesa", 0.035, 1.09, 1.16, 0.005, [0.015, 0.005, 0], [0.02, 0.015, -0.01], 0.006, 0.1),
        Filme("mato", "Mato", 0.015, 1.12, 0.98, 0.01, [-0.02, 0.02, 0.02], [0.035, 0.025, -0.02], 0.014, 0.14),
        Filme("noite", "Noite", -0.05, 1.14, 0.95, 0.015, [-0.02, 0.01, 0.05], [0.04, 0, -0.02], 0.04, 0.26),
        Filme("nevoa", "Névoa", -0.02, 0.86, 0.82, 0.08, [0.01, 0.02, 0.04], [0.01, 0.015, 0.02], 0.02, 0),
        Filme("pb", "P&B", 0, 1.22, 0, 0.01, [0, 0, 0], [0, 0, 0], 0.045, 0.2),
        Filme("desbotado", "Desbotado", 0.02, 0.82, 0.7, 0.1, [0.01, 0.01, 0.04], [0.02, 0.01, -0.02], 0.04, 0),
    ]
    public static func achar(_ id: String) -> Filme { todos.first { $0.id == id } ?? todos[0] }
    public func forca(_ f: Double) -> Filme {
        let n = Filme.todos[0], k = f / 100; var o = self; func m(_ a: Double, _ b: Double) -> Double { a + (b - a) * k }
        o.temp = m(n.temp, temp); o.con = m(n.con, con); o.sat = m(n.sat, sat); o.lava = m(n.lava, lava); o.grao = m(0, grao); o.vinheta = m(0, vinheta)
        o.som = som.map { $0 * k }; o.luz = luz.map { $0 * k }; return o
    }
}

/// -100...100 em tudo; girar em graus.
public struct Ajuste: Equatable, Sendable {
    public var luz = 0.0, sombras = 0.0, claros = 0.0, contraste = 0.0, calor = 0.0, cor = 0.0, definicao = 0.0, nitidez = 0.0, grao = 0.0, vinheta = 0.0, girar = 0.0
    public init() {}
}

/// Tabela de cor 3D do filme com os ajustes, no formato do CIColorCube (RGBA float, vermelho varia mais rápido).
public func tabela(_ f: Filme, _ e: Ajuste, lado n: Int = 33) -> [Float] {
    var t = [Float](repeating: 1, count: n * n * n * 4), k = 0
    let g = pow(2, abs(e.luz) / 100), temp = f.temp + e.calor / 100 * 0.22, con = f.con * (1 + e.contraste / 100 * 0.4), sat = f.sat * (1 + e.cor / 100 * 0.7)
    func suave(_ a: Double, _ b: Double, _ x: Double) -> Double { let q = limita((x - a) / (b - a)); return q * q * (3 - 2 * q) }
    func tom(_ c: Double) -> Double { e.luz > 0 ? 1 - pow(1 - c, g) : e.luz < 0 ? pow(c, g) : c }
    let curva = (0..<n).map { tom(Double($0) / Double(n - 1)) }
    for bi in 0..<n { for gi in 0..<n { for ri in 0..<n {
        var c = (curva[ri], curva[gi], curva[bi]); func lum() -> Double { c.0 * 0.299 + c.1 * 0.587 + c.2 * 0.114 }
        var l = lum(); let a = 1 + e.sombras / 100 * 0.9 * (1 - suave(0, 0.55, l)), b = e.claros / 100 * 0.28 * suave(0.55, 1, l)
        c = (c.0 * a + b, c.1 * a + b, c.2 * a + b)
        c.0 += temp * c.0; c.2 -= temp * c.2; c = ((c.0 - 0.5) * con + 0.5, (c.1 - 0.5) * con + 0.5, (c.2 - 0.5) * con + 0.5)
        l = lum(); c = (l + (c.0 - l) * sat, l + (c.1 - l) * sat, l + (c.2 - l) * sat)
        let s = 1 - suave(0, 0.55, l), q = suave(0.45, 1, l)
        c = (c.0 + f.som[0] * s + f.luz[0] * q, c.1 + f.som[1] * s + f.luz[1] * q, c.2 + f.som[2] * s + f.luz[2] * q)
        t[k] = Float(limita(f.lava + c.0 * (1 - f.lava))); t[k + 1] = Float(limita(f.lava + c.1 * (1 - f.lava))); t[k + 2] = Float(limita(f.lava + c.2 * (1 - f.lava))); k += 4
    } } }
    return t
}
