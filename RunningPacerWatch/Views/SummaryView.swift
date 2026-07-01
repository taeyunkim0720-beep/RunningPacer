import SwiftUI

/// 운동 종료 후 결과 요약. "완료"를 누르면 시작 화면으로 돌아간다.
struct SummaryView: View {
    let summary: WorkoutSummary
    @EnvironmentObject private var workout: WorkoutManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Label(summary.mode.title + " 완료", systemImage: summary.mode.symbolName)
                    .font(.headline)

                row("거리", String(format: "%.2f km", summary.distanceMeters / 1000))
                row("시간", PaceFormatter.displayDuration(summary.elapsedSeconds))
                row("평균 페이스", PaceFormatter.display(secondsPerKm: summary.averagePaceSecPerKm) + " /km")

                if summary.hasHeartRateData {
                    Divider()
                    Text("존별 시간")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ZoneBarsView(durations: summary.zoneDurations)
                }

                Button {
                    workout.lastSummary = nil
                } label: {
                    Text("완료").frame(maxWidth: .infinity)
                }
                .tint(.blue)
                .padding(.top, 4)
            }
            .padding(.horizontal, 4)
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).monospacedDigit()
        }
        .font(.footnote)
    }
}
