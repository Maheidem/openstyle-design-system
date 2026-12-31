import AppKit
import OpenstyleDesignSystem
import SwiftUI
import Testing

/// All components in one view. The test draws it in light and dark.
/// To see it: OS_GALLERY=<folder> swift test --filter gallery
private struct Gallery: View {
    @State private var name = "Alinhamento de produto"
    @State private var empty = ""
    @State private var query = "design"
    @State private var note = "Notas da reunião"
    @State private var theme = 1
    @State private var on = true
    @State private var off = false
    @State private var level = 0.6
    private let options = [(value: 0, title: "Sistema"), (value: 1, title: "Claro"), (value: 2, title: "Escuro")]

    var body: some View {
        HStack(spacing: 0) {
            OSSidebar {
                HStack { OSMark(); OSMark(size: 36); Text("Openstyle").osText(.title, OSColor.Neutral.foreground) }.padding(.bottom, OSSpace.space3)
                OSNavItem("Início", symbol: .home, selected: true) {}
                OSNavItem("Reuniões", symbol: .meetings, selected: false) {}
                OSNavItem("Perguntar", symbol: .ask, selected: false) {}
                OSNavItem("Pessoas", symbol: .people, selected: false) {}
                OSEyebrow("Pastas").padding(.top, OSSpace.space4)
                ForEach(Array([OSColor.Folder.slate, OSColor.Folder.sage, OSColor.Folder.ochre, OSColor.Folder.plum, OSColor.Folder.sand].enumerated()), id: \.offset) { _, color in
                    HStack { OSIcon(.folder).foregroundStyle(color); Text("Pasta").osText(.label, OSColor.Neutral.foreground) }
                }
            }
            VStack(alignment: .leading, spacing: OSSpace.space4) {
                OSPageHeader("Biblioteca", subtitle: "Gravações transcritas neste Mac.")
                HStack {
                    OSButton("Gravar", symbol: .mic, kind: .primary) {}
                    OSStopButton("Finalizar") {}
                    OSButton("Importar", symbol: .importFile) {}
                    OSButton("Salvar", kind: .secondary, loading: true) {}
                    OSButton("Excluir", symbol: .trash, kind: .destructive) {}
                    OSButton("Inativo") {}.disabled(true)
                    OSIconButton("Copiar", symbol: .copy) {}
                    OSMenuButton("Mais ações") { OSMenuItem("Renomear", symbol: .edit) {} }
                }
                HStack {
                    OSLiveBadge("Ao vivo"); OSActiveBadge("Em uso"); OSBadge("Neutro"); OSBadge("Pronto", tone: .success)
                    OSBadge("Memória", tone: .warning); OSBadge("Erro", tone: .destructive); OSKeys(["⌥", "Space"])
                    OSEqualizer(); OSEqualizer(paused: true); OSSpinner(); OSTimer(seconds: 441)
                }
                HStack(alignment: .top) {
                    OSTextField("Título", text: $name)
                    OSTextField("Chave", text: $empty, prompt: "Chave da API", state: .error("Informe a chave"))
                    OSSearchField("Buscar", text: $query, clearLabel: "Limpar")
                }
                HStack {
                    OSSegments("Tema", selection: $theme, options: options)
                    OSSelect("Tema", selection: $theme, options: options)
                    OSChip("Todas", on: true) {}; OSChip("Favoritas", on: false) {}
                    OSSlider("Volume", value: $level, in: 0 ... 1).frame(width: 140)
                }
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: OSSpace.space2) {
                        Text("Gravação · 15 dez.").osText(.title, OSColor.Neutral.foreground)
                        Text("Trecho da transcrição em duas linhas para ver a altura de linha do texto do cartão.").osText(.body, OSColor.Neutral.mutedForeground)
                        OSProgress("Transcrição", value: 0.45)
                    }.osCard()
                    VStack(alignment: .leading) {
                        OSToggle("Som", note: "Toca ao iniciar", isOn: $on)
                        OSToggle("Sugestões", isOn: $off)
                    }.osCard(selected: true)
                    VStack(alignment: .leading) { Text("Camada flutuante").osText(.label, OSColor.Neutral.foreground); OSProgress("Pronto", value: 1) }
                        .padding(OSSpace.space3).osFloating()
                }
                OSNotice("Pouca memória livre para este modelo.", tone: .warning) { OSButton("Trocar", size: .sm) {} }
                OSNotice("Atualização disponível.", tone: .neutral)
                HStack {
                    OSCapsule { OSVoiceBars(levels: [0.1, 0.3, 0.8, 1, 0.6, 0.2, 0, 0.4, 0.9, 0.5]) }
                    OSCapsule { OSEqualizer(); OSTimer(seconds: 3725, ink: OSColor.Overlay.ink); OSCapsuleButton("Pausar", symbol: .pause) {}; OSCapsuleButton("Parar", symbol: .stop) {} }
                    Text("04:52").osText(.liveTimer, OSColor.Neutral.foreground)
                    OSTextArea("Notas", text: $note).frame(height: 60)
                }
                Text("A mesma prosa confortável guia a leitura da transcrição e do resumo, com o itálico certo.").osText(.prose, italic: true).foregroundStyle(OSColor.Neutral.foreground)
                OSEmptyState("Nenhuma reunião", note: "Grave ou importe um áudio.") { OSButton("Importar", symbol: .importFile, size: .lg) {} }
            }
            .padding(OSSpace.space6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(OSColor.Neutral.background)
        }
        .frame(width: 1120, height: 960)
    }
}

@MainActor private func draw(_ view: some View, dark: Bool, name: String) throws {
    let host = NSHostingView(rootView: view.environment(\.controlActiveState, .key))
    host.frame = NSRect(origin: .zero, size: host.fittingSize)
    let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    #expect(image.pixelsWide >= Int(host.bounds.width))
    if let folder = ProcessInfo.processInfo.environment["OS_GALLERY"] {
        try #require(image.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name)-\(dark ? "dark" : "light").png"))
    }
}

@MainActor @Test(arguments: [false, true]) func gallery(dark: Bool) throws {
    try draw(Gallery(), dark: dark, name: "gallery")
    let dialog = Color.clear.frame(width: 560, height: 320).background(OSColor.Neutral.background)
        .osDialog("Excluir permanentemente?", isPresented: .constant(true), message: "Esta ação remove o áudio e a transcrição deste Mac e não pode ser desfeita.", confirm: "Excluir", cancel: "Cancelar", destructive: true) {}
    try draw(dialog, dark: dark, name: "dialog")
    let modal = Color.clear.frame(width: 560, height: 320).background(OSColor.Neutral.background)
        .osModal(isPresented: .constant(true)) {
            VStack(alignment: .leading, spacing: OSSpace.space4) {
                Text("Nova pasta").osText(.sectionTitle, OSColor.Neutral.foreground)
                OSTextField("Nome", text: .constant(""), prompt: "Nome da pasta")
                HStack { Spacer(); OSButton("Cancelar") {}; OSButton("Criar", kind: .primary) {} }
            }
        }
    try draw(modal, dark: dark, name: "modal")
}
