import SwiftUI

/// 모드 선택 + 목표 페이스 확인 + 시작 버튼
struct StartView: View {
    @EnvironmentObject private var workout: WorkoutManager
    @EnvironmentObject private var settings: AppSettings

    @State private var selectedMode: WorkoutMode = .running

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    // 모드 선택
                    Picker("모드", selection: $selectedMode) {
                        ForEach(WorkoutMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.symbolName)
                                .tag(mode)
                        }
                    }
                    .pickerStyle(.navigationLink)

                    // 목표 요약 (코칭 대상에 맞춰 표시)
                    VStack(spacing: 4) {
                        if settings.coachTarget.includesPace {
                            targetSummary(title: "목표 페이스",
                                          value: PaceFormatter.display(secondsPerKm: settings.targetPaceSecPerKm) + " /km")
                        }
                        if settings.coachTarget.includesHeartRate {
                            targetSummary(title: "목표 심박 존",
                                          value: HeartRateZones.title(zone: settings.targetZone))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)

                    // 시작 버튼
                    Button {
                        workout.start(with: settings.makeConfig(mode: selectedMode))
                    } label: {
                        Label("시작", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .tint(.green)

                    // 설정 이동
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Label("설정", systemImage: "gearshape")
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 4)
            }
            .navigationTitle("페이서")
        }
    }

    private func targetSummary(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.monospacedDigit())
                .fontWeight(.semibold)
        }
    }
}
