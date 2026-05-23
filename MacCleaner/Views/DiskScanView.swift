import SwiftUI

/// 디스크 정리 화면
/// 불필요한 파일을 스캔하고 카테고리별로 선택하여 삭제할 수 있다.
struct DiskScanView: View {
    @StateObject private var viewModel = DiskViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // 메인 콘텐츠
            if viewModel.isScanning {
                scanningView
            } else if let result = viewModel.scanResult {
                scanResultView(result)
            } else {
                emptyStateView
            }

            // 하단 바 (스캔 결과가 있을 때만)
            if viewModel.scanResult != nil && !viewModel.isScanning {
                bottomBar
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            if viewModel.isCleaning {
                ProgressOverlay(
                    message: "선택된 파일을 정리하고 있습니다...",
                    onCancel: nil
                )
            }
        }
        .alert("삭제 확인", isPresented: $viewModel.showConfirmation) {
            Button("취소", role: .cancel) {}
            Button("삭제", role: .destructive) {
                viewModel.cleanSelectedFiles()
            }
        } message: {
            Text("\(viewModel.selectedFiles.count)개 파일 (\(DashboardViewModel.formatBytes(UInt64(viewModel.selectedTotalSize))))을 휴지통으로 이동하시겠습니까?")
        }
        .alert("정리 완료", isPresented: .init(
            get: { viewModel.cleanResult != nil },
            set: { if !$0 { viewModel.cleanResult = nil } }
        )) {
            Button("확인", role: .cancel) {}
        } message: {
            if let result = viewModel.cleanResult {
                Text("성공: \(result.succeeded.count)개, 실패: \(result.failed.count)개, 건너뜀: \(result.skipped.count)개\n해제된 용량: \(DashboardViewModel.formatBytes(UInt64(result.freedBytes)))")
            }
        }
    }

    // MARK: - Subviews

    /// 스캔 전 초기 상태 뷰
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "internaldrive")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("디스크 정리")
                .font(.title)
            Text("불필요한 파일을 스캔하고 정리합니다.")
                .font(.body)
                .foregroundStyle(.secondary)
            Button(action: { viewModel.startScan() }) {
                Label("스캔 시작", systemImage: "magnifyingglass")
                    .font(.system(size: 14))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 스캔 진행 중 뷰
    private var scanningView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text(viewModel.scanProgress)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 스캔 결과 뷰
    private func scanResultView(_ result: ScanResult) -> some View {
        VStack(spacing: 0) {
            // 상단 요약
            HStack {
                Text("스캔 결과: \(result.fileCount)개 파일, \(DashboardViewModel.formatBytes(UInt64(result.totalSize)))")
                    .font(.system(size: 14, weight: .medium))
                Spacer()
                Button(action: { viewModel.startScan() }) {
                    Label("다시 스캔", systemImage: "arrow.clockwise")
                        .font(.system(size: 13))
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            // 카테고리별 리스트
            List {
                ForEach(result.categories, id: \.category) { categoryResult in
                    if !categoryResult.files.isEmpty {
                        categorySection(categoryResult)
                    }
                }
            }
            .listStyle(.inset)
        }
    }

    /// 카테고리 섹션
    private func categorySection(_ categoryResult: CategoryResult) -> some View {
        DisclosureGroup {
            ForEach(categoryResult.files) { file in
                fileRow(file)
            }
        } label: {
            categoryHeader(categoryResult)
        }
    }

    /// 카테고리 헤더
    private func categoryHeader(_ categoryResult: CategoryResult) -> some View {
        HStack(spacing: 12) {
            Toggle(
                isOn: Binding(
                    get: { viewModel.allSelected(for: categoryResult.category) },
                    set: { isOn in
                        if isOn {
                            viewModel.selectAll(for: categoryResult.category)
                        } else {
                            viewModel.deselectAll(for: categoryResult.category)
                        }
                    }
                )
            ) {
                EmptyView()
            }
            .toggleStyle(.checkbox)
            .frame(minWidth: 24, minHeight: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(categoryResult.category.displayName)
                    .font(.system(size: 14, weight: .medium))
                Text("\(categoryResult.files.count)개 파일 · \(DashboardViewModel.formatBytes(UInt64(categoryResult.totalSize)))")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }

    /// 파일 행
    private func fileRow(_ file: JunkFile) -> some View {
        HStack(spacing: 12) {
            Toggle(
                isOn: Binding(
                    get: { viewModel.isSelected(file) },
                    set: { _ in viewModel.toggleFileSelection(file) }
                )
            ) {
                EmptyView()
            }
            .toggleStyle(.checkbox)
            .frame(minWidth: 24, minHeight: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(file.url.lastPathComponent)
                    .font(.system(size: 13))
                    .lineLimit(1)
                Text(file.path)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            Spacer()

            Text(DashboardViewModel.formatBytes(UInt64(file.size)))
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    /// 하단 액션 바
    private var bottomBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 16) {
                Text("선택: \(viewModel.selectedFiles.count)개 파일")
                    .font(.system(size: 13))
                Text(DashboardViewModel.formatBytes(UInt64(viewModel.selectedTotalSize)))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.blue)

                Spacer()

                Button(action: { viewModel.showConfirmation = true }) {
                    Label("삭제", systemImage: "trash")
                        .font(.system(size: 13))
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(viewModel.selectedFiles.isEmpty)
                .frame(minWidth: 24, minHeight: 24)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(.bar)
    }
}

#Preview {
    DiskScanView()
        .frame(width: 700, height: 500)
}
