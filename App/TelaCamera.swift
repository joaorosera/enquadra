import PhotosUI
import SwiftUI

struct TelaCamera: View {
    @ObservedObject var c: Cerebro
    @State private var escolhida: PhotosPickerItem?
    @State private var focoEm: CGPoint?
    @State private var opcoes = false
    @State private var qualManual = "Luz"

    var body: some View {
        ZStack {
            Color.fundo.ignoresSafeArea()
            if c.semPermissao { semCamera } else {
                VStack(spacing: 0) {
                    topo
                    GeometryReader { g in let w = min(g.size.width, g.size.height * c.asp); quadro(CGSize(width: w, height: w / c.asp)).frame(maxWidth: .infinity, maxHeight: .infinity) }
                    Text(c.frase).font(.system(size: 16, weight: c.tom == .bom ? .semibold : .regular)).foregroundStyle(c.tom == .bom ? Color.marca : c.tom == .vivo ? .tinta : .fraca).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85).frame(height: 44).padding(.horizontal, 16)
                    if c.manual { painelManual }
                    if c.poses { fitaPoses }
                    base
                }
            }
        }
        .fullScreenCover(item: $c.foto) { TelaEditor(f: $0) { c.fechou() } }
        .onChange(of: escolhida) { _, i in guard let i else { return }; escolhida = nil; Task { if let d = try? await i.loadTransferable(type: Data.self) { await MainActor.run { c.importa(d) } } } }
    }

    private var semCamera: some View {
        VStack(spacing: 14) {
            Text("O Enquadra precisa da câmera").font(.title2.bold()).multilineTextAlignment(.center); Text("Libera em Ajustes pra ele achar as fotos.").foregroundStyle(Color.fraca)
            Button("Abrir Ajustes") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }.font(.headline).foregroundStyle(Color.fundo).padding(.horizontal, 26).frame(height: 52).background(Color.marca, in: Capsule()).padding(.top, 8)
        }.padding(24)
    }

    private var topo: some View {
        HStack(spacing: 0) {
            Menu {
                Section("Em pé") { ForEach(Cerebro.proporcoes.prefix(4), id: \.0) { p in razao(p) } }
                Section("Deitada") { ForEach(Cerebro.proporcoes.suffix(2), id: \.0) { p in razao(p) } }
            } label: { Text(c.proporcao).frame(minWidth: 52, minHeight: 44) }.accessibilityLabel("Proporção")
            Spacer()
            Menu { Picker("Filme", selection: $c.filme) { Text("Automático").tag(String?.none); ForEach(Filme.todos) { Text($0.nome).tag(String?.some($0.id)) } } } label: { Text("Filme: " + (c.filme.map { Filme.achar($0).nome } ?? "auto")).frame(minHeight: 44) }
            Spacer()
            Button { c.flash.toggle() } label: { Image(systemName: c.flash ? "bolt.fill" : "bolt.slash").foregroundStyle(c.flash ? Color.marca : .tinta).frame(width: 44, height: 44) }.accessibilityLabel(c.flash ? "Flash ligado" : "Flash desligado")
            Button { withAnimation(.snappy) { c.alternaManual() } } label: { Image(systemName: "camera.aperture").foregroundStyle(c.manual ? Color.marca : .tinta).frame(width: 44, height: 44) }.accessibilityLabel("Controles manuais")
            Button { opcoes = true } label: { Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44) }.accessibilityLabel("Opções")
        }.font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.tinta).padding(.horizontal, 8)
            .sheet(isPresented: $opcoes) { Opcoes(c: c).presentationDetents([.height(430)]).presentationDragIndicator(.visible) }
    }
    private func razao(_ p: (String, Double)) -> some View { Button { c.usa(proporcao: p.1) } label: { if p.0 == c.proporcao { Label(p.0, systemImage: "checkmark") } else { Text(p.0) } } }

    private var valorISO: Binding<Double> { Binding(get: { log2(max(c.expo.iso, c.expo.isoMin)) }, set: { c.poe(iso: pow(2, $0)) }) }
    private var valorTempo: Binding<Double> { Binding(get: { max(-13, min(-1, log2(max(c.expo.tempo, 0.0001)))) }, set: { c.poe(tempo: pow(2, $0)) }) }
    private func valorManual(_ k: String) -> String {
        let e = c.expo
        if k == "ISO" { return "\(Int(e.iso))" }
        if k == "Luz" { return String(format: "%+.1f", e.ev).replacingOccurrences(of: ".", with: ",") }
        if e.tempo >= 0.3 { return String(format: "%.1fs", e.tempo).replacingOccurrences(of: ".", with: ",") }
        let d: Double = 1 / max(e.tempo, 0.00001); return "1/\(Int(d.rounded()))"
    }
    /// Luz, ISO e tempo na mão. Tocar em Auto devolve tudo pro iPhone.
    private var painelManual: some View {
        let e = c.expo
        return VStack(spacing: 2) {
            HStack(spacing: 6) {
                Button { c.expoAutomatica() } label: { Text("Auto").foregroundStyle(c.expoAuto ? Color.fundo : .tinta).padding(.horizontal, 14).frame(height: 34).background(c.expoAuto ? Color.marca : .painel, in: Capsule()) }
                ForEach(["Luz", "ISO", "Tempo"], id: \.self) { k in
                    let v = valorManual(k)
                    Button { qualManual = k } label: { HStack(spacing: 5) { Text(k).foregroundStyle(Color.fraca); Text(v).monospacedDigit() }.foregroundStyle(qualManual == k ? Color.marca : .tinta).frame(maxWidth: .infinity, minHeight: 34).background(Color.painel, in: Capsule()) }
                }
            }.font(.system(size: 13, weight: .semibold))
            switch qualManual {
            case "ISO": Slider(value: valorISO, in: log2(e.isoMin)...log2(max(e.isoMax, e.isoMin + 1)))
            case "Tempo": Slider(value: valorTempo, in: -13.0 ... -1.0)
            default: Slider(value: Binding(get: { e.ev }, set: { c.poeEV($0) }), in: -3...3)
            }
        }.tint(.marca).padding(.horizontal, 12).padding(.top, 8)
    }

    private func quadro(_ t: CGSize) -> some View {
        ZStack {
            imagem.frame(width: t.width, height: t.height).clipped()
                .gesture(SpatialTapGesture().onEnded { p in c.toca(p.location.x / t.width, p.location.y / t.height); focoEm = p.location; let q = p.location; DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { if focoEm == q { withAnimation { focoEm = nil } } } })
            if c.grade { Grade().stroke(.white.opacity(0.28), lineWidth: 0.6).allowsHitTesting(false) }
            if c.poses { camadaPose(t) }
            guia(t).allowsHitTesting(false)
            if c.nivel, let r = c.roll, abs(r) < 30, c.fase != .busca { Nivel(roll: r).allowsHitTesting(false) }
            if let f = focoEm { RoundedRectangle(cornerRadius: 8).stroke(Color.marca, lineWidth: 1.5).frame(width: 70, height: 70).position(f).allowsHitTesting(false).transition(.opacity) }
            etiqueta(t)
            if c.fase == .mira { fitaIdeias(t) }
            if c.fase == .parado || c.fase == .pronto { VStack { Spacer(); lentes.padding(.bottom, 10) } }
            if let n = c.conta { Text("\(n)").font(.system(size: 130, weight: .bold)).shadow(radius: 12).contentTransition(.numericText()) }
            if c.clarao { Color.black }
        }.frame(width: t.width, height: t.height).clipped()
    }
    @ViewBuilder private var imagem: some View {
        #if targetEnvironment(simulator)
        if let i = c.falsa { Image(decorative: i, scale: 1).resizable().aspectRatio(contentMode: .fill) } else { Color.black }
        #else
        Previa(camera: c.camera)
        #endif
    }

    private func guia(_ t: CGSize) -> some View {
        TimelineView(.animation(paused: c.fase == .parado || c.fase == .pronto)) { tl in
            let s = tl.date.timeIntervalSinceReferenceDate
            Canvas { x, _ in
                func r(_ q: Quadro) -> CGRect { CGRect(x: q.x0 * t.width, y: q.y0 * t.height, width: q.w * t.width, height: q.h * t.height) }
                let m = CGPoint(x: t.width / 2, y: t.height / 2), mira = Path(ellipseIn: CGRect(x: m.x - 12, y: m.y - 12, width: 24, height: 24))
                switch c.fase {
                case .busca:
                    let l = 0.3 + 0.07 * sin(s * 2.3), cx = 0.5 + 0.27 * sin(s * 1.7), cy = 0.45 + 0.2 * sin(s * 2.6 + 1)
                    x.stroke(Cantos().path(in: r(Quadro(cx - l / 2, cy - l / 2, cx + l / 2, cy + l / 2))), with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                case .mira:
                    let b = r(c.caixa); var fora = Path(CGRect(origin: .zero, size: t)); fora.addRoundedRect(in: b, cornerSize: CGSize(width: 10, height: 10)); x.fill(fora, with: .color(.black.opacity(0.36)), style: FillStyle(eoFill: true))
                    x.stroke(Cantos().path(in: b), with: .color(.marca), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    let d = hypot(b.midX - m.x, b.midY - m.y), n = Int(d / 11)
                    if n > 3 { for k in 2..<n { let f = (Double(k) + (s * 3.5).truncatingRemainder(dividingBy: 1)) / Double(n); if f < 1 { x.fill(Path(ellipseIn: CGRect(x: m.x + (b.midX - m.x) * f - 1.9, y: m.y + (b.midY - m.y) * f - 1.9, width: 3.8, height: 3.8)), with: .color(.marca)) } } }
                    x.fill(Path(ellipseIn: CGRect(x: b.midX - 4.5, y: b.midY - 4.5, width: 9, height: 9)), with: .color(.marca)); x.stroke(mira, with: .color(c.alinhado ? .marca : .white), lineWidth: 2.5)
                case .pronto:
                    x.stroke(mira, with: .color(c.alinhado ? .marca : .white), lineWidth: 2.5); x.fill(Path(ellipseIn: CGRect(x: c.caixa.cx * t.width - 4.5, y: c.caixa.cy * t.height - 4.5, width: 9, height: 9)), with: .color(.marca))
                    if c.alinhado { x.stroke(Cantos(braco: 28, raio: 12).path(in: CGRect(origin: .zero, size: t).insetBy(dx: 6, dy: 6)), with: .color(.marca), style: StrokeStyle(lineWidth: 4, lineCap: .round)) }
                default: break
                }
            }
        }
    }

    @ViewBuilder private func etiqueta(_ t: CGSize) -> some View {
        if c.fase == .mira || c.fase == .pronto {
            let ex = c.caixa.cx - 0.5, ey = c.caixa.cy - 0.5, mira = c.fase == .mira, baixo = c.caixa.y1 * t.height + 30
            let seta = c.alinhado ? "checkmark" : abs(ex) * c.asp > abs(ey) ? (ex > 0 ? "arrow.right" : "arrow.left") : (ey > 0 ? "arrow.down" : "arrow.up")
            Button { c.outra() } label: {
                HStack(spacing: 8) { Text(c.nome).foregroundStyle(Color.tinta); if mira { Image(systemName: seta).foregroundStyle(Color.marca) } else { Text(c.alinhado ? "pronto" : "ajusta").foregroundStyle(Color.marca) } }
                    .font(.system(size: 15, weight: .semibold)).padding(.horizontal, 14).frame(height: 36).background(.black.opacity(0.72), in: Capsule()).padding(4)
            }.accessibilityHint("Mostra outra foto da mesma cena")
                .position(x: mira ? min(t.width - 80, max(80, c.caixa.cx * t.width)) : t.width / 2, y: mira ? min(t.height - 84, max(26, baixo > t.height - 84 ? c.caixa.y0 * t.height - 28 : baixo)) : 32)
        }
    }

    /// Até 3 fotos diferentes da mesma cena, pra escolher.
    private func fitaIdeias(_ t: CGSize) -> some View {
        VStack(spacing: 8) {
            ForEach(Array(c.ideias.enumerated()), id: \.offset) { i, u in
                Button { c.escolhe(i) } label: { Image(uiImage: u).resizable().aspectRatio(contentMode: .fill).frame(width: 50, height: min(80, 50 / c.asp)).clipShape(RoundedRectangle(cornerRadius: 9)).overlay(RoundedRectangle(cornerRadius: 9).stroke(i == c.ideia ? Color.marca : .white.opacity(0.55), lineWidth: i == c.ideia ? 3 : 1.5)) }.accessibilityLabel("Ideia \(i + 1)")
            }
        }.padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
    }

    private var lentes: some View {
        let z = c.zoom, meio = c.zoomMin < 0.9, ops = (meio ? [0.5] : []) + [1.0, 2.0], at = ops.last { z >= $0 - 0.03 } ?? ops[0]
        return HStack(spacing: 5) {
            ForEach(ops, id: \.self) { o in
                Button { c.mudaZoom(o) } label: { Text((o == at && abs(z - o) > 0.06 ? String(format: "%.1f", z) : o == 0.5 ? ",5" : "\(Int(o))").replacingOccurrences(of: ".", with: ",") + (o == at ? "x" : "")).font(.system(size: 13, weight: .bold)).foregroundStyle(o == at ? Color.marca : .tinta).frame(width: 44, height: 44).background(.black.opacity(0.55), in: Circle()) }
            }
            Button { c.vira() } label: { Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.tinta).frame(width: 44, height: 44).background(.black.opacity(0.55), in: Circle()) }.accessibilityLabel("Trocar câmera")
        }
    }

    private func camadaPose(_ t: CGSize) -> some View {
        let ok = c.conselho?.pronto ?? false
        return ZStack {
            BonecoVista(alvo: alvo(Pose.todas[c.pose], asp: c.asp), cor: ok ? .marca : .tinta, ruim: c.corpos.isEmpty ? nil : c.conselho?.membro).compositingGroup().opacity(ok ? 0.3 : 0.42)
            Canvas { x, _ in
                for g in c.corpos { var p = Path(); for (a, b) in [(Corpo.Junta.ombroA, Corpo.Junta.ombroB), (.ombroA, .cotoveloA), (.cotoveloA, .punhoA), (.ombroB, .cotoveloB), (.cotoveloB, .punhoB), (.ombroA, .quadrilA), (.ombroB, .quadrilB), (.quadrilA, .quadrilB), (.quadrilA, .joelhoA), (.joelhoA, .peA), (.quadrilB, .joelhoB), (.joelhoB, .peB)] where g.ve(a) && g.ve(b) { p.move(to: CGPoint(x: g[a].x * t.width, y: g[a].y * t.height)); p.addLine(to: CGPoint(x: g[b].x * t.width, y: g[b].y * t.height)) }; x.stroke(p, with: .color(ok ? .marca : .white.opacity(0.9)), style: StrokeStyle(lineWidth: 2, lineCap: .round)) }
            }
        }.allowsHitTesting(false)
    }
    private var fitaPoses: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button { c.alternaSozinho() } label: { Text("Tô sozinho").font(.system(size: 14, weight: .semibold)).foregroundStyle(c.sozinho ? Color.marca : .tinta).padding(.horizontal, 14).frame(height: 62).background(Color.painel, in: RoundedRectangle(cornerRadius: 12)) }
                ForEach(Array(Pose.todas.enumerated()), id: \.offset) { i, p in
                    Button { c.pose = i; c.paraConta() } label: { BonecoVista(alvo: alvo(p, asp: 1), cor: .tinta).frame(width: 58, height: 58).padding(2).background(Color.painel, in: RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).stroke(i == c.pose ? Color.marca : .clear, lineWidth: 2)) }.accessibilityLabel(p.nome)
                }
            }.padding(.horizontal, 12)
        }.frame(height: 70)
    }

    private var base: some View {
        HStack(spacing: 0) {
            Group { if let u = c.ultima { Button { c.foto = u } label: { mini(u) }.accessibilityLabel("Última foto") } else { PhotosPicker(selection: $escolhida, matching: .images) { icone("photo", "Galeria") } } }.frame(maxWidth: .infinity)
            Button { c.mudaTimer() } label: { icone("timer", c.timer == 0 ? "Timer" : "\(c.timer) s", c.timer > 0) }.frame(maxWidth: .infinity)
            Button { c.disparo() } label: { ZStack { Circle().stroke(c.alinhado ? Color.marca : .tinta, lineWidth: 3).frame(width: 78, height: 78); if c.tirando { ProgressView() } else { Circle().fill(Color.tinta).frame(width: 66, height: 66) } } }.accessibilityLabel("Tirar foto").frame(width: 90)
            Button { c.alternaPoses() } label: { icone("figure.stand", "Poses", c.poses) }.frame(maxWidth: .infinity)
            Button { c.botao() } label: {
                let x = c.fase == .busca || c.fase == .mira || c.fase == .zoom
                Image(systemName: c.fase == .pronto ? "arrow.clockwise" : x ? "xmark" : "viewfinder").font(.system(size: 24, weight: .bold)).foregroundStyle(x ? Color.tinta : .fundo).frame(width: 56, height: 56).background(x ? Color.painel : .marca, in: Circle())
            }.accessibilityLabel(c.fase == .parado ? "Achar a foto" : c.fase == .pronto ? "Achar outra foto" : "Cancelar").frame(maxWidth: .infinity)
        }.padding(.horizontal, 8).padding(.vertical, 8)
    }
    private func mini(_ f: Foto) -> some View { MiniFoto(f: f) }
    private func icone(_ s: String, _ t: String, _ on: Bool = false) -> some View { VStack(spacing: 4) { Image(systemName: s).font(.system(size: 21, weight: .medium)).frame(height: 26); Text(t).font(.system(size: 12, weight: .semibold)) }.foregroundStyle(on ? Color.marca : .fraca).frame(minWidth: 52, minHeight: 50) }
}
struct MiniFoto: View { @ObservedObject var f: Foto; var body: some View { Group { if let v = f.vista { Image(uiImage: v).resizable().aspectRatio(contentMode: .fill) } else { Color.painel } }.frame(width: 52, height: 52).clipShape(RoundedRectangle(cornerRadius: 12)) } }

struct Opcoes: View {
    @ObservedObject var c: Cerebro
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Opções").font(.title2.bold()).padding(.bottom, 10)
            linha("Tirar sozinho quando alinhar", "Segura a mira e ele dispara", $c.tiraSozinho)
            linha("Guardar a foto inteira também", "48 MP completos, sem recorte nem filme", $c.guardaInteira)
            linha("Grade", nil, $c.grade)
            linha("Nível", nil, $c.nivel)
            Spacer(minLength: 0)
        }.padding(24).frame(maxWidth: .infinity, alignment: .leading).background(Color.fundo.ignoresSafeArea()).foregroundStyle(Color.tinta).preferredColorScheme(.dark).fontDesign(.rounded)
    }
    private func linha(_ t: String, _ d: String?, _ v: Binding<Bool>) -> some View {
        Toggle(isOn: v) { VStack(alignment: .leading, spacing: 2) { Text(t).font(.system(size: 17, weight: .semibold)); if let d { Text(d).font(.system(size: 14)).foregroundStyle(Color.fraca) } } }.tint(.marca).frame(minHeight: 58)
    }
}
