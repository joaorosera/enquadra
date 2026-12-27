import AVFoundation
import ImageIO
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
    private(set) var minimo = 1.0
    var zoomMin: Double { minimo }
    /// A câmera "dupla" procura em 0,5x e aproxima sem cortes, mas entrega foto menor. De 1x pra cima quem fotografa é a principal sozinha, em 48 MP.
    private var ampla: AVCaptureDevice?, principal: AVCaptureDevice?
    var temFlash: Bool { aparelho?.hasFlash ?? false }
    var flash = AVCaptureDevice.FlashMode.off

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
        let tipos: [AVCaptureDevice.DeviceType] = frente ? [.builtInTrueDepthCamera, .builtInWideAngleCamera] : [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]
        guard let ap = tipos.lazy.compactMap({ AVCaptureDevice.default($0, for: .video, position: frente ? .front : .back) }).first else { return false }
        ampla = ap; principal = frente ? nil : AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        let meio = !frente && ap.constituentDevices.contains { $0.deviceType == .builtInUltraWideCamera }
        minimo = meio ? 0.5 : 1
        return monta(ap, frente: frente, zoom: minimo)               // começa aberto: tem mais cena pra procurar
    }

    private func monta(_ ap: AVCaptureDevice, frente: Bool, zoom z: Double) -> Bool {
        guard let entrada = try? AVCaptureDeviceInput(device: ap) else { return false }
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
        for c in [saidaVideo.connection(with: .video), saidaFoto.connection(with: .video)].compactMap({ $0 }) {
            if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            if c.isVideoMirroringSupported { c.automaticallyAdjustsVideoMirroring = false; c.isVideoMirrored = frente }
        }
        maiorFoto(ap); sessao.commitConfiguration(); maiorFoto(ap)       // o formato pode mudar no commit: confere de novo
        um = ap.constituentDevices.contains { $0.deviceType == .builtInUltraWideCamera } ? CGFloat(truncating: ap.virtualDeviceSwitchOverVideoZoomFactors.first ?? 1) : 1
        aparelho = ap; self.frente = frente
        guard (try? ap.lockForConfiguration()) != nil else { return true }
        ap.videoZoomFactor = min(ap.maxAvailableVideoZoomFactor, max(ap.minAvailableVideoZoomFactor, um * CGFloat(z)))
        if ap.isFocusModeSupported(.continuousAutoFocus) { ap.focusMode = .continuousAutoFocus }
        if ap.isExposureModeSupported(.continuousAutoExposure) { ap.exposureMode = .continuousAutoExposure }
        ap.setExposureTargetBias(0); ap.unlockForConfiguration()
        saidaFoto.setPreparedPhotoSettingsArray([ajusteFoto()]) { _, _ in }  // deixa a memória dos 48 MP reservada: o disparo sai na hora
        return true
    }
    private func maiorFoto(_ ap: AVCaptureDevice) {
        if let d = ap.activeFormat.supportedMaxPhotoDimensions.max(by: { Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height) }), d.width != saidaFoto.maxPhotoDimensions.width { saidaFoto.maxPhotoDimensions = d }
    }
    private func ajusteFoto() -> AVCapturePhotoSettings {
        let s = saidaFoto.availablePhotoCodecTypes.contains(.hevc) ? AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc]) : AVCapturePhotoSettings(), d = saidaFoto.maxPhotoDimensions
        s.maxPhotoDimensions = d
        s.photoQualityPrioritization = d.width > 8000 ? .balanced : .quality        // com .quality o iOS às vezes troca os 48 MP por 12
        if saidaFoto.supportedFlashModes.contains(flash) { s.flashMode = flash }
        return s
    }

    /// Vai até o zoom de forma contínua e chama `fim` quando a lente assenta.
    func vai(_ z: Double, fim: (() -> Void)? = nil) {
        guard let ap = aparelho else { fim?(); return }
        let z = min(6, max(minimo, z)), quer = z >= 0.99 ? (principal ?? ap) : (ampla ?? ap)
        if quer.uniqueID == ap.uniqueID || frente { rampa(ap, z, fim); return }
        if z >= 0.99 { rampa(ap, z) { self.fila.async { _ = self.monta(quer, frente: false, zoom: z); DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { fim?() } } } }
        else { fila.async { _ = self.monta(quer, frente: false, zoom: 1); DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.rampa(quer, z, fim) } } }
    }
    private func rampa(_ ap: AVCaptureDevice, _ z: Double, _ fim: (() -> Void)?) {
        let alvo = min(max(CGFloat(z) * um, ap.minAvailableVideoZoomFactor), ap.maxAvailableVideoZoomFactor)
        guard (try? ap.lockForConfiguration()) != nil else { fim?(); return }
        ap.ramp(toVideoZoomFactor: alvo, withRate: 5); ap.unlockForConfiguration(); espera(ap, alvo, 40, fim)
    }
    private func espera(_ ap: AVCaptureDevice, _ alvo: CGFloat, _ n: Int, _ fim: (() -> Void)?) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [self] in
            if n == 0 || (!ap.isRampingVideoZoom && abs(ap.videoZoomFactor - alvo) < 0.03) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { fim?() } } else { espera(ap, alvo, n - 1, fim) }
        }
    }

    // MARK: manual

    struct Exposicao: Equatable { var tempo = 1.0 / 60, iso = 100.0, ev = 0.0, isoMin = 30.0, isoMax = 3000.0 }
    func exposicao() -> Exposicao? { guard let a = aparelho else { return nil }; return Exposicao(tempo: a.exposureDuration.seconds, iso: Double(a.iso), ev: Double(a.exposureTargetBias), isoMin: Double(a.activeFormat.minISO), isoMax: Double(min(a.activeFormat.maxISO, 6400))) }
    func ev(_ v: Double) { mexe { $0.setExposureTargetBias(min($0.maxExposureTargetBias, max($0.minExposureTargetBias, Float(v)))) } }
    func manual(tempo: Double, iso: Double) {
        mexe { a in
            guard a.isExposureModeSupported(.custom) else { return }; let f = a.activeFormat
            let t = min(f.maxExposureDuration.seconds, max(f.minExposureDuration.seconds, tempo))
            a.setExposureModeCustom(duration: CMTime(seconds: t, preferredTimescale: 1_000_000_000), iso: min(f.maxISO, max(f.minISO, Float(iso))))
        }
    }
    func automatica() { mexe { if $0.isExposureModeSupported(.continuousAutoExposure) { $0.exposureMode = .continuousAutoExposure }; $0.setExposureTargetBias(0) } }
    private func mexe(_ f: (AVCaptureDevice) -> Void) { guard let a = aparelho, (try? a.lockForConfiguration()) != nil else { return }; f(a); a.unlockForConfiguration() }

    /// Foco e exposição no ponto da tela (fração da prévia).
    func foca(_ x: Double, _ y: Double) {
        guard let ap = aparelho, let c = camada else { return }
        let p = c.captureDevicePointConverted(fromLayerPoint: CGPoint(x: x * c.bounds.width, y: y * c.bounds.height))
        guard (try? ap.lockForConfiguration()) != nil else { return }
        if ap.isFocusPointOfInterestSupported { ap.focusPointOfInterest = p; if ap.isFocusModeSupported(.continuousAutoFocus) { ap.focusMode = .continuousAutoFocus } }
        if ap.isExposurePointOfInterestSupported { ap.exposurePointOfInterest = p; if ap.isExposureModeSupported(.continuousAutoExposure) { ap.exposureMode = .continuousAutoExposure } }
        ap.unlockForConfiguration()
    }

    /// Fotografa. Com `inteira`, a principal volta pra 1x só no clique e entrega os 48 MP completos; quem recorta é o app.
    /// Devolve a foto e quanto dela estava na tela (1 = tudo).
    /// Se o iOS devolver 12 MP no lugar dos 48 pedidos, refaz uma vez sem a saída de vídeo, que é o que às vezes derruba a resolução.
    func tira(inteira: Bool, exposta: @escaping () -> Void, _ fim: @escaping (Data?, Double) -> Void) {
        fila.async { [self] in
            if semVideo == .ligado { tiraVideo() }
            guard sessao.isRunning, let ap = aparelho, saidaFoto.connection(with: .video)?.isActive == true else { DispatchQueue.main.async { exposta(); fim(nil, 1) }; return }
            let z = ap.videoZoomFactor, abre = inteira && !frente && um == 1 && z > 1.02
            if abre, (try? ap.lockForConfiguration()) != nil { ap.videoZoomFactor = 1; ap.unlockForConfiguration(); Thread.sleep(forTimeInterval: 0.12) }
            let s = ajusteFoto()
            let volta = { [weak self] in _ = self?.fila.async { if abre, let a = self?.aparelho, a === ap, (try? a.lockForConfiguration()) != nil { a.videoZoomFactor = z; a.unlockForConfiguration() } }; DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { exposta() } }
            let e = Entrega(volta) { [weak self] d in
                self?.fila.async {
                    guard let c = self else { return }
                    c.entregas[s.uniqueID] = nil; let pediu = s.maxPhotoDimensions.width > 8000, veio = d.map(Camera.pixels) ?? 0
                    if pediu, veio > 0, veio < 40_000_000, c.semVideo == .nunca { c.semVideo = .ligado; c.tira(inteira: inteira, exposta: {}, fim); return }
                    if c.semVideo == .ligado { c.poeVideo(); if veio < 40_000_000 { c.semVideo = .inutil } }   // não era isso (pouca luz, por exemplo): não insiste
                    DispatchQueue.main.async { fim(d, abre ? 1 / Double(z) : 1) }
                }
            }
            entregas[s.uniqueID] = e; saidaFoto.capturePhoto(with: s, delegate: e)
        }
    }
    private enum SemVideo { case nunca, ligado, inutil }
    private var semVideo = SemVideo.nunca
    private func tiraVideo() { sessao.beginConfiguration(); sessao.removeOutput(saidaVideo); sessao.commitConfiguration(); if let a = aparelho { maiorFoto(a) }; Thread.sleep(forTimeInterval: 0.2) }
    private func poeVideo() {
        guard !sessao.outputs.contains(saidaVideo) else { return }
        sessao.beginConfiguration(); if sessao.canAddOutput(saidaVideo) { sessao.addOutput(saidaVideo) }
        if let c = saidaVideo.connection(with: .video) { if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }; if c.isVideoMirroringSupported { c.automaticallyAdjustsVideoMirroring = false; c.isVideoMirrored = frente } }
        sessao.commitConfiguration(); if let a = aparelho { maiorFoto(a) }
    }
    private static func pixels(_ d: Data) -> Int {
        guard let f = CGImageSourceCreateWithData(d as CFData, nil), let p = CGImageSourceCopyPropertiesAtIndex(f, 0, nil) as? [CFString: Any] else { return 0 }
        return ((p[kCGImagePropertyPixelWidth] as? Int) ?? 0) * ((p[kCGImagePropertyPixelHeight] as? Int) ?? 0)
    }
    private final class Entrega: NSObject, AVCapturePhotoCaptureDelegate {
        let fim: (Data?) -> Void, exposta: () -> Void; init(_ e: @escaping () -> Void, _ f: @escaping (Data?) -> Void) { exposta = e; fim = f }
        func photoOutput(_ o: AVCapturePhotoOutput, didCapturePhotoFor r: AVCaptureResolvedPhotoSettings) { exposta() }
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
