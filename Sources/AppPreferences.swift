import Combine
import Foundation

@MainActor
final class AppPreferences: ObservableObject {
    static let shared = AppPreferences()
    static let sizes = [640, 1024, 1280, 1920]
    static let qualities = [30, 40, 50, 60, 70, 80, 90, 100]

    private let defaults = UserDefaults.standard

    @Published var language: String {
        didSet { defaults.set(language, forKey: "language") }
    }
    @Published var defaultSize: String {
        didSet {
            if let size = Int(defaultSize), size > 0, size <= Int(Int32.max) {
                defaults.set(String(size), forKey: "defaultSize")
            }
        }
    }
    @Published var defaultQuality: Int {
        didSet { defaults.set(String(defaultQuality), forKey: "defaultQuality") }
    }

    private init() {
        language = defaults.string(forKey: "language") == "en" ? "en" : "uk"
        let size = defaults.integer(forKey: "defaultSize")
        defaultSize = String(size > 0 ? size : 640)
        let quality = defaults.integer(forKey: "defaultQuality")
        defaultQuality = Self.qualities.contains(quality) ? quality : 90
    }

    func text(_ ukrainian: String, _ english: String) -> String {
        language == "en" ? english : ukrainian
    }

    func diagnostic(_ message: String) -> String {
        guard language != "en" else { return message }
        switch message {
        case "Only local files and folders are supported.": return "Підтримуються лише локальні файли та папки."
        case "Generated output folders are not processed.": return "Папки з попередніми результатами не обробляються."
        case "This item is not a regular file or folder.": return "Цей об’єкт не є звичайним файлом або папкою."
        case "The image could not be read.": return "Не вдалося прочитати зображення."
        case "The image could not be resized.": return "Не вдалося змінити розмір зображення."
        case "The output location is not a folder.": return "Місце для результатів не є папкою."
        case "The JPEG output could not be opened.": return "Не вдалося створити файл JPEG."
        case "The JPEG output could not be saved.": return "Не вдалося зберегти файл JPEG."
        case "Size must be positive, quality must be between 1 and 100, and output must be a local folder.":
            return "Розмір має бути додатним, якість — від 1 до 100, а місце збереження — локальною папкою."
        default: return message
        }
    }

    func reset() {
        language = "uk"
        defaultSize = "640"
        defaultQuality = 90
    }
}
