import Foundation
import SwiftUI

/// 대시보드 화면의 비즈니스 로직을 담당하는 ViewModel
/// 디스크 사용량, 메모리 사용량, 카테고리별 사용량을 관리한다.
/// 5초 주기로 메모리 사용량을 자동 갱신한다.
@MainActor
class DashboardViewModel: ObservableObject {
    /// 디스크 사용량 정보
    @Published var diskUsage: DiskUsage?
    /// 메모리 사용량 정보
    @Published var memoryUsage: MemoryUsage?
    /// 데이터 로딩 중 여부
    @Published var isLoading: Bool = true
    /// 에러 메시지 (nil이면 에러 없음)
    @Published var errorMessage: String?
    /// 카테고리별 디스크 사용량
    @Published var categoryUsages: [(category: FileCategory, size: UInt64)] = []

    private let memoryService = MemoryService()
    private var timer: Timer?

    /// 최대 재시도 횟수
    private let maxRetryCount = 3
    /// 현재 재시도 횟수
    private var retryCount = 0

    init() {
        loadData()
        startMemoryTimer()
    }

    deinit {
        timer?.invalidate()
    }

    /// 디스크 + 메모리 데이터를 모두 로드한다.
    /// 최대 3회까지만 재시도한다.
    func loadData() {
        isLoading = true
        errorMessage = nil

        refreshDiskUsage()
        Task {
            await refreshMemoryUsage()
            loadCategoryUsages()
            isLoading = false
        }
    }

    /// 에러 발생 후 수동 재시도. 최대 횟수 초과 시 안내 메시지 표시.
    func retryLoadData() {
        retryCount += 1
        if retryCount > maxRetryCount {
            errorMessage = "여러 차례 시도했지만 데이터를 불러올 수 없습니다. 잠시 후 다시 시도해주세요."
            return
        }
        loadData()
    }

    /// 재시도 카운터를 초기화한다 (화면 전환 등에서 사용).
    func resetRetryCount() {
        retryCount = 0
    }

    /// 디스크 사용량을 조회한다.
    /// FileManager의 attributesOfFileSystem을 사용하여 루트 볼륨 정보를 가져온다.
    func refreshDiskUsage() {
        do {
            let attributes = try FileManager.default.attributesOfFileSystem(forPath: "/")
            guard let totalSize = attributes[.systemSize] as? UInt64,
                  let freeSize = attributes[.systemFreeSize] as? UInt64 else {
                errorMessage = "디스크 정보를 읽을 수 없습니다."
                return
            }
            let usedSize = totalSize - freeSize
            diskUsage = DiskUsage(total: totalSize, used: usedSize, free: freeSize)
        } catch {
            errorMessage = "디스크 정보 조회 실패: \(error.localizedDescription)"
        }
    }

    /// 메모리 사용량을 조회한다.
    /// MemoryService actor를 통해 시스템 메모리 상태를 가져온다.
    func refreshMemoryUsage() async {
        let usage = await memoryService.getCurrentMemoryUsage()
        memoryUsage = usage
    }

    /// 5초 주기로 메모리 사용량을 갱신하는 타이머를 시작한다.
    private func startMemoryTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor in
                await self.refreshMemoryUsage()
            }
        }
    }

    /// 카테고리별 디스크 사용량을 계산한다.
    /// 각 카테고리의 scanPaths를 순회하며 디렉토리 크기를 합산한다.
    private func loadCategoryUsages() {
        var results: [(category: FileCategory, size: UInt64)] = []

        for category in FileCategory.allCases {
            var totalSize: UInt64 = 0
            for path in category.scanPaths {
                totalSize += directorySize(at: path)
            }
            results.append((category: category, size: totalSize))
        }

        categoryUsages = results.sorted { $0.size > $1.size }
    }

    /// 지정된 경로의 디렉토리 크기를 계산한다 (1단계 깊이만).
    /// 접근 불가한 경로는 0을 반환한다.
    private func directorySize(at path: String) -> UInt64 {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: path) else { return 0 }

        var size: UInt64 = 0
        guard let enumerator = fileManager.enumerator(
            at: URL(fileURLWithPath: path),
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return 0 }

        // 최대 1000개 파일만 계산 (성능 보호)
        var count = 0
        let maxFiles = 1000

        while let fileURL = enumerator.nextObject() as? URL, count < maxFiles {
            count += 1
            do {
                let resourceValues = try fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
                if resourceValues.isRegularFile == true {
                    size += UInt64(resourceValues.fileSize ?? 0)
                }
            } catch {
                continue
            }
        }

        return size
    }

    /// 바이트를 사람이 읽기 쉬운 형식으로 변환한다.
    static func formatBytes(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824.0
        if gb >= 1.0 {
            return String(format: "%.2f GB", gb)
        }
        let mb = Double(bytes) / 1_048_576.0
        if mb >= 1.0 {
            return String(format: "%.1f MB", mb)
        }
        let kb = Double(bytes) / 1024.0
        return String(format: "%.0f KB", kb)
    }
}
