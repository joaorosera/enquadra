import AVFoundation
import SwiftUI

/// Junta tudo: parado > busca > mira > zoom > pronto. Imagens chegam na fila de vídeo; a tela só muda na principal.
final class Cerebro: ObservableObject {
    enum Fase { case parado, busca, mira, zoom, pronto }
    enum Tom { case calmo, vivo, bom }

    @Published var fase = Fase.parado
    @Published var caixa = Quadro(0.3, 0.3, 0.7, 0.7)
    @Published var nome = ""
    @Published var frase = "Aponta pra cena e toca no botão verde"
    @Published var tom = Tom.calmo
    @Published var alinhado = false
    @Published var roll: Double?
    @Published var zoom = 1.0
    @Published var zoomMin = 1.0
    @Published var poses = false
    @Published var pose = 0
    @Published var corpos: [Corpo] = []
    @Published var conselho: Conselho?
    @Published var sozinho = false
    @Published var timer = 0
    @Published var conta: Int?
    @Published var tirando = false
    @Published var clarao = false
    @Published var asp = 0.75
    @Published var filme: String?
    @Published var ideias: [UIImage] = []
    @Published var ideia = 0
    @Published var flash = false
    @Published var manual = false
    @Published var expo = Camera.Exposicao()
    @Published var expoAuto = true
    @AppStorage("grade") var grade = true
    @AppStorage("nivel") var nivel = true
    @AppStorage("auto") var tiraSozinho = false
    @AppStorage("inteira") var guardaInteira = true
    @Published var ligada = false
    @Published var semPermissao = false
    @Published var frente = false
    @Published var foto: Foto?
    @Published var ultima: Foto?
    #if targetEnvironment(simulator)
    let camera: Camera = CameraFalsa()
    @Published var falsa: CGImage?
    #else
    let camera = Camera()
    #endif
    let sensores = Sensores()

    // só a fila de vídeo mexe daqui pra baixo
    private var rastro: Rastro?, querCena: ((CGImage?, [Float], [UInt8]) -> Void)?, ultimo = 0.0, estavel = 0, modo = Fase.parado, modoPoses = false, aspV = 0.75, marca = Quadro(0.16, 0.16, 0.84, 0.84), largada: (g: [Float], q: Quadro, zoom: Double)?
    // só a principal
    private var vez = 0, opcoes: [Olho.Foto] = [], qual = 0, atual: Olho.Foto?, candidata = "", desde = 0.0, firme = 0.0, folga = 0.0
    private let olhar = DispatchQueue(label: "enquadra.olho", qos: .userInitiated), voz = AVSpeechSynthesizer(); private var falado = "", falouEm = 0.0
    private let toque = UIImpactFeedbackGenerator(style: .medium), aviso = UINotificationFeedbackGenerator()

    private var agora: Double { CACurrentMediaTime() }

    func comeca() {
        Task { @MainActor in
            guard await Camera.permissao() else { semPermissao = true; return }
            semPermissao = false; sensores.liga()
            camera.aoQuadro = { [weak self] in self?.quadro($0) }
            #if targetEnvironment(simulator)
            let f = camera as! CameraFalsa
            f.aoVer = { [weak self] in self?.falsa = $0 }
            f.puxa = { [weak self] in guard let s = self, s.fase == .mira || s.fase == .pronto else { return nil }; return (s.caixa.cx - 0.5, s.caixa.cy - 0.5) }
            #endif
            abre()
        }
    }
    private func abre() { camera.liga(frente: frente) { [self] ok in ligada = ok; zoom = camera.zoom; zoomMin = camera.zoomMin; if !ok { diz("Não consegui abrir a câmera", .vivo) } } }

    private func diz(_ t: String, _ c: Tom) { if frase != t { frase = t }; if tom != c { tom = c } }
    private func muda(_ f: Fase) { fase = f; if f != .pronto { alinhado = false }; camera.filaVideo.async { self.modo = f; self.estavel = 0 }; if f == .parado, !poses { diz("Aponta pra cena e toca no botão verde", .calmo) } }

    // MARK: achar a foto

    func botao() { paraConta(); if poses { alternaPoses() }; switch fase { case .parado, .pronto: procura(); default: para() } }
    func para() { vez += 1; camera.filaVideo.async { self.rastro = nil }; muda(.parado) }

    private func procura() {
        vez += 1; let eu = vez; toque.prepare(); toque.impactOccurred(intensity: 0.6)
        muda(.busca); diz("Procurando a foto…", .vivo)
        let olha = { [self] in
            guard eu == vez else { return }
            let a = asp, meio = zoomMin < 0.9
            camera.filaVideo.async { self.querCena = { cg, g, _ in
                _ = self.sensores.giro(); self.rastro = self.novoRastro(g)      // já segue a cena enquanto procura: o celular não fica parado
                self.olhar.async {
                    let t0 = CACurrentMediaTime(), r = cg.map { Olho.procura($0, asp: a, min: meio ? 0.24 : 0.4, max: meio ? 0.5 : 0.62) } ?? []
                    DispatchQueue.main.asyncAfter(deadline: .now() + max(0, 0.7 - (CACurrentMediaTime() - t0))) {
                        guard eu == self.vez else { return }
                        guard let p = r.first else { self.para(); self.diz("Aqui não tem foto boa. Mostra mais do lugar ou chega perto de algo", .vivo); return }
                        self.opcoes = r; self.qual = 0; self.ideia = 0
                        self.ideias = r.count < 2 ? [] : r.compactMap { f in cg?.cropping(to: CGRect(x: f.quadro.x0 * Double(cg!.width), y: f.quadro.y0 * Double(cg!.height), width: f.quadro.w * Double(cg!.width), height: f.quadro.h * Double(cg!.height))).map { UIImage(cgImage: $0) } }
                        self.mira(p, novo: true)
                    }
                }
            } }
        }
        if camera.zoom > camera.zoomMin + 0.03 { camera.vai(camera.zoomMin) { self.zoom = self.camera.zoom; olha() } } else { olha() }
    }
    /// Toque na etiqueta: outra foto da mesma cena.
    func outra() { escolhe((qual + 1) % max(1, opcoes.count)) }
    func escolhe(_ i: Int) { guard fase == .mira, i < opcoes.count, opcoes.count > 1, i != qual else { return }; qual = i; ideia = i; toque.impactOccurred(intensity: 0.5); mira(opcoes[qual], novo: false) }

    private func mira(_ f: Olho.Foto, novo: Bool) {
        atual = f; nome = f.nome?.nome ?? "melhor ângulo"; prontoDesde = 0; jaTirou = false; if novo { caixa = f.quadro }
        camera.filaVideo.async { [self] in marca = f.quadro; rastro?.mira(marca); let q = rastro?.caixa(marca) ?? marca; DispatchQueue.main.async { self.caixa = q } }
        muda(.mira); diz(dica(f), .vivo); toque.impactOccurred()
    }
    /// Distância focal em larguras de tela, pela lente em uso.
    private var focal: Double { 26 * camera.zoom / (25.96 * min(1, aspV / 0.75)) }
    private func novoRastro(_ g: [Float]) -> Rastro { Rastro(g, Rastro.largura, g.count / Rastro.largura, foco: focal * Double(Rastro.largura)) }

    private func dica(_ f: Olho.Foto) -> String {
        if let n = f.nome {
            if f.cortado > 0.18 { return "Afasta um passo, \(n.artigo) \(n.nome) não coube inteir\(n.artigo)" }
            if n.modo == .construcao { return "Segue as linhas d\(n.artigo) \(n.nome) e fecha o quadro" }
            let o = "\(n.artigo) \(n.nome)", x = (f.foco.cx - f.quadro.x0) / f.quadro.w
            if f.media < 45 { return "Luz baixa: chega n\(o) e firma a mão" }
            return x < 0.42 ? "Deixa \(o) à esquerda e ignora o resto" : x > 0.58 ? "Deixa \(o) à direita e ignora o resto" : "Centraliza \(o) e ignora o resto"
        }
        return f.media < 45 ? "Luz baixa: firma a mão" : f.detalhe > 0.75 ? "Isola os detalhes e ignora o resto" : "Fecha nesse canto e limpa a cena"
    }

    private func aproxima() {
        guard let f = atual else { return }; let eu = vez, alvo = min(3, max(frente ? 0.1 : 1, camera.zoom / caixa.w)) /* de 1x pra cima é a câmera principal, a de 48 MP */; muda(.zoom); toque.impactOccurred(intensity: 0.8)
        camera.vai(alvo) { [self] in
            guard eu == vez else { return }; zoom = camera.zoom
            let q = f.quadro; camera.filaVideo.async { self.recomeca = true }
            camera.foca(min(0.95, max(0.05, (f.foco.cx - q.x0) / q.w)), min(0.95, max(0.05, (f.foco.cy - q.y0) / q.h)))
            muda(.pronto); diz("Quase, firma a mão", .vivo)
        }
    }
    private var recomeca = false, prontoDesde = 0.0, jaTirou = false

    // MARK: cada imagem da câmera (fila de vídeo)

    private func quadro(_ b: CVPixelBuffer) {
        let a = aspV, W = Rastro.largura, H = Int((Double(W) / a).rounded()), t = CACurrentMediaTime()
        if let q = querCena { querCena = nil; let d = Imagem.reduz(b, asp: a, w: W, h: H); q(Imagem.cena(b, asp: a), Imagem.cinza(d), d); return }
        if modoPoses { guard t - ultimo > 0.07 else { return }; ultimo = t; olhaPose(b, a); return }
        guard modo == .busca || modo == .mira || modo == .pronto, var r = rastro else { if t - ultimo > 0.1 { ultimo = t; let v = sensores.roll; DispatchQueue.main.async { self.roll = v } }; return }
        guard t - ultimo > 0.03 else { return }; ultimo = t
        let g = Imagem.cinza(Imagem.reduz(b, asp: a, w: W, h: H)), v = sensores.giro()
        let pronto = modo == .pronto, frente = camera.frente
        if pronto, recomeca {
            // a mão anda durante o zoom: confere onde caiu e guia pro enquadramento que foi escolhido, não pro centro de agora
            recomeca = false; var cx = 0.5, cy = 0.5
            if let l = largada, l.g.count == g.count, let s = Rastro.salto(l.g, g, W, H, camera.zoom / l.zoom) { let k = camera.zoom / l.zoom; cx = limita(0.5 + (l.q.cx - 0.5 - s.x) * k, 0.1, 0.9); cy = limita(0.5 + (l.q.cy - 0.5 - s.y) * k, 0.1, 0.9) }
            marca = Quadro(cx - 0.34, cy - 0.34, cx + 0.34, cy + 0.34); r = novoRastro(g); r.mira(marca); rastro = r
        } else {
            let fx = tan(limita(v.x, -0.6, 0.6)) * focal, fy = tan(limita(v.y, -0.6, 0.6)) * focal * a                      // graus viram fração do quadro pela lente em uso
            r.passo(g, anda: frente ? nil : (-fx, fy))
        }
        if modo == .busca { return }
        let p = r.caixa(marca)
        let certo = abs(p.cx - 0.5) < 0.05 && abs(p.cy - 0.5) < 0.05 && r.perdido < 3; estavel = certo ? estavel + 1 : 0
        let chegou = estavel > 3, sumido = r.perdido, nivel = sensores.roll, q = p
        if chegou, !pronto { largada = (g, p, camera.zoom) }
        DispatchQueue.main.async { pronto ? self.confere(q, sumido, nivel) : self.segue(q, chegou, sumido, nivel) }
    }
    private func segue(_ q: Quadro, _ chegou: Bool, _ sumido: Int, _ nivel: Double?) {
        guard fase == .mira, let f = atual else { return }; roll = nivel; let k = 0.55
        caixa = Quadro(caixa.x0 + (q.x0 - caixa.x0) * k, caixa.y0 + (q.y0 - caixa.y0) * k, caixa.x1 + (q.x1 - caixa.x1) * k, caixa.y1 + (q.y1 - caixa.y1) * k)
        if sumido > 150 { para(); diz("Perdi o ponto. Toca no botão de novo", .vivo); return }
        let perto = hypot(q.cx - 0.5, q.cy - 0.5) < 0.07; if perto != alinhado { alinhado = perto; if perto { toque.impactOccurred(intensity: 0.7) } }
        let ex = q.cx - 0.5, ey = q.cy - 0.5, fora = max(abs(ex), abs(ey)) > 0.55
        if sumido > 15 { diz("Mais devagar, volta pro ponto", .vivo) } else if fora { diz(abs(ex) > abs(ey) ? "Vira pra \(ex > 0 ? "direita" : "esquerda")" : "Inclina pra \(ey > 0 ? "baixo" : "cima")", .vivo) } else { diz(dica(f), .vivo) }
        if chegou { aproxima() }
    }
    private func confere(_ q: Quadro, _ sumido: Int, _ nivel: Double?) {
        guard fase == .pronto else { return }; roll = nivel; caixa = q
        let ex = q.cx - 0.5, ey = q.cy - 0.5, longe = hypot(ex, ey) > 0.09, torto = nivel.map { abs($0) > 2.5 && abs($0) < 30 } ?? false, cego = sumido > 90, ok = !longe && !torto && !cego   // sem textura pra conferir: não promete que tá certo
        if ok, !alinhado { aviso.notificationOccurred(.success) }
        if ok != alinhado { alinhado = ok }
        if sumido > 150 { para(); diz("Perdi o ponto. Toca no botão de novo", .vivo); return }
        if !ok { prontoDesde = 0 } else if prontoDesde == 0 { prontoDesde = agora }
        if tiraSozinho, ok, !jaTirou, conta == nil, agora - prontoDesde > 1 { jaTirou = true; tira() }
        if longe { diz(abs(ex) > abs(ey) ? "Volta um pouco pra \(ex > 0 ? "direita" : "esquerda")" : "Volta um pouco pra \(ey > 0 ? "baixo" : "cima")", .vivo) } else { diz(torto ? "Endireita o celular e tira" : cego ? "Perdi a referência, confere na tela e tira" : "Pronto, pode tirar", torto || cego ? .vivo : .bom) }
    }

    // MARK: poses

    func alternaPoses() {
        para(); poses.toggle(); sozinho = false; corpos = []; conselho = nil; let p = poses; camera.filaVideo.async { self.modoPoses = p }
        if p { diz("Escolhe a pose e aponta pra pessoa", .vivo); if camera.zoom < 0.97 { mudaZoom(1) } } else { muda(.parado) }
    }
    private func olhaPose(_ b: CVPixelBuffer, _ a: Double) {
        let cs = Olho.corpos(b, asp: a), w = 60, h = Int(60 / a), g = Imagem.cinza(Imagem.reduz(b, asp: a, w: w, h: h)); var luz = Luz(media: Double(g.reduce(0, +)) / Double(g.count), estouro: 0, rosto: nil)
        if let c = cs.first, c.ve(.cabeca) {
            let r = max(0.02, abs(c[.ombroA].x - c[.ombroB].x) * 0.22), cx = c[.cabeca].x, cy = c[.cabeca].y; var s: Float = 0, n: Float = 0
            for y in max(0, Int((cy - r * a) * Double(h)))...max(0, min(h - 1, Int((cy + r * a) * Double(h)))) where y < h { for x in max(0, Int((cx - r) * Double(w)))...max(0, min(w - 1, Int((cx + r) * Double(w)))) where x < w { s += g[y * w + x]; n += 1 } }
            if n > 0 { luz.rosto = Double(s / n) }
        }
        let l = luz, nivel = sensores.roll; DispatchQueue.main.async { self.confereP(cs, l, nivel) }
    }
    private func confereP(_ cs: [Corpo], _ l: Luz, _ nivel: Double?) {
        guard poses else { return }; corpos = cs; roll = nivel; let p = Pose.todas[pose]
        let c = aconselha(cs, pose: p, alvo: alvo(p, asp: asp), asp: asp, luz: l, roll: nivel, falaComPessoa: frente || sozinho, ultra: camera.zoom < 0.8), t = agora
        if c.id != candidata { candidata = c.id; desde = t }
        guard t - desde > 0.4 else { return }                          // evita dica piscando
        conselho = c; diz(c.texto, c.pronto ? .bom : .vivo); if conta == nil { fala(c.texto) }
        if !c.pronto { firme = 0; alinhado = false; return }
        if firme == 0 { firme = t; alinhado = true; toque.impactOccurred() }
        if sozinho, conta == nil, t > folga, t - firme > 0.9 { Task { @MainActor in await contagem(3) } }
    }
    func alternaSozinho() { sozinho.toggle(); if sozinho { folga = agora + 3; fala("Apoia o celular e entra no quadro", ja: true) } else { paraConta(); voz.stopSpeaking(at: .immediate) } }
    private func fala(_ t: String, ja: Bool = false) {
        guard sozinho else { return }; let n = agora; if !ja, voz.isSpeaking || n - falouEm < (t == falado ? 7 : 2.6) { return }
        if ja { voz.stopSpeaking(at: .immediate) }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .duckOthers)                                                       // fala mesmo no silencioso
        let u = AVSpeechUtterance(string: t); u.voice = AVSpeechSynthesisVoice(language: "pt-BR"); voz.speak(u); falado = t; falouEm = n
    }

    // MARK: controles e foto

    func mudaZoom(_ z: Double) { if fase != .parado { para() }; camera.vai(z) { self.zoom = self.camera.zoom } ; zoom = z; toque.impactOccurred(intensity: 0.4) }
static let proporcoes: [(String, Double)] = [("3:4", 0.75), ("4:5", 0.8), ("1:1", 1), ("9:16", 9.0 / 16), ("4:3", 4.0 / 3), ("16:9", 16.0 / 9)]
    var proporcao: String { Self.proporcoes.first { abs($0.1 - asp) < 0.01 }?.0 ?? "3:4" }
    func usa(proporcao a: Double) { asp = a; camera.filaVideo.async { self.aspV = a }; if !poses { para() } }

    func alternaManual() { manual.toggle(); if manual { le() } else { expoAuto = true; camera.automatica() } }
    private func le() { guard manual else { return }; if let e = camera.exposicao(), expoAuto { if e != expo { expo = e } }; DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self.le() } }
    func poeEV(_ v: Double) { expo.ev = v; camera.ev(v) }
    func poe(iso: Double? = nil, tempo: Double? = nil) { expoAuto = false; if let i = iso { expo.iso = i }; if let t = tempo { expo.tempo = t }; camera.manual(tempo: expo.tempo, iso: expo.iso) }
    func expoAutomatica() { expoAuto = true; camera.automatica() }
    func vira() { frente.toggle(); if !poses { para() }; abre() }
    func toca(_ x: Double, _ y: Double) { camera.foca(x, y); toque.impactOccurred(intensity: 0.4) }
    func mudaTimer() { timer = timer == 0 ? 3 : timer == 3 ? 10 : 0; paraConta() }
    private var contando = 0
    func paraConta() { contando += 1; conta = nil }
    @MainActor private func contagem(_ n: Int) async {
        contando += 1; let eu = contando
        for k in stride(from: n, to: 0, by: -1) { conta = k; if k <= 3 { fala("\(k)", ja: true) }; toque.impactOccurred(intensity: 0.5); try? await Task.sleep(nanoseconds: 950_000_000); guard eu == contando else { return }; if sozinho, corpos.isEmpty { paraConta(); folga = agora + 1.5; return } }
        conta = nil; tira(); folga = agora + 6
    }
    func disparo() { if conta != nil { paraConta() } else if timer > 0 { Task { @MainActor in await contagem(timer) } } else { tira() } }
    private func tira() {
        guard ligada, !tirando else { return }; tirando = true; clarao = true; toque.impactOccurred(); DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.clarao = false }
        let a = asp, m: Modo = poses ? .pessoa : atual?.nome?.modo ?? .ambiente, nivel = sensores.deitado > 60 ? nil : sensores.roll, f = filme, continua = sozinho
        camera.flash = flash ? .on : .off
        camera.tira(inteira: guardaInteira, exposta: { self.clarao = false }) { d, parte in
            guard let d else { self.tirando = false; self.diz("A foto falhou, tenta de novo", .vivo); return }
            self.olhar.async { let x = Foto(dados: d, asp: a, modo: m, roll: nivel, filme: f, parte: parte); DispatchQueue.main.async { self.tirando = false; guard let x else { return }; self.ultima = x; if continua { self.fala("Foto tirada", ja: true); x.salva(inteira: self.guardaInteira) { _ in } } else { self.foto = x } } }
        }
    }
    func importa(_ d: Data) { olhar.async { let x = Foto(dados: d, asp: nil, modo: .ambiente, roll: nil, filme: nil); DispatchQueue.main.async { if let x { self.ultima = x; self.foto = x } } } }
    func fechou() { foto = nil; if !poses { para() } }
}
