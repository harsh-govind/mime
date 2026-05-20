import SwiftUI

struct ContentView: View {
    enum MainTab {
        case transactions
        case manage
    }

    private enum ActiveSheet: Identifiable {
        case addTransaction
        case createCategory
        case editCategory(Category)
        case createSource
        case editSource(Source)

        var id: String {
            switch self {
            case .addTransaction:
                return "add-transaction"
            case .createCategory:
                return "create-category"
            case .editCategory(let category):
                return "edit-category-\(category.id.uuidString)"
            case .createSource:
                return "create-source"
            case .editSource(let source):
                return "edit-source-\(source.id.uuidString)"
            }
        }
    }

    @StateObject private var store = ExpenseStore()
    @State private var selectedTab: MainTab = .transactions
    @State private var showingClearAllAlert = false
    @State private var activeSheet: ActiveSheet?
    @State private var actionMessage: String?

    private var totalText: String {
        currencyText(for: store.totalAmount)
    }

    var body: some View {
        NavigationStack {
            Group {
                switch selectedTab {
                case .transactions:
                    transactionsView
                case .manage:
                    manageView
                }
            }
            .navigationTitle(selectedTab == .transactions ? "Transactions" : "Manage")
        }
        .safeAreaInset(edge: .bottom) {
            MainBottomDrawer(selectedTab: $selectedTab) {
                activeSheet = .addTransaction
            }
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .addTransaction:
                AddExpenseView(store: store)
            case .createCategory:
                CategoryEditorView(title: "Create Category", initialName: "", initialEmoji: "") {
                    name,
                    emoji in
                    do {
                        try store.addCategory(name: name, emoji: emoji)
                        return nil
                    } catch {
                        return error.localizedDescription
                    }
                }
            case .editCategory(let category):
                CategoryEditorView(
                    title: "Edit Category",
                    initialName: category.name,
                    initialEmoji: category.emoji
                ) { name, emoji in
                    do {
                        try store.updateCategory(id: category.id, name: name, emoji: emoji)
                        return nil
                    } catch {
                        return error.localizedDescription
                    }
                }
            case .createSource:
                SourceEditorView(title: "Create Source", initialName: "", initialType: .cash) {
                    name,
                    type in
                    do {
                        try store.addSource(name: name, type: type)
                        return nil
                    } catch {
                        return error.localizedDescription
                    }
                }
            case .editSource(let source):
                SourceEditorView(
                    title: "Edit Source",
                    initialName: source.name,
                    initialType: source.type
                ) { name, type in
                    do {
                        try store.updateSource(id: source.id, name: name, type: type)
                        return nil
                    } catch {
                        return error.localizedDescription
                    }
                }
            }
        }
    }

    private var transactionsView: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Total Spent")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(totalText)
                    .font(.largeTitle.bold())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))

            if store.expenses.isEmpty {
                ContentUnavailableView(
                    "No transactions yet",
                    systemImage: "tray",
                    description: Text("Tap + to add your first transaction.")
                )
                .frame(maxHeight: .infinity)
            } else {
                List {
                    ForEach(store.expenses) { expense in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(expense.title)
                                    .font(.headline)

                                Text(expense.details)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)

                                Text("\(categoryLabel(for: expense)) - \(sourceLabel(for: expense))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)

                                Text(expense.date, format: .dateTime.day().month().year())
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }

                            Spacer()

                            Text(currencyText(for: expense.amount))
                                .fontWeight(.semibold)
                        }
                        .padding(.vertical, 4)
                    }
                    .onDelete(perform: store.deleteExpenses)
                }
                .listStyle(.plain)
            }
        }
        .padding(.horizontal)
    }

    private var manageView: some View {
        List {
            Section("Summary") {
                LabeledContent("Transactions", value: "\(store.expenses.count)")
                LabeledContent("Total Spent", value: totalText)
            }

            Section {
                if store.categories.isEmpty {
                    Text("No categories yet.")
                        .foregroundStyle(.secondary)
                }

                ForEach(store.categories) { category in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(category.displayName)
                            Spacer()
                            Text("\(store.transactionsCount(forCategoryID: category.id)) txns")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        if !store.canDeleteCategory(id: category.id) {
                            Text("Delete blocked: category has transactions.")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Edit") {
                            activeSheet = .editCategory(category)
                        }
                        .tint(.blue)

                        Button("Delete", role: .destructive) {
                            deleteCategory(category)
                        }
                    }
                }
            } header: {
                manageHeader(title: "Categories") {
                    activeSheet = .createCategory
                }
            }

            Section {
                if store.sources.isEmpty {
                    Text("No sources yet.")
                        .foregroundStyle(.secondary)
                }

                ForEach(store.sources) { source in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(source.name)
                                Text(source.type.rawValue)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(store.transactionsCount(forSourceID: source.id)) txns")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        if !store.canDeleteSource(id: source.id) {
                            Text("Delete blocked: source has transactions.")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Edit") {
                            activeSheet = .editSource(source)
                        }
                        .tint(.blue)

                        Button("Delete", role: .destructive) {
                            deleteSource(source)
                        }
                    }
                }
            } header: {
                manageHeader(title: "Sources") {
                    activeSheet = .createSource
                }
            }

            Section("Spend by Category") {
                if store.categories.isEmpty {
                    Text("Create categories to track spend by category.")
                        .foregroundStyle(.secondary)
                }

                ForEach(store.categories) { category in
                    LabeledContent(
                        category.displayName,
                        value: currencyText(for: store.totalForCategory(id: category.id))
                    )
                }
            }

            Section {
                Button("Clear All Transactions", role: .destructive) {
                    showingClearAllAlert = true
                }
                .disabled(store.expenses.isEmpty)
            }
        }
        .listStyle(.insetGrouped)
        .alert("Clear all transactions?", isPresented: $showingClearAllAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Clear", role: .destructive) {
                store.clearAll()
            }
        } message: {
            Text("This action cannot be undone.")
        }
        .alert(
            "Action Not Allowed",
            isPresented: Binding(
                get: { actionMessage != nil },
                set: { newValue in
                    if !newValue {
                        actionMessage = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(actionMessage ?? "")
        }
    }

    private func deleteCategory(_ category: Category) {
        do {
            try store.deleteCategory(id: category.id)
        } catch {
            actionMessage = error.localizedDescription
        }
    }

    private func deleteSource(_ source: Source) {
        do {
            try store.deleteSource(id: source.id)
        } catch {
            actionMessage = error.localizedDescription
        }
    }

    private func manageHeader(title: String, onAddTap: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
            Spacer()
            Button(action: onAddTap) {
                Label("Add", systemImage: "plus")
                    .labelStyle(.iconOnly)
            }
            .accessibilityLabel("Add \(title)")
        }
    }

    private func categoryLabel(for expense: Expense) -> String {
        store.category(for: expense)?.displayName ?? "Unknown Category"
    }

    private func sourceLabel(for expense: Expense) -> String {
        store.source(for: expense)?.displayName ?? "Unknown Source"
    }

    private func currencyText(for amount: Double) -> String {
        amount.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD"))
    }
}

private struct CategoryEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    let initialName: String
    let initialEmoji: String
    let onSave: (String, String) -> String?

    @State private var name: String
    @State private var emoji: String
    @State private var errorMessage: String?

    init(
        title: String,
        initialName: String,
        initialEmoji: String,
        onSave: @escaping (String, String) -> String?
    ) {
        self.title = title
        self.initialName = initialName
        self.initialEmoji = initialEmoji
        self.onSave = onSave
        _name = State(initialValue: initialName)
        _emoji = State(initialValue: initialEmoji)
    }

    private var canSubmit: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !emoji.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Category") {
                    TextField("Emoji", text: $emoji)
                    TextField("Name", text: $name)
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSubmit)
                }
            }
            .alert(
                "Unable to Save",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { newValue in
                        if !newValue {
                            errorMessage = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func save() {
        if let message = onSave(name, emoji) {
            errorMessage = message
            return
        }
        dismiss()
    }
}

private struct SourceEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    let initialName: String
    let initialType: SourceType
    let onSave: (String, SourceType) -> String?

    @State private var name: String
    @State private var type: SourceType
    @State private var errorMessage: String?

    init(
        title: String,
        initialName: String,
        initialType: SourceType,
        onSave: @escaping (String, SourceType) -> String?
    ) {
        self.title = title
        self.initialName = initialName
        self.initialType = initialType
        self.onSave = onSave
        _name = State(initialValue: initialName)
        _type = State(initialValue: initialType)
    }

    private var canSubmit: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Source") {
                    TextField("Name", text: $name)
                    Picker("Type", selection: $type) {
                        ForEach(SourceType.allCases) { sourceType in
                            Text(sourceType.rawValue).tag(sourceType)
                        }
                    }
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSubmit)
                }
            }
            .alert(
                "Unable to Save",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { newValue in
                        if !newValue {
                            errorMessage = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func save() {
        if let message = onSave(name, type) {
            errorMessage = message
            return
        }
        dismiss()
    }
}

private struct MainBottomDrawer: View {
    @Binding var selectedTab: ContentView.MainTab
    let onAddTap: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            DrawerTabButton(
                title: "Transactions",
                systemImage: "list.bullet.rectangle",
                isSelected: selectedTab == .transactions
            ) {
                selectedTab = .transactions
            }

            Button(action: onAddTap) {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(.blue, in: Circle())
                    .shadow(color: .blue.opacity(0.35), radius: 10, y: 4)
            }
            .accessibilityLabel("Add Transaction")

            DrawerTabButton(
                title: "Manage",
                systemImage: "slider.horizontal.3",
                isSelected: selectedTab == .manage
            ) {
                selectedTab = .manage
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.horizontal)
        .padding(.top, 4)
    }
}

private struct DrawerTabButton: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .semibold))
                Text(title)
                    .font(.caption)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .foregroundStyle(isSelected ? .blue : .secondary)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ContentView()
}
