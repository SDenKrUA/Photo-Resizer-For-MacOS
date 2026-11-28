import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

@main
struct PhotoResizeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel.shared
    @StateObject private var preferences = AppPreferences.shared

    var body: some Scene {
        WindowGroup("PhotoResize") {
            MainView(model: model, preferences: preferences)
                .frame(minWidth: 720, idealWidth: 800, minHeight: 440, idealHeight: 500)
                .accentColor(.teal)
        }
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(preferences.text("Додати фотографії…", "Add Photos…")) { model.chooseInputs() }
                    .keyboardShortcut("o")
                    .disabled(model.isRunning || model.isScanning)
                Button(preferences.text("Додати папку…", "Add Folder…")) { model.chooseInputs(folders: true) }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
                    .disabled(model.isRunning || model.isScanning)
            }
        }
        Settings { PreferencesView(preferences: preferences) }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        AppModel.shared.add(urls)
        application.activate(ignoringOtherApps: true)
        application.windows.first { $0.title == "PhotoResize" }?.makeKeyAndOrderFront(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let model = AppModel.shared
        guard model.isRunning else { return .terminateNow }
        let p = AppPreferences.shared
        let alert = NSAlert()
        alert.messageText = p.text("Зупинити обробку й вийти?", "Stop processing and quit?")
        alert.informativeText = p.text("Уже створені фотографії залишаться в папці результатів.",
                                       "Photos already created will remain in the output folder.")
        alert.addButton(withTitle: p.text("Продовжити обробку", "Keep Processing"))
        alert.addButton(withTitle: p.text("Зупинити й вийти", "Stop and Quit"))
        guard alert.runModal() == .alertSecondButtonReturn else { return .terminateCancel }
        model.cancel()
        Task {
            await model.processingTask?.value
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

private struct MainView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var preferences: AppPreferences
    @State private var isDropTarget = false

    private var busy: Bool { model.isRunning || model.isScanning }
    private func t(_ uk: String, _ en: String) -> String { preferences.text(uk, en) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(t("Фотографії", "Photos")).font(.title2.weight(.semibold))
                        Spacer()
                        Text("\(model.files.count)")
                            .font(.system(.subheadline, design: .rounded).weight(.medium))
                            .foregroundColor(.secondary)
                    }
                    if model.files.isEmpty {
                        emptyState
                    } else {
                        fileList
                    }
                    if model.isScanning {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text(t("Перевіряю файли…", "Reading files…")).foregroundColor(.secondary)
                        }
                    }
                    if model.duplicateCount > 0 {
                        Text(t("Повторні файли не додано: ", "Duplicate files ignored: ") + "\(model.duplicateCount)")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(isDropTarget ? Color.teal.opacity(0.08) : Color(nsColor: .textBackgroundColor))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(isDropTarget ? Color.teal : .clear, lineWidth: 2).padding(8))
                .onDrop(of: [.fileURL], isTargeted: $isDropTarget, perform: receiveDrop)

                Divider()
                optionsPanel
            }
            Divider()
            footer
        }
        .toolbar {
            ToolbarItemGroup(placement: .automatic) {
                Button(action: { model.chooseInputs() }) {
                    Label(t("Додати фото", "Add Photos"), systemImage: "plus")
                }
                .help(t("Додати фотографії (⌘O)", "Add photos (⌘O)"))
                .disabled(busy)
                Button(action: { model.chooseInputs(folders: true) }) {
                    Label(t("Додати папку", "Add Folder"), systemImage: "folder.badge.plus")
                }
                .disabled(busy)
                Button(action: model.clear) {
                    Label(t("Очистити", "Clear"), systemImage: "trash")
                }
                .disabled(busy || (model.files.isEmpty && model.issues.isEmpty))
                settingsButton
            }
        }
        .alert(t("PhotoResize", "PhotoResize"), isPresented: Binding(
            get: { model.notice != nil }, set: { if !$0 { model.notice = nil } }
        )) {
            Button("OK") { model.notice = nil }
        } message: { Text(model.notice ?? "") }
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 60, weight: .ultraLight))
                .foregroundStyle(.teal)
                .accessibilityHidden(true)
            VStack(spacing: 7) {
                Text(t("Перетягни фотографії сюди", "Drop your photos here"))
                    .font(.title3.weight(.medium))
                    .multilineTextAlignment(.center)
                Text(t("JPEG, PNG, HEIC · файли та папки", "JPEG, PNG, HEIC · files and folders"))
                    .font(.subheadline).foregroundColor(.secondary)
            }
            Button(t("Обрати фотографії…", "Choose Photos…")) { model.chooseInputs() }
                .controlSize(.large)
                .disabled(busy)
            Spacer()
            Text(t("Оригінали залишаються без змін", "Your originals stay untouched"))
                .font(.caption).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var fileList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(model.files, id: \.self) { file in
                    FileRow(url: file, result: model.results[file], preferences: preferences,
                            canRemove: !busy, remove: { model.remove(file) })
                    if file != model.files.last { Divider().padding(.leading, 62) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var optionsPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text(t("Параметри", "Export Options")).font(.headline)
                VStack(alignment: .leading, spacing: 9) {
                    Text(t("Довша сторона", "Longest edge")).font(.subheadline.weight(.medium))
                    Picker(t("Розмір", "Size"), selection: $model.selectedSize) {
                        ForEach(AppPreferences.sizes, id: \.self) { size in Text("\(size) px").tag(size) }
                        Text(t("Власний розмір", "Custom size")).tag(0)
                    }.labelsHidden()
                    if model.selectedSize == 0 {
                        HStack {
                            TextField(t("Пікселі", "Pixels"), text: $model.customSize)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityLabel(t("Власний розмір у пікселях", "Custom size in pixels"))
                            Text("px").foregroundColor(.secondary)
                        }
                        if model.targetSize == nil {
                            Text(t("Введи ціле число від 1 до 2147483647.", "Enter a whole number from 1 to 2147483647."))
                                .font(.caption).foregroundColor(.red).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Text(t("Пропорції зберігаються. Менші фото не збільшуються.",
                           "Keeps proportions. Smaller photos are never enlarged."))
                        .font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 9) {
                    Text(t("Якість JPEG", "JPEG quality")).font(.subheadline.weight(.medium))
                    Picker(t("Якість JPEG", "JPEG quality"), selection: $model.quality) {
                        ForEach(AppPreferences.qualities, id: \.self) { value in Text("\(value)%").tag(value) }
                    }.labelsHidden()
                    Text(t("Усі результати зберігаються як JPEG.", "All photos are exported as JPEG."))
                        .font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                VStack(alignment: .leading, spacing: 9) {
                    Label(t("Зберегти в", "Save to"), systemImage: "folder")
                        .font(.subheadline.weight(.medium))
                    Text(model.targetSize == nil ? "—" : model.outputDirectory.lastPathComponent)
                        .font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    Text(model.outputRoot.path)
                        .font(.caption).foregroundColor(.secondary)
                        .lineLimit(3).truncationMode(.middle)
                        .help(model.outputRoot.path)
                    Button(t("Змінити папку…", "Change Folder…"), action: model.chooseOutput)
                        .font(.caption)
                }
                Button(t("Використати типові параметри", "Use Default Options"), action: model.useDefaults)
                    .font(.caption)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .disabled(busy)
        .frame(width: 248)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !model.issues.isEmpty {
                DisclosureGroup(t("Не вдалося додати: \(model.issues.count)", "Could not add: \(model.issues.count)")) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(model.issues.enumerated()), id: \.offset) { _, issue in
                                Text("\(issue.url.lastPathComponent): \(preferences.diagnostic(issue.message))")
                                    .font(.caption).textSelection(.enabled)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.frame(maxHeight: 80)
                }.font(.caption).foregroundColor(.secondary)
            }
            HStack(spacing: 16) {
                if model.isRunning {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(model.completedCount) / \(model.files.count) · \(model.currentFile)")
                            .font(.caption).lineLimit(1).truncationMode(.middle)
                        ProgressView(value: Double(model.completedCount), total: Double(max(1, model.files.count)))
                            .progressViewStyle(.linear)
                    }
                    Spacer(minLength: 8)
                    Button(t("Зупинити", "Stop"), action: model.cancel)
                } else {
                    VStack(alignment: .leading, spacing: 5) {
                        if model.hasFinished {
                            Label(model.cancelledCount > 0 ? t("Обробку зупинено", "Processing stopped") : t("Готово", "Finished"),
                                  systemImage: model.cancelledCount > 0 ? "stop.circle" : "checkmark.circle")
                                .font(.subheadline.weight(.medium))
                            Text(t("Створено: \(model.createdCount) · Пропущено: \(model.skippedCount) · Помилки: \(model.failedCount)",
                                   "Created: \(model.createdCount) · Skipped: \(model.skippedCount) · Errors: \(model.failedCount)"))
                                .font(.caption).foregroundColor(.secondary)
                        } else {
                            Text(t("Зменшення фотографій без зайвих кроків", "Smaller photos, ready to share"))
                                .font(.subheadline)
                            Text(t("Оригінали залишаються без змін", "Your originals stay untouched"))
                                .font(.caption).foregroundColor(.secondary)
                        }
                    }
                    Spacer(minLength: 8)
                    if model.hasOutput {
                        Button(t("Відкрити папку", "Open Folder"), action: model.showOutput)
                    }
                    resizeButton
                }
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 16)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder private var resizeButton: some View {
        let title = t("Зменшити", "Resize")
        if #available(macOS 26.0, *) {
            Button(action: model.start) { Label(title, systemImage: "arrow.down.right.and.arrow.up.left") }
                .buttonStyle(.glassProminent).controlSize(.large)
                .disabled(busy || model.files.isEmpty || model.targetSize == nil)
                .keyboardShortcut(.return, modifiers: .command)
        } else {
            Button(action: model.start) { Label(title, systemImage: "arrow.down.right.and.arrow.up.left") }
                .buttonStyle(.borderedProminent).controlSize(.large)
                .disabled(busy || model.files.isEmpty || model.targetSize == nil)
                .keyboardShortcut(.return, modifiers: .command)
        }
    }

    @ViewBuilder private var settingsButton: some View {
        if #available(macOS 14.0, *) {
            SettingsLink { Label(t("Налаштування", "Settings"), systemImage: "gearshape") }
        } else {
            Button {
                if #available(macOS 13.0, *) {
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                } else {
                    NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
                }
            } label: { Label(t("Налаштування", "Settings"), systemImage: "gearshape") }
        }
    }

    private func receiveDrop(_ providers: [NSItemProvider]) -> Bool {
        guard !busy else { return false }
        Task {
            var urls: [URL] = []
            var failures = 0
            for provider in providers {
                let url: URL? = await withCheckedContinuation { continuation in
                    _ = provider.loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url) }
                }
                if let url { urls.append(url) } else { failures += 1 }
            }
            model.add(urls)
            if failures > 0 {
                model.notice = t("Не вдалося отримати шляхи файлів: \(failures). Спробуй додати їх кнопкою «Додати фото».",
                                 "Could not read \(failures) dropped file URLs. Try the Add Photos button.")
            }
        }
        return true
    }
}

private struct FileRow: View {
    let url: URL
    let result: ResizeResult?
    @ObservedObject var preferences: AppPreferences
    let canRemove: Bool
    let remove: () -> Void
    @State private var thumbnail: NSImage?

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor))
                if let thumbnail {
                    Image(nsImage: thumbnail).resizable().scaledToFit().padding(2)
                } else {
                    Image(systemName: "photo").foregroundColor(.secondary)
                }
            }.frame(width: 48, height: 48).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(url.lastPathComponent).font(.subheadline.weight(.medium)).lineLimit(1).truncationMode(.middle)
                if let result {
                    Text(outcomeText(result.outcome)).font(.caption)
                        .foregroundColor(result.outcome == .failed ? .red : .secondary)
                        .help(result.message.map(preferences.diagnostic) ?? outcomeText(result.outcome))
                    if let message = result.message, result.outcome == .failed {
                        Text(preferences.diagnostic(message)).font(.caption).foregroundColor(.secondary).lineLimit(2).textSelection(.enabled)
                    }
                } else {
                    Text(url.deletingLastPathComponent().lastPathComponent)
                        .font(.caption).foregroundColor(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if result?.outcome == .created {
                Image(systemName: "checkmark.circle.fill").foregroundColor(.teal)
                    .accessibilityLabel(outcomeText(.created))
            } else if canRemove {
                Button(action: remove) { Image(systemName: "xmark").font(.caption).foregroundColor(.secondary) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(preferences.text("Вилучити ", "Remove ") + url.lastPathComponent)
            }
        }
        .padding(.vertical, 10)
        .help(url.path)
        .task(id: url) {
            let image = await Task.detached(priority: .utility) {
                guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil as CGImage? }
                return CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 96
                ] as CFDictionary)
            }.value
            if let image, !Task.isCancelled { thumbnail = NSImage(cgImage: image, size: .zero) }
        }
    }

    private func outcomeText(_ outcome: ResizeOutcome) -> String {
        let p = preferences
        switch outcome {
        case .created: return p.text("Збережено", "Saved")
        case .smaller: return p.text("Уже достатньо мале", "Already small enough")
        case .alreadyResized: return p.text("Уже зменшене фото", "Previously resized photo")
        case .existing: return p.text("Результат уже існує", "Output already exists")
        case .unsupported: return p.text("Непідтримуваний або нечитабельний файл", "Unsupported or unreadable file")
        case .failed: return p.text("Не вдалося обробити", "Could not process")
        case .cancelled: return p.text("Не оброблено — зупинено", "Not processed — stopped")
        }
    }
}

private struct PreferencesView: View {
    @ObservedObject var preferences: AppPreferences
    @State private var confirmReset = false

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text(preferences.text("Налаштування", "Settings")).font(.title2.weight(.semibold))
            Form {
                Picker(preferences.text("Мова", "Language"), selection: $preferences.language) {
                    Text("Українська").tag("uk")
                    Text("English").tag("en")
                }
                TextField(preferences.text("Типовий розмір, px", "Default size, px"), text: $preferences.defaultSize)
                    .textFieldStyle(.roundedBorder)
                if Int(preferences.defaultSize).map({ $0 > 0 && $0 <= Int(Int32.max) }) != true {
                    Text(preferences.text("Введи додатне ціле число.", "Enter a positive whole number."))
                        .font(.caption).foregroundColor(.red)
                }
                Picker(preferences.text("Типова якість JPEG", "Default JPEG quality"), selection: $preferences.defaultQuality) {
                    ForEach(AppPreferences.qualities, id: \.self) { value in Text("\(value)%").tag(value) }
                }
            }
            Text(preferences.text("Типові параметри застосовуються після запуску або кнопкою «Використати типові параметри».",
                                  "Defaults apply when the app starts or when you choose Use Default Options."))
                .font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider()
            Button(preferences.text("Скинути налаштування…", "Reset Settings…")) { confirmReset = true }
        }
        .padding(28).frame(width: 420)
        .alert(preferences.text("Скинути налаштування?", "Reset settings?"), isPresented: $confirmReset) {
            Button(preferences.text("Скасувати", "Cancel"), role: .cancel) {}
            Button(preferences.text("Скинути", "Reset"), role: .destructive) { preferences.reset() }
        } message: {
            Text(preferences.text("Українська мова, 640 px, якість JPEG 90%.", "Ukrainian, 640 px, JPEG quality 90%."))
        }
    }
}
