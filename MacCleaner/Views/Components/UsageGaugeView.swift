import SwiftUI

/// 원형 프로그레스 게이지 뷰
/// 디스크/메모리 사용률을 시각적으로 표시한다.
/// 80% 이상일 때 경고 색상(주황→빨강)으로 전환된다.
struct UsageGaugeView: View {
    /// 게이지 제목 (예: "디스크", "메모리")
    let title: String
    /// 사용률 (0.0 ~ 100.0)
    let percentage: Double
    /// 사용량 텍스트 (예: "123.45 GB")
    let usedText: String
    /// 전체 용량 텍스트 (예: "256.00 GB")
    let totalText: String
    /// 경고 상태 여부 (80% 이상)
    let isWarning: Bool

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                // 배경 원
                Circle()
                    .stroke(lineWidth: 12)
                    .opacity(0.2)
                    .foregroundStyle(.gray)

                // 프로그레스 원
                Circle()
                    .trim(from: 0, to: min(percentage / 100.0, 1.0))
                    .stroke(
                        gaugeGradient,
                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.5), value: percentage)

                // 중앙 퍼센트 텍스트
                VStack(spacing: 2) {
                    Text(String(format: "%.1f%%", percentage))
                        .font(.title2.bold())
                        .foregroundStyle(isWarning ? .red : .primary)
                    Text(usedText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 120, height: 120)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(title) 사용률 \(String(format: "%.1f", percentage))퍼센트, \(usedText) 사용 중")

            Text(title)
                .font(.headline)

            Text("\(usedText) / \(totalText)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 140, minHeight: 180)
    }

    /// 게이지 그라데이션 색상
    /// 정상(< 80%): 파랑 → 초록
    /// 경고(>= 80%): 주황 → 빨강
    private var gaugeGradient: AngularGradient {
        if isWarning {
            return AngularGradient(
                gradient: Gradient(colors: [.orange, .red]),
                center: .center,
                startAngle: .degrees(-90),
                endAngle: .degrees(-90 + 360 * min(percentage / 100.0, 1.0))
            )
        } else {
            return AngularGradient(
                gradient: Gradient(colors: [.blue, .green]),
                center: .center,
                startAngle: .degrees(-90),
                endAngle: .degrees(-90 + 360 * min(percentage / 100.0, 1.0))
            )
        }
    }
}

#Preview {
    HStack(spacing: 32) {
        UsageGaugeView(
            title: "디스크",
            percentage: 65.3,
            usedText: "326.50 GB",
            totalText: "500.00 GB",
            isWarning: false
        )
        UsageGaugeView(
            title: "메모리",
            percentage: 85.7,
            usedText: "13.71 GB",
            totalText: "16.00 GB",
            isWarning: true
        )
    }
    .padding()
}
