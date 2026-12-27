import AVFoundation
import CoreImage
import CoreMotion
import UIKit

/// Câmera, lentes, foco e sensores. O zoom é o que a pessoa vê: 0,5 / 1 / 2.
class Camera: NSObject {
    let sessao = AVCaptureSession()
    let filaVideo = DispatchQueue(label: "enquadra.video", qos: .userInteractive)
    private let fila = DispatchQueue(label: "enquadra.sessao")
    private let saidaFoto = AVCapturePhotoOutput(), saidaVideo = AVCaptureVideoDataOutput()
    private var aparelho: AVCaptureDevice?, um: CGFloat = 1
    private var entregas: [Int64: Entrega] = [:]
    weak var camada: AVCaptureVideoPreviewLayer?
    var frente = false
    var aoQuadro: ((CVPixelBuffer) -> Void)?

    var zoom: Double { Double((aparelho?.videoZoomFactor ?? 1) / um) }
    var zoomMin: Double { Double((aparelho?.minAvailableVideoZoomFactor ?? 1) / um) }

    static func permissao() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video)
        default: return false
        }
    }

    func liga(frente: Bool, pronto: @escaping (Bool) -> Void) {
        fila.async { [self] in
            let ok = configura(frente: frente)
            if ok, !sessao.isRunning { sessao.startRunning() }
            DispatchQueue.main.async { pronto(ok) }
        }
    }
    func pausa() { fila.async { if self.sessao.isRunning { self.sessao.stopRunning() } } }
    func retoma() { fila.async { if !self.sessao.isRunning, self.aparelho != nil { self.sessao.startRunning() } } }

    private func configura(frente: Bool) -> Bool {
        // a câmera "dupla" junta 0,5x e 1x e troca de lente sozinha durante o zoom
        let tipos: [AVCaptureDevice.DeviceType] = frente ? [.builtInTrueDepthCamera, .builtInWideAngleCamera] : [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]
        guard let ap = tipos.lazy.compactMap({ AVCaptureDevice.default($0, for: .video, position: frente ? .front : .back) }).first, let entrada = try? AVCaptureDeviceInput(device: ap) else { return false }
        sessao.beginConfiguration()
        sessao.sessionPreset = .photo
        sessao.inputs.forEach(sessao.removeInput)
        guard sessao.canAddInput(entrada) else { sessao.commitConfiguration(); return false }
        sessao.addInput(entrada)
        if sessao.outputs.isEmpty {
            saidaVideo.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            saidaVideo.alwaysDiscardsLateVideoFrames = true
            saidaVideo.setSampleBufferDelegate(self, queue: filaVideo)
            if sessao.canAddOutput(saidaVideo) { sessao.addOutput(saidaVideo) }
            if sessao.canAddOutput(saidaFoto) { sessao.addOutput(saidaFoto) }
            saidaFoto.maxPhotoQualityPrioritization = .quality
        }
        um = frente || !ap.constituentDevices.contains { $0.deviceType == .builtInUltraWideCamera } ? 1 : CGFloat(truncating: ap.virtualDeviceSwitchOverVideoZoomFactors.first ?? 1)
        // o formato da câmera só vale depois do commit: tamanho da foto e zoom vêm daqui pra baixo
        for c in [saidaVideo.connection(with: .video), saidaFoto.connection(with: .video)].compactMap({ $0 }) {
            if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            if c.isVideoMirroringSupported { c.automaticallyAdjustsVideoMirroring = false; c.isVideoMirrored = frente }
        }
        sessao.commitConfiguration()
        aparelho = ap; self.frente = frente
        // até 24 MP: mais detalhe sem deixar a edição pesada
        if let d = ap.activeFormat.supportedMaxPhotoDimensions.filter({ $0.width <= 5800 }).max(by: { $0.width < $1.width }) { saidaFoto.maxPhotoDimensions = d }
        guard (try? ap.lockForConfiguration()) != nil else { return true }
        ap.videoZoomFactor = frente ? ap.minAvailableVideoZoomFactor : max(ap.minAvailableVideoZoomFactor, um * 0.5)      // começa aberto: tem mais cena pra procurar
        if ap.isFocusModeSupported(.continuousAutoFocus) { ap.focusMode = .continuousAutoFocus }
        if ap.isExposureModeSupported(.continuousAutoExposure) { ap.exposureMode = .continuousAutoExposure }
        ap.unlockForConfiguration()
        return true
    }

    /// Vai até o zoom de forma contínua e chama `fim` quando a lente assenta.
    func vai(_ z: Double, fim: (() -> Void)? = nil) {
        guard let ap = aparelho else { fim?(); return }
        let alvo = min(max(CGFloat(z) * um, ap.minAvailableVideoZoomFactor), min(ap.maxAvailableVideoZoomFactor, um * 6))
        guard (try? ap.lockForConfiguration()) != nil else { fim?(); return }
        ap.ramp(toVideoZoomFactor: alvo, withRate: 4); ap.unlockForConfiguration()
        espera(alvo, 40, fim)
    }
    private func espera(_ alvo: CGFloat, _ n: Int, _ fim: (() -> Void)?) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [self] in
            guard let ap = aparelho else { fim?(); return }
            if n == 0 || (!ap.isRampingVideoZoom && abs(ap.videoZoomFactor - alvo) < 0.03) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { fim?() } } else { espera(alvo, n - 1, fim) }
        }
    }

    /// Foco e exposição no ponto da tela (fração da prévia).
    func foca(_ x: Double, _ y: Double) {
        guard let ap = aparelho, let c = camada else { return }
        let p = c.captureDevicePointConverted(fromLayerPoint: CGPoint(x: x * c.bounds.width, y: y * c.bounds.height))
        guard (try? ap.lockForConfiguration()) != nil else { return }
        if ap.isFocusPointOfInterestSupported { ap.focusPointOfInterest = p; if ap.isFocusModeSupported(.continuousAutoFocus) { ap.focusMode = .continuousAutoFocus } }
        if ap.isExposurePointOfInterestSupported { ap.exposurePointOfInterest = p; if ap.isExposureModeSupported(.continuousAutoExposure) { ap.exposureMode = .continuousAutoExposure } }
        ap.unlockForConfiguration()
    }

    func tira(_ fim: @escaping (Data?) -> Void) {
        fila.async { [self] in
            guard sessao.isRunning, saidaFoto.connection(with: .video)?.isActive == true else { DispatchQueue.main.async { fim(nil) }; return }
            let s = saidaFoto.availablePhotoCodecTypes.contains(.hevc) ? AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc]) : AVCapturePhotoSettings()
            s.maxPhotoDimensions = saidaFoto.maxPhotoDimensions; s.photoQualityPrioritization = .quality
            let e = Entrega { [weak self] d in DispatchQueue.main.async { fim(d) }; self?.fila.async { self?.entregas[s.uniqueID] = nil } }
            entregas[s.uniqueID] = e; saidaFoto.capturePhoto(with: s, delegate: e)
        }
    }
    private final class Entrega: NSObject, AVCapturePhotoCaptureDelegate {
        let fim: (Data?) -> Void; init(_ f: @escaping (Data?) -> Void) { fim = f }
        func photoOutput(_ o: AVCapturePhotoOutput, didFinishProcessingPhoto p: AVCapturePhoto, error: Error?) { fim(error == nil ? p.fileDataRepresentation() : nil) }
    }
}

extension Camera: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ o: AVCaptureOutput, didOutput b: CMSampleBuffer, from c: AVCaptureConnection) { if let p = CMSampleBufferGetImageBuffer(b) { aoQuadro?(p) } }
}

/// Nível do celular e quanto ele girou desde a última leitura.
final class Sensores {
    private let mm = CMMotionManager(), fila = OperationQueue(), trava = NSLock()
    private var gx = 0.0, gy = 0.0, antes: TimeInterval?
    private(set) var roll: Double?, deitado = 0.0
    func liga() {
        guard mm.isDeviceMotionAvailable, !mm.isDeviceMotionActive else { return }
        fila.maxConcurrentOperationCount = 1; mm.deviceMotionUpdateInterval = 1 / 100
        mm.startDeviceMotionUpdates(to: fila) { [weak self] m, _ in
            guard let self, let m else { return }
            trava.lock(); defer { trava.unlock() }
            if let a = antes { let dt = m.timestamp - a; gx -= m.rotationRate.y * dt; gy += m.rotationRate.x * dt }
            antes = m.timestamp
            let g = m.gravity, plano = hypot(g.x, g.y); deitado = atan2(abs(g.z), plano) * 180 / .pi
            if plano < 0.3 { roll = nil } else { let r = atan(g.x / (abs(g.y) < 1e-4 ? 1e-4 : g.y)) * 180 / .pi; roll = roll.map { $0 + (r - $0) * 0.2 } ?? r }
        }
    }
    /// radianos: x > 0 virou pra direita, y > 0 virou pra cima
    func giro() -> (x: Double, y: Double) { trava.lock(); defer { gx = 0; gy = 0; trava.unlock() }; return (gx, gy) }
}
