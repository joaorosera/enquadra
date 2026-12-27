import CoreImage
import CoreVideo
import UIKit

enum Imagem {
    static let ctx = CIContext(options: [.workingColorSpace: CGColorSpace(name: CGColorSpace.displayP3)!, .cacheIntermediates: false])

    /// Encolhe a parte central do quadro (na proporção pedida) pra w x h, RGBA. Média de 3x3 pontos por célula.
    static func reduz(_ b: CVPixelBuffer, asp: Double, w: Int, h: Int) -> [UInt8] {
        CVPixelBufferLockBaseAddress(b, .readOnly); defer { CVPixelBufferUnlockBaseAddress(b, .readOnly) }
        var o = [UInt8](repeating: 255, count: w * h * 4)
        guard let base = CVPixelBufferGetBaseAddress(b)?.assumingMemoryBound(to: UInt8.self) else { return o }
        let bw = CVPixelBufferGetWidth(b), bh = CVPixelBufferGetHeight(b), linha = CVPixelBufferGetBytesPerRow(b)
        let cw = min(Double(bw), Double(bh) * asp), ch = cw / asp, ox = (Double(bw) - cw) / 2, oy = (Double(bh) - ch) / 2, sx = cw / Double(w), sy = ch / Double(h)
        for y in 0..<h { for x in 0..<w {
            var r = 0, g = 0, a = 0
            for j in 0..<3 { let py = min(bh - 1, max(0, Int(oy + (Double(y) + (Double(j) + 0.5) / 3) * sy))) * linha
                for i in 0..<3 { let p = base + py + min(bw - 1, max(0, Int(ox + (Double(x) + (Double(i) + 0.5) / 3) * sx))) * 4; a += Int(p[0]); g += Int(p[1]); r += Int(p[2]) } }
            let k = (y * w + x) * 4; o[k] = UInt8(r / 9); o[k + 1] = UInt8(g / 9); o[k + 2] = UInt8(a / 9)
        } }
        return o
    }
    static func cinza(_ d: [UInt8]) -> [Float] { (0..<(d.count / 4)).map { Float(d[$0 * 4]) * 0.299 + Float(d[$0 * 4 + 1]) * 0.587 + Float(d[$0 * 4 + 2]) * 0.114 } }

    static func recorte(_ e: CGRect, asp: Double) -> CGRect {
        let w = min(e.width, e.height * asp), h = w / asp
        return CGRect(x: e.midX - w / 2, y: e.midY - h / 2, width: w, height: h).integral.intersection(e)
    }
    static func cena(_ b: CVPixelBuffer, asp: Double) -> CGImage? { let c = CIImage(cvPixelBuffer: b); return ctx.createCGImage(c, from: recorte(c.extent, asp: asp)) }

    static func rgba(_ c: CGImage, w: Int, h: Int) -> [UInt8] {
        var o = [UInt8](repeating: 0, count: w * h * 4)
        o.withUnsafeMutableBytes { p in
            guard let x = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return }
            x.interpolationQuality = .high; x.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return o
    }
}
