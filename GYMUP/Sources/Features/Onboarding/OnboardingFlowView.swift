import SwiftUI

struct OnboardingFlowView: View {
    let onFinish: () -> Void
    @State private var submissionViewModel: OnboardingSubmissionViewModel
    @State private var step = 2
    @State private var progressStart: Int?
    @State private var draft = OnboardingDraft()
    @State private var isSubmissionStarted = false
    @State private var hasFinished = false
    @AppStorage("onboarding.experience") private var savedExperience = -1
    @AppStorage("onboarding.purposes") private var savedPurposes = ""
    @AppStorage("onboarding.frequency") private var savedFrequency = 3
    @AppStorage("onboarding.goal") private var savedGoal = 0
    @AppStorage("onboarding.weeks") private var savedWeeks = 12
    @AppStorage("onboarding.goal.startedAt") private var savedGoalStartedAt = ""

    init(
        submissionService: OnboardingSubmissionServicing? = nil,
        onFinish: @escaping () -> Void
    ) {
        self.onFinish = onFinish
        _submissionViewModel = State(
            initialValue: OnboardingSubmissionViewModel(service: submissionService)
        )
    }

    var body: some View {
        ZStack {
            stepView
                .id(step)
                .transition(.gymupStep)
                .environment(\.onboardingProgressStart, progressStart)
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var stepView: some View {
        switch step {
        case 2: OnboardingWelcomeView { go(to: 3) }
        case 3: OnboardingExperienceView(selection: $draft.experience, onBack: { go(to: 2) }, onNext: { go(to: 4) })
        case 4: OnboardingPurposeView(draft: $draft, onBack: { go(to: 3) }, onNext: { go(to: 5) })
        case 5: OnboardingFrequencyView(draft: $draft, onBack: { go(to: 4) }, onNext: { go(to: 6) })
        case 6: OnboardingGoalView(goal: $draft.goal, weeks: $draft.weeks, frequency: draft.frequency,
                                  onBack: { go(to: 5) }, onNext: { go(to: 7) })
        case 7: OnboardingGoalCreatedView(frequency: draft.frequency, weeks: draft.weeks) { go(to: 8) }
        default:
            OnboardingNotificationView(
                isSubmitting: submissionViewModel.isSubmitting || isSubmissionStarted,
                errorMessage: submissionViewModel.errorMessage,
                canRetry: submissionViewModel.canRetry,
                onSubmit: submit,
                onRetry: submit,
                onContinueLocally: { finishLocally(goalStartedAt: submissionViewModel.submittedGoalStartedAt) }
            )
        }
    }

    /// 화면을 옆으로 밀지 않고 겹쳐 바꾼다. 상단 진행 바는 직전 단계의 칸 수에서 이어서 차오른다.
    private func go(to nextStep: Int) {
        progressStart = OnboardingProgress.filledSteps(forFlowStep: step)
        withAnimation(GymupMotion.standard) { step = nextStep }
    }

    private func submit() {
        guard !isSubmissionStarted, !hasFinished else { return }
        isSubmissionStarted = true
        Task {
            if await submissionViewModel.submit(draft: draft) {
                finishLocally(goalStartedAt: submissionViewModel.submittedGoalStartedAt)
            } else {
                isSubmissionStarted = false
            }
        }
    }

    private func finishLocally(goalStartedAt: Date? = nil) {
        guard !hasFinished else { return }
        hasFinished = true
        savedExperience = draft.experience ?? -1
        savedPurposes = draft.purposes.sorted().joined(separator: ",")
        savedFrequency = draft.frequency
        savedGoal = draft.goal
        savedWeeks = draft.weeks
        savedGoalStartedAt = ISO8601DateFormatter().string(from: goalStartedAt ?? .now)
        onFinish()
    }
}
