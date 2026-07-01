import Foundation

/// 운동 종료 시점의 결과 스냅샷.
struct WorkoutSummary {
    let mode: WorkoutMode
    let distanceMeters: Double
    let elapsedSeconds: TimeInterval
    let averagePaceSecPerKm: Double

    /// 존별 누적 시간. index 0 = Z0(휴식) ~ index 5 = Z5.
    let zoneDurations: [TimeInterval]

    /// 심박 데이터가 하나라도 기록됐는지 (존별 요약 표시 여부 판단)
    var hasHeartRateData: Bool {
        zoneDurations.dropFirst().reduce(0, +) > 0
    }
}
