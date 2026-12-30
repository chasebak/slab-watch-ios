import SwiftUI

// A slab that is not on the list yet. What the label said is filled in and marked; every box can be changed.
struct NewSlabForm: View {
    let cert: String
    let onSave: (Slab) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var boxes: LabelFill.Boxes
    @State private var paid = ""
    @State private var market = ""
    private let wasRead: Bool

    static let graders = ["PSA", "BGS", "CGC", "SGC"]

    init(cert: String, reading: LabelReading, onSave: @escaping (Slab) -> Void) {
        self.cert = cert
        self.onSave = onSave
        let empty = LabelFill.Boxes(cert: cert, grader: "PSA", graderChosen: false, cardName: "", cardNo: "", grade: "")
        let result = LabelFill.apply(reading, to: empty)
        _boxes = State(initialValue: result.boxes)
        wasRead = !result.filled.isEmpty
    }

    private var paidCents: Int? {
        guard let cents = Money.cents(fromText: paid), cents > 0 else {
            return nil
        }
        return cents
    }

    private var canSave: Bool {
        return paidCents != nil && !boxes.cardName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Cert", value: cert)
                    Picker("Grader", selection: $boxes.grader) {
                        ForEach(NewSlabForm.graders, id: \.self) { grader in
                            Text(grader).tag(grader)
                        }
                    }
                    box("Card name", text: $boxes.cardName, identifier: "nameBox")
                    box("Card #", text: $boxes.cardNo, identifier: "numberBox")
                    box("Grade", text: $boxes.grade, identifier: "gradeBox")
                } footer: {
                    if wasRead {
                        Label("Filled in from the label", systemImage: "text.viewfinder")
                            .foregroundStyle(Color.lime)
                            .accessibilityIdentifier("fromLabel")
                    }
                }
                Section("Money") {
                    MoneyBox(title: "Paid", text: $paid, identifier: "paidBox")
                    MoneyBox(title: "Market value", text: $market, identifier: "newMarketBox")
                }
                if let cents = Money.cents(fromText: market), cents > 0 {
                    Section("Most to pay") {
                        ForEach(Pricing.steps, id: \.self) { step in
                            LabeledContent("For \(Pricing.stepText(step)) profit",
                                           value: Money.text(Pricing.buyCheck(marketCents: cents, stepBP: step) ?? 0))
                        }
                    }
                }
            }
            .navigationTitle("New slab")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!canSave)
                        .accessibilityIdentifier("saveSlab")
                }
            }
        }
    }

    private func box(_ label: String, text: Binding<String>, identifier: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField(label, text: text)
                .multilineTextAlignment(.trailing)
                .accessibilityIdentifier(identifier)
        }
    }

    private func save() {
        guard let cents = paidCents else {
            return
        }
        let slab = Slab(cert: cert, grader: boxes.grader, cardName: boxes.cardName, cardNo: boxes.cardNo,
                        grade: boxes.grade, paidCents: cents, marketCents: Money.cents(fromText: market),
                        dayIn: DayDate.today().text)
        onSave(slab)
        dismiss()
    }
}
