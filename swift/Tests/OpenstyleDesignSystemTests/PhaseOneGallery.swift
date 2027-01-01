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

/// The components of Meetings.
@MainActor @Test(arguments: [false, true]) func meetingsGallery(dark: Bool) throws {
    let capsule = OSMeetingCapsule.Texts(recording: "Recording", paused: "Paused", stopping: "Saving", pause: "Pause", resume: "Resume", stop: "Stop")
    let row = OSFolderRow<OSMenuItem>.Texts(open: "Open", close: "Close", more: "Actions")
    func pill(_ phase: OSMeetingPhase, _ seconds: Int, problem: String? = nil) -> some View {
        OSMeetingCapsule(phase: phase, seconds: seconds, problem: problem, texts: capsule, onPause: {}, onResume: {}, onStop: {}, onEnd: {})
    }
    func folder(_ name: String, _ color: OSFolderColor?, _ count: Int, level: Int = 0, selected: Bool = false, target: Bool = false, open: Bool = false) -> some View {
        OSFolderRow(name, color: color, count: count, level: level, selected: selected, target: target, isOpen: .constant(open), texts: row, action: {}) { OSMenuItem("Rename") {} }
    }
    let overlays = VStack(spacing: OSSpace.space4) {
        HStack(spacing: OSSpace.space4) { pill(.recording, 65); pill(.paused, 65); pill(.paused, 65, problem: "The microphone did not open"); pill(.stopping, 3725) }
        OSCaptions(final: "So the second draft is ready, and the numbers for March are still missing from it.", partial: "I will add them after")
    }
    try draw(overlays.padding(OSSpace.space8).background(OSColor.Neutral.background), dark: dark, name: "meeting-capsule")

    let tree = VStack(alignment: .leading, spacing: OSSpace.space4) {
        OSFolderTree("Folders", addLabel: "New folder", onAdd: {}) {
            folder("Work", .slate, 12, open: true)
            folder("Clients", .plum, 5, level: 1)
            OSMeetingRow("Product review", details: ["Mon, 21 Dec 10:00", "42:10"], level: 1, selected: true, action: {}) { OSBadge("Summarized") }
            OSMeetingRow("Weekly plan with a long name that does not fit", details: ["Tue 09:30", "18:02"], level: 1, selected: false, action: {}) { OSJobBadge("Transcribing", progress: 0.42) }
            OSMeetingRow("Interview", details: ["Tue 11:00", "55:47"], level: 1, selected: false, action: {}) { OSJobBadge("Queued", waits: true) }
            folder("Family", .sage, 3, target: true)
            folder("Studies", .ochre, 0)
            OSNameField("Folder name", name: "House/Garden", save: "Save", cancel: "Cancel", state: .error("A name cannot have a slash."), onSave: { _ in }, onCancel: {})
            OSFolderRow("No folder", color: nil, symbol: .inbox, count: 1204, selected: false, texts: .init(open: "", close: "", more: "")) {}
        }
        OSFolderColorPicker("Color", selection: .constant(.sage), none: "No color") { $0.rawValue }
        OSLevelMeter("Microphone", symbol: .mic, level: 0.6)
        OSLevelMeter("Mac", symbol: .soundOn, level: 1)
    }
    try draw(tree.frame(width: 320).padding(OSSpace.space4).background(OSColor.Neutral.background), dark: dark, name: "meeting-folders")

    let page = OSPage {
        VStack(alignment: .leading, spacing: OSSpace.space5) {
            OSMeetingHeader("Product review with the team", details: ["Mon, 21 Dec 10:00", "42:10"]) {
                HStack(spacing: OSSpace.space1) { OSFolderDot(.slate); Text("Work").osText(.label, OSColor.Neutral.foreground) }
                OSBadge("Enhanced", tone: .success)
            } actions: {
                OSButton("Summarize", symbol: .sparkles, kind: .primary, size: .sm) {}
                OSIconButton("Inspector", symbol: .inspect) {}
            }
            OSJobCard("Transcribing · 3/7", progress: 3 / 7, cancel: "Cancel") {}
            OSAudioPlayer(playing: true, position: 754, duration: 2530, rate: .constant(1.25), texts: .init(play: "Play", pause: "Pause", position: "Position", speed: "Speed"), onToggle: {}, onSeek: { _ in })
            OSSegments("Text", selection: .constant(1), options: [(0, "Raw"), (1, "Enhanced")])
            VStack(alignment: .leading, spacing: OSTranscript.rowGap) {
                OSTranscriptRow("The second draft is ready. The numbers for March are still missing, and I will add them after lunch. Then we can send it to the client.", seconds: 12, playLabel: "Play", onPlay: {}) { OSSpeakerBadge("Me", speaker: .me) }
                OSTranscriptRow("Send it to me first. I want to read the part about the price.", seconds: 31, state: .playing, playLabel: "Stop", onPlay: {}) { OSSpeakerBadge("Søren", speaker: .voice(1), actionLabel: "Correct Søren") {} }
                OSTranscriptRow("I agree.", seconds: 3725, playLabel: "Play", onPlay: {}) { OSSpeakerBadge("Bartholomew Featherstonehaugh", speaker: .voice(2), selected: true, actionLabel: "Correct") {} }
                OSTranscriptRow("Yes, on Friday.", seconds: 52, state: .dimmed) { OSSpeakerBadge("Speaker 3", speaker: .voice(3)) }
                OSTranscriptRow("And the other", seconds: 58, state: .partial) { OSSpeakerBadge("Speaker 4", speaker: .voice(4)) }
                OSTranscriptRow("Hello?", seconds: 60, state: .found, playLabel: "Play", onPlay: {}) { OSSpeakerBadge("Unidentified", speaker: .unknown) }
            }
        }
    }
    try draw(page.frame(width: 860, height: 820), dark: dark, name: "meeting-page")

    let inspector = VStack(alignment: .leading, spacing: OSSpace.space4) {
        OSList {
            OSRunRow("Enhance", status: "Completed", details: ["10:44", "7 calls", "12.4 s"]) {}
            OSRunRow("Summarize", status: "Failed", tone: .destructive, details: ["10:52", "2 calls"], problem: "The model did not answer in time.") {}
            OSRunRow("Map 3", status: "Skipped", details: ["0 calls"], selected: true) {}
        }
        OSList {
            OSDisclosure("Overview", isOpen: .constant(true)) { OSFacts([("Model", "gemma-4-e2b"), ("Input tokens", "1204"), ("Reasoning tokens", "–"), ("Latency", "840 ms")]) }
            OSDisclosure("Messages", isOpen: .constant(true)) { OSCodeBlock("Prompt", text: "You correct a transcript.\nKeep the words of the speaker.\n{ \"segments\": [12, 13] }") }
            OSDisclosure("Answer", isOpen: .constant(true)) { OSCodeBlock("Answer", text: (0 ..< 30).map { "{ \"id\": \($0), \"text\": \"line\" }" }.joined(separator: "\n")) }
            OSDisclosure("Schema", isOpen: .constant(false)) {}
        }
    }
    try draw(inspector.frame(width: 420).padding(OSSpace.space4).background(OSColor.Neutral.background), dark: dark, name: "meeting-inspector")
}

/// The components of Ask, search, people, folders and import.
@MainActor @Test(arguments: [false, true]) func askGallery(dark: Bool) throws {
    let cites = [
        OSCite(id: "S1", title: "Weekly plan", kind: "Transcript", time: "12:34", snippet: "We move the launch to Friday, because the numbers for March are late."),
        OSCite(id: "S2", title: "Product review", kind: "Summary", snippet: "The team agreed on the new price."),
        OSCite(id: "S3", title: "Old meeting", kind: "Transcript", time: "01:00", removed: true),
    ]
    let answer = "The launch moves to **Friday** [S1], and the team agreed on the *new price* [S2].\n\n## What is still open\n\n1. The numbers for `March` [S3]\n2. The text for the page\n   - in Portuguese\n   - in English, see [the guide](https://example.com)\n\n> We move the launch to Friday.\n\n| Topic | Owner |\n|---|---|\n| Price | **Ana** |\n| Numbers | Søren |\n\n```\nlaunch = friday\n```"
    let scope = OSSelect("Where", selection: .constant(0), options: [(0, "All meetings"), (1, "Work")])
    func composer(_ text: String, busy: Bool = false, limit: Int = 2000) -> some View {
        OSComposer(text: .constant(text), limit: limit, busy: busy, texts: .init(label: "Question", prompt: "Ask about your meetings", send: "Ask", stop: "Stop"), onSend: { _ in }, onStop: {}) { scope }
    }
    let page = HStack(alignment: .top, spacing: OSSpace.space5) {
        VStack(spacing: OSSpace.space05) {
            OSThreadRow("When is the launch, and who has the numbers?", selected: true, more: "Actions", action: {}) { OSMenuItem("Rename") {} }
            OSThreadRow("Price", selected: false, more: "Actions", action: {}) { OSMenuItem("Rename") {} }
            OSNameField("Name", name: "Decisions", save: "Save", cancel: "Cancel", onSave: { _ in }, onCancel: {})
        }
        .frame(width: 240)
        VStack(alignment: .leading, spacing: OSSpace.space5) {
            OSQuestion("When is the launch?")
            OSAnswer("Openstyle", details: ["gemma-4-e2b", "1.2 s"]) {
                OSAnswerText(answer, cites: cites) { _ in }
                OSProposalCard("Rename the meeting", detail: "Weekly plan → Launch plan", symbol: .edit) { OSButton("Apply", kind: .primary, size: .xs) {}; OSButton("Dismiss", kind: .ghost, size: .xs) {} }
                OSProposalCard("Add a tag", detail: "Weekly plan · +launch", symbol: .tag, status: "Done")
                ForEach(cites) { OSSourceCard($0, open: "Open in the meeting", removed: "Deleted") { _ in } }
            } actions: { OSButton("Copy", symbol: .copy, kind: .ghost, size: .xs) {}; OSButton("Ask again", symbol: .refresh, kind: .ghost, size: .xs) {} }
            OSQuestion("And who has the numbers? I need them before the call with the client on Thursday morning.")
            OSAnswer("Openstyle", status: "Reading 4 meetings") { OSAnswerText("Søren has them [S", cites: cites, streaming: true) { _ in } }
            composer("", busy: true)
            composer("This question is too long", limit: 20)
        }
    }
    try draw(page.frame(width: 900).padding(OSSpace.space5).background(OSColor.Neutral.background), dark: dark, name: "ask")

    let bubble = OSAskBubbleContent(scope: "In Work", close: "Close", onClose: {}) { composer("When is the launch?") } answer: {
        OSQuestion("When is the launch?")
        OSAnswer("Openstyle") { OSAnswerText("On **Friday** [S1]. The numbers for March are late.\n\n- Ana has the price [S2]\n- Søren has the numbers", cites: cites, compact: true) { _ in } }
    } footer: { Text("Return asks, Escape closes").osText(.caption, OSColor.Neutral.mutedForeground); Spacer(); OSButton("Open in Ask", size: .sm) {} }
    let small = OSAskBubbleContent(scope: "In all meetings", close: "Close", onClose: {}) { composer("") }
    try draw(VStack(spacing: OSSpace.space8) { small; bubble }.padding(OSSpace.space8).background(OSColor.Neutral.background), dark: dark, name: "ask-bubble")

    let ana = OSPerson(id: "a", name: "Ana Souza", details: ["12 meetings", "3h 20m"]), anna = OSPerson(id: "b", name: "Anna", details: ["2 meetings", "14m"])
    let people = VStack(alignment: .leading, spacing: OSSpace.space5) {
        OSPersonHeader(ana) { OSVoiceStrengthMark(.strong, label: "Strong") } actions: { OSIconButton("Rename", symbol: .edit) {}; OSButton("Merge", symbol: .merge, size: .sm) {} }
        VStack(spacing: OSSpace.space05) {
            OSPersonRow(ana, selected: true, action: {}) { OSVoiceStrengthMark(.strong, label: "Strong") }
            OSPersonRow(OSPerson(id: "c", name: "Søren", details: ["5 meetings"]), selected: false, action: {}) { OSBadge("Me"); OSVoiceStrengthMark(.good, label: "Good") }
            OSPersonRow(anna, selected: false, action: {}) { OSVoiceStrengthMark(.weak, label: "Weak") }
        }
        OSMergeForm(ana, anna, keep: .constant("a"), texts: .init(title: "Are they the same person?", note: "All meetings and voices go to one person. You cannot undo it.", merge: "Merge", cancel: "Cancel"), onMerge: { _, _ in }, onCancel: {}) { _ in OSIconButton("Play", symbol: .play, kind: .secondary, size: .md) {} }.osCard()
    }
    try draw(people.frame(width: 420).padding(OSSpace.space5).background(OSColor.Neutral.background), dark: dark, name: "people")

    let sources = [OSItemSource(id: "1", title: "Weekly plan · 21 Dec"), OSItemSource(id: "2", title: "Product review · 19 Dec"), OSItemSource(id: "3", title: "A meeting with quite a long name")]
    var over = OSDropZone("Drop a recording here", note: "MP3, M4A or WAV", extensions: ["mp3"], onDrop: { _ in }) { OSButton("Choose a file") {} }
    over.over = true
    let overview = VStack(alignment: .leading, spacing: OSSpace.space5) {
        OSSection("Where it stands") { OSStanding(["The launch moves to Friday.", "The price is agreed, and the text for the page is still missing in Portuguese."], note: "Written on 21 Dec. 2 newer meetings are not in it.") } actions: { OSButton("Write again", symbol: .sparkles, size: .xs) {} }
        OSSection("To do") {
            OSList {
                OSItemRow("Send the numbers for March to the client", details: ["Søren", "Friday"], sources: sources, done: .constant(false))
                OSItemRow("Write the text for the page", sources: [sources[0]], done: .constant(true))
                OSItemRow("The new price is valid from January", sources: [sources[1]], onOpen: { _ in }) { OSIconButton("Dismiss", symbol: .close, size: .xs) {} }
            }
        }
        OSSection("Results") {
            OSList {
                OSSearchHit("Weekly plan", details: ["21 Dec", "12:34"], text: "So we said that we would look at it again after the holidays, but then the budget came and the launch moved to Friday.", query: "launch budget") {}
                OSSearchHit("Product review", details: ["19 Dec", "Summary"], text: "The team agreed on the new price.", query: "cost") {}
            }
        }
        OSDropZone("Drop a recording here", note: "MP3, M4A or WAV", extensions: ["mp3"], onDrop: { _ in }) { OSButton("Choose a file") {} }
        over
        OSDropZone("Reading the file", note: "interview.mp3", extensions: ["mp3"], busy: true, problem: "The last file had no sound.", onDrop: { _ in }) { OSButton("Choose a file") {} }
    }
    try draw(overview.frame(width: 640).padding(OSSpace.space5).background(OSColor.Neutral.background), dark: dark, name: "overview")
}

/// Settings with a toggle in the column of the controls, and the icon of an app in a row.
@MainActor @Test(arguments: [false, true]) func settingRowsGallery(dark: Bool) throws {
    let finder = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.finder")
    let rows = VStack(alignment: .leading, spacing: OSSpace.space5) {
        OSList(framed: false) {
            OSSettingRow("Activation") { OSSegments("Activation", selection: .constant(0), options: [(0, "Hold"), (1, "Toggle")]) }
            OSSettingRow("Sounds", note: "A soft tone at the start and at the end of a recording.") { OSToggle("Sounds", isOn: .constant(true), labelHidden: true) }
            OSSettingRow("Pause the history", note: "New dictations are not saved.") { OSToggle("Pause the history", isOn: .constant(false), labelHidden: true) }
        }
        OSList {
            OSRow("Finder", app: OSAppIcon(finder)) { EmptyView() } trailing: { OSButton("Add", size: .sm) {} }
            OSRow("mail.example.com", note: "Website", app: OSAppIcon(nil, fallback: .web)) { EmptyView() } trailing: { OSIconButton("Remove", symbol: .close) {} }
        }
    }
    try draw(rows.frame(width: 640).padding(OSSpace.space5).background(OSColor.Neutral.background), dark: dark, name: "setting-rows")
}

/// A modal with many rows in the smallest window of the app, and one with two rows.
@MainActor @Test(arguments: [false, true]) func modalScrollGallery(dark: Bool) throws {
    func modal(_ rows: Int) -> some View {
        Color.clear.frame(width: 760, height: 480).background(OSColor.Neutral.background).osModal(isPresented: .constant(true), size: .wide) {
            VStack(alignment: .leading, spacing: OSSpace.space4) {
                Text("Voice model").osText(.sectionTitle, OSColor.Neutral.foreground)
                OSModalScroll { OSList { ForEach(0 ..< rows, id: \.self) { OSRow("Model \($0)", note: "1 GB") } } }
                HStack { Spacer(); OSButton("Close") {} }
            }
        }
    }
    try draw(HStack(spacing: 0) { modal(20); modal(2) }, dark: dark, name: "modal-scroll")
}

private struct AppKitRow: NSViewRepresentable {
    let text: String
    let state: OSTranscriptState
    func makeNSView(context: Context) -> TableRow { TableRow(text, state, frame: .zero) }
    func updateNSView(_ view: TableRow, context: Context) {}
}

/// The tags of a meeting, its editor, rows to choose, and each state of the transcript: SwiftUI, then AppKit.
@MainActor @Test(arguments: [false, true]) func meetingTagsGallery(dark: Bool) throws {
    let tags = ["budget", "client", "a tag with a very long name that is cut", "launch", "march", "pricing", "roadmap"]
    func line(_ tags: [String], _ width: CGFloat) -> some View { OSTagLine("Tags", tags: tags, edit: "Add a tag", all: { "Show \($0) more" }, action: {}).frame(width: width, alignment: .leading) }
    func editor(_ tags: [String], _ text: String, _ state: OSFieldState, _ suggestions: [String]) -> some View {
        OSPopoverContent { OSTagEditor(tags: tags, text: .constant(text), suggestions: suggestions, texts: .init(add: "Add a tag", suggestions: "Existing tags", remove: { "Remove \($0)" }), state: state, onAdd: { _ in }, onRemove: { _ in }) }
    }
    func row(_ title: String, on: Bool, selected: Bool = false) -> some View {
        OSMeetingRow(title, details: ["Mon, 21 Dec 10:00", "42:10"], selected: selected, check: OSRowCheck("Select \(title)", on: on) { _ in }, action: {}) { OSBadge("Recorded") }
    }
    let view = VStack(alignment: .leading, spacing: OSSpace.space6) {
        OSMeetingHeader("Product review with the team", details: ["Mon, 21 Dec 10:00", "42:10"])
        line([], 300)
        line(Array(tags.prefix(2)), 300)
        line(tags, 300)
        line(tags, 720)
        HStack(alignment: .top, spacing: OSSpace.space6) {
            editor(Array(tags.prefix(3)), "", .normal, ["design", "pricing"])
            editor([], "a name that is much too long for a tag", .error("A tag can have at most 40 characters."), [])
        }
        VStack(spacing: OSSpace.space05) { row("Product review", on: true); row("Weekly plan", on: true, selected: true); row("Interview", on: false) }.frame(width: 320)
        ForEach([OSTranscriptState.normal, .playing, .partial, .dimmed], id: \.self) { state in
            OSTranscriptRow("The second draft is ready.", seconds: 12, state: state) { EmptyView() }
            AppKitRow(text: "The second draft is ready.", state: state).frame(height: OSTextStyle.prose.lineHeight + 2 * OSTranscript.textInset.height)
        }
    }
    try draw(view.frame(width: 760).padding(OSSpace.space5).background(OSColor.Neutral.background), dark: dark, name: "meeting-tags")
}

/// The form that moves a meeting, in the smallest window of the app.
private struct MoveModal: View {
    let title: String, count: Int
    var place: (CGRect) -> Void = { _ in }

    var body: some View {
        Color.clear.frame(width: 760, height: 480).background(OSColor.Neutral.background).osModal(isPresented: .constant(true)) {
            VStack(alignment: .leading, spacing: OSSpace.space3) {
                Text(title).osText(.sectionTitle, OSColor.Neutral.foreground).lineLimit(2)
                OSChoiceList(search: "Search folders", clear: "Clear", empty: "None", options: (1 ... count).map { (value: $0, title: "Project \($0)") }, selected: [], wide: true) { _ in }
                HStack { Spacer(minLength: 0); OSButton("Cancel") {} }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { place($0) }
        }
    }
}

/// A choice list in a modal: a few folders, and more than the window can show.
@MainActor @Test(arguments: [false, true]) func choiceListModalGallery(dark: Bool) throws {
    try draw(VStack(spacing: 0) {
        MoveModal(title: "Move “Weekly plan” to", count: 3)
        MoveModal(title: "Move “Product review with the design and the research team, second part” to", count: 30)
    }, dark: dark, name: "choice-list-modal")
}

/// With many folders and a title of two lines, the list gives way: the panel keeps its distance from the edge.
@MainActor @Test func aLongChoiceListStaysInTheWindow() async throws {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 480), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    defer { window.orderOut(nil) }
    var heights: [CGFloat] = []
    for (title, count) in [("Move “Weekly plan” to", 3), ("Move “Product review with the design and the research team, second part” to", 30)] {
        var place = CGRect.zero
        window.contentView = NSHostingView(rootView: MoveModal(title: title, count: count) { place = $0 })
        window.orderFrontRegardless()
        try await Task.sleep(for: .seconds(0.8))
        let edge = OSSpace.space8 + OSSpace.space6
        #expect(place.minY >= edge - 1 && place.maxY <= 480 - edge + 1, "\(place)")
        heights.append(place.height)
    }
    // A short list is as high as its rows.
    #expect(heights[0] < 250 && heights[1] > 340, "\(heights)")
}
