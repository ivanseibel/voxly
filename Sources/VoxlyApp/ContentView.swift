import SwiftUI

struct ContentView: View {
    @ObservedObject var store: VoxlyStore
    let coordinator: DictationCoordinator
    @State private var section: Pane = .modes
    enum Pane: String, CaseIterable, Identifiable { case modes = "Modes", history = "History", diagnosis = "Diagnostics"; var id: String { rawValue } }
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                BrandMark()
                Spacer().frame(height: 28)
                ForEach(Pane.allCases) { item in
                    Button { section = item } label: { Label(item.rawValue, systemImage: icon(item)).frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(NavButton(selected: section == item))
                }
                Spacer()
                StatusStrip(status: store.status)
            }
            .padding(18).frame(width: 190).background(VoxlyColor.canvas)
            Divider().overlay(VoxlyColor.line)
            VStack(spacing: 0) { Header(store: store); Divider().overlay(VoxlyColor.line); Group { switch section { case .modes: ModesView(store: store); case .history: HistoryView(store: store); case .diagnosis: DiagnosisView(store: store, coordinator: coordinator) } }.frame(maxWidth: .infinity, maxHeight: .infinity) }
                .background(VoxlyColor.base)
        }
        .frame(minWidth: 820, minHeight: 560)
    }
    func icon(_ item: Pane) -> String { switch item { case .modes: "slider.horizontal.3"; case .history: "clock.arrow.circlepath"; case .diagnosis: "stethoscope" } }
}

enum VoxlyColor { static let base = Color(nsColor: .windowBackgroundColor); static let canvas = Material.ultraThinMaterial; static let raised = Color(nsColor: .tertiarySystemFill); static let inset = Color(nsColor: .secondarySystemFill); static let line = Color(nsColor: .separatorColor); static let softLine = Color(nsColor: .separatorColor); static let ink = Color.primary; static let muted = Color.secondary }

struct BrandMark: View { var body: some View { HStack(spacing: 9) { Image(systemName: "waveform").foregroundStyle(.green).font(.system(size: 18, weight: .medium)); Text("Voxly").font(.system(size: 19, weight: .semibold, design: .rounded)) }.foregroundStyle(VoxlyColor.ink) } }
struct NavButton: ButtonStyle { let selected: Bool; func makeBody(configuration: Configuration) -> some View { configuration.label.padding(.horizontal, 10).padding(.vertical, 8).contentShape(RoundedRectangle(cornerRadius: 7)).foregroundStyle(selected ? Color(nsColor: .alternateSelectedControlTextColor) : VoxlyColor.muted).background(selected ? Color(nsColor: .selectedContentBackgroundColor) : .clear, in: RoundedRectangle(cornerRadius: 7)).opacity(configuration.isPressed ? 0.7 : 1) } }
struct StatusStrip: View { let status: PermissionStatus; var body: some View { VStack(alignment: .leading, spacing: 5) { HStack(spacing: 6) { Circle().fill(status.allReady ? .green : .orange).frame(width: 7, height: 7); Text(status.allReady ? "Ready" : "Attention needed").font(.caption.weight(.medium)) }; Text(status.allReady ? "All local on this Mac" : "Open Diagnostics").font(.caption2).foregroundStyle(VoxlyColor.muted) }.padding(10).frame(maxWidth: .infinity, alignment: .leading).background(VoxlyColor.raised, in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(VoxlyColor.line)) } }
struct Header: View { @ObservedObject var store: VoxlyStore; var body: some View { HStack { VStack(alignment: .leading, spacing: 3) { Text("Voxly").font(.headline); Text(store.lastMessage).font(.caption).foregroundStyle(VoxlyColor.muted) }; Spacer() }.padding(.horizontal, 28).padding(.vertical, 18) } }

struct ModesView: View {
    @ObservedObject var store: VoxlyStore
    @State private var selectedID: UUID?
    @State private var draft: DictationMode?
    @State private var error = ""
    var selected: DictationMode? { store.modes.first { $0.id == selectedID } }
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                Text("Speech modes").font(.title2.weight(.semibold)).padding(.bottom, 10)
                ForEach(store.modes) { mode in
                    HStack(spacing: 0) {
                        Button { selectedID = mode.id; draft = mode; error = "" } label: {
                            HStack(spacing: 10) { VStack(alignment: .leading, spacing: 2) { Text(mode.name); Text("\(mode.outputLanguage == .sameAsInput ? mode.language.rawValue : "\(mode.language.rawValue) · \(mode.outputLanguage.rawValue) output") · \(mode.textProcessingProvider.name)").font(.caption).foregroundStyle(VoxlyColor.muted) }; Spacer(); Text(mode.shortcut).font(.system(.caption, design: .monospaced)).foregroundStyle(VoxlyColor.muted) }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
                        }.buttonStyle(NavButton(selected: mode.id == selectedID))
                        Button { deleteMode(mode) } label: { Image(systemName: "trash").foregroundStyle(VoxlyColor.muted).frame(width: 24, height: 24).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel("Delete mode \(mode.name)").padding(.trailing, 10).disabled(store.modes.count <= 1).opacity(store.modes.count <= 1 ? 0.3 : 1)
                    }
                }
                Button { let new = DictationMode(name: "New mode", language: .automatic, instructions: ""); store.modes.append(new); selectedID = new.id; draft = new } label: { Label("New mode", systemImage: "plus") }.padding(.top, 8).disabled(store.modes.count >= 4).opacity(store.modes.count >= 4 ? 0.3 : 1)
                Spacer()
            }.padding(28).frame(width: 300).background(VoxlyColor.canvas)
            Divider().overlay(VoxlyColor.line)
            if let binding = Binding($draft) {
                ModeEditor(mode: binding, error: $error, save: save, store: store)
            } else { ContentUnavailableView("Select a mode", systemImage: "waveform", description: Text("Configure language, shortcut, instructions, and provider.")) }
        }.onAppear { selectedID = store.modes.first?.id; draft = selected }
    }
    func save() {
        guard let draft else { return }
        guard !draft.name.trimmingCharacters(in: .whitespaces).isEmpty else { error = "Name required"; return }
        guard let index = store.modes.firstIndex(where: { $0.id == draft.id }) else { return }
        store.modes[index] = draft; error = "Saved"
    }
    func deleteMode(_ mode: DictationMode) {
        guard store.modes.count > 1 else { return }
        guard let index = store.modes.firstIndex(where: { $0.id == mode.id }) else { return }
        store.modes.remove(at: index)
        if selectedID == mode.id { selectedID = store.modes.first?.id; draft = selected }
    }
}

struct ModeEditor: View {
    @Binding var mode: DictationMode
    @Binding var error: String
    let save: () -> Void
    let store: VoxlyStore
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 22) {
            Text("Edit mode").font(.title2.weight(.semibold))
            Field(label: "Name") { TextField("Name", text: $mode.name) }
            HStack(spacing: 14) { ShortcutRecorder(keyCode: $mode.shortcutKeyCode, store: store, modeID: mode.id).id(mode.id); Field(label: "Spoken language") { Picker("Spoken language", selection: $mode.language) { ForEach(DictationLanguage.allCases) { Text($0.rawValue).tag($0) } }.labelsHidden().frame(maxWidth: .infinity, alignment: .leading) } }
            Field(label: "Output language") { Picker("Output language", selection: $mode.outputLanguage) { ForEach(DictationOutputLanguage.allCases) { Text($0.rawValue).tag($0) } }.labelsHidden().frame(maxWidth: .infinity, alignment: .leading) }
            Field(label: "Text processing") { Picker("Text processing", selection: $mode.textProcessingProvider) { ForEach(TextProcessingProvider.allCases) { Text($0.name).tag($0) } }.labelsHidden().frame(maxWidth: .infinity, alignment: .leading) }
            if mode.textProcessingProvider.sendsTextExternally {
                Label("External processing: after local transcription, this mode sends the transcript, instructions, and vocabulary to GitHub Copilot CLI. Audio stays on this Mac.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.orange).padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 7))
            }
            Field(label: mode.textProcessingProvider.sendsTextExternally ? "Instructions" : "Local instructions") { TextEditor(text: $mode.instructions).font(.body).scrollContentBackground(.hidden).frame(minHeight: 145).padding(8).background(VoxlyColor.inset, in: RoundedRectangle(cornerRadius: 7)).overlay(RoundedRectangle(cornerRadius: 7).stroke(VoxlyColor.line)) }
            VStack(alignment: .leading, spacing: 5) {
                Field(label: "Vocabulary") { TextEditor(text: $mode.vocabulary).font(.body).scrollContentBackground(.hidden).frame(minHeight: 72).padding(8).background(VoxlyColor.inset, in: RoundedRectangle(cornerRadius: 7)).overlay(RoundedRectangle(cornerRadius: 7).stroke(VoxlyColor.line)) }
                Text(mode.textProcessingProvider.sendsTextExternally ? "Names, products and jargon to preserve, comma separated. Sent with the transcript when this external mode runs." : "Names, products and jargon to preserve during transcription and translation, comma separated. Stays on this Mac.").font(.caption).foregroundStyle(VoxlyColor.muted)
            }
            HStack { VStack(alignment: .leading, spacing: 2) { Text("Output").font(.caption.weight(.medium)).foregroundStyle(VoxlyColor.muted); Text("Insert automatically; clipboard as fallback").font(.subheadline) }; Spacer(); Toggle("", isOn: $mode.automaticInsert).labelsHidden().toggleStyle(.switch) }
                .padding(12).background(VoxlyColor.raised, in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(VoxlyColor.line))
            HStack { if !error.isEmpty { Text(error).font(.caption).foregroundStyle(error == "Saved" ? .green : .orange) }; Spacer(); Button("Save mode", action: save).buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction) }
        }.padding(30) }
    }
}

struct Field<Content: View>: View { let label: String; @ViewBuilder let content: Content; var body: some View { VStack(alignment: .leading, spacing: 7) { Text(label.uppercased()).font(.system(size: 10, weight: .semibold)).tracking(0.8).foregroundStyle(VoxlyColor.muted); content.textFieldStyle(.plain).padding(10).background(VoxlyColor.inset, in: RoundedRectangle(cornerRadius: 7)).overlay(RoundedRectangle(cornerRadius: 7).stroke(VoxlyColor.line)) } } }

/// Pure, deterministic history presentation logic kept apart from the views so it can be
/// unit tested without SwiftUI or the real clock. Never reads `Date()` itself.
enum HistoryPresentation {
    static func filteredEntries(_ entries: [HistoryEntry], query: String) -> [HistoryEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return entries }
        return entries.filter {
            $0.finalText.localizedCaseInsensitiveContains(trimmed) || $0.rawText.localizedCaseInsensitiveContains(trimmed)
        }
    }

    /// Buckets by calendar day and sorts groups and entries newest-first, regardless of input order.
    static func groupedByDay(_ entries: [HistoryEntry], calendar: Calendar = .current) -> [HistoryDayGroup] {
        let buckets = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.createdAt) }
        return buckets.keys.sorted(by: >).map { day in
            let sorted = (buckets[day] ?? []).sorted { $0.createdAt > $1.createdAt }
            return HistoryDayGroup(day: day, entries: sorted)
        }
    }

    /// "Today"/"Yesterday" relative to the injected `now`, otherwise a locale-aware date.
    static func dayHeaderTitle(for day: Date, now: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "Today" }
        let startOfNow = calendar.startOfDay(for: now)
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: startOfNow), calendar.isDate(day, inSameDayAs: yesterday) {
            return "Yesterday"
        }
        return day.formatted(.dateTime.day().month().year())
    }
}

/// Identity is the calendar day itself, not a localized header string, so re-localization never breaks diffing.
struct HistoryDayGroup: Identifiable {
    let day: Date
    let entries: [HistoryEntry]
    var id: Date { day }
}

struct HistoryView: View {
    @ObservedObject var store: VoxlyStore
    @State private var query = ""
    @State private var selectedEntry: HistoryEntry?
    var groups: [HistoryDayGroup] { HistoryPresentation.groupedByDay(HistoryPresentation.filteredEntries(store.history, query: query)) }
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Local history").font(.title2.weight(.semibold))
                    Text("Text only. Audio is never preserved.").font(.caption).foregroundStyle(VoxlyColor.muted)
                }
                Spacer()
                if !store.history.isEmpty { Button("Delete all", role: .destructive) { store.clearHistory() } }
            }.padding(.horizontal, 28).padding(.top, 25)
            TextField("Search text", text: $query).textFieldStyle(.plain).padding(10).background(VoxlyColor.inset, in: RoundedRectangle(cornerRadius: 7)).overlay(RoundedRectangle(cornerRadius: 7).stroke(VoxlyColor.line)).padding(.horizontal, 28)
            if groups.isEmpty {
                Spacer()
                if store.history.isEmpty {
                    ContentUnavailableView("No transcriptions", systemImage: "text.quote", description: Text("Local results appear here."))
                } else {
                    ContentUnavailableView {
                        Label("No matches", systemImage: "magnifyingglass")
                    } description: {
                        Text("No history entries match \u{201C}\(query)\u{201D}.")
                    } actions: {
                        Button("Clear search") { query = "" }
                    }
                }
                Spacer()
            } else {
                let now = Date()
                List {
                    ForEach(groups) { group in
                        Section(HistoryPresentation.dayHeaderTitle(for: group.day, now: now)) {
                            ForEach(group.entries) { entry in
                                HistoryRow(entry: entry, openDetail: { selectedEntry = entry }, delete: { store.deleteHistory(entry) })
                            }.listRowBackground(VoxlyColor.base)
                        }
                    }
                }.scrollContentBackground(.hidden)
            }
        }
        .onChange(of: store.history.map(\.id)) { _, ids in
            // Reconciles the open sheet if its entry was removed elsewhere (e.g. "Delete all").
            if let current = selectedEntry?.id, !ids.contains(current) { selectedEntry = nil }
        }
        .sheet(item: $selectedEntry) { entry in
            HistoryDetailView(entry: entry, delete: {
                store.deleteHistory(entry)
                selectedEntry = nil
            })
        }
    }
}

struct HistoryRow: View {
    let entry: HistoryEntry
    let openDetail: () -> Void
    let delete: () -> Void
    @State private var copySucceeded: Bool?
    @State private var copyResetTask: Task<Void, Never>?

    private var copyIcon: String {
        switch copySucceeded {
        case true?: "checkmark"
        case false?: "exclamationmark.triangle"
        case nil: "doc.on.doc"
        }
    }

    private var copyAccessibilityLabel: String {
        switch copySucceeded {
        case true?: "Copied"
        case false?: "Copy failed"
        case nil: "Copy final text"
        }
    }

    /// Only reports success when the pasteboard actually accepted the string; a new copy cancels the pending reset.
    private func copyFinalText() {
        NSPasteboard.general.clearContents()
        copySucceeded = NSPasteboard.general.setString(entry.finalText, forType: .string)
        copyResetTask?.cancel()
        copyResetTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            copySucceeded = nil
        }
    }

    /// Icon, color, and spoken status per insertion outcome, kept together so visuals and VoiceOver can't drift apart.
    private var statusPresentation: (icon: String, color: Color, status: String) {
        switch entry.insertion {
        case .inserted: ("checkmark.circle.fill", .green, "Inserted")
        case .copied: ("doc.on.clipboard.fill", .blue, "Copied to clipboard")
        case .failed: ("exclamationmark.triangle.fill", .orange, "Failed to insert")
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button(action: openDetail) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: statusPresentation.icon).foregroundStyle(statusPresentation.color)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(entry.finalText).lineLimit(2)
                        HStack(spacing: 7) {
                            Text(entry.mode); Text("-"); Text(entry.createdAt, format: .dateTime.day().month().hour().minute()); Text("-"); Text(entry.language.rawValue)
                        }.font(.caption).foregroundStyle(VoxlyColor.muted)
                    }
                    Spacer(minLength: 0)
                }.contentShape(.rect)
            }.buttonStyle(.plain).accessibilityLabel("Open transcription details, \(statusPresentation.status)")
            Button(action: copyFinalText) { Image(systemName: copyIcon).frame(width: 24, height: 24).contentShape(.rect) }
                .buttonStyle(.borderless).foregroundStyle(VoxlyColor.muted).help("Copiar").accessibilityLabel(copyAccessibilityLabel)
            Button(action: delete) { Image(systemName: "trash").frame(width: 24, height: 24).contentShape(.rect) }
                .buttonStyle(.plain).foregroundStyle(VoxlyColor.muted).accessibilityLabel("Delete transcription")
        }.padding(.vertical, 7)
        .onDisappear { copyResetTask?.cancel() }
    }
}

struct HistoryDetailView: View {
    let entry: HistoryEntry
    let delete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var confirmation: CopyFeedback?
    @State private var confirmationTask: Task<Void, Never>?

    enum CopyKind { case final, raw }

    /// Which text was copied and whether the pasteboard actually accepted it, so the UI never claims success on failure.
    enum CopyFeedback: Equatable {
        case success(CopyKind)
        case failure(CopyKind)

        var kind: CopyKind {
            switch self {
            case .success(let kind), .failure(let kind): kind
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Transcription").font(.title2.weight(.semibold))
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.title3) }
                    .buttonStyle(.plain).foregroundStyle(VoxlyColor.muted).accessibilityLabel("Close")
            }
            HStack(spacing: 7) {
                Text(entry.mode); Text("-"); Text(entry.createdAt, format: .dateTime.day().month().year().hour().minute().second()); Text("-"); Text(entry.language.rawValue); Text("-"); Text(insertionLabel)
            }.font(.caption).foregroundStyle(VoxlyColor.muted)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    detailSection(title: "Final text", text: entry.finalText, kind: .final)
                    detailSection(title: "Raw transcript", text: entry.rawText, kind: .raw)
                }
            }
            HStack {
                Spacer()
                // Deletion is reported to the parent, which clears its selection and dismisses the sheet; no separate dismiss() here to avoid double-dismiss.
                Button("Delete", role: .destructive, action: delete).accessibilityLabel("Delete transcription")
            }
        }
        .padding(24)
        .frame(minWidth: 480, minHeight: 420)
        .onDisappear { confirmationTask?.cancel() }
    }

    private var insertionLabel: String {
        switch entry.insertion {
        case .inserted: "Inserted"
        case .copied: "Copied"
        case .failed: "Failed to insert"
        }
    }

    private func feedback(for kind: CopyKind) -> CopyFeedback? {
        confirmation?.kind == kind ? confirmation : nil
    }

    private func copyLabel(for feedback: CopyFeedback?, kind: CopyKind) -> String {
        switch feedback {
        case .success: "Copied"
        case .failure: "Copy failed"
        case nil: kind == .final ? "Copy final text" : "Copy raw transcript"
        }
    }

    private func copyIcon(for feedback: CopyFeedback?) -> String {
        switch feedback {
        case .success: "checkmark"
        case .failure: "exclamationmark.triangle"
        case nil: "doc.on.doc"
        }
    }

    @ViewBuilder
    private func detailSection(title: String, text: String, kind: CopyKind) -> some View {
        let currentFeedback = feedback(for: kind)
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title.uppercased()).font(.system(size: 10, weight: .semibold)).tracking(0.8).foregroundStyle(VoxlyColor.muted)
                Spacer()
                Button { copy(text, as: kind) } label: {
                    Label(copyLabel(for: currentFeedback, kind: kind), systemImage: copyIcon(for: currentFeedback))
                }.buttonStyle(.plain).font(.caption).accessibilityLabel(copyLabel(for: currentFeedback, kind: kind))
            }
            Text(text).textSelection(.enabled).padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(VoxlyColor.inset, in: RoundedRectangle(cornerRadius: 7))
        }
    }

    /// Cancels any pending clear before starting a new one, so an old timer can never clear a newer confirmation.
    /// Only reports success when the pasteboard actually accepted the string.
    private func copy(_ text: String, as kind: CopyKind) {
        NSPasteboard.general.clearContents()
        let succeeded = NSPasteboard.general.setString(text, forType: .string)
        confirmationTask?.cancel()
        confirmation = succeeded ? .success(kind) : .failure(kind)
        confirmationTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            if confirmation?.kind == kind { confirmation = nil }
        }
    }
}

struct DiagnosisView: View {
    @ObservedObject var store: VoxlyStore
    let coordinator: DictationCoordinator
    var body: some View { VStack(alignment: .leading, spacing: 24) { Text("Diagnostics").font(.title2.weight(.semibold)); Text("Voxly only enables dictation once permissions and local models are available.").foregroundStyle(VoxlyColor.muted)
        CheckRow(title: "Microphone", detail: "Captures voice while shortcut is held", ok: store.status.microphone, action: { Task { await coordinator.requestMicrophone() } })
        CheckRow(title: "Accessibility", detail: "Inserts result into the originally focused field", ok: store.status.accessibility, action: coordinator.requestAccessibility)
        CheckRow(title: "Local models", detail: "Whisper + refinement model in private storage", ok: store.status.models, actionLabel: "Open folder", action: { NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: ModelLocator.shared.installFolder) })
        VStack(alignment: .leading, spacing: 5) { Text("Models folder").font(.caption.weight(.medium)).foregroundStyle(VoxlyColor.muted); Text(ModelLocator.shared.installFolder).font(.system(.caption, design: .monospaced)).textSelection(.enabled) }.padding(12).background(VoxlyColor.inset, in: RoundedRectangle(cornerRadius: 8))
        Spacer()
    }.padding(30) }
}
struct CheckRow: View { let title: String; let detail: String; let ok: Bool; var actionLabel = "Allow"; let action: () -> Void; var body: some View { HStack(spacing: 14) { Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill").foregroundStyle(ok ? .green : .orange).font(.title3); VStack(alignment: .leading, spacing: 3) { Text(title).fontWeight(.medium); Text(detail).font(.caption).foregroundStyle(VoxlyColor.muted) }; Spacer(); if !ok { Button(actionLabel, action: action).buttonStyle(.bordered) } }.padding(13).background(VoxlyColor.raised, in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(VoxlyColor.line)) } }

struct ShortcutRecorder: View {
    @Binding var keyCode: Int
    let store: VoxlyStore
    let modeID: UUID
    @State private var isRecording = false
    @State private var error = ""
    @State private var monitor: Any?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            VStack(alignment: .leading, spacing: 7) {
                Text("GLOBAL SHORTCUT").font(.system(size: 10, weight: .semibold)).tracking(0.8).foregroundStyle(VoxlyColor.muted)
                Button {
                    guard !isRecording else { stopListening(); return }
                    isRecording = true; error = ""
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { beginListening() }
                } label: {
                    HStack(spacing: 6) {
                        Text(isRecording ? "Press key…" : DictationMode.name(for: keyCode))
                            .foregroundStyle(isRecording ? .green : VoxlyColor.ink)
                        if isRecording {
                            Image(systemName: "record.circle").foregroundStyle(.red).font(.caption)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .padding(10)
                .background(VoxlyColor.inset, in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(VoxlyColor.line))
            }
            if !error.isEmpty {
                Text(error).font(.caption).foregroundStyle(.orange)
            }
        }
        .onDisappear { stopListening() }
    }

    private func beginListening() {
        guard isRecording else { return }
        let m = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { event in
            guard self.isRecording else { self.stopListening(); return event }
            if event.type == .keyDown {
                let kc = Int(event.keyCode)
                if kc == 53 { // Escape
                    self.stopListening(); self.error = ""
                    return nil
                }
                self.error = "Press a modifier key (⌘ ⇧ ⌥ ⌃ Fn)"
                return event
            }
            let kc = Int(event.keyCode)
            guard DictationMode.modifierKeyCodes.contains(kc) else { return event }
            let flag = DictationMode.modifierFlag(for: kc)
            guard event.modifierFlags.contains(flag) else { return event }
            // Mark captured — remove monitor immediately to prevent stray captures
            self.stopListening()
            DispatchQueue.main.async { self.capture(kc) }
            return nil
        }
        monitor = m
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            guard self.isRecording else { return }
            self.stopListening(); self.error = "Timeout — press a modifier key"
        }
    }

    private func capture(_ kc: Int) {
        if store.shortcutKeyTaken(kc, excluding: modeID) {
            error = "Shortcut already in use by another mode"
        } else {
            keyCode = kc; error = ""
        }
    }

    private func stopListening() {
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
        isRecording = false
    }
}
