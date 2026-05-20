import Foundation

@MainActor
final class ExpenseStore: ObservableObject {
    enum StoreError: LocalizedError {
        case invalidTitle
        case invalidDescription
        case invalidAmount
        case categoryNotFound
        case sourceNotFound
        case emptyCategoryName
        case emptyCategoryEmoji
        case duplicateCategoryName
        case categoryInUse
        case emptySourceName
        case duplicateSourceName
        case sourceInUse
        case entityNotFound

        var errorDescription: String? {
            switch self {
            case .invalidTitle:
                return "Title is required."
            case .invalidDescription:
                return "Description is required."
            case .invalidAmount:
                return "Amount must be greater than zero."
            case .categoryNotFound:
                return "Selected category was not found."
            case .sourceNotFound:
                return "Selected source was not found."
            case .emptyCategoryName:
                return "Category name is required."
            case .emptyCategoryEmoji:
                return "Category emoji is required."
            case .duplicateCategoryName:
                return "Category name already exists."
            case .categoryInUse:
                return "This category is used by transactions and cannot be deleted."
            case .emptySourceName:
                return "Source name is required."
            case .duplicateSourceName:
                return "Source name already exists."
            case .sourceInUse:
                return "This source is used by transactions and cannot be deleted."
            case .entityNotFound:
                return "Requested item no longer exists."
            }
        }
    }

    private struct PersistedState: Codable {
        var expenses: [Expense]
        var categories: [Category]
        var sources: [Source]
    }

    @Published private(set) var expenses: [Expense] = []
    @Published private(set) var categories: [Category] = []
    @Published private(set) var sources: [Source] = []

    private let userDefaults: UserDefaults
    private let storageKey: String

    var totalAmount: Double {
        expenses.reduce(0) { $0 + $1.amount }
    }

    init(
        userDefaults: UserDefaults = .standard,
        storageKey: String = "mime.store.v2"
    ) {
        self.userDefaults = userDefaults
        self.storageKey = storageKey
        load()
    }

    func addExpense(
        title: String,
        description: String,
        amount: Double,
        categoryID: UUID,
        sourceID: UUID,
        date: Date = .now
    ) throws {
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleanedTitle.isEmpty else { throw StoreError.invalidTitle }
        guard !cleanedDescription.isEmpty else { throw StoreError.invalidDescription }
        guard amount > 0 else { throw StoreError.invalidAmount }
        guard categories.contains(where: { $0.id == categoryID }) else {
            throw StoreError.categoryNotFound
        }
        guard sources.contains(where: { $0.id == sourceID }) else {
            throw StoreError.sourceNotFound
        }

        expenses.insert(
            Expense(
                title: cleanedTitle,
                details: cleanedDescription,
                amount: amount,
                categoryID: categoryID,
                sourceID: sourceID,
                date: date
            ),
            at: 0
        )
        save()
    }

    func deleteExpenses(at offsets: IndexSet) {
        expenses.remove(atOffsets: offsets)
        save()
    }

    func clearAll() {
        expenses.removeAll()
        save()
    }

    func addCategory(name: String, emoji: String) throws {
        let cleanedName = normalize(name)
        let cleanedEmoji = normalize(emoji)

        guard !cleanedName.isEmpty else { throw StoreError.emptyCategoryName }
        guard !cleanedEmoji.isEmpty else { throw StoreError.emptyCategoryEmoji }
        guard !isCategoryNameTaken(cleanedName, excluding: nil) else {
            throw StoreError.duplicateCategoryName
        }

        categories.append(Category(name: cleanedName, emoji: cleanedEmoji))
        categories.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        save()
    }

    func updateCategory(id: UUID, name: String, emoji: String) throws {
        guard let index = categories.firstIndex(where: { $0.id == id }) else {
            throw StoreError.entityNotFound
        }

        let cleanedName = normalize(name)
        let cleanedEmoji = normalize(emoji)

        guard !cleanedName.isEmpty else { throw StoreError.emptyCategoryName }
        guard !cleanedEmoji.isEmpty else { throw StoreError.emptyCategoryEmoji }
        guard !isCategoryNameTaken(cleanedName, excluding: id) else {
            throw StoreError.duplicateCategoryName
        }

        categories[index].name = cleanedName
        categories[index].emoji = cleanedEmoji
        categories.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        save()
    }

    func canDeleteCategory(id: UUID) -> Bool {
        !expenses.contains(where: { $0.categoryID == id })
    }

    func deleteCategory(id: UUID) throws {
        guard let index = categories.firstIndex(where: { $0.id == id }) else {
            throw StoreError.entityNotFound
        }
        guard canDeleteCategory(id: id) else {
            throw StoreError.categoryInUse
        }

        categories.remove(at: index)
        save()
    }

    func addSource(name: String, type: SourceType) throws {
        let cleanedName = normalize(name)

        guard !cleanedName.isEmpty else { throw StoreError.emptySourceName }
        guard !isSourceNameTaken(cleanedName, excluding: nil) else {
            throw StoreError.duplicateSourceName
        }

        sources.append(Source(name: cleanedName, type: type))
        sources.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        save()
    }

    func updateSource(id: UUID, name: String, type: SourceType) throws {
        guard let index = sources.firstIndex(where: { $0.id == id }) else {
            throw StoreError.entityNotFound
        }

        let cleanedName = normalize(name)

        guard !cleanedName.isEmpty else { throw StoreError.emptySourceName }
        guard !isSourceNameTaken(cleanedName, excluding: id) else {
            throw StoreError.duplicateSourceName
        }

        sources[index].name = cleanedName
        sources[index].type = type
        sources.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        save()
    }

    func canDeleteSource(id: UUID) -> Bool {
        !expenses.contains(where: { $0.sourceID == id })
    }

    func deleteSource(id: UUID) throws {
        guard let index = sources.firstIndex(where: { $0.id == id }) else {
            throw StoreError.entityNotFound
        }
        guard canDeleteSource(id: id) else {
            throw StoreError.sourceInUse
        }

        sources.remove(at: index)
        save()
    }

    func transactionsCount(forCategoryID id: UUID) -> Int {
        expenses.filter { $0.categoryID == id }.count
    }

    func transactionsCount(forSourceID id: UUID) -> Int {
        expenses.filter { $0.sourceID == id }.count
    }

    func totalForCategory(id: UUID) -> Double {
        expenses
            .filter { $0.categoryID == id }
            .reduce(0) { $0 + $1.amount }
    }

    func category(for expense: Expense) -> Category? {
        categories.first(where: { $0.id == expense.categoryID })
    }

    func source(for expense: Expense) -> Source? {
        sources.first(where: { $0.id == expense.sourceID })
    }

    private func load() {
        guard let data = userDefaults.data(forKey: storageKey) else {
            expenses = []
            categories = []
            sources = []
            return
        }

        do {
            let state = try JSONDecoder().decode(PersistedState.self, from: data)
            expenses = state.expenses
            categories = state.categories
            sources = state.sources
        } catch {
            expenses = []
            categories = []
            sources = []
        }
    }

    private func save() {
        do {
            let state = PersistedState(expenses: expenses, categories: categories, sources: sources)
            let data = try JSONEncoder().encode(state)
            userDefaults.set(data, forKey: storageKey)
        } catch {
            assertionFailure("Unable to save expenses: \(error)")
        }
    }

    private func normalize(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func isCategoryNameTaken(_ name: String, excluding id: UUID?) -> Bool {
        categories.contains {
            $0.name.caseInsensitiveCompare(name) == .orderedSame && $0.id != id
        }
    }

    private func isSourceNameTaken(_ name: String, excluding id: UUID?) -> Bool {
        sources.contains {
            $0.name.caseInsensitiveCompare(name) == .orderedSame && $0.id != id
        }
    }
}
