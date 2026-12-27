import Foundation

public enum Modo: Sendable { case pessoa, objeto, comida, construcao, ambiente }

/// Resumo de cor e luz de uma foto pequena.
public struct Medida: Sendable {
    public var p2 = 0, p10 = 0, p50 = 0, p98 = 0
    public var alto = 0.0, desvio = 0.0, sat = 0.0, verde = 0.0, azul = 0.0, quente = 0.0
    public var brilho = [Double](repeating: 0, count: 256)           // quanto da foto tem cada nível de brilho
    public init(rgba d: [UInt8]) {
        var hist = [Int](repeating: 0, count: 256), r = 0.0, g = 0.0, b = 0.0, m = 0.0; let n = max(1, d.count / 4)
        var i = 0
        while i + 3 < d.count {
            let R = Double(d[i]), G = Double(d[i + 1]), B = Double(d[i + 2]), l = R * 0.299 + G * 0.587 + B * 0.114, mx = max(R, G, B), mn = min(R, G, B)
            hist[min(255, Int(l))] += 1; sat += mx > 0 ? (mx - mn) / mx : 0
            if l > 30 && l < 235 { r += R; g += G; b += B; m += 1 }
            if mx - mn > 22 { if G == mx && G > B * 1.1 { verde += 1 } else if B == mx { azul += 1 } else if R == mx && R > B * 1.35 { quente += 1 } }
            i += 4
        }
        func pct(_ q: Double) -> Int { var a = 0; for k in 0..<256 { a += hist[k]; if Double(a) >= q * Double(n) { return k } }; return 255 }
        m = max(m, 1); r /= m; g /= m; b /= m; let N = Double(n)
        p2 = pct(0.02); p10 = pct(0.1); p50 = pct(0.5); p98 = pct(0.98); alto = Double(hist[249...].reduce(0, +)) / N
        brilho = hist.map { Double($0) / N }
        desvio = (r - b) / max(1, (r + g + b) / 3); sat /= N; verde /= N; azul /= N; quente /= N
    }
}

public func sugereFilme(_ c: Medida, _ modo: Modo) -> (id: String, por: String) {
    if modo == .comida { return ("mesa", "comida e bebida pedem cor viva") }
    if c.p50 < 52 { return (c.quente > 0.2 ? "cobre" : "noite", "pouca luz") }
    if modo == .construcao { return ("cinema", "contraste que marca as linhas") }
    if c.sat < 0.1 { return c.p98 - c.p2 > 150 ? ("pb", "quase sem cor, o contraste segura a foto") : ("rolo", "cor apagada, ganha textura") }
    if c.verde > 0.32 { return ("mato", "muito verde na cena") }
    if c.azul > 0.3 && c.p50 > 95 { return ("praia", "azul e luz clara") }
    if c.quente > 0.33 && c.desvio > 0.2 { return ("tarde", "luz quente") }
    if modo == .pessoa { return ("praia", "deixa a pele suave") }
    return c.p98 - c.p2 > 190 ? ("cinema", "contraste de luz forte") : ("rolo", "dá textura sem pesar")
}

/// O que acontece com um cinza de brilho `x` depois do filme e dos ajustes: mesma conta da tabela.
func tom(_ x: Double, _ f: Filme, _ e: Ajuste) -> Double {
    func suave(_ a: Double, _ b: Double, _ v: Double) -> Double { let q = limita((v - a) / (b - a)); return q * q * (3 - 2 * q) }
    let g = pow(2, abs(e.luz) / 100); var l = e.luz > 0 ? 1 - pow(1 - x, g) : pow(x, g)
    l *= 1 + e.sombras / 100 * 0.9 * (1 - suave(0, 0.55, l)); l += e.claros / 100 * 0.28 * suave(0.55, 1, l)
    l = (l - 0.5) * f.con * (1 + e.contraste / 100 * 0.4) + 0.5
    let tinta: Double = f.som[0] * 0.3 + f.som[1] * 0.59 + f.som[2] * 0.11
    l += tinta * (1 - suave(0, 0.55, l)); return f.lava + l * (1 - f.lava)
}

public func sugereAjuste(_ c: Medida, _ modo: Modo, rosto: Double? = nil, roll: Double? = nil, filme: String) -> (Ajuste, [String]) {
    var e = Ajuste(), feito: [String] = []
    let noite = c.p50 < 45 && c.p98 > 170                        // noite com luzes: não é pra virar dia
    let de = limita(rosto.map { $0 * 0.6 + Double(c.p50) * 0.4 } ?? Double(c.p50), 6, 249) / 255, para = (noite ? 62 : modo == .ambiente ? 118 : 128) / 255.0
    if de < para - 0.06 || (de > 0.7 && c.alto > 0.04) {         // neve e parede branca são claras de verdade: só escurece se estourou
        let v = de < para ? log2(log(1 - para) / log(1 - de)) : -log2(log(para) / log(de))
        e.luz = limita(v * 55, -22, noite ? 30 : 60).rounded()
    }
    if abs(e.luz) < 5 { e.luz = 0 }
    if e.luz != 0 { feito.append(e.luz > 0 ? "mais luz" : "menos luz") }
    if c.p10 < 26 && !noite { e.sombras = limita(Double(30 - c.p10) * 1.7, 10, 45).rounded(); feito.append("sombras abertas") }
    if c.alto > 0.02 { e.claros = -limita(15 + c.alto * 160, 15, 50).rounded(); feito.append("claros mais suaves") }
    e.definicao = modo == .pessoa ? 10 : 28; e.nitidez = modo == .pessoa ? 12 : 20;     // a foto já vem afiada do iPhone: exagerar serrilha pelo e folha
    feito.append("mais definição")
    let faixa = Double(c.p98 - c.p2)
    if faixa < 165 { e.contraste = limita((165 - faixa) * 0.5, 6, 40).rounded(); feito.append("mais contraste") }
    if c.desvio > 0.42, !["tarde", "mesa", "cobre"].contains(filme), c.p50 < 130, c.azul < 0.03, c.verde < 0.1 { e.calor = -limita((c.desvio - 0.3) * 70, 8, 32).rounded(); feito.append("tirei o amarelado") }
    else if c.desvio < -0.16, c.azul < 0.55 { e.calor = limita((-c.desvio - 0.08) * 70, 6, 28).rounded(); feito.append("esquentei a cor") }
    if c.sat < 0.24 && c.sat > 0.07 { e.cor = modo == .pessoa ? 8 : 12; feito.append("cor mais viva") } else if c.sat > 0.62 { e.cor = -14; feito.append("cor mais calma") }
    // bicho preto, roupa preta: se a edição fechar os pretos, abre as sombras até o detalhe voltar
    let f = Filme.achar(filme); var abriu = false
    func some() -> Double { var s = 0.0; for i in 10..<256 where c.brilho[i] > 0 { if tom(Double(i) / 255, f, e) < 0.04 { s += c.brilho[i] } }; return s }
    while some() > 0.004, e.sombras < 64 { e.sombras += 8; abriu = true }
    if abriu, !feito.contains("sombras abertas") { feito.insert("sombras abertas", at: 0) }
    if let r = roll, abs(r) > 0.6, abs(r) < 9 { e.girar = (-r * 10).rounded() / 10; feito.append("endireitei " + String(format: "%.1f", abs(e.girar)).replacingOccurrences(of: ".", with: ",") + "°") }
    return (e, feito)
}
