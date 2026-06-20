import Foundation
import SwiftUI

/// 디스크 정리 화면의 비즈니스 로직을 담당하는 ViewModel
/// 스캔 결과 관리, 파일 선택, 삭제 작업을 처리한다.
@MainActor
class DiskViewModel: ObservableObject {
    /// 스캔 결과
    @Published var scanResult: ScanResult?
    /// 선택된 파일 ID 집합
    @Published var selectedFiles: Set<UUID> = []
    /// 스캔 진행 중 여부
    @Published var isScanning: Bool = false
    /// 정리 진행 중 여부
    @Published var isCleaning: Bool = false
    /// 스캔 진행 상태 텍스트
    @Published var scanProgress: String = ""
    /// 정리 결과
    @Published var cleanResult: TrashResult?
    /// 삭제 확인 Alert 표시 여부
    @Published var showConfirmation: Bool = false

    private let diskScanner = DiskScannerService()
    private let trashService = TrashService()

    /// 현재 스캔 Task (취소 지원)
    private var scanTask: Task<Void, Never>?

    /// 디스크 스캔을 시작한다.
    func startScan() {
        guard !isScanning else { return }

        isScanning = true
        scanProgress = "스캔 준비 중..."
        scanResult = nil
        selectedFiles = []
        cleanResult = nil

        scanTask = Task {
            do {
                scanProgress = "불필요한 파일을 검색하고 있습니다..."
                let result = try await diskScanner.scanForJunkFiles()

                // Task가 취소되었으면 결과를 반영하지 않음
                if Task.isCancelled {
                    self.scanProgress = "스캔이 취소되었습니다."
                } else {
                    self.scanResult = result
                    self.scanProgress = "스캔 완료: \(result.fileCount)개 파일 발견"
                }
            } catch is CancellationError {
                self.scanProgress = "스캔이 취소되었습니다."
            } catch let error as DiskScanError {
                switch error {
                case .cancelled:
                    self.scanProgress = "스캔이 취소되었습니다."
                case .memoryLimitExceeded:
                    self.scanProgress = "메모리 사용량이 높아 스캔을 중단했습니다. 일부 결과만 표시됩니다."
                }
            } catch {
                self.scanProgress = "스캔 실패: \(error.localizedDescription)"
            }
            self.isScanning = false
        }
    }

    /// 진행 중인 스캔을 취소한다.
    func cancelScan() {
        scanTask?.cancel()
        scanTask = nil
    }

    /// 개별 파일의 선택 상태를 토글한다.
    /// - Parameter file: 선택/해제할 파일
    func toggleFileSelection(_ file: JunkFile) {
        if selectedFiles.contains(file.id) {
            selectedFiles.remove(file.id)
        } else {
            selectedFiles.insert(file.id)
        }
    }

    /// 지정된 카테고리의 모든 파일을 선택한다.
    /// - Parameter category: 전체 선택할 카테고리
    func selectAll(for category: FileCategory) {
        guard let result = scanResult else { return }
        guard let categoryResult = result.categories.first(where: { $0.category == category }) else { return }

        for file in categoryResult.files {
            selectedFiles.insert(file.id)
        }
    }

    /// 지정된 카테고리의 모든 파일 선택을 해제한다.
    /// - Parameter category: 전체 해제할 카테고리
    func deselectAll(for category: FileCategory) {
        guard let result = scanResult else { return }
        guard let categoryResult = result.categories.first(where: { $0.category == category }) else { return }

        for file in categoryResult.files {
            selectedFiles.remove(file.id)
        }
    }

    /// 선택된 파일을 휴지통으로 이동한다.
    func cleanSelectedFiles() {
        guard !isCleaning, !selectedFiles.isEmpty else { return }

        isCleaning = true

        Task {
            let filesToClean = allSelectedJunkFiles.map { $0.url }

            do {
                let result = try await trashService.moveToTrash(filesToClean)
                self.cleanResult = result
                // 성공적으로 삭제된 파일을 선택 목록에서 제거
                let succeededPaths = Set(result.succeeded.map { $0.path })
                self.selectedFiles = self.selectedFiles.filter { id in
                    guard let file = self.findFile(by: id) else { return false }
                    return !succeededPaths.contains(file.path)
                }
            } catch {
                self.scanProgress = "정리 실패: \(error.localizedDescription)"
            }
            self.isCleaning = false
        }
    }

    /// 선택된 파일의 총 크기 (바이트)
    var selectedTotalSize: Int64 {
        allSelectedJunkFiles.reduce(0) { $0 + $1.size }
    }

    /// 파일이 선택되었는지 확인한다.
    /// - Parameter file: 확인할 파일
    /// - Returns: 선택되었으면 true
    func isSelected(_ file: JunkFile) -> Bool {
        selectedFiles.contains(file.id)
    }

    /// 지정된 카테고리의 모든 파일이 선택되었는지 확인한다.
    /// - Parameter category: 확인할 카테고리
    /// - Returns: 모든 파일이 선택되었으면 true (빈 카테고리는 false)
    func allSelected(for category: FileCategory) -> Bool {
        guard let result = scanResult else { return false }
        guard let categoryResult = result.categories.first(where: { $0.category == category }) else { return false }
        guard !categoryResult.files.isEmpty else { return false }

        return categoryResult.files.allSatisfy { selectedFiles.contains($0.id) }
    }

    // MARK: - Private Helpers

    /// 선택된 모든 JunkFile 객체를 반환한다.
    private var allSelectedJunkFiles: [JunkFile] {
        guard let result = scanResult else { return [] }
        return result.categories.flatMap { $0.files }.filter { selectedFiles.contains($0.id) }
    }

    /// ID로 JunkFile을 찾는다.
    private func findFile(by id: UUID) -> JunkFile? {
        guard let result = scanResult else { return nil }
        return result.categories.flatMap { $0.files }.first { $0.id == id }
    }
}
