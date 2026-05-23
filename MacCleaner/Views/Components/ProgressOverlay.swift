import SwiftUI

/// 작업 진행 중 표시되는 반투명 오버레이
/// ProgressView, 메시지, 선택적 취소 버튼을 포함한다.
struct ProgressOverlay: View {
    /// 진행 상태 메시지
    let message: String
    /// 취소 버튼 액션 (nil이면 취소 버튼 숨김)
    let onCancel: (() -> Void)?

    var body: some View {
        ZStack {
            // 반투명 배경
            Color.black.opacity(0.3)
                .ignoresSafeArea()

            // 중앙 카드
            VStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.5)
                    .padding(.bottom, 4)

                Text(message)
                    .font(.system(size: 14))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)

                if let onCancel = onCancel {
                    Button(action: onCancel) {
                        Text("취소")
                            .font(.system(size: 13))
                    }
                    .buttonStyle(.bordered)
                    .frame(minWidth: 24, minHeight: 24)
                }
            }
            .padding(32)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            .shadow(radius: 10)
        }
    }
}

#Preview {
    ZStack {
        Color.blue.opacity(0.2)
        ProgressOverlay(
            message: "파일을 정리하고 있습니다...",
            onCancel: {}
        )
    }
    .frame(width: 400, height: 300)
}
