import SwiftUI

/// 운동 활성 여부에 따라 시작 화면 / 세션 화면을 전환한다.
struct RootView: View {
    @EnvironmentObject private var workout: WorkoutManager

    var body: some View {
        if workout.isActive {
            SessionView()
        } else if let summary = workout.lastSummary {
            SummaryView(summary: summary)
        } else {
            StartView()
        }
    }
}
