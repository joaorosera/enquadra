import CoreGraphics
import CoreVideo
import Vision

/// Reconhecimento da Apple, todo no aparelho: atenção, objetos, bichos, pessoas, nomes e nota estética.
enum Olho {
    struct Foto { var quadro: Quadro, nota: Double, nome: Nome?, foco: Quadro, media: Double, detalhe: Double, centroX: Double }

    private static func q(_ r: CGRect) -> Quadro { Quadro(r.minX, 1 - r.maxY, r.maxX, 1 - r.minY) }
    private static func corta(_ c: CGImage, _ q: Quadro, folga: Double = 0) -> CGImage? {
        let w = Double(c.width), h = Double(c.height), f = folga
        return c.cropping(to: CGRect(x: (q.x0 - q.w * f) * w, y: (q.y0 - q.h * f) * h, width: q.w * (1 + 2 * f) * w, height: q.h * (1 + 2 * f) * h).intersection(CGRect(x: 0, y: 0, width: w, height: h)))
    }
    private static func pede(_ c: CGImage, _ rs: [VNRequest]) {
        let h = VNImageRequestHandler(cgImage: c, options: [:])
        for r in rs { try? h.perform([r]) }                        // um por um: se um falhar, os outros valem
    }
    static func rotulos(_ c: CGImage) -> [(String, Double)] {
        let r = VNClassifyImageRequest(); pede(c, [r]); return (r.results ?? []).filter { $0.confidence > 0.12 }.map { ($0.identifier, Double($0.confidence)) }
    }
    /// -1...1, o quanto a foto agrada segundo o modelo da Apple. nil antes do iOS 18.
    static func estetica(_ c: CGImage) -> Double? {
        guard #available(iOS 18.0, *) else { return nil }
        let r = VNCalculateImageAestheticsScoresRequest(); pede(c, [r])
        return r.results?.first.map { Double($0.overallScore) - ($0.isUtility ? 0.3 : 0) }
    }

    static func procura(_ cena: CGImage, asp: Double, min menor: Double, max maior: Double) -> [Foto] {
        let at = VNGenerateAttentionBasedSaliencyImageRequest(), ob = VNGenerateObjectnessBasedSaliencyImageRequest(), hu = VNDetectHumanRectanglesRequest(), fa = VNDetectFaceRectanglesRequest(), bi = VNRecognizeAnimalsRequest()
        hu.upperBodyOnly = false; pede(cena, [at, ob, hu, fa, bi])
        var achados: [Achado] = []
        let rostos = (fa.results ?? []).map { q($0.boundingBox) }
        for p in hu.results ?? [] {                                // pessoa com rosto é assunto; perna e braço soltos ficam de fora
            let b = q(p.boundingBox), tem = rostos.contains { $0.comum(b) > 0.5 * $0.w * $0.h }
            achados.append(Achado(quadro: b, peso: tem ? 1.2 : -0.9, certeza: Double(p.confidence), nome: tem ? Nome(artigo: "a", nome: "pessoa", comida: false) : nil))
        }
        for a in bi.results ?? [] { let g = a.labels.first?.identifier == "Cat"; achados.append(Achado(quadro: q(a.boundingBox), peso: 1.4, certeza: Double(a.confidence), nome: Nome(artigo: "o", nome: g ? "gato" : "cachorro", comida: false))) }

        // objetos salientes e uma grade de pedaços: cada um ganha nome, bom ou ruim
        var pedacos = (ob.results?.first?.salientObjects ?? []).map { q($0.boundingBox) }.filter { $0.w * $0.h < 0.5 }
        for y in 0..<4 { for x in 0..<3 { let l = 0.34; pedacos.append(Quadro(Double(x) * 0.33, Double(y) * 0.22, Double(x) * 0.33 + l, Double(y) * 0.22 + l)) } }
        for (i, p) in pedacos.enumerated() {
            guard let c = corta(cena, p, folga: i < pedacos.count - 12 ? 0.06 : 0) else { continue }
            let rs = rotulos(c), objeto = i < pedacos.count - 12
            if let m = rs.compactMap({ r in Nomes.evita[r.0].map { ($0, r.1) } }).max(by: { $0.0 * $0.1 < $1.0 * $1.1 }), m.1 > 0.45 { achados.append(Achado(quadro: p, peso: -m.0 * (objeto ? 1 : 0.6), certeza: m.1)) }
            else if objeto, let b = rs.compactMap({ r in Nomes.bons[r.0].map { ($0, r.1) } }).max(by: { $0.0.peso * $0.1 < $1.0.peso * $1.1 }) { achados.append(Achado(quadro: p, peso: b.0.peso, certeza: b.1, nome: b.1 > 0.45 && b.0.peso >= 0.6 ? b.0.nome : nil)) }
        }

        let w = Cena.largura, h = Int((Double(w) / asp).rounded())
        let c = Cena(rgba: Imagem.rgba(cena, w: w, h: h), w: w, h: h, achados: achados, atencao: at.results?.first.flatMap { mapa($0.pixelBuffer, w, h) })
        var fotos: [Foto] = []
        for k in c.fotos(achados, min: menor, max: maior, quantas: 9) {
            guard let r = corta(cena, k.quadro) else { continue }
            let rs = rotulos(r), miolo = c.miolo(k); var nota = k.nota, nome = k.nome
            if let e = estetica(r) { nota += 0.45 * e }
            for x in rs { if let v = Nomes.evita[x.0] { nota -= 0.18 * v * x.1 } }
            if nome == nil {
                let dentro = corta(cena, miolo, folga: 0.12).map(rotulos) ?? []
                if let b = (dentro + rs.map { ($0.0, $0.1 * 0.8) }).compactMap({ x in Nomes.bons[x.0].map { ($0, x.1) } }).max(by: { $0.0.peso * $0.1 < $1.0.peso * $1.1 }), b.1 > 0.3 { if b.0.peso >= 0.6, b.1 > 0.45 { nome = b.0.nome }; nota += 0.12 * b.0.peso * b.1 }
            }
            fotos.append(Foto(quadro: k.quadro, nota: nota, nome: nome, foco: miolo, media: k.media, detalhe: k.detalhe, centroX: k.centroX))
        }
        fotos.sort { $0.nota > $1.nota }; fotos = Array(fotos.prefix(4))
        // afina o enquadramento das melhores: testa vizinhos e fica com o que o modelo prefere
        for i in fotos.indices.prefix(3) {
            guard let r = corta(cena, fotos[i].quadro), var melhor = estetica(r) else { break }
            let b = fotos[i].quadro
            for (dx, dy, f) in [(-0.09, 0.0, 1.0), (0.09, 0, 1), (0, -0.09, 1), (0, 0.09, 1), (0, 0, 0.88), (0, 0, 1.13)] {
                let l = b.w * f; guard l <= maior + 0.03, l >= menor - 0.02 else { continue }
                let x = Swift.min(1 - l, Swift.max(0, b.cx + dx * b.w - l / 2)), y = Swift.min(1 - l, Swift.max(0, b.cy + dy * b.h - l / 2)), n = Quadro(x, y, x + l, y + l)
                let af = fotos[i].foco; guard n.comum(af) > 0.9 * af.w * af.h, let c2 = corta(cena, n), let e = estetica(c2), e > melhor + 0.02 else { continue }
                fotos[i].nota += 0.45 * (e - melhor); melhor = e; fotos[i].quadro = n
            }
        }
        return fotos.sorted { $0.nota > $1.nota }
    }

    private static func mapa(_ b: CVPixelBuffer, _ w: Int, _ h: Int) -> [Float]? {
        CVPixelBufferLockBaseAddress(b, .readOnly); defer { CVPixelBufferUnlockBaseAddress(b, .readOnly) }
        guard CVPixelBufferGetPixelFormatType(b) == kCVPixelFormatType_OneComponent32Float, let base = CVPixelBufferGetBaseAddress(b) else { return nil }
        let bw = CVPixelBufferGetWidth(b), bh = CVPixelBufferGetHeight(b), l = CVPixelBufferGetBytesPerRow(b); var o = [Float](repeating: 0, count: w * h), m: Float = 1e-4
        for y in 0..<h { let p = (base + (y * bh / h) * l).assumingMemoryBound(to: Float.self); for x in 0..<w { let v = p[x * bw / w]; o[y * w + x] = v; m = max(m, v) } }
        return o.map { $0 / m }
    }

    /// Corpos na imagem da câmera, já na proporção da tela.
    static func corpos(_ b: CVPixelBuffer, asp: Double) -> [Corpo] {
        let r = VNDetectHumanBodyPoseRequest(); try? VNImageRequestHandler(cvPixelBuffer: b, orientation: .up).perform([r])
        let bw = Double(CVPixelBufferGetWidth(b)), bh = Double(CVPixelBufferGetHeight(b)), fx = min(1, bh * asp / bw), fy = min(1, bw / asp / bh)
        return (r.results ?? []).compactMap { o in
            guard let ps = try? o.recognizedPoints(.all), let e = ps[.leftShoulder], let d = ps[.rightShoulder], e.confidence > 0.2, d.confidence > 0.2 else { return nil }
            var c = Corpo(); c.espelhado = e.location.x < d.location.x
            func poe(_ j: Corpo.Junta, _ n: VNHumanBodyPoseObservation.JointName) { guard let p = ps[n], p.confidence > 0.1 else { return }; c.x[j.rawValue] = (p.location.x - (1 - fx) / 2) / fx; c.y[j.rawValue] = (1 - p.location.y - (1 - fy) / 2) / fy; c.v[j.rawValue] = Double(p.confidence) }
            poe(.cabeca, .nose); let m = c.espelhado
            poe(.ombroA, m ? .leftShoulder : .rightShoulder); poe(.ombroB, m ? .rightShoulder : .leftShoulder); poe(.cotoveloA, m ? .leftElbow : .rightElbow); poe(.cotoveloB, m ? .rightElbow : .leftElbow)
            poe(.punhoA, m ? .leftWrist : .rightWrist); poe(.punhoB, m ? .rightWrist : .leftWrist); poe(.quadrilA, m ? .leftHip : .rightHip); poe(.quadrilB, m ? .rightHip : .leftHip)
            poe(.joelhoA, m ? .leftKnee : .rightKnee); poe(.joelhoB, m ? .rightKnee : .leftKnee); poe(.peA, m ? .leftAnkle : .rightAnkle); poe(.peB, m ? .rightAnkle : .leftAnkle)
            return c
        }
    }
}
