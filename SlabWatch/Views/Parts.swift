import SwiftUI

struct Panel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

struct MoneyBox: View {
    let title: String
    @Binding var text: String
    let identifier: String

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
            Spacer()
            Text("$")
                .foregroundStyle(.secondary)
            TextField("0.00", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 120)
                .accessibilityIdentifier(identifier)
        }
    }
}

// "+$16.00 profit" or "-$4.00 loss": a sign and a word, never the color alone.
struct ProfitText: View {
    let profitCents: Int
    let paidCents: Int

    var body: some View {
        Text(words)
            .foregroundStyle(profitCents >= 0 ? Color.green : Color.red)
    }

    private var words: String {
        let sign = profitCents >= 0 ? "+" : ""
        let word = profitCents >= 0 ? "profit" : "loss"
        var text = "\(sign)\(Money.text(profitCents)) \(word)"
        if let tenths = Pricing.profitTenths(profitCents: profitCents, paidCents: paidCents) {
            text += " · \(Pricing.percentText(tenths: tenths))"
        }
        return text
    }
}

struct SyncBadge: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 4) {
            if model.waitingCount > 0 {
                Image(systemName: "icloud.slash")
                Text("\(model.waitingCount) waiting")
            } else {
                Image(systemName: "checkmark.icloud")
                Text("Synced")
            }
        }
        .font(.caption)
        .foregroundStyle(model.waitingCount > 0 ? Color.orange : Color.secondary)
        .fixedSize()
        .padding(.horizontal, 6)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("syncBadge")
    }
}
