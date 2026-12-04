import Foundation

/// 앱 화면들이 서버 서비스를 얻는 한 곳.
///
/// - Release: 이메일 로그인 세션(`accountSession`)의 토큰으로 요청한다.
/// - Debug: 기본은 `local-user` 개발 토큰을 쓴다. 실행 인자 `--account-auth`를 주면 Release와 같은 계정 로그인을 쓴다.
enum AppNetworking {
    enum AuthMode: Equatable {
        case developmentToken
        case account
    }

    static let accountAuthLaunchArgument = "--account-auth"

    static func authMode(arguments: [String] = ProcessInfo.processInfo.arguments) -> AuthMode {
#if DEBUG
        arguments.contains(accountAuthLaunchArgument) ? .account : .developmentToken
#else
        .account
#endif
    }

    /// 앱 전체가 함께 쓰는 로그인 세션. 서버 주소가 설정되지 않았으면 nil이다.
    static let accountSession: AuthSession? = {
        guard let environment = APIEnvironmentConfiguration.makeEnvironment() else { return nil }
        return AuthSession(service: AuthAPIService(environment: environment), store: KeychainAuthTokenStore())
    }()

    /// 로그인 화면을 거쳐야 하는 실행인지. 서버 주소가 없으면 로그인 없이 오프라인으로 동작한다.
    static var requiresAccountSignIn: Bool {
        authMode() == .account && accountSession != nil && !isUITestOffline()
    }

    static func makeAPIServiceContainer(
        bundle: Bundle = .main,
        processEnvironment: [String: String] = ProcessInfo.processInfo.environment,
        arguments: [String] = ProcessInfo.processInfo.arguments
    ) -> APIServiceContainer? {
        guard !isUITestOffline(processEnvironment) else { return nil }

        switch authMode(arguments: arguments) {
        case .developmentToken:
#if DEBUG
            return APIServiceContainer(bundle: bundle) { environment in
                DevelopmentBearerTokenProvider(environment: environment)
            }
#else
            return nil
#endif
        case .account:
            return APIServiceContainer(bundle: bundle) { _ in accountSession }
        }
    }

    /// UI 테스트가 실제 서버에 연결하지 않도록 끈 실행인지. Release에서는 항상 false다.
    static func isUITestOffline(_ processEnvironment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
#if DEBUG
        processEnvironment[DebugOnboardingNetworking.uiTestOfflineEnvironmentKey] == "1"
#else
        false
#endif
    }

    static func makePlateCalculatorService() -> PlateCalculatorAPIService? { makeAPIServiceContainer()?.plateCalculator }
    static func makeExerciseReadService() -> ExerciseReadAPIService? { makeAPIServiceContainer()?.exerciseRead }
    static func makeExerciseStatisticsService() -> ExerciseStatisticsAPIService? {
        makeAPIServiceContainer()?.exerciseStatistics
    }
    static func makeWorkoutSessionService() -> WorkoutSessionAPIService? { makeAPIServiceContainer()?.workoutSession }
    static func makeWorkoutReadService() -> WorkoutReadAPIService? { makeAPIServiceContainer()?.workoutRead }
    static func makeWorkoutHistoryService() -> WorkoutHistoryAPIService? { makeAPIServiceContainer()?.workoutHistory }
    static func makePhotosService() -> PhotosAPIService? { makeAPIServiceContainer()?.photos }
    static func makeWorkoutRewardService() -> WorkoutRewardAPIService? { makeAPIServiceContainer()?.workoutReward }
}
