import CoreGraphics
import CoreVideo
import Vision

/// Reconhecimento da Apple, todo no aparelho: atenção, objetos, bichos, pessoas, nomes e nota estética.
enum Olho {
    struct Foto { var quadro: Quadro, nota: Double, nome: Nome?, foco: Quadro, media: Double, detalhe: Double, centroX: Double, cortado = 0.0 }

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

        // o classificador olha a cena em pedaços: é ele que sabe onde está a ponte, o café, a igreja
        let ini = CFAbsoluteTimeGetCurrent()
        func olha(_ ps: [Quadro], ate limite: Double) -> [Visto] {
            var o = [Visto?](repeating: nil, count: ps.count); let trava = NSLock()
            DispatchQueue.concurrentPerform(iterations: ps.count) { (i: Int) -> Void in
                guard CFAbsoluteTimeGetCurrent() - ini < limite, let c = corta(cena, ps[i]) else { return }
                var mau = 0.0, melhor = 0.0, v = Visto(ps[i])
                for (id, certeza) in rotulos(c) {
                    if let m = Nomes.evita[id] { mau += m * certeza }
                    if certeza > 0.2, let b = Nomes.bons[id], b.peso * certeza > melhor { melhor = b.peso * certeza; v.nome = b.nome; v.peso = b.peso; v.certeza = certeza }
                }
                v.mau = Swift.min(1, mau); trava.lock(); o[i] = v; trava.unlock()
            }
            return o.compactMap { $0 }
        }
        var vistos = olha(Visto.grade() + (ob.results?.first?.salientObjects ?? []).map { q($0.boundingBox) }.filter { $0.w * $0.h < 0.3 }, ate: 2.2)

        let w = Cena.largura, h = Int((Double(w) / asp).rounded())
        let c = Cena(rgba: Imagem.rgba(cena, w: w, h: h), w: w, h: h, achados: achados, atencao: at.results?.first.flatMap { mapa($0.pixelBuffer, w, h) })
        var cs = c.fotos(achados, vistos: vistos, min: menor, max: maior, quantas: 9)
        // segunda passada: vizinhos das duas melhores, pra fechar certinho no assunto
        let voltas: [(Double, Double, Double)] = [(0, 0, 1), (0.06, 0, 1), (-0.06, 0, 1), (0, 0.06, 1), (0, -0.06, 1), (0, 0, 0.84), (0, 0, 1.18)]
        var perto: [Quadro] = []
        for k in cs.filter({ $0.tema > 0.18 }).prefix(2) {
            for (dx, dy, z) in voltas {
                let f: Double = Swift.min(maior, Swift.max(menor, k.quadro.w * z)), x: Double = Swift.min(1 - f, Swift.max(0, k.quadro.cx + dx - f / 2)), y: Double = Swift.min(1 - f, Swift.max(0, k.quadro.cy + dy - f / 2))
                perto.append(Quadro(x, y, x + f, y + f))
            }
        }
        if !perto.isEmpty { vistos += olha(perto, ate: 3.2); cs = c.fotos(achados, vistos: vistos, min: menor, max: maior, quantas: 9) }

        cs = cs.filter { $0.vale }

        // nota estética da Apple: decide entre boas opções e afina o enquadramento
        var fotos = [Foto?](repeating: nil, count: cs.count); let trava = NSLock()
        DispatchQueue.concurrentPerform(iterations: cs.count) { (i: Int) -> Void in
            let k = cs[i]; guard let r = corta(cena, k.quadro) else { return }
            let e = estetica(r) ?? 0, f = Foto(quadro: k.quadro, nota: k.nota + 0.4 * e, nome: k.assunto?.nome ?? nomeia(k.quadro, vistos), foco: c.miolo(k), media: k.media, detalhe: k.detalhe, centroX: k.centroX, cortado: k.cortado)
            trava.lock(); fotos[i] = f; trava.unlock()
        }
        var top = Array(fotos.compactMap { $0 }.sorted { $0.nota > $1.nota }.prefix(3))
        for i in top.indices {
            guard let r = corta(cena, top[i].quadro), var melhor = estetica(r) else { break }
            let b = top[i].quadro
            for (dx, dy, f) in [(-0.09, 0.0, 1.0), (0.09, 0, 1), (0, -0.09, 1), (0, 0.09, 1), (0, 0, 0.9), (0, 0, 1.1)] {
                let l = b.w * f; guard l <= maior, l >= menor else { continue }
                let x = Swift.min(1 - l, Swift.max(0, b.cx + dx * b.w - l / 2)), y = Swift.min(1 - l, Swift.max(0, b.cy + dy * b.h - l / 2)), n = Quadro(x, y, x + l, y + l), af = top[i].foco
                guard n.comum(af) > 0.9 * af.w * af.h, let c2 = corta(cena, n), let e = estetica(c2), e > melhor + 0.02 else { continue }
                top[i].nota += 0.4 * (e - melhor); melhor = e; top[i].quadro = n
            }
        }
        top.sort { $0.nota > $1.nota }
        let corte = Swift.max(0.1, (top.first?.nota ?? 0) - 0.35)          // ideia fraca do lado de uma boa só atrapalha
        return top.filter { $0.nota > corte }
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
