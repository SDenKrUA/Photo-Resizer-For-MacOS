import AppKit
import Combine
import UniformTypeIdentifiers

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published private(set) var files: [URL] = []
    @Published private(set) var results: [URL: ResizeResult] = [:]
    @Published private(set) var issues: [ScanIssue] = []
    @Published private(set) var duplicateCount = 0
    @Published private(set) var isScanning = false
    @Published private(set) var isRunning = false
    @Published private(set) var hasFinished = false
    @Published private(set) var currentFile: String = ""
    @Published var notice: String?
    @Published var selectedSize: Int
    @Published var customSize: String
    @Published var quality: Int
    @Published var outputRoot = Bundle.main.bundleURL.deletingLastPathComponent()

    private var pendingInputs: [URL] = []
    private var lastOutputDirectory: URL?
    private(set) var processingTask: Task<Void, Never>?
    private let preferences = AppPreferences.shared

    private init() {
        let size = Int(AppPreferences.shared.defaultSize) ?? 640
        selectedSize = AppPreferences.sizes.contains(size) ? size : 0
        customSize = String(size)
        quality = AppPreferences.shared.defaultQuality
    }

    var targetSize: Int? {
        let value = selectedSize == 0 ? Int(customSize) : selectedSize
        guard let value, value > 0, value <= Int(Int32.max) else { return nil }
        return value
    }

    var outputDirectory: URL {
        outputRoot.appendingPathComponent("Resize \(targetSize ?? 0) q\(quality)", isDirectory: true)
    }

    var completedCount: Int { results.values.filter { $0.outcome != .cancelled }.count }
    var createdCount: Int { results.values.filter { $0.outcome == .created }.count }
    var hasOutput: Bool {
        results.values.contains { $0.outcome == .created || $0.outcome == .existing }
    }
    var failedCount: Int { results.values.filter { $0.outcome == .failed }.count + issues.count }
    var skippedCount: Int {
        results.values.filter {
            [.smaller, .alreadyResized, .existing, .unsupported].contains($0.outcome)
        }.count
    }
    var cancelledCount: Int { results.values.filter { $0.outcome == .cancelled }.count }

    func add(_ urls: [URL]) {
        guard !isRunning else {
            notice = preferences.text("Дочекайся завершення обробки, щоб додати нові файли.",
                                      "Wait for processing to finish before adding more files.")
            return
        }
        pendingInputs.append(contentsOf: urls)
        guard !isScanning else { return }
        isScanning = true
        Task {
            while !pendingInputs.isEmpty {
                let inputs = pendingInputs
                let existingFiles = files
                pendingInputs.removeAll()
                let scan = await Task.detached(priority: .userInitiated) {
                    ResizeEngine.scan(existingFiles + inputs)
                }.value
                if scan.files != files { hasFinished = false }
                files = scan.files
                results = results.filter { files.contains($0.key) }
                duplicateCount += scan.duplicates.count
                issues.append(contentsOf: scan.issues)
            }
            isScanning = false
        }
    }

    func chooseInputs(folders: Bool = false) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = !folders
        panel.canChooseDirectories = folders
        panel.allowsMultipleSelection = true
        panel.prompt = preferences.text("Додати", "Add")
        if !folders { panel.allowedContentTypes = [.jpeg, .png, .heic, .heif] }
        panel.begin { response in
            if response == .OK { self.add(panel.urls) }
        }
    }

    func chooseOutput() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = outputRoot
        panel.prompt = preferences.text("Обрати", "Choose")
        panel.message = preferences.text("Папку Resize буде створено в обраній папці.",
                                         "The Resize folder will be created inside this folder.")
        panel.begin { response in
            if response == .OK, let url = panel.url { self.outputRoot = url }
        }
    }

    func clear() {
        guard !isRunning, !isScanning else { return }
        files.removeAll()
        results.removeAll()
        issues.removeAll()
        duplicateCount = 0
        hasFinished = false
        notice = nil
    }

    func remove(_ url: URL) {
        guard !isRunning, !isScanning else { return }
        files.removeAll { $0 == url }
        results.removeValue(forKey: url)
        hasFinished = false
    }

    func start() {
        guard !isRunning, !isScanning, !files.isEmpty, let size = targetSize else { return }
        let options = ResizeOptions(targetSize: size, quality: quality, outputRoot: outputRoot)
        lastOutputDirectory = options.outputDirectory
        let batch = files
        results.removeAll()
        notice = nil
        hasFinished = false
        isRunning = true
        processingTask = Task {
            for (index, file) in batch.enumerated() {
                if Task.isCancelled {
                    for remaining in batch[index...] {
                        results[remaining] = ResizeResult(input: remaining, output: nil,
                                                         outcome: .cancelled, message: nil)
                    }
                    break
                }
                currentFile = file.lastPathComponent
                let result = await Task.detached(priority: .userInitiated) {
                    ResizeEngine.resize(file, options: options)
                }.value
                results[file] = result
            }
            currentFile = ""
            isRunning = false
            hasFinished = true
        }
    }

    func cancel() { processingTask?.cancel() }

    func useDefaults() {
        let size = Int(preferences.defaultSize) ?? 640
        selectedSize = AppPreferences.sizes.contains(size) ? size : 0
        customSize = String(size)
        quality = preferences.defaultQuality
    }

    func showOutput() {
        guard let directory = lastOutputDirectory,
              FileManager.default.fileExists(atPath: directory.path) else { return }
        NSWorkspace.shared.open(directory)
    }
}
