import SwiftUI

// One price paid for several slabs, shared by market value to the exact cent.
struct LotSplitScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var total = "150.00"
    @State private var values = ["80.00", "65.00", "40.00"]

    private var shares: [LotSplit.Share] {
        guard let cents = Money.cents(fromText: total) else {
            return []
        }
        var items: [LotSplit.Item] = []
        for (index, text) in values.enumerated() {
            guard let value = Money.cents(fromText: text) else {
                return []
            }
            items.append(LotSplit.Item(key: "\(index)", compCents: value))
        }
        do {
            return try LotSplit.split(totalCents: cents, byComp: items)
        } catch {
            return []       // an amount is zero: the screen asks for it below
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Paid for the whole lot") {
                    MoneyBox(title: "Total", text: $total, identifier: "lotTotal")
                }
                Section("Market value of each slab") {
                    ForEach(values.indices, id: \.self) { index in
                        MoneyBox(title: "Slab \(index + 1)", text: $values[index], identifier: "lotValue\(index)")
                    }
                    Button("Add a slab") {
                        values.append("")
                    }
                }
                Section("Paid for each slab") {
                    if shares.isEmpty {
                        Text("Type a total and a market value for every slab.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(shares, id: \.key) { share in
                        LabeledContent("Slab \((Int(share.key) ?? 0) + 1)", value: Money.text(share.paidCents))
                    }
                }
            }
            .navigationTitle("Split a lot price")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
