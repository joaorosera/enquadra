import SwiftUI

struct TelaEditor: View {
    @ObservedObject var f: Foto
    var fecha: () -> Void
    enum Aba: String, CaseIterable { case filmes = "Filmes", ajustes = "Ajustes", moldura = "Moldura" }
    private static let ajustes: [(String, WritableKeyPath<Ajuste, Double>, ClosedRange<Double>)] = [("Luz", \.luz, -100...100), ("Sombras", \.sombras, -100...100), ("Claros", \.claros, -100...100), ("Contraste", \.contraste, -100...100), ("Calor", \.calor, -100...100), ("Cor", \.cor, -100...100), ("Definição", \.definicao, 0...100), ("Nitidez", \.nitidez, 0...100), ("Girar", \.girar, -12...12), ("Grão", \.grao, 0...100), ("Vinheta", \.vinheta, 0...100)]
    @State private var aba = Aba.filmes
    @State private var qual = 0
    @State private var original = false
    @State private var crua: UIImage?
    @State private var salvando = false
    @State private var salva = false
    @State private var erro = false
    @Namespace private var ns

    var body: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .topLeading) {
                Group { if let v = original ? (crua ?? f.vista) : f.vista { Image(uiImage: v).resizable().aspectRatio(contentMode: .fit) } else { ProgressView() } }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onLongPressGesture(minimumDuration: 0.12, perform: {}, onPressingChanged: { p in if p, crua == nil { crua = f.original }; original = p })
                Button { fecha() } label: { Image(systemName: "chevron.left").font(.system(size: 17, weight: .bold)).foregroundStyle(Color.tinta).frame(width: 44, height: 44).background(.black.opacity(0.6), in: Circle()) }.accessibilityLabel("Voltar pra câmera").padding(8)
            }
            Text(erro ? "Não consegui salvar. Libera Fotos em Ajustes > Enquadra." : f.texto).font(.system(size: 15)).foregroundStyle(erro ? Color.tinta : .fraca).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85).frame(height: 42).padding(.horizontal, 14)
            HStack(spacing: 0) { ForEach(Aba.allCases, id: \.self) { a in Button { withAnimation(.snappy(duration: 0.2)) { aba = a } } label: { Text(a.rawValue).font(.system(size: 15, weight: .semibold)).foregroundStyle(a == aba ? Color.fundo : .fraca).frame(maxWidth: .infinity, minHeight: 44).background { if a == aba { Capsule().fill(Color.tinta).matchedGeometryEffect(id: "aba", in: ns) } } } } }.background(Color.painel, in: Capsule()).padding(.horizontal, 14)
            Group { switch aba { case .filmes: filmes; case .ajustes: ajustes; case .moldura: molduras } }.frame(height: 150)
            HStack(spacing: 8) {
                Button { f.desfaz() } label: { Image(systemName: "arrow.uturn.backward").font(.system(size: 18, weight: .semibold)).frame(width: 54, height: 54).background(Color.painel, in: Circle()) }.disabled(f.passos.count < 2).opacity(f.passos.count < 2 ? 0.35 : 1).accessibilityLabel("Desfazer")
                Button { guard !salvando else { return }; salvando = true; erro = false; f.salva(inteira: UserDefaults.standard.object(forKey: "inteira") as? Bool ?? true) { ok in salvando = false; salva = ok; erro = !ok; UINotificationFeedbackGenerator().notificationOccurred(ok ? .success : .error); if ok { DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { fecha() } } } } label: {
                    HStack(spacing: 8) { if salvando { ProgressView().tint(.fundo) } else if salva { Image(systemName: "checkmark") }; Text(salva ? "Salva em Fotos" : "Salvar") }.font(.system(size: 18, weight: .bold)).foregroundStyle(Color.fundo).frame(maxWidth: .infinity, minHeight: 54).background(Color.marca, in: Capsule())
                }
            }.foregroundStyle(Color.tinta).padding(.horizontal, 14).padding(.bottom, 6)
        }.background(Color.fundo.ignoresSafeArea()).preferredColorScheme(.dark).fontDesign(.rounded)
            .onAppear { let a = ProcessInfo.processInfo.arguments; if a.contains("-achar") { DispatchQueue.main.asyncAfter(deadline: .now() + 4) { aba = .ajustes; DispatchQueue.main.asyncAfter(deadline: .now() + 3) { aba = .moldura; f.r.moldura = .negativo; f.r.data = true } } } }
    }

    private var filmes: some View {
        VStack(spacing: 4) {
            ScrollViewReader { s in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(Filme.todos) { x in
                            let on = x.id == f.r.filme
                            Button { f.r.filme = x.id; f.r.forca = 100; f.lembra() } label: {
                                VStack(spacing: 4) {
                                    Group { if let i = f.minis[x.id] { Image(uiImage: i).resizable().aspectRatio(contentMode: .fill) } else { Color.painel } }.frame(width: 64, height: 76).clipShape(RoundedRectangle(cornerRadius: 10)).overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? Color.marca : .clear, lineWidth: 2.5))
                                    Text(x.id == f.sugestao.id ? "Sugerido" : x.nome).font(.system(size: 12, weight: .semibold)).foregroundStyle(on ? Color.marca : .fraca).lineLimit(1).minimumScaleFactor(0.8).frame(width: 68)
                                }
                            }.id(x.id).accessibilityLabel(x.nome)
                        }
                    }.padding(.horizontal, 14).padding(.top, 3)
                }.onAppear { s.scrollTo(f.r.filme, anchor: .center) }
            }
            regua("Força", valor: Binding(get: { f.r.forca }, set: { f.r.forca = $0 }), 0...100, texto: "\(Int(f.r.forca))%").opacity(f.r.filme == "normal" ? 0 : 1)
        }
    }
    private var ajustes: some View {
        let a = Self.ajustes[qual], v = f.r.ajuste[keyPath: a.1]
        return VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    pilula("Automático", f.r.auto, f.r.auto) { f.r.auto.toggle(); f.r.ajuste = f.r.auto ? f.ajusteSugerido : Ajuste(); f.lembra() }
                    ForEach(Self.ajustes.indices, id: \.self) { i in pilula(Self.ajustes[i].0, i == qual, f.r.ajuste[keyPath: Self.ajustes[i].1] != 0) { qual = i } }
                }.padding(.horizontal, 14)
            }
            regua(a.0, valor: Binding(get: { v }, set: { var r = f.r; r.ajuste[keyPath: a.1] = abs($0) < (a.0 == "Girar" ? 0.25 : 4) ? 0 : $0; r.auto = false; f.r = r }), a.2, texto: a.0 == "Girar" ? String(format: "%.1f°", v).replacingOccurrences(of: ".", with: ",") : (v > 0 ? "+" : "") + "\(Int(v))")
        }
    }
    private var molduras: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 6) { ForEach(Moldura.allCases) { m in pilula(m.rawValue, m == f.r.moldura, false) { f.r.moldura = m; f.lembra() } } }.padding(.horizontal, 14) }
            pilula("Data na foto", f.r.data, f.r.data) { f.r.data.toggle(); f.lembra() }
        }
    }
    private func pilula(_ t: String, _ on: Bool, _ cor: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { Text(t).font(.system(size: 15, weight: .semibold)).foregroundStyle(cor ? Color.marca : on ? .tinta : .fraca).padding(.horizontal, 15).frame(height: 44).background(on ? Color.painel : .clear, in: Capsule()) } }
    private func regua(_ n: String, valor: Binding<Double>, _ r: ClosedRange<Double>, texto: String) -> some View { HStack(spacing: 12) { Slider(value: valor, in: r) { e in if !e { f.lembra() } }.tint(.marca).accessibilityLabel(n); Text(texto).font(.system(size: 15, weight: .medium)).monospacedDigit().frame(width: 52, alignment: .trailing) }.foregroundStyle(Color.tinta).padding(.horizontal, 16).frame(height: 40) }
}
