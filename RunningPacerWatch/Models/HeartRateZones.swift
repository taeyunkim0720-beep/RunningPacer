import Foundation

/// 최대 심박수(maxHR) 대비 %로 계산하는 표준 5존 모델.
/// Z1 50–60% / Z2 60–70% / Z3 70–80% / Z4 80–90% / Z5 90–100%.
enum HeartRateZones {

    static let count = 5

    /// 각 존(1~5)의 %maxHR 하한. 상한은 다음 존의 하한.
    private static let lowerFraction: [Double] = [0.50, 0.60, 0.70, 0.80, 0.90]

    /// 현재 심박수로 존(1~5)을 계산한다. 존1 미만이면 0(휴식).
    static func zone(hr: Double, maxHR: Double) -> Int {
        guard hr > 0, maxHR > 0 else { return 0 }
        let frac = hr / maxHR
        guard frac >= lowerFraction[0] else { return 0 }
        for z in stride(from: count, through: 1, by: -1) where frac >= lowerFraction[z - 1] {
            return z
        }
        return 0
    }

    /// 특정 존의 bpm 범위. 상한은 다음 존 하한 -1, 존5는 maxHR.
    static func bpmRange(zone: Int, maxHR: Double) -> ClosedRange<Int> {
        let z = min(max(zone, 1), count)
        let lower = Int((lowerFraction[z - 1] * maxHR).rounded())
        let upper: Int
        if z < count {
            upper = Int((lowerFraction[z] * maxHR).rounded()) - 1
        } else {
            upper = Int(maxHR.rounded())
        }
        return lower...max(lower, upper)
    }

    /// 존 이름 (화면·음성 공용)
    static func title(zone: Int) -> String {
        switch zone {
        case 1: return "Z1 회복"
        case 2: return "Z2 유산소"
        case 3: return "Z3 지구력"
        case 4: return "Z4 임계"
        case 5: return "Z5 최대"
        default: return "Z0 휴식"
        }
    }
}
