#if targetEnvironment(simulator)
import CoreImage
import CoreVideo
import UIKit

/// No simulador não existe câmera: uma cena desenhada anda na frente da "lente" e segue o quadro sozinha.
final class CameraFalsa: Camera {
    private let cena = CIImage(image: UIImage(named: "cena.jpg") ?? UIImage())!, ctx = CIContext()
    private var yaw: CGFloat = 0, pitch: CGFloat = 0, z = 0.5, relogio: Timer?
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
        // gira como um celular de verdade: cada canto da tela é uma direção, projetada na cena
        let e = cena.extent, alto = (lado * 4 / 3).rounded(), meia = e.width * 0.4, f = CGFloat(z)
        func canto(_ u: CGFloat, _ v: CGFloat) -> CIVector {
            var x = u / f, y = v * 4 / 3 / f, k: CGFloat = 1
            (y, k) = (y * cos(pitch) + k * sin(pitch), k * cos(pitch) - y * sin(pitch))
            (x, k) = (x * cos(yaw) + k * sin(yaw), k * cos(yaw) - x * sin(yaw))
            return CIVector(x: e.midX + x / k * meia, y: e.height * 0.45 - y / k * meia)
        }
        let c = cena.clampedToExtent().applyingFilter("CIPerspectiveCorrection", parameters: ["inputTopLeft": canto(-0.5, -0.5), "inputTopRight": canto(0.5, -0.5), "inputBottomLeft": canto(-0.5, 0.5), "inputBottomRight": canto(0.5, 0.5)])
        let r = c.extent, p = c.transformed(by: CGAffineTransform(translationX: -r.minX, y: -r.minY)).transformed(by: CGAffineTransform(scaleX: lado / r.width, y: alto / r.height))
        return ctx.createCGImage(p, from: CGRect(x: 0, y: 0, width: lado, height: alto))!
    }
    private var ocupada = false                                       // igual à câmera de verdade: imagem atrasada é descartada, não empilhada
    private func quadro() {
        if ocupada { return }
        if let (dx, dy) = puxa?() { yaw += CGFloat(atan(dx / z)) * 0.1; pitch += CGFloat(atan(dy * 4 / 3 / z)) * 0.1 }
        let c = visivel(480); aoVer?(c); var b: CVPixelBuffer?
        CVPixelBufferCreate(nil, 480, 640, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &b)
        guard let b else { return }; ctx.render(CIImage(cgImage: c), to: b); ocupada = true; filaVideo.async { self.aoQuadro?(b); DispatchQueue.main.async { self.ocupada = false } }
    }
}
#endif
