import Foundation
import UIKit

struct ExpenseItem: Identifiable, Codable, Equatable {
    let id: UUID
    var dateKey: String // Định dạng: yyyy-MM-dd
    var title: String
    var amount: Double
    var imageFileName: String?
    var createdAt: Date

    init(id: UUID = UUID(), dateKey: String, title: String, amount: Double, imageFileName: String? = nil, createdAt: Date = Date()) {
        self.id = id
        self.dateKey = dateKey
        self.title = title
        self.amount = amount
        self.imageFileName = imageFileName
        self.createdAt = createdAt
    }
}

class ExpenseStore: ObservableObject {
    @Published var items: [ExpenseItem] = []

    private let dataFileName = "expenses_data.json"

    init() {
        loadItems()
    }

    var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    var imagesDirectory: URL {
        let dir = documentsDirectory.appendingPathComponent("ExpensePhotos", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    func loadItems() {
        let fileURL = documentsDirectory.appendingPathComponent(dataFileName)
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([ExpenseItem].self, from: data) else {
            items = []
            return
        }
        items = decoded.sorted { $0.createdAt > $1.createdAt }
    }

    private func saveItems() {
        let fileURL = documentsDirectory.appendingPathComponent(dataFileName)
        if let encoded = try? JSONEncoder().encode(items) {
            try? encoded.write(to: fileURL, options: .atomic)
        }
    }

    func addExpense(date: Date, title: String, amount: Double, image: UIImage?) {
        let key = Self.dateKey(for: date)
        var savedFileName: String? = nil

        if let image = image, let jpegData = image.jpegData(compressionQuality: 0.72) {
            let fileName = "\(UUID().uuidString).jpg"
            let fileURL = imagesDirectory.appendingPathComponent(fileName)
            try? jpegData.write(to: fileURL, options: .atomic)
            savedFileName = fileName
        }

        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let newItem = ExpenseItem(
            dateKey: key,
            title: cleanTitle.isEmpty ? "Món đồ đã mua" : cleanTitle,
            amount: amount,
            imageFileName: savedFileName,
            createdAt: Date()
        )
        items.insert(newItem, at: 0)
        saveItems()
    }

    func deleteExpense(_ item: ExpenseItem) {
        if let fileName = item.imageFileName {
            let fileURL = imagesDirectory.appendingPathComponent(fileName)
            try? FileManager.default.removeItem(at: fileURL)
        }
        items.removeAll { $0.id == item.id }
        saveItems()
    }

    func loadImage(named fileName: String?) -> UIImage? {
        guard let fileName = fileName else { return nil }
        let fileURL = imagesDirectory.appendingPathComponent(fileName)
        return UIImage(contentsOfFile: fileURL.path)
    }

    func items(for date: Date) -> [ExpenseItem] {
        let key = Self.dateKey(for: date)
        return items.filter { $0.dateKey == key }
    }

    func totalAmount(for date: Date) -> Double {
        items(for: date).reduce(0) { $0 + $1.amount }
    }

    func items(inMonthOf date: Date) -> [ExpenseItem] {
        let prefix = Self.monthKey(for: date)
        return items.filter { $0.dateKey.hasPrefix(prefix) }
    }

    func totalAmount(inMonthOf date: Date) -> Double {
        items(inMonthOf: date).reduce(0) { $0 + $1.amount }
    }

    static func dateKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func monthKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM"
        return formatter.string(from: date)
    }

    static func formatVND(_ amount: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "."
        formatter.maximumFractionDigits = 0
        let str = formatter.string(from: NSNumber(value: amount)) ?? "0"
        return "\(str) ₫"
    }

    static func formatShortVND(_ amount: Double) -> String {
        if amount <= 0 { return "" }
        if amount >= 1_000_000 {
            let millions = amount / 1_000_000
            if millions.truncatingRemainder(dividingBy: 1) == 0 {
                return String(format: "%.0ftr", millions)
            } else {
                return String(format: "%.1ftr", millions)
            }
        } else if amount >= 1_000 {
            let thousands = amount / 1_000
            return String(format: "%.0fk", thousands)
        } else {
            return String(format: "%.0f", amount)
        }
    }
}
