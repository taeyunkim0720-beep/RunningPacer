import Foundation
import WatchKit

/// 목표 페이스 대비 상태를 손목 진동(햅틱)으로 알린다.
/// - 목표에 맞음: `.success`
/// - 목표보다 느림(속도 ↑ 필요): `.directionUp` 두 번
/// - 목표보다 빠름(속도 ↓ 필요): `.directionDown` 한 번
final class HapticCoach {

    private let device = WKInterfaceDevice.current()

    func play(_ type: WKHapticType) {
        device.play(type)
    }

    /// 페이스 상태에 맞는 햅틱을 재생한다.
    func announce(currentPace: Double, targetPace: Double) {
        guard currentPace.isFinite, currentPace > 0 else {
            device.play(.notification)   // 페이스 미측정
            return
        }
        let diff = currentPace - targetPace   // 양수 = 목표보다 느림
        if abs(diff) < 5 {
            device.play(.success)
        } else if diff > 0 {
            playRepeated(.directionUp, times: 2, interval: 0.35)   // 더 빠르게
        } else {
            device.play(.directionDown)                            // 더 천천히
        }
    }

    /// 심박 존 상태에 맞는 햅틱을 재생한다.
    /// - 목표 존: `.success`
    /// - 목표보다 낮음(강도 ↑ 필요): `.directionUp` 두 번
    /// - 목표보다 높음(강도 ↓ 필요): `.directionDown` 한 번
    func announceZone(currentZone: Int, targetZone: Int) {
        guard currentZone > 0 else {
            device.play(.notification)   // 심박 미측정
            return
        }
        if currentZone == targetZone {
            device.play(.success)
        } else if currentZone < targetZone {
            playRepeated(.directionUp, times: 2, interval: 0.35)   // 강도 높이기
        } else {
            device.play(.directionDown)                            // 강도 낮추기
        }
    }

    /// 짧은 간격을 두고 같은 햅틱을 여러 번 재생한다.
    /// (연속 호출은 워치가 합쳐버리므로 딜레이가 필요)
    private func playRepeated(_ type: WKHapticType, times: Int, interval: TimeInterval) {
        guard times > 0 else { return }
        device.play(type)
        for i in 1..<times {
            DispatchQueue.main.asyncAfter(deadline: .now() + interval * Double(i)) { [weak self] in
                self?.device.play(type)
            }
        }
    }
}
