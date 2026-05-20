import SwiftUI

struct AddExpenseView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: ExpenseStore

    @State private var title = ""
    @State private var descriptionText = ""
    @State private var amountText = ""
    @State private var selectedCategoryID: UUID?
    @State private var selectedSourceID: UUID?
    @State private var formErrorMessage: String?

    private var parsedAmount: Double? {
        Double(amountText.replacingOccurrences(of: ",", with: "."))
    }

    private var hasRequiredSetup: Bool {
        !store.categories.isEmpty && !store.sources.isEmpty
    }

    private var canSave: Bool {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDescription = descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)

        guard
            hasRequiredSetup,
            !trimmedTitle.isEmpty,
            !trimmedDescription.isEmpty,
            let amount = parsedAmount,
            let categoryID = selectedCategoryID,
            let sourceID = selectedSourceID
        else {
            return false
        }

        let categoryExists = store.categories.contains(where: { $0.id == categoryID })
        let sourceExists = store.sources.contains(where: { $0.id == sourceID })
        return amount > 0 && categoryExists && sourceExists
    }

    var body: some View {
        NavigationStack {
            Form {
                if !hasRequiredSetup {
                    Section("Setup Required") {
                        if store.categories.isEmpty {
                            Text("Create at least one category in Manage before adding transactions.")
                        }
                        if store.sources.isEmpty {
                            Text("Create at least one source in Manage before adding transactions.")
                        }
                    }
                }

                Section("Transaction") {
                    TextField("Title", text: $title)
                    TextField("Description", text: $descriptionText, axis: .vertical)
                        .lineLimit(2...4)
                    TextField("Amount", text: $amountText)
                        .keyboardType(.decimalPad)

                    if !store.categories.isEmpty {
                        Picker("Category", selection: $selectedCategoryID) {
                            ForEach(store.categories) { value in
                                Text(value.displayName).tag(Optional(value.id))
                            }
                        }
                    }

                    if !store.sources.isEmpty {
                        Picker("Source", selection: $selectedSourceID) {
                            ForEach(store.sources) { source in
                                Text(source.displayName).tag(Optional(source.id))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add Transaction")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveTransaction()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                syncSelections()
            }
            .onChange(of: store.categories) { _ in
                syncSelections()
            }
            .onChange(of: store.sources) { _ in
                syncSelections()
            }
            .alert(
                "Cannot Save Transaction",
                isPresented: Binding(
                    get: { formErrorMessage != nil },
                    set: { newValue in
                        if !newValue {
                            formErrorMessage = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(formErrorMessage ?? "")
            }
        }
    }

    private func syncSelections() {
        if let selectedCategoryID, !store.categories.contains(where: { $0.id == selectedCategoryID }) {
            self.selectedCategoryID = nil
        }
        if let selectedSourceID, !store.sources.contains(where: { $0.id == selectedSourceID }) {
            self.selectedSourceID = nil
        }

        if self.selectedCategoryID == nil {
            self.selectedCategoryID = store.categories.first?.id
        }
        if self.selectedSourceID == nil {
            self.selectedSourceID = store.sources.first?.id
        }
    }

    private func saveTransaction() {
        guard
            let amount = parsedAmount,
            let categoryID = selectedCategoryID,
            let sourceID = selectedSourceID
        else {
            return
        }

        do {
            try store.addExpense(
                title: title,
                description: descriptionText,
                amount: amount,
                categoryID: categoryID,
                sourceID: sourceID
            )
            dismiss()
        } catch {
            formErrorMessage = error.localizedDescription
        }
    }
}

#Preview {
    AddExpenseView(store: ExpenseStore())
}
