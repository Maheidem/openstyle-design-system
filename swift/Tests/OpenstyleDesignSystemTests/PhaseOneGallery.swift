import AppKit
@testable import OpenstyleDesignSystem
import SwiftUI
import Testing

private let hotkeyTexts = OSHotkeyRecorder.Texts(change: "Alterar", clear: "Limpar", cancel: "Cancelar", press: "Pressione um modificador… Esc cancela", release: "Solte para salvar", needsModifier: "Adicione um modificador", taken: "Atalho já em uso")
private let pillTexts = OSVoicePill.Texts(listening: "Gravando", silent: "Sem áudio do microfone", transcribing: "Transcrevendo", delivered: "Pronto", cancel: "Cancelar ditado", dismiss: "Dispensar", retry: "Tentar de novo")
private let wave = [0.1, 0.3, 0.8, 1, 0.6, 0.2, 0.05, 0.4, 0.9, 0.5]

/// The tray panel with the content of the dictation phase.
private struct Tray: View {
    let recording: Bool

    var body: some View {
        OSTrayContent {
            HStack(spacing: OSSpace.space2) {
                OSMark(size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Openstyle").osText(.title, OSColor.Neutral.foreground)
                    Text("Segure fn para ditar").osText(.caption, OSColor.Neutral.mutedForeground)
                }
                Spacer()
                if recording { OSLiveBadge("Gravando") } else { OSBadge("Pronto") }
            }
            if recording {
                HStack(spacing: OSSpace.space3) {
                    OSEqualizer(); OSTimer(seconds: 754, style: .liveTimer); Spacer()
                }
                HStack { OSButton("Pausar", symbol: .pause) {}; Spacer(); OSStopButton("Parar") {} }
            } else {
                OSButton("Gravar reunião", symbol: .mic, kind: .primary, size: .lg, wide: true) {}
            }
            HStack { OSEyebrow("Recentes"); Spacer(); OSLink("Histórico") {} }
            OSList {
                OSRow("Confirma a reunião de amanhã às dez com o time de produto.", note: "11:42") { EmptyView() } trailing: { OSCopyButton("Copiar", done: "Copiado") {} }
                OSRow("Lista de compras: café, pão e queijo.", note: "10:15") { EmptyView() } trailing: { OSCopyButton("Copiar", done: "Copiado") {} }
            }
            HStack(spacing: OSSpace.space1) {
                Text("Versão 4.0 · Atualizado").osText(.caption, OSColor.Neutral.mutedForeground)
                Spacer()
                OSIconButton("Abrir o Openstyle", symbol: .appWindow) {}
                OSIconButton("Ajustes", symbol: .settings) {}
                OSIconButton("Sair", symbol: .quit) {}
            }
        }
    }
}

private struct Pills: View {
    private func pill(_ phase: OSVoicePillPhase, at time: Double, levels: [Double] = [], silent: Bool = false, seconds: Int = 0, language: String? = nil, status: OSVoicePillStatus? = nil) -> some View {
        var pill = OSVoicePill(phase: phase, levels: levels, silent: silent, seconds: seconds, language: language, status: status, texts: pillTexts, onCancel: {}, onRetry: {}, onEnd: {})
        pill.frozen = time
        return pill
    }

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: OSSpace.space5, verticalSpacing: OSSpace.space3) {
            GridRow {
                pill(.listening, at: 1); pill(.listening, at: 1, levels: wave); pill(.listening, at: 1, levels: wave, language: "PT"); pill(.listening, at: 1, silent: true)
            }
            GridRow {
                pill(.listening, at: 1, levels: wave, seconds: 65); pill(.transcribing, at: 0.8); pill(.transcribing, at: 0.8, status: .working("Carregando o modelo")); pill(.transcribing, at: 1, status: .waiting(2, "2 na fila"))
            }
            GridRow {
                pill(.delivered, at: 0.06); pill(.delivered, at: 0.13); pill(.delivered, at: 0.4); pill(.listening, at: 1, levels: wave, status: .problem("Sem conexão"))
            }
        }
        pill(.failed(title: "A transcrição falhou", message: "O modelo local não respondeu. O áudio está guardado."), at: 1)
    }
}

private struct PhaseOne: View {
    @State private var hotkey = OSHotkey(accelerator: "Control+Alt+Space")
    @State private var none: OSHotkey?
    @State private var key = "sk-123456"
    @State private var on = true
    @State private var off = false
    @State private var sound = 0
    @State private var day: Date? = Date(timeIntervalSince1970: 1_797_350_400)
    private let last = Date(timeIntervalSince1970: 1_798_700_000)

    private var draft: HotkeyDraft {
        var draft = HotkeyDraft()
        draft.press(.control, right: nil)
        draft.press(.option, right: nil)
        return draft
    }

    var body: some View {
        HStack(alignment: .top, spacing: OSSpace.space6) {
            VStack(alignment: .leading, spacing: OSSpace.space4) {
                OSList(framed: false) {
                    OSSettingRow("Atalho do ditado", note: "Segure para falar e solte para colar.") { OSHotkeyRecorder("Atalho do ditado", hotkey: $hotkey, texts: hotkeyTexts, canClear: true) }
                    OSSettingRow("Atalho do inglês") { OSHotkeyRecorder("Atalho do inglês", hotkey: $none, texts: hotkeyTexts) }
                    OSSettingRow("Gravando um atalho") { OSHotkeyRecorder("Atalho", hotkey: $none, texts: hotkeyTexts, draft: draft) }
                    OSSettingRow("Microfone", note: "Openstyle ouve só durante o ditado.") { OSStatus("Permitido", tone: .success) }
                    OSSettingRow("Som") { OSSegments("Som", selection: $sound, options: [(value: 0, title: "Ligado"), (value: 1, title: "Desligado")]) }
                    OSSettingRow("Idiomas", stacked: true) { HStack { OSToken("Português", removeLabel: "Remover português") {}; OSToken("English", removeLabel: "Remover inglês") {}; OSButton("Adicionar", symbol: .add, size: .sm) {} } }
                    OSSettingRow("Chave da API") { OSSecretField("Chave da API", text: $key, show: "Mostrar", hide: "Ocultar") }
                }
                OSList {
                    OSRow("Parakeet TDT 0.6B", note: "Local · 1,2 GB · rápido", selected: true) { EmptyView() } trailing: { OSActiveBadge("Em uso") }
                    OSRow("Whisper Large v3", note: "Local · 2,9 GB") { OSProgress("Baixando", value: 0.4) } trailing: { OSButton("Cancelar", size: .sm) {} }
                    OSRow("Scribe", note: "ElevenLabs") { EmptyView() } trailing: { OSButton("Adicionar chave", symbol: .key, size: .sm) {} }
                    OSRow("Maheidem", note: "Nome próprio", style: .term) { EmptyView() } trailing: { OSRowActions { OSIconButton("Editar", symbol: .edit) {}; OSIconButton("Excluir", symbol: .trash) {} }.environment(\.osRowActive, true) }
                    OSLinkRow("Servidores", note: "2 conectados", symbol: .server) {}
                }
            }
            .frame(width: 620)
            VStack(alignment: .leading, spacing: OSSpace.space4) {
                Pills()
                OSEntryCard(time: "11:42", details: ["Parakeet TDT", "0:08"], text: "Confirma a reunião de amanhã às dez com o time de produto.") { OSBadge("Sem limpeza", tone: .warning) } actions: { OSCopyButton("Copiar", done: "Copiado") {} }
                HStack(alignment: .top) {
                    OSChoiceCard("Natural", note: "Corrige a pontuação e mantém o seu jeito.", selected: true, action: {})
                    OSChoiceCard("Formal", note: "Frases completas e sem gírias.", selected: false, action: {})
                }
                HStack(alignment: .top) {
                    OSPopoverContent { OSCalendar(selection: $day, last: last, previous: "Mês anterior", next: "Próximo mês", marked: { Calendar.current.component(.day, from: $0) % 5 == 0 }) }
                    OSPopoverContent {
                        OSChoiceList(search: "Buscar idioma", clear: "Limpar", empty: "Nenhum idioma", options: [(value: "pt", title: "Português"), (value: "en", title: "English"), (value: "fr", title: "Français"), (value: "es", title: "Español")], selected: ["pt"], choose: { _ in })
                    }
                }
                HStack { OSStat("12.480", label: "palavras ditadas"); OSStat("2 h 10", label: "economizadas", note: "No último mês") }
                OSHeatmap("Atividade", days: (0 ..< 180).map { Double(($0 * 37) % 11) - 3 }, help: { "\($0)" })
                HStack { OSCheckbox("Selecionado", isOn: $on); OSCheckbox("Livre", isOn: $off); OSLink("Abrir a página", external: true) {}; OSSteps(step: 2, of: 5, text: "Passo 2 de 5") }
            }
            .frame(width: 640)
            VStack(spacing: OSSpace.space6) {
                Tray(recording: false)
                Tray(recording: true)
                OSSidebar { OSNavItem("Início", symbol: .home, selected: true, shortcut: "⌘1") {}; OSNavItem("Modelos", symbol: .models, selected: false, shortcut: "⌘5", warnings: 2, warningsLabel: "2 modelos faltam") {} }.frame(height: 100)
            }
        }
        .padding(OSSpace.space6)
        .background(OSColor.Neutral.background)
        .environment(\.locale, Locale(identifier: "pt_BR"))
        .fixedSize()
    }
}

@MainActor @Test(arguments: [false, true]) func phaseOneGallery(dark: Bool) throws {
    try draw(PhaseOne(), dark: dark, name: "phase1")
}

/// The icon of the menu bar at its size and enlarged, in the ink that macOS gives to a template.
@MainActor @Test(arguments: [false, true]) func menuBarGallery(dark: Bool) throws {
    let view = VStack(spacing: OSSpace.space4) {
        ForEach([CGFloat(1), 6], id: \.self) { scale in
            HStack(spacing: OSSpace.space4) {
                ForEach(OSMark.MenuBarState.allCases, id: \.self) { state in
                    Image(nsImage: OSMark.menuBarImage(state)).resizable().frame(width: 18 * scale, height: 18 * scale)
                }
            }
        }
    }
    .foregroundStyle(OSColor.Neutral.foreground)
    .padding(OSSpace.space4)
    .background(OSColor.Neutral.surface)
    try draw(view, dark: dark, name: "menu-bar")
}

/// A page that is wider than its largest width, and the same page below a dialog.
@MainActor @Test(arguments: [false, true]) func pageGallery(dark: Bool) throws {
    let page = OSPage {
        VStack(alignment: .leading, spacing: OSSpace.space5) {
            OSPageHeader("Dictations", subtitle: "Everything you've dictated, in one searchable place.")
            ForEach(0 ..< 12) { OSEntryCard(time: "10:\($0 + 10)", details: ["0:08"], text: "Confirm tomorrow's meeting at 10 with the product team.") }
        }
    }
    try draw(page.frame(width: 1200, height: 480), dark: dark, name: "page")
    try draw(page.osDialog("Delete this dictation?", isPresented: .constant(true), message: "You cannot get it back.", confirm: "Delete", cancel: "Cancel", destructive: true) {}.frame(width: 1200, height: 480), dark: dark, name: "page-dialog")
}

/// The components of Settings, Tone, Models and Onboarding.
@MainActor @Test(arguments: [false, true]) func settingsGallery(dark: Bool) throws {
    let json = "{\n  \"temperature\": 0.2,\n  \"top_p\": 0.9\n}"
    let finder = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.finder")
    let page = OSPage {
        VStack(alignment: .leading, spacing: OSSpace.space5) {
            OSSegments("Tone", selection: .constant(0), options: [(0, "Cleanup"), (1, "Personal"), (2, "Work"), (3, "Email"), (4, "Everything else")])
            OSList {
                OSDisclosure("Cleanup", note: "Gemma 4 E2B", isOpen: .constant(true)) { OSBadge("Precise") } content: {
                    VStack(alignment: .leading, spacing: OSSpace.space3) {
                        OSSelect("Model", selection: .constant("a"), groups: [("On this Mac", [("a", "Gemma 4 E2B")]), ("Cloud", [("b", "Claude")])])
                        OSTextArea("Values", text: .constant(json), code: true).frame(height: 90)
                        OSTextArea("Values", text: .constant("{ temperature }"), code: true, state: .error("This is not valid JSON.")).frame(height: 90)
                    }
                }
                OSDisclosure("Summary", note: "The same model as the cleanup", isOpen: .constant(false)) { OSBadge("Automatic") } content: {}
            }
            OSTextArea("Prompt", text: .constant(""), prompt: "Tell how the text must read").frame(height: 60)
            OSSlider("Keep ready", value: .constant(20), in: 0 ... 61, step: 1).frame(width: 300)
            HStack(spacing: OSSpace.space2) {
                OSAppIcon(finder); Text("Finder").osText(.label, OSColor.Neutral.foreground)
                OSAppIcon(nil, fallback: .web); Text("mail.example.com").osText(.label, OSColor.Neutral.foreground)
            }
        }
    }
    try draw(page.frame(width: 840, height: 760), dark: dark, name: "settings")
    let models = page.osModal(isPresented: .constant(true), size: .wide) {
        VStack(alignment: .leading, spacing: OSSpace.space4) {
            Text("Voice model").osText(.sectionTitle, OSColor.Neutral.foreground)
            OSSearchField("Search models", text: .constant(""), clearLabel: "Clear")
            ScrollView {
                OSList {
                    ForEach(0 ..< 14) { i in
                        OSRow("Model \(i)", note: "1.2 GB · 25 languages", selected: i == 0) { if i == 1 { OSProgress("Download", value: 0.4) } } trailing: { if i > 1 { OSButton("Download", size: .sm) {} } }
                    }
                }
            }
        }
    }
    try draw(models.frame(width: 840, height: 560), dark: dark, name: "modal-wide")
    let step = OSPage(width: .narrow) {
        VStack(alignment: .leading, spacing: OSSpace.space5) {
            OSSteps(step: 2, of: 5, text: "Step 2 of 5 · Permissions")
            OSPageHeader("Let Openstyle hear you", subtitle: "macOS asks one time for each permission.")
            OSList {
                OSRow("Microphone", note: "To hear your voice.", symbol: .mic) { EmptyView() } trailing: { OSStatus("Allowed", tone: .success) }
                OSRow("Accessibility", note: "To paste into other apps.", symbol: .accessibility) { EmptyView() } trailing: { OSButton("Allow", kind: .primary, size: .sm) {} }
            }
            HStack { OSButton("Back") {}; Spacer(); OSButton("Continue", kind: .primary) {}.disabled(true) }
        }
    }
    try draw(step.frame(width: 1000, height: 460), dark: dark, name: "onboarding")
}
