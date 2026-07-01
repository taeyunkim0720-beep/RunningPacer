import Foundation
import HealthKit

/// 러닝 / 걷기 모드. HealthKit 운동 타입과 매핑된다.
enum WorkoutMode: String, CaseIterable, Identifiable {
    case running
    case walking

    var id: String { rawValue }

    /// 화면에 표시할 한글 제목
    var title: String {
        switch self {
        case .running: return "러닝"
        case .walking: return "걷기"
        }
    }

    /// 음성 안내에서 부를 이름
    var spokenName: String { title }

    var symbolName: String {
        switch self {
        case .running: return "figure.run"
        case .walking: return "figure.walk"
        }
    }

    var hkActivityType: HKWorkoutActivityType {
        switch self {
        case .running: return .running
        case .walking: return .walking
        }
    }
}
