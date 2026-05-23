import SwiftUI

/// 메모리 관리 화면
/// 메모리 사용률 게이지, 상세 정보, 경고 배너, 정리 버튼을 제공한다.
struct MemoryView: View {
    @StateObject private var viewModel = MemoryViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if viewModel.isLoading {
                    ProgressView("메모리 정보 로딩 중...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.top, 80)
                } else if let usage = viewModel.memoryUsage {
                    // 상단: 메모리 사용률 게이지
                    UsageGaugeView(
                        title: "메모리",
                        percentage: usage.percentUsed,
                        usedText: DashboardViewModel.formatBytes(usage.used),
                        totalText: DashboardViewModel.formatBytes(usage.total),
                        isWarning: usage.isWarning
                    )
                    .padding(.top, 16)

                    // 중간: 메모리 상세 정보
                    memoryDetailSection(usage: usage)

                    // 경고 배너 (80% 초과 시)
                    if usage.isWarning {
                        warningBanner(percentage: usage.percentUsed)
                    }

                    // 메모리 정리 버튼
                    cleanButton

                    // 정리 결과 표시
                    if let resultMB = viewModel.cleanResultMB {
                        Text(String(format: "%.2f MB 해제됨", resultMB))
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.green)
                            .padding(.top, 4)
                    }

                    // 에러 메시지 표시
                    if let error = viewModel.errorMessage {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .font(.system(size: 14))
                            .foregroundStyle(.red)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color.red.opacity(0.1))
                            )
                    }
                } else {
                    Text("메모리 정보를 불러올 수 없습니다.")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                        .padding(.top, 80)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("메모리 관리")
    }

    /// 메모리 상세 정보 섹션
    @ViewBuilder
    private func memoryDetailSection(usage: MemoryUsage) -> some View {
        VStack(spacing: 12) {
            Text("상세 정보")
                .font(.system(size: 15, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)

            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 16),
                GridItem(.flexible(), spacing: 16)
            ], spacing: 12) {
                memoryInfoCard(
                    title: "사용 중",
                    value: String(format: "%.2f GB", usage.usedGB),
                    color: .blue
                )
                memoryInfoCard(
                    title: "여유",
                    value: String(format: "%.2f GB", usage.freeGB),
                    color: .green
                )
                memoryInfoCard(
                    title: "비활성",
                    value: String(format: "%.2f GB", usage.inactiveGB),
                    color: .orange
                )
                memoryInfoCard(
                    title: "Wired",
                    value: String(format: "%.2f GB", Double(usage.wired) / 1_073_741_824.0),
                    color: .purple
                )
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.controlBackgroundColor))
        )
    }

    /// 메모리 정보 카드
    private func memoryInfoCard(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 15, weight: .medium))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(value)")
    }

    /// 경고 배너
    private func warningBanner(percentage: Double) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16))
            Text(percentage >= 90
                 ? "메모리 사용량이 매우 높습니다. 즉시 정리를 권장합니다."
                 : "메모리 사용량이 높습니다. 정리를 권장합니다.")
                .font(.system(size: 13))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(percentage >= 90 ? Color.red : Color.orange)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("경고: 메모리 사용량 \(String(format: "%.0f", percentage))퍼센트")
    }

    /// 메모리 정리 버튼
    private var cleanButton: some View {
        Button(action: {
            viewModel.cleanMemory()
        }) {
            HStack(spacing: 8) {
                if viewModel.isCleaning {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "memorychip")
                        .font(.system(size: 14))
                }
                Text("메모리 정리")
                    .font(.system(size: 14, weight: .medium))
            }
            .frame(minWidth: 140, minHeight: 24)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
        }
        .buttonStyle(.borderedProminent)
        .disabled(viewModel.isCleaning)
        .accessibilityLabel("메모리 정리 버튼")
        .accessibilityHint("비활성 메모리를 해제합니다")
    }
}

#Preview {
    MemoryView()
        .frame(width: 500, height: 600)
}
