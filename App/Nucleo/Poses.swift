import Foundation

public typealias P2 = (x: Double, y: Double)

/// Corpo com os lados da TELA: a = esquerda, b = direita. Coordenadas 0...1.
public struct Corpo: Sendable {
    public enum Junta: Int, CaseIterable, Sendable { case cabeca, ombroA, ombroB, cotoveloA, cotoveloB, punhoA, punhoB, quadrilA, quadrilB, joelhoA, joelhoB, peA, peB }
    public var x = [Double](repeating: 0, count: 13), y = [Double](repeating: 0, count: 13), v = [Double](repeating: 0, count: 13)
    /// o lado esquerdo da pessoa está na esquerda da tela? (selfie espelhada ou de costas)
    public var espelhado = false
    public init() {}
    public subscript(_ j: Junta) -> P2 { get { (x[j.rawValue], y[j.rawValue]) } set { x[j.rawValue] = newValue.x; y[j.rawValue] = newValue.y; v[j.rawValue] = max(v[j.rawValue], 1) } }
    public func ve(_ j: Junta) -> Bool { let i = j.rawValue; return v[i] > 0.3 && x[i] > -0.02 && x[i] < 1.02 && y[i] > -0.02 && y[i] < 1.02 }
    public func tem(_ j: Junta) -> Bool { v[j.rawValue] > 0 }
}

/// Ângulos em graus: 0 = pra baixo, 90 = direita da tela, 180 = pra cima, -90 = esquerda.
public struct Boneco: Sendable {
    var a: (Double, Double), b: (Double, Double), pa: (Double, Double)? = nil, pb: (Double, Double)? = nil, inclina = 0.0, x = 0.0, encurta = 1.0
}
public struct Pose: Identifiable, Sendable {
    public var id: String, nome: String, meio = false, gente: [Boneco]
    public static let todas: [Pose] = [
        Pose(id: "natural", nome: "Natural", gente: [Boneco(a: (-10, -4), b: (10, 4), pa: (-5, -2), pb: (6, 3))]),
        Pose(id: "cintura", nome: "Mão na cintura", gente: [Boneco(a: (-48, 42), b: (10, 5), pa: (-3, 0), pb: (12, 6), inclina: 2)]),
        Pose(id: "duas", nome: "Mãos na cintura", gente: [Boneco(a: (-48, 42), b: (48, -42), pa: (-12, -8), pb: (12, 8))]),
        Pose(id: "cabelo", nome: "Mão no cabelo", gente: [Boneco(a: (-12, 0), b: (128, 212), pa: (-3, 1), pb: (13, 4), inclina: -3)]),
        Pose(id: "atras", nome: "Mãos atrás da cabeça", gente: [Boneco(a: (-125, 142), b: (125, -142), pa: (-6, -3), pb: (6, 3))]),
        Pose(id: "cruzado", nome: "Pernas cruzadas", gente: [Boneco(a: (-14, 14), b: (14, -14), pa: (9, 9), pb: (-8, -10))]),
        Pose(id: "comemora", nome: "Braços pro alto", gente: [Boneco(a: (-148, -165), b: (148, 165), pa: (-13, -8), pb: (13, 8))]),
        Pose(id: "aberto", nome: "Braços abertos", gente: [Boneco(a: (-82, -96), b: (82, 96), pa: (-10, -6), pb: (10, 6))]),
        Pose(id: "passo", nome: "Andando", gente: [Boneco(a: (-24, -8), b: (18, 30), pa: (-20, -12), pb: (16, 2), inclina: 3)]),
        Pose(id: "encosta", nome: "Encostado", gente: [Boneco(a: (-10, 14), b: (16, -10), pa: (4, 2), pb: (34, -30), inclina: -7)]),
        Pose(id: "aceno", nome: "Um braço no alto", gente: [Boneco(a: (-12, -4), b: (150, 168), pa: (-4, -2), pb: (12, 5), inclina: -3)]),
        Pose(id: "sentado", nome: "Sentado", gente: [Boneco(a: (-16, 20), b: (16, -20), pa: (-26, 4), pb: (26, -4), encurta: 0.45)]),
        Pose(id: "queixo", nome: "Mão no queixo", meio: true, gente: [Boneco(a: (-14, 62), b: (22, 205))]),
        Pose(id: "bracos", nome: "Braços cruzados", meio: true, gente: [Boneco(a: (-16, 82), b: (16, -82))]),
        Pose(id: "ombro", nome: "Mão no ombro", meio: true, gente: [Boneco(a: (-14, -2), b: (38, 232))]),
        Pose(id: "lado", nome: "Lado a lado", gente: [Boneco(a: (-14, -4), b: (14, 4), pa: (-5, -2), pb: (5, 2), x: -0.13), Boneco(a: (-14, -4), b: (14, 4), pa: (-5, -2), pb: (5, 2), x: 0.13)]),
        Pose(id: "maos", nome: "Mãos dadas", gente: [Boneco(a: (-12, -4), b: (22, 38), pa: (-7, -4), pb: (5, 3), x: -0.2), Boneco(a: (-22, -38), b: (12, 4), pa: (-5, -3), pb: (7, 4), x: 0.2)]),
        Pose(id: "festa", nome: "Casal comemorando", gente: [Boneco(a: (-145, -165), b: (16, 8), pa: (-10, -6), pb: (6, 3), x: -0.17), Boneco(a: (-16, -8), b: (145, 165), pa: (-6, -3), pb: (10, 6), x: 0.17)]),
    ]
}

/// Pose já posicionada no quadro. k = altura do corpo em fração do quadro.
public struct Alvo: Sendable { public var k: Double, gente: [Corpo] }

func monta(_ g: Boneco, meio: Bool) -> Corpo {
    func vai(_ p: P2, _ ang: Double, _ l: Double) -> P2 { (p.x + sin(ang * .pi / 180) * l, p.y + cos(ang * .pi / 180) * l) }
    let c = vai((g.x, 0), 180 - g.inclina, 0.30), co = cos(g.inclina * .pi / 180), se = sin(g.inclina * .pi / 180); var o = Corpo()
    o[.ombroA] = (c.x - 0.095 * co, c.y - 0.095 * se); o[.ombroB] = (c.x + 0.095 * co, c.y + 0.095 * se)
    o[.quadrilA] = (g.x - 0.055, 0); o[.quadrilB] = (g.x + 0.055, 0); o[.cabeca] = vai(c, 180 - g.inclina, 0.125)
    o[.cotoveloA] = vai(o[.ombroA], g.a.0, 0.165); o[.punhoA] = vai(o[.cotoveloA], g.a.1, 0.15)
    o[.cotoveloB] = vai(o[.ombroB], g.b.0, 0.165); o[.punhoB] = vai(o[.cotoveloB], g.b.1, 0.15)
    if !meio, let a = g.pa, let b = g.pb {
        o[.joelhoA] = vai(o[.quadrilA], a.0, 0.235 * g.encurta); o[.peA] = vai(o[.joelhoA], a.1, 0.235)
        o[.joelhoB] = vai(o[.quadrilB], b.0, 0.235 * g.encurta); o[.peB] = vai(o[.joelhoB], b.1, 0.235)
    }
    return o
}

public func alvo(_ p: Pose, asp: Double) -> Alvo {
    let bs = p.gente.map { monta($0, meio: p.meio) }; var x0 = 9.0, x1 = -9.0, y0 = 9.0, y1 = -9.0
    for b in bs {
        for j in Corpo.Junta.allCases where b.tem(j) { let q = b[j]; x0 = min(x0, q.x); x1 = max(x1, q.x); y0 = min(y0, q.y); y1 = max(y1, q.y) }
        x0 = min(x0, b[.cabeca].x - 0.06); x1 = max(x1, b[.cabeca].x + 0.06); y0 = min(y0, b[.cabeca].y - 0.08)
    }
    let k = p.meio ? min(1.4, 0.86 * asp / (x1 - x0)) : min(0.76 / (y1 - y0), 0.9 * asp / (x1 - x0)), oy = p.meio ? 0.18 - y0 * k : 0.92 - y1 * k, cx = (x0 + x1) / 2
    return Alvo(k: k, gente: bs.map { b in var o = b; for j in Corpo.Junta.allCases where b.tem(j) { let q = b[j]; o[j] = (0.5 + (q.x - cx) * k / asp, oy + q.y * k) }; return o })
}
