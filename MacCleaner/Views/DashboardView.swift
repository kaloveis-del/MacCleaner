import SwiftUI

/// 대시보드 메인 뷰
/// 디스크/메모리 사용률 게이지와 카테고리별 사용량을 표시한다.
struct DashboardView: View {
    @StateObject private var viewModel = DashboardViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if viewModel.isLoading {
                    loadingView
                } else if let errorMessage = viewModel.errorMessage {
                    errorView(message: errorMessage)
                } else {
                    gaugeSection
                    Divider()
                    categorySection
                }
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("대시보드")
    }

    // MARK: - 게이지 섹션

    /// 디스크/메모리 사용률 원형 게이지 (가로 배치)
    private var gaugeSection: some View {
        HStack(spacing: 32) {
            // 디스크 게이지
            if let disk = viewModel.diskUsage {
                UsageGaugeView(
                    title: "디스크",
                    percentage: disk.percentUsed,
                    usedText: String(format: "%.2f GB", disk.usedGB),
                    totalText: String(format: "%.2f GB", disk.totalGB),
                    isWarning: disk.percentUsed >= 80.0
                )
            }

            // 메모리 게이지
            if let memory = viewModel.memoryUsage {
                UsageGaugeView(
                    title: "메모리",
                    percentage: memory.percentUsed,
                    usedText: String(format: "%.2f GB", memory.usedGB),
                    totalText: String(format: "%.2f GB", Double(memory.total) / 1_073_741_824.0),
                    isWarning: memory.isWarning
                )
            }
        }
        .padding(.vertical, 16)
    }

    // MARK: - 카테고리 섹션

    /// 카테고리별 디스크 사용량 리스트
    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("카테고리별 사용량")
                .font(.title3.bold())

            if viewModel.categoryUsages.isEmpty {
                Text("카테고리 정보를 불러오는 중...")
                    .font(.body)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.categoryUsages, id: \.category.id) { item in
                    categoryRow(category: item.category, size: item.size)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 카테고리 행 뷰
    private func categoryRow(category: FileCategory, size: UInt64) -> some View {
        HStack {
            Image(systemName: categoryIcon(for: category))
                .frame(width: 24, height: 24)
                .foregroundStyle(categoryColor(for: category))

            Text(category.displayName)
                .font(.body)

            Spacer()

            Text(DashboardViewModel.formatBytes(size))
                .font(.body.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.primary.opacity(0.03))
        )
    }

    // MARK: - 로딩 뷰

    /// 데이터 로딩 중 표시
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("시스템 정보를 불러오는 중...")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 100)
    }

    // MARK: - 에러 뷰

    /// 에러 메시지 + 재시도 버튼
    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 40))
                .foregroundStyle(.orange)

            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button(action: {
                viewModel.loadData()
            }) {
                Label("다시 시도", systemImage: "arrow.clockwise")
                    .font(.body)
            }
            .buttonStyle(.borderedProminent)
            .frame(minWidth: 24, minHeight: 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 100)
    }

    // MARK: - 헬퍼

    /// 카테고리별 아이콘
    private func categoryIcon(for category: FileCategory) -> String {
        switch category {
        case .systemCache: return "gearshape"
        case .appCache: return "app.badge"
        case .logs: return "doc.text"
        case .tempFiles: return "clock.arrow.circlepath"
        case .browserCache: return "globe"
        case .downloads: return "arrow.down.circle"
        }
    }

    /// 카테고리별 색상
    private func categoryColor(for category: FileCategory) -> Color {
        switch category {
        case .systemCache: return .blue
        case .appCache: return .purple
        case .logs: return .orange
        case .tempFiles: return .gray
        case .browserCache: return .green
        case .downloads: return .cyan
        }
    }
}

#Preview {
    DashboardView()
        .frame(width: 600, height: 500)
}
