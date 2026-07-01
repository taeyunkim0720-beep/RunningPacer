import Foundation
import Combine

/// 안내 트리거 방식: 일정 거리마다 / 일정 시간마다
enum AnnounceTrigger: String, CaseIterable, Identifiable {
    case distance
    case time

    var id: String { rawValue }
    var title: String {
        switch self {
        case .distance: return "거리마다"
        case .time: return "시간마다"
        }
    }
}

/// 코칭 대상: 페이스 / 심박 존 / 둘 다
enum CoachTarget: String, CaseIterable, Identifiable {
    case pace
    case heartRate
    case both

    var id: String { rawValue }
    var title: String {
        switch self {
        case .pace: return "페이스"
        case .heartRate: return "심박 존"
        case .both: return "페이스+심박"
        }
    }

    var includesPace: Bool { self == .pace || self == .both }
    var includesHeartRate: Bool { self == .heartRate || self == .both }
}

/// 페이스 안내 방식: 음성 / 햅틱 / 둘 다 / 끔
enum FeedbackMode: String, CaseIterable, Identifiable {
    case voice
    case haptic
    case both
    case off

    var id: String { rawValue }
    var title: String {
        switch self {
        case .voice: return "음성"
        case .haptic: return "햅틱"
        case .both: return "음성+햅틱"
        case .off: return "끔"
        }
    }

    var usesVoice: Bool { self == .voice || self == .both }
    var usesHaptic: Bool { self == .haptic || self == .both }
}

/// 사용자 설정. UserDefaults에 즉시 저장된다.
final class AppSettings: ObservableObject {

    private let defaults = UserDefaults.standard

    /// 목표 페이스 (초/km). 기본 6:00 = 360초.
    @Published var targetPaceSecPerKm: Double {
        didSet { defaults.set(targetPaceSecPerKm, forKey: Keys.targetPace) }
    }

    /// 안내 트리거 방식
    @Published var trigger: AnnounceTrigger {
        didSet { defaults.set(trigger.rawValue, forKey: Keys.trigger) }
    }

    /// 거리 안내 간격 (m). 기본 1000m = 1km.
    @Published var distanceIntervalMeters: Double {
        didSet { defaults.set(distanceIntervalMeters, forKey: Keys.distanceInterval) }
    }

    /// 시간 안내 간격 (초). 기본 300초 = 5분.
    @Published var timeIntervalSeconds: Double {
        didSet { defaults.set(timeIntervalSeconds, forKey: Keys.timeInterval) }
    }

    /// 안내 방식 (음성 / 햅틱 / 둘 다 / 끔)
    @Published var feedbackMode: FeedbackMode {
        didSet { defaults.set(feedbackMode.rawValue, forKey: Keys.feedbackMode) }
    }

    /// 코칭 대상 (페이스 / 심박 존 / 둘 다)
    @Published var coachTarget: CoachTarget {
        didSet { defaults.set(coachTarget.rawValue, forKey: Keys.coachTarget) }
    }

    /// 최대 심박수 (bpm). 존 계산 기준. 기본 190.
    @Published var maxHeartRate: Double {
        didSet { defaults.set(maxHeartRate, forKey: Keys.maxHeartRate) }
    }

    /// 목표 심박 존 (1~5). 기본 3.
    @Published var targetZone: Int {
        didSet { defaults.set(targetZone, forKey: Keys.targetZone) }
    }

    /// 목표 이탈 시 구간 전에도 즉시 경고. 기본 켜짐.
    @Published var instantAlertEnabled: Bool {
        didSet { defaults.set(instantAlertEnabled, forKey: Keys.instantAlert) }
    }

    /// 경고 발동에 필요한 이탈 지속 시간(초). 기본 8.
    @Published var alertSustainSeconds: Double {
        didSet { defaults.set(alertSustainSeconds, forKey: Keys.alertSustain) }
    }

    /// 경고 간 최소 간격(초). 기본 25.
    @Published var alertCooldownSeconds: Double {
        didSet { defaults.set(alertCooldownSeconds, forKey: Keys.alertCooldown) }
    }

    /// 페이스 허용 오차(초/km). 기본 15.
    @Published var paceToleranceSec: Double {
        didSet { defaults.set(paceToleranceSec, forKey: Keys.paceTolerance) }
    }

    init() {
        targetPaceSecPerKm = (defaults.object(forKey: Keys.targetPace) as? Double) ?? 360
        trigger = AnnounceTrigger(rawValue: defaults.string(forKey: Keys.trigger) ?? "") ?? .distance
        distanceIntervalMeters = (defaults.object(forKey: Keys.distanceInterval) as? Double) ?? 1000
        timeIntervalSeconds = (defaults.object(forKey: Keys.timeInterval) as? Double) ?? 300
        feedbackMode = FeedbackMode(rawValue: defaults.string(forKey: Keys.feedbackMode) ?? "") ?? .both
        coachTarget = CoachTarget(rawValue: defaults.string(forKey: Keys.coachTarget) ?? "") ?? .pace
        maxHeartRate = (defaults.object(forKey: Keys.maxHeartRate) as? Double) ?? 190
        targetZone = (defaults.object(forKey: Keys.targetZone) as? Int) ?? 3
        instantAlertEnabled = (defaults.object(forKey: Keys.instantAlert) as? Bool) ?? true
        alertSustainSeconds = (defaults.object(forKey: Keys.alertSustain) as? Double) ?? 8
        alertCooldownSeconds = (defaults.object(forKey: Keys.alertCooldown) as? Double) ?? 25
        paceToleranceSec = (defaults.object(forKey: Keys.paceTolerance) as? Double) ?? 15
    }

    /// WorkoutManager에 전달할 실행 설정 스냅샷 생성
    func makeConfig(mode: WorkoutMode) -> PacerConfig {
        PacerConfig(
            mode: mode,
            targetPaceSecPerKm: targetPaceSecPerKm,
            trigger: trigger,
            announceEveryMeters: distanceIntervalMeters,
            announceEverySeconds: timeIntervalSeconds,
            feedbackMode: feedbackMode,
            coachTarget: coachTarget,
            maxHeartRate: maxHeartRate,
            targetZone: targetZone,
            instantAlertEnabled: instantAlertEnabled,
            alertSustainSeconds: alertSustainSeconds,
            alertCooldownSeconds: alertCooldownSeconds,
            paceToleranceSec: paceToleranceSec
        )
    }

    private enum Keys {
        static let targetPace = "targetPaceSecPerKm"
        static let trigger = "announceTrigger"
        static let distanceInterval = "distanceIntervalMeters"
        static let timeInterval = "timeIntervalSeconds"
        static let feedbackMode = "feedbackMode"
        static let coachTarget = "coachTarget"
        static let maxHeartRate = "maxHeartRate"
        static let targetZone = "targetZone"
        static let instantAlert = "instantAlertEnabled"
        static let alertSustain = "alertSustainSeconds"
        static let alertCooldown = "alertCooldownSeconds"
        static let paceTolerance = "paceToleranceSec"
    }
}

/// 운동 시작 시점에 고정되는 실행 설정
struct PacerConfig {
    var mode: WorkoutMode
    var targetPaceSecPerKm: Double
    var trigger: AnnounceTrigger
    var announceEveryMeters: Double
    var announceEverySeconds: Double
    var feedbackMode: FeedbackMode
    var coachTarget: CoachTarget
    var maxHeartRate: Double
    var targetZone: Int
    var instantAlertEnabled: Bool
    var alertSustainSeconds: Double
    var alertCooldownSeconds: Double
    var paceToleranceSec: Double

    var usesVoice: Bool { feedbackMode.usesVoice }
    var usesHaptic: Bool { feedbackMode.usesHaptic }
    var hasFeedback: Bool { feedbackMode != .off }
}
