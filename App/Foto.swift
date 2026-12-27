import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO
import Photos
import SwiftUI
import UniformTypeIdentifiers

enum Moldura: String, CaseIterable, Identifiable { case sem = "Sem", branca = "Branca", polaroid = "Polaroid", preta = "Preta", negativo = "Negativo"; var id: String { rawValue } }

/// Uma foto e tudo que foi escolhido pra ela. O original nunca muda.
final class Foto: ObservableObject, Identifiable {
    struct Receita: Equatable { var filme: String, forca = 100.0, ajuste = Ajuste(), auto = true, moldura = Moldura.sem, data = false }
    let id = UUID(), quando = Date(), sugestao: (id: String, por: String), ajusteSugerido: Ajuste, feito: [String]
    let dados: Data, recortada: Bool
    private let toda: CIImage, cheia: CIImage, media: CIImage, mini: CIImage, meta: [String: Any]
    @Published var r: Receita { didSet { if r != oldValue { desenha() } } }
    @Published var vista: UIImage?
    @Published var minis: [String: UIImage] = [:]
    private(set) var passos: [Receita] = []
    private var pedido = 0; private static let fila = DispatchQueue(label: "enquadra.revela", qos: .userInitiated)

    init?(dados: Data, asp: Double?, modo: Modo, roll: Double?, filme: String?, parte: Double = 1) {
        guard var i = CIImage(data: dados, options: [.applyOrientationProperty: true]) else { return nil }
        let todo = i.extent; var t = i; if let a = asp { t = t.cropped(to: Imagem.recorte(t.extent, asp: t.extent.width > t.extent.height ? 1 / a : a)) }
        t = t.transformed(by: CGAffineTransform(translationX: -t.extent.minX, y: -t.extent.minY))
        if parte < 0.99 { let e = i.extent; i = i.cropped(to: CGRect(x: e.midX - e.width * parte / 2, y: e.midY - e.height * parte / 2, width: e.width * parte, height: e.height * parte).integral) }
        if let a = asp { let c = Imagem.recorte(i.extent, asp: i.extent.width > i.extent.height ? 1 / a : a); i = i.cropped(to: c) }
        i = i.transformed(by: CGAffineTransform(translationX: -i.extent.minX, y: -i.extent.minY))
        func menor(_ l: CGFloat) -> CIImage? {
            let k = min(1, l / max(i.extent.width, i.extent.height)), f = CIFilter.lanczosScaleTransform(); f.inputImage = i; f.scale = Float(k); f.aspectRatio = 1
            guard let o = f.outputImage, let c = Imagem.ctx.createCGImage(o, from: CGRect(x: 0, y: 0, width: (i.extent.width * k).rounded(.down), height: (i.extent.height * k).rounded(.down)), format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.displayP3)!) else { return nil }
            return CIImage(cgImage: c)
        }
        guard let md = menor(1500), let mn = menor(220), let cg = Imagem.ctx.createCGImage(mn, from: mn.extent) else { return nil }
        self.dados = dados; recortada = i.extent.width * i.extent.height < todo.width * todo.height * 0.97
        toda = t; cheia = i; media = md; mini = mn; meta = (CGImageSourceCreateWithData(dados as CFData, nil).flatMap { CGImageSourceCopyPropertiesAtIndex($0, 0, nil) } as? [String: Any]) ?? [:]
        let m = Medida(rgba: Imagem.rgba(cg, w: cg.width, h: cg.height)); sugestao = sugereFilme(m, modo); let usa = filme ?? sugestao.id
        (ajusteSugerido, feito) = sugereAjuste(m, modo, roll: roll, filme: usa)
        r = Receita(filme: usa, ajuste: ajusteSugerido); passos = [r]
        vista = UIImage(cgImage: Imagem.ctx.createCGImage(Foto.revela(md, r), from: md.extent) ?? cg)
        desenha()
        Foto.fila.async { [weak self] in
            for f in Filme.todos { guard let s = self else { return }; let c = Imagem.ctx.createCGImage(Foto.revela(mn, Receita(filme: f.id, ajuste: s.ajusteSugerido)), from: mn.extent); DispatchQueue.main.async { s.minis[f.id] = c.map { UIImage(cgImage: $0) } } }
        }
    }

    private static func conta(_ i: CIImage) -> String { let v = i.extent.width * i.extent.height / 1e6; return (v < 10 ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : "\(Int(v.rounded()))") + " MP" }
    /// Com zoom, o recorte tem menos pixels que o sensor: a foto inteira vai junto, com a mesma edição.
    var mp: String { recortada && (UserDefaults.standard.object(forKey: "inteira") as? Bool ?? true) ? "Inteira: \(Foto.conta(toda)). Recorte: \(Foto.conta(cheia))" : Foto.conta(cheia) }
    var texto: String {
        guard r.auto else { return "Segura a foto pra ver o original. \(mp)" }
        let a = feito.isEmpty ? "A luz já tava boa." : feito.prefix(3).joined(separator: ", ").primeiraMaiuscula + ".", n = Filme.achar(r.filme).nome
        return "\(a) \(n)\(r.filme == sugestao.id ? ": \(sugestao.por)" : ""). \(mp)"
    }
    func lembra() { if passos.last != r { passos.append(r) }; objectWillChange.send() }
    func desfaz() { guard passos.count > 1 else { return }; passos.removeLast(); r = passos.last! }

    static func revela(_ i: CIImage, _ r: Receita) -> CIImage {
        let e = i.extent, f = Filme.achar(r.filme).forca(r.forca), a = r.ajuste; var o = i
        if a.girar != 0 {                                              // gira e amplia o suficiente pra não sobrar canto vazio
            let g = a.girar * .pi / 180, p = Double(e.width / e.height), z = cos(g) + max(p, 1 / p) * abs(sin(g))
            o = o.clampedToExtent().transformed(by: CGAffineTransform(translationX: e.midX, y: e.midY).rotated(by: -g).scaledBy(x: z, y: z).translatedBy(x: -e.midX, y: -e.midY)).cropped(to: e)
        }
        let c = CIFilter.colorCube(); c.cubeDimension = 33; c.cubeData = tabela(f, a).withUnsafeBufferPointer { Data(buffer: $0) }; c.inputImage = o; o = c.outputImage ?? o
        let lado = max(e.width, e.height)
        if a.definicao > 0 { let u = CIFilter.unsharpMask(); u.inputImage = o.clampedToExtent(); u.radius = Float(lado * 0.022); u.intensity = Float(a.definicao / 100 * 0.42); o = u.outputImage?.cropped(to: e) ?? o }
        if a.nitidez > 0 { let u = CIFilter.unsharpMask(); u.inputImage = o.clampedToExtent(); u.radius = Float(max(0.9, lado / 4600)); u.intensity = Float(a.nitidez / 100 * 0.9); o = u.outputImage?.cropped(to: e) ?? o }
        let v = f.vinheta + a.vinheta / 100 * 0.5
        if v > 0.005 {
            let g = CIFilter.radialGradient(), l = Float(max(e.width, e.height)), k = 1 - v; g.center = CGPoint(x: e.midX, y: e.midY); g.radius0 = l * 0.24; g.radius1 = l * 0.7; g.color0 = .white; g.color1 = CIColor(red: k, green: k, blue: k)
            let m = CIFilter.multiplyCompositing(); m.inputImage = g.outputImage?.cropped(to: e); m.backgroundImage = o; o = m.outputImage?.cropped(to: e) ?? o
        }
        let n = f.grao + a.grao / 100 * 0.14
        if n > 0.003, let ruido = CIFilter.randomGenerator().outputImage {
            let k = n * 1.7, s = max(1, e.height / 900), m = CIFilter.colorMatrix(); m.inputImage = ruido.transformed(by: CGAffineTransform(scaleX: s, y: s)).cropped(to: e)
            let x = CIVector(x: k, y: 0, z: 0, w: 0); m.rVector = x; m.gVector = x; m.bVector = x; m.aVector = CIVector(x: 0, y: 0, z: 0, w: 0); m.biasVector = CIVector(x: 0.5 - k / 2, y: 0.5 - k / 2, z: 0.5 - k / 2, w: 1)
            let b = CIFilter.overlayBlendMode(); b.inputImage = m.outputImage; b.backgroundImage = o; o = b.outputImage?.cropped(to: e) ?? o
        }
        return o
    }

    private func desenha() {
        pedido += 1; let n = pedido, r = r, q = quando
        Foto.fila.async { [weak self] in
            guard let s = self, n == s.pedido, let c = Imagem.ctx.createCGImage(Foto.revela(s.media, r), from: s.media.extent) else { return }
            let i = Foto.emoldura(c, r, q); DispatchQueue.main.async { if n >= s.pedido { s.vista = UIImage(cgImage: i) } }
        }
    }
    var original: UIImage? { Imagem.ctx.createCGImage(media, from: media.extent).map { UIImage(cgImage: $0) } }

    static func emoldura(_ c: CGImage, _ r: Receita, _ quando: Date) -> CGImage {
        guard r.moldura != .sem || r.data else { return c }
        let w = CGFloat(c.width), h = CGFloat(c.height), m = min(w, h), M = r.moldura, bx = M == .sem ? 0 : (m * (M == .negativo ? 0.02 : 0.05)).rounded(), by = M == .sem ? 0 : (m * (M == .negativo ? 0.1 : 0.05)).rounded(), pe = M == .polaroid ? (m * 0.17).rounded() : by
        let t = CGSize(width: w + bx * 2, height: h + by + pe)
        guard let x = CGContext(data: nil, width: Int(t.width), height: Int(t.height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.displayP3)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return c }
        x.setFillColor(M == .preta || M == .negativo ? UIColor(white: 0.045, alpha: 1).cgColor : UIColor(red: 0.985, green: 0.98, blue: 0.96, alpha: 1).cgColor); x.fill(CGRect(origin: .zero, size: t)); x.draw(c, in: CGRect(x: bx, y: pe, width: w, height: h))
        if M == .negativo {
            x.setFillColor(UIColor(red: 0.945, green: 0.93, blue: 0.885, alpha: 1).cgColor); let n = (t.width / (by * 0.75)).rounded(), p = t.width / n
            for j in 0..<Int(n) { for y in [by * 0.28, by + h + by * 0.28] { x.addPath(CGPath(roundedRect: CGRect(x: CGFloat(j) * p + p * 0.26, y: y, width: p * 0.48, height: by * 0.44), cornerWidth: by * 0.09, cornerHeight: by * 0.09, transform: nil)) } }; x.fillPath()
        }
        if r.data {
            let f = DateFormatter(); f.dateFormat = "dd MM ''yy"; let s = (m * 0.036).rounded(); UIGraphicsPushContext(x); x.saveGState(); x.translateBy(x: 0, y: t.height); x.scaleBy(x: 1, y: -1); x.setShadow(offset: .zero, blur: s * 0.4, color: UIColor(red: 0.8, green: 0.23, blue: 0, alpha: 1).cgColor)
            let a = NSAttributedString(string: f.string(from: quando), attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: s, weight: .semibold), .foregroundColor: UIColor(red: 1, green: 0.6, blue: 0.24, alpha: 1)]), l = a.size()
            a.draw(at: CGPoint(x: bx + w - l.width - s * 1.2, y: by + h - l.height - s * 1.1)); x.restoreGState(); UIGraphicsPopContext()
        }
        return x.makeImage() ?? c
    }

    /// Guarda em Fotos, em HEIC, com os dados da câmera.
    func salva(inteira: Bool, _ fim: @escaping (Bool) -> Void) {
        let r = r
        Foto.fila.async { [self] in
            func acaba(_ ok: Bool) { DispatchQueue.main.async { fim(ok) } }
            var p: [String: Any] = [kCGImageDestinationLossyCompressionQuality as String: 0.92, kCGImagePropertyOrientation as String: 1]
            for k in [kCGImagePropertyExifDictionary, kCGImagePropertyGPSDictionary] as [CFString] { if let v = meta[k as String] { p[k as String] = v } }
            if var t = meta[kCGImagePropertyTIFFDictionary as String] as? [String: Any] { t[kCGImagePropertyTIFFOrientation as String] = 1; p[kCGImagePropertyTIFFDictionary as String] = t }
            func grava(_ x: CIImage) -> Data? { autoreleasepool { () -> Data? in
            guard let c = Imagem.ctx.createCGImage(Foto.revela(x, r), from: x.extent, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.displayP3)!) else { return nil }
            let i = Foto.emoldura(c, r, quando), d = NSMutableData()
            guard let g = CGImageDestinationCreateWithData(d, UTType.heic.identifier as CFString, 1, nil) ?? CGImageDestinationCreateWithData(d, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(g, i, p as CFDictionary); return CGImageDestinationFinalize(g) ? d as Data : nil
            } }
            guard let d = grava(cheia) else { return acaba(false) }
            let completa = inteira && recortada ? grava(toda) : nil
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { s in
                guard s == .authorized || s == .limited else { return acaba(false) }
                PHPhotoLibrary.shared().performChanges({
                    PHAssetCreationRequest.forAsset().addResource(with: .photo, data: d, options: nil)
                    if let c = completa { PHAssetCreationRequest.forAsset().addResource(with: .photo, data: c, options: nil) }      // o sensor inteiro, 48 MP, com a mesma edição
                }) { ok, _ in acaba(ok) }
            }
        }
    }
}
extension String { var primeiraMaiuscula: String { prefix(1).uppercased() + dropFirst() } }
