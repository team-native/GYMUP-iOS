import SwiftUI

@main
struct GYMUPApp: App {
    @State private var isShowingSplash = true
    @AppStorage("onboarding.completed") private var hasCompletedOnboarding = false
    @State private var account: AccountSessionModel
    private let apiServiceContainer: APIServiceContainer?
    private let onboardingSubmissionService: OnboardingSubmissionServicing?
    private let restTimeService: ProfileRestTimeUpdating?

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--uitest-reset-onboarding") {
            UserDefaults.standard.removeObject(forKey: "onboarding.completed")
        }

        let apiServiceContainer = AppNetworking.makeAPIServiceContainer()
        self.apiServiceContainer = apiServiceContainer
        onboardingSubmissionService = Self.makeOnboardingSubmissionService(
            arguments: arguments,
            apiServiceContainer: apiServiceContainer
        )
        restTimeService = Self.isEphemeralUITest(arguments) ? nil : apiServiceContainer?.userSettings
        _account = State(initialValue: AccountSessionModel(
            session: AppNetworking.requiresAccountSignIn ? AppNetworking.accountSession : nil
        ))
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if isShowingSplash {
                    SplashView()
                        .task {
                            try? await Task.sleep(for: .seconds(1.5))
                            guard !Task.isCancelled else { return }
                            isShowingSplash = false
                        }
                } else if account.requiresSignIn {
                    AccountAuthView(account: account)
                        .transition(.opacity)
                } else if !hasCompletedOnboarding {
                    OnboardingFlowView(
                        submissionService: onboardingSubmissionService
                    ) {
                        hasCompletedOnboarding = true
                    }
                } else {
                    MainTabView(
                        restTimeService: restTimeService,
                        apiServiceContainer: apiServiceContainer
                    )
                }
            }
            .animation(GymupMotion.standard, value: account.isSignedIn)
            .environment(account)
            .preferredColorScheme(.dark)
        }
    }

    private static func isEphemeralUITest(_ arguments: [String]) -> Bool {
#if DEBUG
        arguments.contains("--uitest-ephemeral")
#else
        false
#endif
    }

    private static func makeOnboardingSubmissionService(
        arguments: [String],
        apiServiceContainer: APIServiceContainer?
    ) -> OnboardingSubmissionServicing? {
#if DEBUG
        if arguments.contains("--uitest-no-onboarding-service") {
            return nil
        }
        if arguments.contains("--uitest-ephemeral") {
            return UITestOnboardingSubmissionService(failsFirstRequest: arguments.contains("--uitest-onboarding-error"))
        }
#endif
        return apiServiceContainer?.onboarding
    }
}
