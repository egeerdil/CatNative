import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var languageService: LanguageService
    @Binding var showOnboarding: Bool
    @State private var selection: Int = 0

    private let pages: [OnboardingPage] = [
        OnboardingPage(emoji: "🐱", titleKey: "app_title", subtitleKey: "app_subtitle"),
        OnboardingPage(emoji: "🎤", titleKey: "cat_translator_heading", subtitleKey: "cat_translator_onboarding_desc"),
        OnboardingPage(emoji: "📸", titleKey: "cat_mood_camera_heading", subtitleKey: "cat_mood_camera_onboarding_desc"),
        OnboardingPage(emoji: "🏥", titleKey: "health_tracker_heading", subtitleKey: "health_tracker_onboarding_desc")
    ]

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $selection) {
                ForEach(Array(pages.enumerated()), id: \.offset) { (index, page) in
                    OnboardingPageView(
                        emoji: page.emoji,
                        title: languageService.translate(page.titleKey),
                        subtitle: languageService.translate(page.subtitleKey)
                    )
                    .tag(index)
                }
            }
            .tabViewStyle(PageTabViewStyle(indexDisplayMode: .always))

            controls
                .padding()
                .background(Color(.systemBackground))
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button(action: goPrevious) {
                Text(languageService.translate("previous"))
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))
            }
            .disabled(selection == 0)

            Button(action: primaryAction) {
                Text(selection == pages.count - 1 ? languageService.translate("get_started") : languageService.translate("next"))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.orange))
            }
        }
    }

    private func goPrevious() {
        guard selection > 0 else { return }
        withAnimation { selection -= 1 }
    }

    private func primaryAction() {
        if selection < pages.count - 1 {
            withAnimation { selection += 1 }
        } else {
            showOnboarding = false
        }
    }
}

private struct OnboardingPage {
    let emoji: String
    let titleKey: String
    let subtitleKey: String
}

private struct OnboardingPageView: View {
    let emoji: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Text(emoji)
                .font(.system(size: 80))

            VStack(spacing: 8) {
                Text(title)
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)

                Text(subtitle)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

#Preview {
    StatefulPreviewWrapper(true) { binding in
        OnboardingView(showOnboarding: binding)
            .environmentObject(LanguageService())
    }
}

// Helper to preview a Binding
struct StatefulPreviewWrapper<Value>: View {
    @State var value: Value
    var content: (Binding<Value>) -> AnyView

    init(_ initialValue: Value, content: @escaping (Binding<Value>) -> some View) {
        _value = State(wrappedValue: initialValue)
        self.content = { binding in AnyView(content(binding)) }
    }

    var body: some View {
        content($value)
    }
}


