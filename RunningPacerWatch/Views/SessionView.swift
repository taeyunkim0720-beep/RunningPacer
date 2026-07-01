import SwiftUI

/// 운동 중 실시간 지표 + 일시정지/종료 제어
struct SessionView: View {
    @EnvironmentObject private var workout: WorkoutManager
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        TabView {
            metricsPage
            zoneTimePage
            controlsPage
        }
        .tabViewStyle(.verticalPage)
    }

    // MARK: - 지표 페이지

    private var metricsPage: some View {
        VStack(alignment: .leading, spacing: 6) {
            // 현재 페이스 (크게)
            VStack(alignment: .leading, spacing: 0) {
                Text("현재 페이스")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(PaceFormatter.display(secondsPerKm: workout.currentPaceSecPerKm))
                        .font(.system(size: 40, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(paceColor)
                    Text("/km")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            metricRow("거리", value: String(format: "%.2f km", workout.distanceMeters / 1000))
            metricRow("시간", value: PaceFormatter.displayDuration(workout.elapsedSeconds))
            metricRow("평균", value: PaceFormatter.display(secondsPerKm: workout.averagePaceSecPerKm) + " /km")
            if workout.heartRate > 0 {
                metricRow("심박", value: "\(Int(workout.heartRate)) bpm")
                HStack {
                    Text("존").foregroundStyle(.secondary)
                    Spacer()
                    Text(HeartRateZones.title(zone: currentZone))
                        .foregroundStyle(zoneColor)
                        .fontWeight(.semibold)
                }
                .font(.footnote)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }

    private func metricRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).monospacedDigit()
        }
        .font(.footnote)
    }

    /// 현재 심박 존 (설정된 최대 심박 기준)
    private var currentZone: Int {
        HeartRateZones.zone(hr: workout.heartRate, maxHR: settings.maxHeartRate)
    }

    /// 존별 색상 (Z1 청록 → Z5 빨강)
    private var zoneColor: Color { ZoneStyle.color(currentZone) }

    /// 목표 대비 색상: 목표보다 느리면 주황, 잘 맞으면 초록
    private var paceColor: Color {
        let current = workout.currentPaceSecPerKm
        guard current > 0 else { return .primary }
        let diff = current - settings.targetPaceSecPerKm
        if abs(diff) < 5 { return .green }
        return diff > 0 ? .orange : .cyan
    }

    // MARK: - 존별 시간 페이지

    private var zoneTimePage: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("존별 시간")
                .font(.caption)
                .foregroundStyle(.secondary)
            ZoneBarsView(durations: workout.zoneDurations)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }

    // MARK: - 제어 페이지

    private var controlsPage: some View {
        VStack(spacing: 10) {
            if workout.isPaused {
                Button {
                    workout.resume()
                } label: {
                    Label("재개", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .tint(.green)
            } else {
                Button {
                    workout.pause()
                } label: {
                    Label("일시정지", systemImage: "pause.fill")
                        .frame(maxWidth: .infinity)
                }
                .tint(.yellow)
            }

            Button {
                workout.end()
            } label: {
                Label("종료", systemImage: "stop.fill")
                    .frame(maxWidth: .infinity)
            }
            .tint(.red)
        }
        .padding(.horizontal, 4)
    }
}
