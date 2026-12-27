import Foundation

public struct Luz: Sendable { public var media, estouro: Double, rosto: Double?; public init(media: Double, estouro: Double, rosto: Double?) { self.media = media; self.estouro = estouro; self.rosto = rosto } }
public struct Membro: Equatable, Sendable { public var pessoa: Int, perna: Bool, ladoA: Bool }
public struct Conselho: Sendable { public var id: String, texto: String, pronto: Bool, membro: Membro? }

/// Coach de pessoa: compara quem está na câmera com a pose escolhida e devolve UMA dica por vez.
/// falaComPessoa: selfie ou sozinho, a dica é pra quem aparece na foto e não pra quem segura o celular.
public func aconselha(_ gente: [Corpo], pose: Pose, alvo t: Alvo, asp: Double, luz: Luz?, roll: Double?, falaComPessoa: Bool, ultra: Bool) -> Conselho {
    typealias J = Corpo.Junta
    func dica(_ id: String, _ s: String, _ m: Membro? = nil) -> Conselho { Conselho(id: id, texto: s, pronto: false, membro: m) }
    let escuro = (luz?.media ?? 99) < 38
    if gente.isEmpty { return escuro ? dica("escuro", "Tá muito escuro, procura uma luz") : dica("ninguem", falaComPessoa ? "Não te achei, entra no quadro" : "Aponta pra pessoa") }
    let quantos = pose.gente.count, ps = Array(gente.sorted { $0[.ombroA].x + $0[.ombroB].x < $1[.ombroA].x + $1[.ombroB].x }.prefix(quantos))
    if ps.count < quantos { return dica("dupla", "Essa pose é pra duas pessoas, só achei uma") }

    func medidas(_ p: Corpo) -> (s: P2, h: P2, torso: Double, quadril: Bool) {
        let s: P2 = ((p[.ombroA].x + p[.ombroB].x) / 2, (p[.ombroA].y + p[.ombroB].y) / 2), h: P2 = ((p[.quadrilA].x + p[.quadrilB].x) / 2, (p[.quadrilA].y + p[.quadrilB].y) / 2)
        let larg = hypot((p[.ombroA].x - p[.ombroB].x) * asp, p[.ombroA].y - p[.ombroB].y), q = p.ve(.quadrilA) && p.ve(.quadrilB)
        return (s, h, max(0.02, q ? hypot((s.x - h.x) * asp, s.y - h.y) : larg * 1.6), q)
    }
    let ms = ps.map(medidas), mt = t.gente.map(medidas); func md(_ a: [Double]) -> Double { a.reduce(0, +) / Double(max(1, a.count)) }
    let raz = md(ms.map(\.torso)) / md(mt.map(\.torso))
    let dx = md(ms.map { $0.quadril ? ($0.s.x + $0.h.x) / 2 : $0.s.x }) - md(mt.map { ($0.s.x + $0.h.x) / 2 }), dy = md(ms.map(\.s.y)) - md(mt.map(\.s.y))

    if escuro { return dica("escuro", "Tá muito escuro, procura uma luz") }
    if raz < 0.8 { return dica("perto", falaComPessoa ? "Chega mais perto" : "Chega mais perto da pessoa") }
    if raz > 1.25 { return dica("longe", falaComPessoa ? "Vai um pouco pra trás" : "Dá um passo pra trás") }
    if abs(dx) > 0.08 {
        let d = dx > 0
        // de frente pra câmera sem espelho, a esquerda da tela é a direita da pessoa
        return falaComPessoa ? dica("x\(d)", "Vai um pouco pra tua \(d == ps[0].espelhado ? "esquerda" : "direita")") : dica("x\(d)", "Vira a câmera pra \(d ? "direita" : "esquerda")")
    }
    if abs(dy) > 0.1 { return dica("y\(dy > 0)", "Inclina a câmera pra \(dy > 0 ? "baixo" : "cima")") }
    if let l = luz, let r = l.rosto, l.media - r > 45, r < 95 { return dica("contra", falaComPessoa ? "Contraluz: vira de frente pra luz" : "Contraluz: troca de lado com a pessoa") }
    if let r = roll, abs(r) > 3, abs(r) < 35 { return dica("nivel", "Celular torto, alinha a linha do meio") }
    if ultra && md(ms.map(\.torso)) > 0.3 { return dica("lente", "0,5x deforma o rosto de perto, usa a 1x") }

    var pior: (e: Double, m: Membro, s: String)?
    for (i, p) in ps.enumerated() {
        let g = t.gente[i]
        for ladoA in [true, false] { for perna in [false, true] {
            if perna && (pose.meio || pose.gente[i].encurta < 1) { continue }
            let ini: J = perna ? (ladoA ? .quadrilA : .quadrilB) : (ladoA ? .ombroA : .ombroB), meio: J = perna ? (ladoA ? .joelhoA : .joelhoB) : (ladoA ? .cotoveloA : .cotoveloB), fim: J = perna ? (ladoA ? .peA : .peB) : (ladoA ? .punhoA : .punhoB)
            var erro = 0.0
            for (de, ate, w) in [(ini, meio, 1.0), (meio, fim, perna ? 0.7 : 1.2)] where p.ve(de) && p.ve(ate) {
                func ang(_ c: Corpo) -> Double { atan2((c[ate].x - c[de].x) * asp, c[ate].y - c[de].y) * 180 / .pi }
                let d = abs((ang(p) - ang(g) + 540).truncatingRemainder(dividingBy: 360) - 180); erro += (1 - limita(1 - (d - 14) / 50)) * w
            }
            guard erro > 0.55, erro > (pior?.e ?? 0) else { continue }
            let direito = ladoA != p.espelhado, lado = direito ? "direit" : "esquerd", fora = ladoA ? -1.0 : 1.0
            func rel(_ c: Corpo, _ torso: Double) -> P2 { ((c[fim].x - c[ini].x) * asp / torso, (c[fim].y - c[ini].y) / torso) }
            let r = rel(p, ms[i].torso), a = rel(g, mt[i].torso), ey = a.y - r.y, ex = (a.x - r.x) * fora, s: String
            if perna { s = abs(ex) > 0.12 ? "\(ex > 0 ? "abre" : "fecha") mais a perna \(lado)a" : "ajeita a perna \(lado)a" }
            else if abs(ey) > 0.22 && abs(ey) >= abs(ex) { s = "\(ey < 0 ? "sobe" : "abaixa") a mão \(lado)a" }
            else if abs(ex) > 0.15 { s = "\(ex > 0 ? "afasta" : "aproxima") a mão \(lado)a do corpo" }
            else { s = "ajeita o cotovelo \(lado)o" }
            pior = (erro, Membro(pessoa: i, perna: perna, ladoA: ladoA), s)
        } }
    }
    if let q = pior {
        let quem = ps.count > 1 ? "Quem tá à \(q.m.pessoa == 0 ? "esquerda" : "direita"): \(q.s)" : falaComPessoa ? q.s.prefix(1).uppercased() + q.s.dropFirst() : "Pede: \(q.s)"
        return dica("m\(q.s)", quem, q.m)
    }
    return Conselho(id: "pronto", texto: falaComPessoa ? "Boa! Segura aí" : "Boa! Pode tirar", pronto: true, membro: nil)
}
