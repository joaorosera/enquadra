import SwiftUI

@main struct EnquadraApp: App {
    @StateObject private var c = Cerebro()
    @Environment(\.scenePhase) private var cena
    var body: some Scene {
        WindowGroup {
            TelaCamera(c: c).preferredColorScheme(.dark).statusBarHidden(false).fontDesign(.rounded)
                .onAppear { c.comeca(); UIApplication.shared.isIdleTimerDisabled = true; Roteiro.roda(c) }
                .onChange(of: cena) { _, n in if n == .active { c.camera.retoma() } else if n == .background { c.paraConta(); c.camera.pausa() } }
        }
    }
}

/// Usado só nos testes do GitHub: percorre o app sozinho pra tirar as telas.
enum Roteiro {
    static func roda(_ c: Cerebro) {
        #if targetEnvironment(simulator)
        let a = ProcessInfo.processInfo.arguments
        func depois(_ s: Double, _ f: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: f) }
        if a.contains("-achar") { depois(3) { c.botao() }; espera(c, 200) }
        if a.contains("-manual") { depois(2) { c.alternaManual() } }
        if a.contains("-poses") { depois(2) { c.alternaPoses(); c.pose = 3 } }
        #endif
    }
    private static func espera(_ c: Cerebro, _ n: Int) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { if c.fase == .pronto { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { c.disparo() } } else if n > 0 { espera(c, n - 1) } } }
}
