import SwiftUI

/// 존별 머문 시간을 가로 막대로 보여준다. (Z1~Z5)
struct ZoneBarsView: View {
    /// index 0 = Z0(휴식) ~ index 5 = Z5
    let durations: [TimeInterval]

    /// Z1~Z5 합계 (비율 계산 기준)
    private var total: TimeInterval {
        durations.dropFirst().reduce(0, +)
    }

    var body: some View {
        if total <= 0 {
            Text("심박 데이터 없음")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(1...HeartRateZones.count, id: \.self) { zone in
                    row(zone: zone, duration: durations.indices.contains(zone) ? durations[zone] : 0)
                }
            }
        }
    }

    private func row(zone: Int, duration: TimeInterval) -> some View {
        let fraction = total > 0 ? duration / total : 0
        return HStack(spacing: 6) {
            Text("Z\(zone)")
                .font(.caption2.monospaced())
                .frame(width: 22, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.gray.opacity(0.25))
                    Capsule()
                        .fill(ZoneStyle.color(zone))
                        .frame(width: max(2, geo.size.width * fraction))
                }
            }
            .frame(height: 8)

            Text(PaceFormatter.displayDuration(duration))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 46, alignment: .trailing)
        }
    }
}
