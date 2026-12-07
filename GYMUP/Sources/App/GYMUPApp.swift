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
                            // 움직임 없는 로고 화면이라 길게 붙잡을 이유가 없다. 브랜드만 보이고 바로 넘어간다.
                            try? await Task.sleep(for: .seconds(0.6))
                            guard !Task.isCancelled else { return }
                            isShowingSplash = false
                        }
                } else if account.requiresSignIn {
                    AccountAuthView(account: account)
                        // 바깥 컨테이너도 키보드 영역을 무시해야 키보드가 올라올 때 화면 전체가 들썩이지 않는다.
                        .ignoresSafeArea(.keyboard)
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
            // Spotify를 깨워 재생을 시작한 뒤 돌아오는 URL로 원격 제어 연결을 이어받는다.
            .onOpenURL { url in SpotifyRemotePlayer.shared.handle(url) }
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
