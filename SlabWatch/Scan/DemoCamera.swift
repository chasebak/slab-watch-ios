import SwiftUI

// The simulator has no camera, so this shows made-up slabs to "point" at. The label is drawn to a real picture,
// and that picture goes through the same text recognition and label rules as a photo from the camera.
struct DemoCamera: View {
    let isReading: Bool
    let onPhoto: (UIImage) -> Void
    @State private var index = 0

    var body: some View {
        VStack(spacing: 14) {
            TabView(selection: $index) {
                ForEach(Array(DemoData.labels.enumerated()), id: \.offset) { position, label in
                    DemoSlab(label: label)
                        .tag(position)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .frame(height: 440)
            .accessibilityIdentifier("demoCamera")

            Button {
                take()
            } label: {
                Group {
                    if isReading {
                        ProgressView().tint(.black)
                    } else {
                        Label("Scan this slab", systemImage: "camera.viewfinder")
                    }
                }
                .font(.headline)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isReading)
            .accessibilityIdentifier("scanButton")
        }
    }

    private func take() {
        let renderer = ImageRenderer(content: DemoLabel(label: DemoData.labels[index]))
        renderer.scale = 4
        if let picture = renderer.uiImage {
            onPhoto(picture)
        }
    }
}

struct DemoLabel: View {
    let label: DemoData.Label

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 1) {
                Text(label.setLine)
                Text(label.name)
                Text(label.variety)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 1) {
                Text(label.cardNo)
                Text(label.gradeWords)
                Text(label.grade)
                Text(label.cert)
            }
        }
        .font(.system(size: 13, weight: .semibold))
        .lineLimit(1)
        .foregroundStyle(.black)
        .padding(12)
        .frame(width: 290, height: 92)
        .background(Color(white: 0.96))
    }
}

struct DemoSlab: View {
    let label: DemoData.Label

    var body: some View {
        VStack(spacing: 12) {
            DemoLabel(label: label)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            RoundedRectangle(cornerRadius: 10)
                .fill(LinearGradient(colors: [.lime.opacity(0.9), .teal, .indigo], startPoint: .topLeading,
                                     endPoint: .bottomTrailing))
                .overlay {
                    VStack(spacing: 10) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 54))
                        Text(label.name.capitalized)
                            .font(.title3.bold())
                        Text("Made-up card")
                            .font(.caption)
                    }
                    .foregroundStyle(.white)
                }
                .frame(width: 170, height: 210)
        }
        .padding(14)
        .background(Color(white: 0.16), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.25)))
        .padding(.bottom, 44)
    }
}
