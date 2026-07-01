import Foundation
import HealthKit
import CoreLocation
import Combine

/// 운동 세션 전체를 관리한다.
/// - HealthKit `HKWorkoutSession`: 백그라운드 실행 유지 + 심박수 수집 + 건강 앱 저장
/// - CoreLocation: GPS로 거리·페이스 계산
/// - VoiceCoach: 목표 페이스 대비 음성 안내
@MainActor
final class WorkoutManager: NSObject, ObservableObject {

    static let shared = WorkoutManager()

    // MARK: - UI에 노출되는 상태
    @Published var isActive = false
    @Published var isPaused = false
    @Published var elapsedSeconds: TimeInterval = 0
    @Published var distanceMeters: Double = 0
    @Published var currentPaceSecPerKm: Double = 0   // 최근 구간 순간 페이스
    @Published var averagePaceSecPerKm: Double = 0    // 전체 평균 페이스
    @Published var heartRate: Double = 0
    @Published var gpsIsReady = false
    @Published var authorizationFailed = false

    /// 존별 누적 시간 (index 0 = Z0 ~ index 5 = Z5)
    @Published var zoneDurations: [TimeInterval] = Array(repeating: 0, count: 6)

    /// 종료 직후 요약 (표시 후 nil로 지움)
    @Published var lastSummary: WorkoutSummary?

    // MARK: - HealthKit
    private let healthStore = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?

    // MARK: - CoreLocation
    private let locationManager = CLLocationManager()
    private var lastLocation: CLLocation?

    /// 순간 페이스 계산용 최근 위치 윈도우(약 15초)
    private var recentLocations: [CLLocation] = []
    private let paceWindow: TimeInterval = 15

    // MARK: - 안내 관리
    private var config: PacerConfig?
    private let voice = VoiceCoach()
    private let haptic = HapticCoach()
    private var lastAnnounceDistance: Double = 0
    private var lastAnnounceTime: TimeInterval = 0
    private var timer: Timer?

    // MARK: - 즉시 경고 상태
    private var alertActiveKind: InstantAlertKind?
    private var offTargetSeconds = 0          // 현재 이탈 지속 시간(초)
    private var lastInstantAlertTime: TimeInterval = -1000

    /// 시작 직후 워밍업(초) 동안은 경고하지 않음 (고정)
    private let alertWarmup: TimeInterval = 15

    private override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.activityType = .fitness
        locationManager.distanceFilter = kCLDistanceFilterNone
    }

    // MARK: - 권한

    /// HealthKit 권한 요청. 위치 권한은 start() 시점에 요청한다.
    func requestAuthorization() async {
        let typesToShare: Set = [HKQuantityType.workoutType()]
        let typesToRead: Set = [
            HKQuantityType(.heartRate),
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.distanceWalkingRunning)
        ]
        do {
            try await healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead)
        } catch {
            print("[WorkoutManager] HealthKit 권한 요청 실패: \(error)")
        }
    }

    // MARK: - 세션 제어

    func start(with config: PacerConfig) {
        guard !isActive else { return }
        self.config = config
        lastSummary = nil
        resetMetrics()

        if config.usesVoice { voice.activateAudioSession() }

        // 위치 업데이트 시작
        locationManager.requestWhenInUseAuthorization()
        if #available(watchOS 4.0, *) {
            locationManager.allowsBackgroundLocationUpdates = true
        }
        locationManager.startUpdatingLocation()

        startWorkoutSession(mode: config.mode)

        isActive = true
        isPaused = false
        startTimer()

        if config.usesVoice {
            var s = "\(config.mode.spokenName) 시작합니다"
            if config.coachTarget.includesPace {
                s += ", 목표 페이스 " + PaceFormatter.spokenKorean(secondsPerKm: config.targetPaceSecPerKm)
            }
            if config.coachTarget.includesHeartRate {
                s += ", 목표 심박 존 \(config.targetZone)"
            }
            voice.speak(s)
        }
        if config.usesHaptic { haptic.play(.start) }
    }

    func pause() {
        guard isActive, !isPaused else { return }
        isPaused = true
        session?.pause()
        locationManager.stopUpdatingLocation()
        recentLocations.removeAll()
        lastLocation = nil
        if config?.usesVoice == true { voice.speak("일시정지") }
        if config?.usesHaptic == true { haptic.play(.stop) }
    }

    func resume() {
        guard isActive, isPaused else { return }
        isPaused = false
        session?.resume()
        locationManager.startUpdatingLocation()
        if config?.usesVoice == true { voice.speak("다시 시작") }
        if config?.usesHaptic == true { haptic.play(.start) }
    }

    func end() {
        guard isActive else { return }
        isActive = false
        isPaused = false
        stopTimer()
        locationManager.stopUpdatingLocation()

        if config?.usesVoice == true {
            voice.speak("운동 종료. 총 거리 " + PaceFormatter.spokenDistance(meters: distanceMeters) +
                        ", 평균 페이스 " + PaceFormatter.spokenKorean(secondsPerKm: averagePaceSecPerKm))
        }
        if config?.usesHaptic == true { haptic.play(.stop) }
        endWorkoutSession(metadata: buildZoneMetadata())
        if config?.usesVoice == true { voice.deactivateAudioSession() }

        lastSummary = WorkoutSummary(
            mode: config?.mode ?? .running,
            distanceMeters: distanceMeters,
            elapsedSeconds: elapsedSeconds,
            averagePaceSecPerKm: averagePaceSecPerKm,
            zoneDurations: zoneDurations
        )
    }

    /// 건강 앱 워크아웃에 함께 저장할 존별 시간 메타데이터를 만든다.
    private func buildZoneMetadata() -> [String: Any] {
        var metadata: [String: Any] = [:]
        for z in 1...HeartRateZones.count {
            let seconds = zoneDurations.indices.contains(z) ? Int(zoneDurations[z].rounded()) : 0
            metadata[MetadataKey.zoneTime(z)] = seconds
        }
        if let config {
            metadata[MetadataKey.maxHeartRate] = Int(config.maxHeartRate)
            metadata[MetadataKey.targetZone] = config.targetZone
        }
        return metadata
    }

    private func resetMetrics() {
        elapsedSeconds = 0
        distanceMeters = 0
        currentPaceSecPerKm = 0
        averagePaceSecPerKm = 0
        heartRate = 0
        lastAnnounceDistance = 0
        lastAnnounceTime = 0
        recentLocations.removeAll()
        lastLocation = nil
        gpsIsReady = false
        zoneDurations = Array(repeating: 0, count: 6)
        alertActiveKind = nil
        offTargetSeconds = 0
        lastInstantAlertTime = -1000
    }

    // MARK: - HealthKit 워크아웃 세션

    private func startWorkoutSession(mode: WorkoutMode) {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = mode.hkActivityType
        configuration.locationType = .outdoor

        do {
            let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore,
                                                         workoutConfiguration: configuration)
            session.delegate = self
            builder.delegate = self

            self.session = session
            self.builder = builder

            let startDate = Date()
            session.startActivity(with: startDate)
            builder.beginCollection(withStart: startDate) { success, error in
                if let error { print("[WorkoutManager] beginCollection 실패: \(error)") }
            }
        } catch {
            print("[WorkoutManager] 워크아웃 세션 생성 실패: \(error)")
            authorizationFailed = true
        }
    }

    private func endWorkoutSession(metadata: [String: Any]) {
        guard let session, let builder else { return }
        session.end()
        builder.endCollection(withEnd: Date()) { _, endError in
            if let endError { print("[WorkoutManager] endCollection 실패: \(endError)") }
            // 존별 시간 메타데이터를 붙인 뒤 저장 (finishWorkout 전에 호출해야 함)
            builder.addMetadata(metadata) { _, metaError in
                if let metaError { print("[WorkoutManager] addMetadata 실패: \(metaError)") }
                builder.finishWorkout { _, finishError in
                    if let finishError { print("[WorkoutManager] finishWorkout 실패: \(finishError)") }
                }
            }
        }
    }

    // MARK: - 타이머 (경과 시간 + 시간 기반 안내)

    private func startTimer() {
        stopTimer()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard isActive, !isPaused else { return }
        elapsedSeconds += 1
        recomputeAveragePace()
        accumulateZoneTime()
        evaluateInstantAlert()
        maybeAnnounceByTime()
    }

    /// 현재 심박 존에 1초를 누적한다.
    private func accumulateZoneTime() {
        let maxHR = config?.maxHeartRate ?? 190
        let zone = HeartRateZones.zone(hr: heartRate, maxHR: maxHR)
        if zoneDurations.indices.contains(zone) {
            zoneDurations[zone] += 1
        }
    }

    // MARK: - 위치 처리

    fileprivate func process(locations: [CLLocation]) {
        guard isActive, !isPaused else { return }

        for location in locations {
            // 정확도 필터: 수평 정확도가 나쁜 값은 버린다
            guard location.horizontalAccuracy >= 0,
                  location.horizontalAccuracy < 25 else { continue }

            if !gpsIsReady { gpsIsReady = true }

            if let last = lastLocation {
                let delta = location.distance(from: last)
                // 비정상적으로 큰 점프(순간 오차)는 제외
                if delta < 100 {
                    distanceMeters += delta
                }
            }
            lastLocation = location

            // 순간 페이스용 윈도우 갱신
            recentLocations.append(location)
            let cutoff = location.timestamp.addingTimeInterval(-paceWindow)
            recentLocations.removeAll { $0.timestamp < cutoff }
            recomputeCurrentPace()
        }

        recomputeAveragePace()
        maybeAnnounceByDistance()
    }

    private func recomputeCurrentPace() {
        guard recentLocations.count >= 2,
              let first = recentLocations.first,
              let last = recentLocations.last else {
            return
        }
        var windowDistance: Double = 0
        for i in 1..<recentLocations.count {
            windowDistance += recentLocations[i].distance(from: recentLocations[i - 1])
        }
        let windowTime = last.timestamp.timeIntervalSince(first.timestamp)
        guard windowDistance > 5, windowTime > 0 else { return }
        // 초/km = 시간(초) / 거리(km)
        currentPaceSecPerKm = windowTime / (windowDistance / 1000)
    }

    private func recomputeAveragePace() {
        guard distanceMeters > 10, elapsedSeconds > 0 else { return }
        averagePaceSecPerKm = elapsedSeconds / (distanceMeters / 1000)
    }

    // MARK: - 안내 트리거

    private func maybeAnnounceByDistance() {
        guard let config, config.hasFeedback, config.trigger == .distance else { return }
        let interval = config.announceEveryMeters
        guard interval > 0 else { return }

        if distanceMeters - lastAnnounceDistance >= interval {
            // 여러 구간을 건너뛰었어도 가장 최근 경계로 스냅
            lastAnnounceDistance = (distanceMeters / interval).rounded(.down) * interval
            fireAnnouncement()
        }
    }

    private func maybeAnnounceByTime() {
        guard let config, config.hasFeedback, config.trigger == .time else { return }
        let interval = config.announceEverySeconds
        guard interval > 0 else { return }

        if elapsedSeconds - lastAnnounceTime >= interval {
            lastAnnounceTime = elapsedSeconds
            fireAnnouncement()
        }
    }

    private func fireAnnouncement() {
        guard let config else { return }
        // 순간 페이스가 있으면 그것을, 없으면 평균 페이스를 안내
        let pace = currentPaceSecPerKm > 0 ? currentPaceSecPerKm : averagePaceSecPerKm
        let zone = HeartRateZones.zone(hr: heartRate, maxHR: config.maxHeartRate)
        let usesPace = config.coachTarget.includesPace
        let usesHR = config.coachTarget.includesHeartRate

        if config.usesVoice {
            var sentences: [String] = []
            if usesPace {
                sentences.append(voice.paceSentence(distanceMeters: distanceMeters,
                                                    currentPace: pace,
                                                    targetPace: config.targetPaceSecPerKm))
            }
            if usesHR {
                sentences.append(voice.heartRateSentence(hr: heartRate,
                                                         currentZone: zone,
                                                         targetZone: config.targetZone))
            }
            if !sentences.isEmpty { voice.speak(sentences.joined(separator: ", ")) }
        }

        if config.usesHaptic {
            // 심박이 코칭 대상이면 심박을 우선 반영, 아니면 페이스
            if usesHR {
                haptic.announceZone(currentZone: zone, targetZone: config.targetZone)
            } else {
                haptic.announce(currentPace: pace, targetPace: config.targetPaceSecPerKm)
            }
        }

        // 방금 구간 안내를 했으니 즉시 경고 쿨다운도 리셋(중복 방지)
        lastInstantAlertTime = elapsedSeconds
        offTargetSeconds = 0
    }

    // MARK: - 즉시 경고 (구간 도달 전)

    /// 목표를 벗어난 상태가 지속되면 쿨다운을 두고 짧게 경고한다.
    private func evaluateInstantAlert() {
        guard let config,
              config.instantAlertEnabled,
              config.hasFeedback,
              elapsedSeconds > alertWarmup else { return }

        guard let kind = detectAlertKind(config) else {
            alertActiveKind = nil
            offTargetSeconds = 0
            return
        }

        if kind == alertActiveKind {
            offTargetSeconds += 1
        } else {
            alertActiveKind = kind
            offTargetSeconds = 1
        }

        if Double(offTargetSeconds) >= config.alertSustainSeconds,
           elapsedSeconds - lastInstantAlertTime >= config.alertCooldownSeconds {
            fireInstantAlert(kind, config: config)
            lastInstantAlertTime = elapsedSeconds
        }
    }

    /// 현재 어떤 이탈 상태인지 판정. 심박이 대상이고 존을 벗어났으면 심박 우선.
    private func detectAlertKind(_ config: PacerConfig) -> InstantAlertKind? {
        if config.coachTarget.includesHeartRate, heartRate > 0 {
            let zone = HeartRateZones.zone(hr: heartRate, maxHR: config.maxHeartRate)
            if zone != 0 {
                if zone < config.targetZone { return .hrLow }
                if zone > config.targetZone { return .hrHigh }
            }
        }
        if config.coachTarget.includesPace, currentPaceSecPerKm > 0 {
            let diff = currentPaceSecPerKm - config.targetPaceSecPerKm
            if diff > config.paceToleranceSec { return .paceSlow }
            if diff < -config.paceToleranceSec { return .paceFast }
        }
        return nil
    }

    private func fireInstantAlert(_ kind: InstantAlertKind, config: PacerConfig) {
        if config.usesVoice { voice.speak(kind.spokenMessage) }
        if config.usesHaptic { haptic.play(kind.needsMoreEffort ? .directionUp : .directionDown) }
    }

    // MARK: - 심박수 갱신

    fileprivate func updateHeartRate(from statistics: HKStatistics?) {
        guard let statistics,
              let quantity = statistics.mostRecentQuantity() else { return }
        let unit = HKUnit.count().unitDivided(by: .minute())
        heartRate = quantity.doubleValue(for: unit)
    }
}

/// 건강 앱 워크아웃 메타데이터 키 (앱 네임스페이스 접두)
private enum MetadataKey {
    private static let prefix = "com.taeyunkim.runningpacer."
    static func zoneTime(_ zone: Int) -> String { "\(prefix)timeInZoneSeconds.Z\(zone)" }
    static let maxHeartRate = prefix + "maxHeartRate"
    static let targetZone = prefix + "targetZone"
}

/// 즉시 경고 종류
private enum InstantAlertKind {
    case paceSlow   // 페이스가 목표보다 느림 → 속도 ↑
    case paceFast   // 페이스가 목표보다 빠름 → 속도 ↓
    case hrLow      // 심박이 목표 존보다 낮음 → 강도 ↑
    case hrHigh     // 심박이 목표 존보다 높음 → 강도 ↓

    /// 더 힘을 내야 하는 상태인지 (햅틱 방향 결정)
    var needsMoreEffort: Bool {
        self == .paceSlow || self == .hrLow
    }

    var spokenMessage: String {
        switch self {
        case .paceSlow: return "속도를 올리세요"
        case .paceFast: return "조금 천천히"
        case .hrLow: return "강도를 높이세요"
        case .hrHigh: return "강도를 낮추세요"
        }
    }
}

// MARK: - HKWorkoutSessionDelegate
extension WorkoutManager: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession,
                                    didChangeTo toState: HKWorkoutSessionState,
                                    from fromState: HKWorkoutSessionState,
                                    date: Date) {}

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession,
                                    didFailWithError error: Error) {
        print("[WorkoutManager] 세션 오류: \(error)")
    }
}

// MARK: - HKLiveWorkoutBuilderDelegate
extension WorkoutManager: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder,
                                    didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let heartRateType = HKQuantityType(.heartRate)
        guard collectedTypes.contains(heartRateType) else { return }
        let statistics = workoutBuilder.statistics(for: heartRateType)
        Task { @MainActor in self.updateHeartRate(from: statistics) }
    }
}

// MARK: - CLLocationManagerDelegate
extension WorkoutManager: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in self.process(locations: locations) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didFailWithError error: Error) {
        print("[WorkoutManager] 위치 오류: \(error)")
    }
}
