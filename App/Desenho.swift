import AVFoundation
import SwiftUI

extension Color { static let marca = Color(red: 0.776, green: 0.941, blue: 0.302), fundo = Color(red: 0.039, green: 0.043, blue: 0.039), painel = Color(red: 0.106, green: 0.118, blue: 0.11), tinta = Color(red: 0.957, green: 0.965, blue: 0.941), fraca = Color(red: 0.6, green: 0.64, blue: 0.61) }

struct Previa: UIViewRepresentable {
    final class V: UIView { override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }; var l: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer } }
    let camera: Camera
    func makeUIView(context: Context) -> V { let v = V(); v.l.session = camera.sessao; v.l.videoGravity = .resizeAspectFill; camera.camada = v.l; return v }
    func updateUIView(_ v: V, context: Context) {}
}

/// Quatro cantos arredondados em volta de um retângulo.
struct Cantos: Shape {
    var braco: CGFloat = 24, raio: CGFloat = 10
    func path(in r: CGRect) -> Path {
        var p = Path(); let b = min(braco, min(r.width, r.height) / 2.4), k = min(raio, b)
        for (x, y, a, c) in [(r.minX, r.minY, 1.0, 1.0), (r.maxX, r.minY, -1, 1), (r.maxX, r.maxY, -1, -1), (r.minX, r.maxY, 1, -1)] {
            p.move(to: CGPoint(x: x + a * b, y: y)); p.addArc(tangent1End: CGPoint(x: x, y: y), tangent2End: CGPoint(x: x, y: y + c * b), radius: k); p.addLine(to: CGPoint(x: x, y: y + c * b))
        }
        return p
    }
}

struct Grade: Shape { func path(in r: CGRect) -> Path { var p = Path(); for t in [1.0 / 3, 2.0 / 3] { p.move(to: CGPoint(x: r.width * t, y: 0)); p.addLine(to: CGPoint(x: r.width * t, y: r.height)); p.move(to: CGPoint(x: 0, y: r.height * t)); p.addLine(to: CGPoint(x: r.width, y: r.height * t)) }; return p } }

struct Nivel: View {
    var roll: Double
    var body: some View {
        let bom = abs(roll) < 1.2
        ZStack {
            HStack(spacing: 118) { Capsule().frame(width: 16, height: 1.8); Capsule().frame(width: 16, height: 1.8) }.foregroundStyle(.white.opacity(0.7))
            HStack(spacing: 40) { Capsule().frame(width: 34, height: 1.8); Capsule().frame(width: 34, height: 1.8) }.foregroundStyle(bom ? Color.marca : .white).rotationEffect(.degrees(bom ? 0 : roll))
        }
    }
}

struct BonecoVista: View {
    var alvo: Alvo, cor: Color, ruim: Membro? = nil
    var body: some View {
        Canvas { c, t in
            let u = alvo.k * t.height; func p(_ g: Corpo, _ j: Corpo.Junta) -> CGPoint { CGPoint(x: g[j].x * t.width, y: g[j].y * t.height) }
            for (i, g) in alvo.gente.enumerated() {
                var tronco = Path(); tronco.addLines([p(g, .ombroA), p(g, .ombroB), p(g, .quadrilB), p(g, .quadrilA)]); tronco.closeSubpath()
                c.fill(tronco, with: .color(cor)); c.stroke(tronco, with: .color(cor), style: StrokeStyle(lineWidth: 0.055 * u, lineCap: .round, lineJoin: .round))
                let k = p(g, .cabeca), a = p(g, .ombroA), b = p(g, .ombroB); var pescoco = Path(); pescoco.move(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)); pescoco.addLine(to: k); c.stroke(pescoco, with: .color(cor), lineWidth: 0.055 * u)
                c.fill(Path(ellipseIn: CGRect(x: k.x - 0.05 * u, y: k.y - 0.067 * u, width: 0.1 * u, height: 0.134 * u)), with: .color(cor))
                for (de, ate, l, perna, ladoA) in [(Corpo.Junta.ombroA, Corpo.Junta.cotoveloA, 0.047, false, true), (.cotoveloA, .punhoA, 0.042, false, true), (.ombroB, .cotoveloB, 0.047, false, false), (.cotoveloB, .punhoB, 0.042, false, false), (.quadrilA, .joelhoA, 0.078, true, true), (.joelhoA, .peA, 0.058, true, true), (.quadrilB, .joelhoB, 0.078, true, false), (.joelhoB, .peB, 0.058, true, false)] where g.tem(ate) {
                    var o = Path(); o.move(to: p(g, de)); o.addLine(to: p(g, ate)); let r = ruim == Membro(pessoa: i, perna: perna, ladoA: ladoA)
                    c.stroke(o, with: .color(r ? Color(red: 1, green: 0.47, blue: 0.35) : cor), style: StrokeStyle(lineWidth: l * u, lineCap: .round))
                }
            }
        }
    }
}
