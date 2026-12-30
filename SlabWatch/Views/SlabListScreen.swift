import SwiftUI

struct SlabListScreen: View {
    @Environment(AppModel.self) private var model
    @State private var showSold = false
    @State private var search = ""

    private var shown: [Slab] {
        let group = showSold ? model.sold : model.inHand
        let words = search.trimmingCharacters(in: .whitespaces)
        if words.isEmpty {
            return group
        }
        return group.filter { $0.cardName.localizedCaseInsensitiveContains(words) || $0.cert.contains(words) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Show", selection: $showSold) {
                        Text("In hand").tag(false)
                        Text("Sold").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                Section {
                    totals
                }
                Section {
                    ForEach(shown) { slab in
                        NavigationLink(value: slab.id) {
                            row(slab)
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "Name or cert")
            .navigationTitle("My slabs")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { SyncBadge() }
            }
            .navigationDestination(for: String.self) { id in
                SlabCardScreen(slabID: id)
            }
        }
    }

    private var totals: some View {
        let sums = SlabTotals.of(shown)
        return HStack {
            total("Slabs", "\(sums.count)")
            Spacer()
            total("Paid", Money.text(sums.paidCents))
            Spacer()
            if showSold {
                total("Profit", Money.text(sums.profitCents))
            } else {
                total("Market", Money.text(sums.marketCents))
            }
        }
    }

    private func total(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .monospacedDigit()
        }
    }

    private func row(_ slab: Slab) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(slab.cardName)
                    .font(.headline)
                Text("\(slab.grader) \(slab.grade) · \(slab.cert)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(Money.text(slab.paidCents))
                    .monospacedDigit()
                if let profit = slab.profitCents {
                    ProfitText(profitCents: profit, paidCents: slab.paidCents)
                        .font(.caption)
                } else if let market = slab.marketCents {
                    Text("Market \(Money.text(market))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("No market value")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
    }
}
