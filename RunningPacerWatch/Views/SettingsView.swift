import SwiftUI

/// 목표 페이스 · 안내 간격 · 음성 사용 설정
struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        List {
            Section("코칭 대상") {
                Picker("대상", selection: $settings.coachTarget) {
                    ForEach(CoachTarget.allCases) { target in
                        Text(target.title).tag(target)
                    }
                }
            }

            if settings.coachTarget.includesPace {
                Section("목표 페이스") {
                    Stepper(value: $settings.targetPaceSecPerKm, in: 180...900, step: 5) {
                        HStack {
                            Text(PaceFormatter.display(secondsPerKm: settings.targetPaceSecPerKm))
                                .font(.body.monospacedDigit())
                            Text("/km")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            if settings.coachTarget.includesHeartRate {
                Section("심박 존") {
                    Stepper(value: $settings.maxHeartRate, in: 120...220, step: 1) {
                        Text("최대 심박 \(Int(settings.maxHeartRate)) bpm")
                    }
                    Picker("목표 존", selection: $settings.targetZone) {
                        ForEach(1...HeartRateZones.count, id: \.self) { z in
                            Text(HeartRateZones.title(zone: z) + "  " + zoneRangeText(z)).tag(z)
                        }
                    }
                }
            }

            Section("안내") {
                Picker("안내 방식", selection: $settings.feedbackMode) {
                    ForEach(FeedbackMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }

                Toggle("즉시 경고", isOn: $settings.instantAlertEnabled)

                Picker("안내 기준", selection: $settings.trigger) {
                    ForEach(AnnounceTrigger.allCases) { t in
                        Text(t.title).tag(t)
                    }
                }

                if settings.trigger == .distance {
                    Stepper(value: $settings.distanceIntervalMeters, in: 200...5000, step: 100) {
                        Text(String(format: "%.1f km 마다", settings.distanceIntervalMeters / 1000))
                    }
                } else {
                    Stepper(value: $settings.timeIntervalSeconds, in: 60...1800, step: 30) {
                        Text("\(Int(settings.timeIntervalSeconds / 60))분 마다")
                    }
                }
            }

            if settings.instantAlertEnabled {
                Section("즉시 경고 임계값") {
                    Stepper(value: $settings.alertSustainSeconds, in: 3...30, step: 1) {
                        Text("이탈 지속 \(Int(settings.alertSustainSeconds))초")
                    }
                    Stepper(value: $settings.alertCooldownSeconds, in: 10...120, step: 5) {
                        Text("쿨다운 \(Int(settings.alertCooldownSeconds))초")
                    }
                    if settings.coachTarget.includesPace {
                        Stepper(value: $settings.paceToleranceSec, in: 5...60, step: 5) {
                            Text("페이스 허용 ±\(Int(settings.paceToleranceSec))초/km")
                        }
                    }
                }
            }
        }
        .navigationTitle("설정")
    }

    /// 목표 존 Picker에 표시할 bpm 범위 문자열 (예: "133–151")
    private func zoneRangeText(_ zone: Int) -> String {
        let range = HeartRateZones.bpmRange(zone: zone, maxHR: settings.maxHeartRate)
        return "\(range.lowerBound)–\(range.upperBound)"
    }
}
