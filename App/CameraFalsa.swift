#if targetEnvironment(simulator)
import CoreImage
import CoreVideo
import UIKit

/// No simulador não existe câmera: uma cena desenhada anda na frente da "lente" e segue o quadro sozinha.
final class CameraFalsa: Camera {
    private let cena = CIImage(image: UIImage(named: "cena.jpg") ?? UIImage())!, ctx = CIContext()
    private var centro = CGPoint(x: 0.5, y: 0.55), z = 0.5, relogio: Timer?
    var aoVer: ((CGImage) -> Void)?, puxa: (() -> (Double, Double)?)?
    override var zoom: Double { z }
    override var zoomMin: Double { 0.5 }
    override func liga(frente: Bool, pronto: @escaping (Bool) -> Void) {
        self.frente = frente; relogio?.invalidate()
        relogio = Timer.scheduledTimer(withTimeInterval: 1 / 15, repeats: true) { [weak self] _ in self?.quadro() }
        DispatchQueue.main.async { pronto(true) }
    }
    override func pausa() {}
    override func retoma() {}
    override func foca(_ x: Double, _ y: Double) {}
    override func vai(_ f: Double, fim: (() -> Void)?) { z = min(6, max(0.5, f)); DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { fim?() } }
    override func tira(inteira: Bool, exposta: @escaping () -> Void, _ fim: @escaping (Data?, Double) -> Void) {
        let c = visivel(1200); exposta(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { fim(UIImage(cgImage: c).jpegData(compressionQuality: 0.95), 1) }
    }
    private func visivel(_ lado: CGFloat) -> CGImage {
        let e = cena.extent, w = e.width * 0.8 * 0.5 / z, h = w * 4 / 3, x = min(e.width - w, max(0, centro.x * e.width - w / 2)), y = min(e.height - h, max(0, (1 - centro.y) * e.height - h / 2))
        let c = cena.cropped(to: CGRect(x: x, y: y, width: w, height: h)).transformed(by: CGAffineTransform(translationX: -x, y: -y)).transformed(by: CGAffineTransform(scaleX: lado / w, y: lado / w))
        return ctx.createCGImage(c, from: CGRect(x: 0, y: 0, width: lado, height: (lado * 4 / 3).rounded()))!
    }
    private func quadro() {
        if let (dx, dy) = puxa?() { let k = 0.8 * 0.5 / z * 0.07; centro.x += dx * k; centro.y += dy * k * 1.0 }
        let c = visivel(480); aoVer?(c); var b: CVPixelBuffer?
        CVPixelBufferCreate(nil, 480, 640, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &b)
        guard let b else { return }; ctx.render(CIImage(cgImage: c), to: b); filaVideo.async { self.aoQuadro?(b) }
    }
}
#endif
