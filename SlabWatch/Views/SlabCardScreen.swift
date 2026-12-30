import SwiftUI

struct SlabCardScreen: View {
    let slabID: String
    @Environment(AppModel.self) private var model
    @State private var tryPrice = ""
    @State private var market = ""
    @State private var showSell = false

    var body: some View {
        ScrollView {
            if let slab = model.slab(id: slabID) {
                VStack(spacing: 14) {
                    top(slab)
                    if let sale = slab.sale {
                        sold(slab, sale: sale)
                    } else {
                        ladder(slab)
                        marketPanel(slab)
                        tryPanel(slab)
                    }
                }
                .padding(.horizontal)
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle("Slab")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { SyncBadge() }
        }
        .safeAreaInset(edge: .bottom) {
            if let slab = model.slab(id: slabID), !slab.isSold {
                Button {
                    showSell = true
                } label: {
                    Text("Sold…")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal)
                .padding(.bottom, 8)
                .accessibilityIdentifier("soldButton")
            }
        }
        .sheet(isPresented: $showSell) {
            if let slab = model.slab(id: slabID) {
                SellSheet(slab: slab)
            }
        }
    }

    private func top(_ slab: Slab) -> some View {
        Panel {
            Text(slab.cardName)
                .font(.title2.bold())
                .accessibilityIdentifier("cardName")
            HStack {
                Text("\(slab.grader) \(slab.grade) · #\(slab.cardNo)")
                Spacer()
                Text("Cert \(slab.cert)")
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)
            Text("Paid")
                .foregroundStyle(.secondary)
            Text(Money.text(slab.paidCents))
                .font(.system(size: 46, weight: .bold, design: .rounded))
                .accessibilityIdentifier("paid")
        }
    }

    private func ladder(_ slab: Slab) -> some View {
        Panel {
            Text("Price to take")
                .font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 8) {
                GridRow {
                    Text("Profit")
                    Text("Cash")
                    Text("Online")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                ForEach(Pricing.steps, id: \.self) { step in
                    GridRow {
                        Text(Pricing.stepText(step))
                        Text(price(Pricing.cashPrice(paidCents: slab.paidCents, stepBP: step)))
                            .bold()
                        Text(price(Pricing.onlinePrice(paidCents: slab.paidCents, stepBP: step)))
                            .bold()
                    }
                    .monospacedDigit()
                }
            }
            Text("Online leaves room for a 15% selling fee.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func marketPanel(_ slab: Slab) -> some View {
        Panel {
            HStack {
                Text("Market value")
                Spacer()
                Text(price(slab.marketCents))
                    .bold()
                    .accessibilityIdentifier("marketValue")
            }
            MoneyBox(title: "New value", text: $market, identifier: "marketBox")
            if let cents = Money.cents(fromText: market), cents > 0 {
                Button("Save value") {
                    model.make(.setMarket(slabID: slab.id, cents: cents))
                    market = ""
                }
                .accessibilityIdentifier("saveMarket")
            }
        }
    }

    // the answer sits above the box, so the keyboard never covers it
    private func tryPanel(_ slab: Slab) -> some View {
        Panel {
            if let cents = Money.cents(fromText: tryPrice), cents > 0 {
                ForEach(SaleChannel.allCases, id: \.self) { channel in
                    HStack {
                        Text(channel.words)
                        Spacer()
                        ProfitText(profitCents: Pricing.moneyInHand(priceCents: cents, channel: channel) - slab.paidCents,
                                   paidCents: slab.paidCents)
                    }
                }
            }
            MoneyBox(title: "If I sell for", text: $tryPrice, identifier: "tryPrice")
        }
    }

    private func sold(_ slab: Slab, sale: Sale) -> some View {
        Panel {
            Text("Sold \(sale.day)")
                .font(.headline)
                .accessibilityIdentifier("soldLine")
            HStack {
                Text("\(Money.text(sale.priceCents)) · \(sale.channel.words)")
                Spacer()
                ProfitText(profitCents: slab.profitCents ?? 0, paidCents: slab.paidCents)
            }
            Button("Undo sale", role: .destructive) {
                model.make(.undoSale(slabID: slab.id))
            }
            .accessibilityIdentifier("undoSale")
        }
    }

    private func price(_ cents: Int?) -> String {
        guard let cents = cents else {
            return "–"
        }
        return Money.text(cents)
    }
}

struct SellSheet: View {
    let slab: Slab
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var price = ""
    @State private var channel = SaleChannel.cash

    private var priceCents: Int? {
        guard let cents = Money.cents(fromText: price), cents > 0 else {
            return nil
        }
        return cents
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(slab.cardName) {
                    MoneyBox(title: "Sold for", text: $price, identifier: "sellPrice")
                    Picker("How", selection: $channel) {
                        ForEach(SaleChannel.allCases, id: \.self) { way in
                            Text(way.words).tag(way)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                if let cents = priceCents {
                    Section {
                        ProfitText(profitCents: Pricing.moneyInHand(priceCents: cents, channel: channel) - slab.paidCents,
                                   paidCents: slab.paidCents)
                            .font(.title3.bold())
                    }
                }
            }
            .navigationTitle("Sold")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(priceCents == nil)
                        .accessibilityIdentifier("saveSale")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        guard let cents = priceCents else {
            return
        }
        let sale = Sale(priceCents: cents, channel: channel, day: DayDate.today().text)
        model.make(.sell(slabID: slab.id, sale: sale))
        dismiss()
    }
}
