import SwiftUI

@main
struct TolkApp: App {
    var body: some Scene {
        WindowGroup {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Tolk").font(.largeTitle)
                    Text("Klaviaturani qo‘shish").font(.title2)
                    Text("Sozlamalar → Umumiy → Klaviatura → Klaviaturalar → Yangi klaviatura. Ro‘yxatdan Tolk’ni tanlang.")
                    Text("Yozish paytida globus tugmasi orqali Tolk’ga o‘ting.")
                        .foregroundStyle(.secondary)
                    Text("Shu yerda sinang").font(.headline).padding(.top, 6)
                    KeyboardPreview()
                        .frame(height: 334)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .padding(20)
            }
        }
    }
}

private struct KeyboardPreview: UIViewRepresentable {
    final class Coordinator {
        let session = TypingSession()
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIStackView {
        let field = UITextView()
        field.font = .preferredFont(forTextStyle: .title2)
        field.backgroundColor = .secondarySystemGroupedBackground
        field.accessibilityLabel = "Tolk sinov maydoni"
        field.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        field.inputView = UIView(frame: .zero)
        let keyboard = KeyboardSurface()
        let session = context.coordinator.session
        keyboard.onKey = { [weak field] key in
            guard let field else { return }
            if !field.isFirstResponder { field.becomeFirstResponder() }
            session.handle(key, in: field)
        }
        keyboard.heightAnchor.constraint(equalToConstant: 240).isActive = true

        let preview = UIStackView(arrangedSubviews: [field, keyboard])
        preview.axis = .vertical
        return preview
    }

    func updateUIView(_ preview: UIStackView, context: Context) {}
}
