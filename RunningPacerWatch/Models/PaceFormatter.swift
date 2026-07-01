import Foundation

/// 페이스(초/km)를 화면 문자열과 음성 문자열로 변환하는 헬퍼.
enum PaceFormatter {

    /// 화면 표시용: 초/km -> "6:10" (분:초)
    static func display(secondsPerKm: Double) -> String {
        guard secondsPerKm.isFinite, secondsPerKm > 0, secondsPerKm < 60 * 60 else {
            return "--:--"
        }
        let total = Int(secondsPerKm.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// 음성 안내용: 초/km -> "6분 10초"
    static func spokenKorean(secondsPerKm: Double) -> String {
        guard secondsPerKm.isFinite, secondsPerKm > 0, secondsPerKm < 60 * 60 else {
            return "측정 중"
        }
        let total = Int(secondsPerKm.rounded())
        let m = total / 60
        let s = total % 60
        if s == 0 { return "\(m)분" }
        return "\(m)분 \(s)초"
    }

    /// 거리(m) -> "3.2 킬로미터"
    static func spokenDistance(meters: Double) -> String {
        let km = meters / 1000
        return String(format: "%.1f 킬로미터", km)
    }

    /// 초 단위 경과 시간 -> "12:34"
    static func displayDuration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }
}
