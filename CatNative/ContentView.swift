import SwiftUI

struct ContentView: View {
    @StateObject private var supabaseService = SupabaseService.shared
    @EnvironmentObject var subscriptionService: SubscriptionService
    @State private var showOnboarding = true
    @State private var isLoading = true
    @State private var showSubscriptionScreen = false
    
    var body: some View {
        Group {
            if isLoading {
                AnyView(
                    VStack {
                        ProgressView()
                            .scaleEffect(1.5)
                        Text("Loading...")
                            .font(.headline)
                            .padding(.top)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemBackground))
                )
            } else if supabaseService.isAuthenticated {
                if supabaseService.isEmailConfirmed {
                    // Check if user is premium, if not show subscription screen first
                    if !subscriptionService.isPremiumActive {
                        AnyView(
                            SubscriptionScreen()
                                .environmentObject(LanguageService())
                                .environmentObject(subscriptionService)
                        )
                    } else {
                        AnyView(MainTabView())
                    }
                } else {
                    AnyView(EmailConfirmationView())
                }
            } else if showOnboarding {
                AnyView(OnboardingView(showOnboarding: $showOnboarding))
            } else {
                AnyView(AuthView())
            }
        }
        .onAppear {
            Task {
                await supabaseService.checkAuthStatus()
                await MainActor.run {
                    isLoading = false
                }
            }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(LanguageService())
        .environmentObject(UsageService())
        .environmentObject(SubscriptionService())
}
