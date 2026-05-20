import Foundation

enum SourceType: String, CaseIterable, Codable, Identifiable {
    case cash = "Cash"
    case cardCredit = "Card (CC)"
    case cardDebit = "Card (Debit)"
    case bank = "Bank"

    var id: String { rawValue }
}

struct Expense: Identifiable, Codable, Equatable {

    let id: UUID
    var title: String
    var details: String
    var amount: Double
    var categoryID: UUID
    var sourceID: UUID
    var date: Date

    init(
        id: UUID = UUID(),
        title: String,
        details: String,
        amount: Double,
        categoryID: UUID,
        sourceID: UUID,
        date: Date = .now
    ) {
        self.id = id
        self.title = title
        self.details = details
        self.amount = amount
        self.categoryID = categoryID
        self.sourceID = sourceID
        self.date = date
    }
}

struct Category: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var emoji: String

    init(id: UUID = UUID(), name: String, emoji: String) {
        self.id = id
        self.name = name
        self.emoji = emoji
    }

    var displayName: String {
        let trimmedEmoji = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedEmoji.isEmpty ? trimmedName : "\(trimmedEmoji) \(trimmedName)"
    }
}

struct Source: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var type: SourceType

    init(id: UUID = UUID(), name: String, type: SourceType) {
        self.id = id
        self.name = name
        self.type = type
    }

    var displayName: String {
        "\(name) - \(type.rawValue)"
    }
}
