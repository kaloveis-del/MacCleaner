import SwiftUI
import AppKit

/// 대용량 파일 검색 화면의 ViewModel
@MainActor
class LargeFilesViewModel: ObservableObject {
    /// 파일 크기 임계값 (바이트, 기본 100MB)
    @Published var threshold: Int64 = 104_857_600
    /// 검색 결과
    @Published var results: [JunkFile] = []
    /// 스캔 진행 중 여부
    @Published var isScanning: Bool = false
    /// 에러 메시지
    @Published var errorMessage: String?

    private let diskScanner = DiskScannerService()

    /// 대용량 파일 스캔을 시작한다.
    func startScan() {
        guard !isScanning else { return }

        isScanning = true
        errorMessage = nil
        results = []

        Task {
            do {
                let files = try await diskScanner.scanForLargeFiles(threshold: threshold)
                self.results = files
            } catch {
                self.errorMessage = "스캔 실패: \(error.localizedDescription)"
            }
            self.isScanning = false
        }
    }

    /// Finder에서 파일을 선택하여 표시한다.
    /// - Parameter file: Finder에서 열 파일
    func openInFinder(_ file: JunkFile) {
        NSWorkspace.shared.activateFileViewerSelecting([file.url])
    }
}

/// 대용량 파일 검색 화면
/// 임계값 이상의 파일을 검색하고 Finder에서 열 수 있다.
struct LargeFilesView: View {
    @StateObject private var viewModel = LargeFilesViewModel()

    /// 슬라이더 범위: 1MB ~ 10GB (로그 스케일 사용)
    private let minThreshold: Int64 = 1_048_576        // 1MB
    private let maxThreshold: Int64 = 10_737_418_240   // 10GB

    var body: some View {
        VStack(spacing: 0) {
            // 상단 설정 영역
            settingsBar

            Divider()

            // 결과 영역
            if viewModel.isScanning {
                scanningView
            } else if !viewModel.results.isEmpty {
                resultsList
            } else if viewModel.errorMessage != nil {
                errorView
            } else {
                emptyStateView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Subviews

    /// 상단 설정 바: 임계값 슬라이더 + 스캔 버튼
    private var settingsBar: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                Text("최소 파일 크기:")
                    .font(.system(size: 13))

                Slider(
                    value: Binding(
                        get: { logValue(viewModel.threshold) },
                        set: { viewModel.threshold = expValue($0) }
                    ),
                    in: logValue(minThreshold)...logValue(maxThreshold)
                )
                .frame(minWidth: 200)

                Text(DashboardViewModel.formatBytes(UInt64(viewModel.threshold)))
                    .font(.system(size: 13, weight: .medium))
                    .frame(minWidth: 80, alignment: .trailing)
            }

            HStack {
                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.system(size: 12))
                        .foregroundStyle(.red)
                } else if !viewModel.results.isEmpty {
                    Text("\(viewModel.results.count)개 파일 발견")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(action: { viewModel.startScan() }) {
                    Label("스캔 시작", systemImage: "magnifyingglass")
                        .font(.system(size: 13))
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isScanning)
                .frame(minHeight: 24)
            }
        }
        .padding(16)
    }

    /// 스캔 진행 중 뷰
    private var scanningView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("대용량 파일을 검색하고 있습니다...")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 결과 리스트
    private var resultsList: some View {
        List(viewModel.results) { file in
            fileRow(file)
        }
        .listStyle(.inset)
    }

    /// 파일 행
    private func fileRow(_ file: JunkFile) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(file.url.lastPathComponent)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(1)
                Text(file.path)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("마지막 접근: \(formattedDate(file.lastAccessed))")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Text(DashboardViewModel.formatBytes(UInt64(file.size)))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.orange)

            Button(action: { viewModel.openInFinder(file) }) {
                Label("Finder에서 열기", systemImage: "folder")
                    .font(.system(size: 12))
            }
            .buttonStyle(.bordered)
            .frame(minWidth: 24, minHeight: 24)
        }
        .padding(.vertical, 4)
    }

    /// 에러 뷰
    private var errorView: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundStyle(.orange)
            Text(viewModel.errorMessage ?? "알 수 없는 오류")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 초기 상태 뷰
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("대용량 파일")
                .font(.title)
            Text("임계값 이상의 큰 파일을 검색합니다.\n위에서 최소 크기를 설정하고 스캔을 시작하세요.")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Helpers

    /// 로그 스케일 변환 (바이트 → 슬라이더 값)
    private func logValue(_ bytes: Int64) -> Double {
        log(Double(bytes))
    }

    /// 로그 스케일 역변환 (슬라이더 값 → 바이트)
    private func expValue(_ logVal: Double) -> Int64 {
        Int64(exp(logVal))
    }

    /// 날짜를 포맷팅한다.
    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = Locale(identifier: "ko_KR")
        return formatter.string(from: date)
    }
}

#Preview {
    LargeFilesView()
        .frame(width: 700, height: 500)
}
