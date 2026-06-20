import Foundation
import AppKit

/// 디스크 스캔 중 발생할 수 있는 에러
enum DiskScanError: Error {
    /// 스캔이 취소됨
    case cancelled
    /// 메모리 제한 초과
    case memoryLimitExceeded
}

/// 디스크를 스캔하여 불필요한 파일을 카테고리별로 탐지하는 서비스
/// Actor로 구현하여 동시 접근 시 data race를 방지한다.
actor DiskScannerService {
    /// 카테고리당 최대 파일 수 제한
    private let maxFilesPerCategory = 500

    /// 로그 파일 보관 기간 (7일)
    private let logRetentionDays: Int = 7

    /// 전체 스캔 결과 최대 파일 수 (메모리 보호)
    private let maxTotalFiles = 5000

    private let fileManager = FileManager.default

    /// 모든 카테고리의 불필요한 파일을 스캔한다.
    /// - Returns: 카테고리별 결과와 건너뛴 파일 수를 포함하는 ScanResult
    /// - Throws: DiskScanError.cancelled (취소 시), DiskScanError.memoryLimitExceeded (메모리 초과 시)
    func scanForJunkFiles() async throws -> ScanResult {
        var categoryResults: [CategoryResult] = []
        var totalSkipped = 0
        var totalFileCount = 0

        for category in FileCategory.allCases {
            // Task 취소 확인
            if Task.isCancelled {
                throw DiskScanError.cancelled
            }

            // 협력적 스케줄링을 위해 각 카테고리 사이에 yield
            await Task.yield()

            let (files, skipped) = await scanCategory(category)
            let categoryResult = CategoryResult(category: category, files: files)
            categoryResults.append(categoryResult)
            totalSkipped += skipped
            totalFileCount += files.count

            // 전체 파일 수 제한 (메모리 보호)
            if totalFileCount >= maxTotalFiles {
                break
            }
        }

        return ScanResult(categories: categoryResults, skippedCount: totalSkipped)
    }

    /// 단일 카테고리의 파일을 스캔한다.
    /// - Parameter category: 스캔할 파일 카테고리
    /// - Returns: 탐지된 파일 목록과 건너뛴 파일 수의 튜플
    private func scanCategory(_ category: FileCategory) async -> ([JunkFile], Int) {
        var files: [JunkFile] = []
        var skippedCount = 0

        for scanPath in category.scanPaths {
            // Task 취소 확인
            if Task.isCancelled {
                break
            }

            // 협력적 스케줄링
            await Task.yield()

            let (scannedFiles, skipped) = scanDirectory(
                at: scanPath,
                category: category
            )
            files.append(contentsOf: scannedFiles)
            skippedCount += skipped

            // 카테고리당 최대 파일 수 제한 확인
            if files.count >= maxFilesPerCategory {
                files = Array(files.prefix(maxFilesPerCategory))
                break
            }
        }

        // 최종적으로 카테고리당 최대 파일 수 제한 적용
        if files.count > maxFilesPerCategory {
            files = Array(files.prefix(maxFilesPerCategory))
        }

        return (files, skippedCount)
    }

    /// 지정된 디렉토리에서 파일을 열거하고 필터링한다.
    /// - Parameters:
    ///   - path: 스캔할 디렉토리 경로
    ///   - category: 파일 카테고리
    /// - Returns: 탐지된 파일 목록과 건너뛴 파일 수의 튜플
    private func scanDirectory(at path: String, category: FileCategory) -> ([JunkFile], Int) {
        var files: [JunkFile] = []
        var skippedCount = 0

        let directoryURL = URL(fileURLWithPath: path)

        // 디렉토리 존재 여부 확인
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return ([], 0)
        }

        // 디렉토리 내 파일 열거
        guard let enumerator = fileManager.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: [.fileSizeKey, .contentAccessDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            skippedCount += 1
            return ([], skippedCount)
        }

        for case let fileURL as URL in enumerator {
            // Task 취소 확인 (동기 컨텍스트에서는 Task.isCancelled 사용 불가하므로 파일 수 제한으로 보호)
            // 카테고리당 최대 파일 수 제한
            if files.count >= maxFilesPerCategory {
                break
            }

            do {
                let resourceValues = try fileURL.resourceValues(
                    forKeys: [.fileSizeKey, .contentAccessDateKey, .isRegularFileKey]
                )

                // 일반 파일만 처리 (디렉토리 제외)
                guard resourceValues.isRegularFile == true else {
                    continue
                }

                let fileSize = Int64(resourceValues.fileSize ?? 0)
                let lastAccessed = resourceValues.contentAccessDate ?? Date.distantPast

                // 로그 카테고리: 7일 이상 된 파일만 포함
                if category == .logs {
                    let sevenDaysAgo = Calendar.current.date(
                        byAdding: .day,
                        value: -logRetentionDays,
                        to: Date()
                    ) ?? Date()

                    if lastAccessed > sevenDaysAgo {
                        continue
                    }
                }

                // 사용 중인 파일 기본 확인 (쓰기 잠금 체크)
                if isFileInUse(fileURL) {
                    skippedCount += 1
                    continue
                }

                let junkFile = JunkFile(
                    path: fileURL.path,
                    size: fileSize,
                    category: category,
                    lastAccessed: lastAccessed
                )
                files.append(junkFile)

            } catch {
                // 권한 오류 등 접근 불가 파일은 건너뛰고 카운트
                skippedCount += 1
                continue
            }
        }

        return (files, skippedCount)
    }

    /// 파일이 다른 프로세스에 의해 사용 중인지 확인한다.
    /// - Parameter url: 확인할 파일의 URL
    /// - Returns: 파일이 사용 중이면 true
    func isFileInUse(_ url: URL) -> Bool {
        let path = url.path
        let fileDescriptor = open(path, O_RDONLY | O_NONBLOCK)

        guard fileDescriptor != -1 else {
            // 파일을 열 수 없으면 사용 중으로 간주
            return true
        }

        defer { close(fileDescriptor) }

        // fcntl로 파일 잠금 상태 확인 (non-blocking)
        var lockInfo = flock()
        lockInfo.l_type = Int16(F_WRLCK)
        lockInfo.l_whence = Int16(SEEK_SET)
        lockInfo.l_start = 0
        lockInfo.l_len = 0

        let result = fcntl(fileDescriptor, F_GETLK, &lockInfo)

        if result == -1 {
            // fcntl 실패 시 안전하게 사용 중으로 간주
            return true
        }

        // 다른 프로세스가 잠금을 보유하고 있으면 사용 중
        return lockInfo.l_type != Int16(F_UNLCK)
    }

    // MARK: - 대용량 파일 스캔

    /// 제외할 시스템 경로 접두사 목록
    private static let excludedSystemPrefixes: [String] = [
        "/System",
        "/usr",
        "/bin",
        "/sbin",
        "/Library/Apple"
    ]

    /// 대용량 파일 결과 최대 개수
    private let maxLargeFileResults = 1000

    /// 지정된 임계값 이상의 대용량 파일을 스캔한다.
    /// - Parameter threshold: 파일 크기 임계값 (바이트 단위, 기본 100MB)
    /// - Returns: 임계값 이상의 파일 목록 (크기 내림차순 정렬, 최대 1000개)
    /// - Throws: DiskScanError.cancelled (취소 시)
    func scanForLargeFiles(threshold: Int64 = 104_857_600) async throws -> [JunkFile] {
        let homeDirectory = NSHomeDirectory()
        let homeURL = URL(fileURLWithPath: homeDirectory)
        let runningBundlePaths = getRunningAppBundlePaths()

        var largeFiles: [JunkFile] = []

        guard let enumerator = fileManager.enumerator(
            at: homeURL,
            includingPropertiesForKeys: [.fileSizeKey, .contentAccessDateKey, .isRegularFileKey, .isDirectoryKey],
            options: [.skipsPackageDescendants]
        ) else {
            return []
        }

        var fileCount = 0

        while let fileURL = enumerator.nextObject() as? URL {
            // Task 취소 확인
            if Task.isCancelled {
                throw DiskScanError.cancelled
            }

            // 협력적 스케줄링: 100개 파일마다 yield
            fileCount += 1
            if fileCount % 100 == 0 {
                await Task.yield()
            }

            let filePath = fileURL.path

            // 시스템 경로 제외
            if isSystemPath(filePath) {
                enumerator.skipDescendants()
                continue
            }

            // 실행 중인 앱 번들 제외
            if runningBundlePaths.contains(where: { filePath.hasPrefix($0) }) {
                enumerator.skipDescendants()
                continue
            }

            do {
                let resourceValues = try fileURL.resourceValues(
                    forKeys: [.fileSizeKey, .contentAccessDateKey, .isRegularFileKey, .isDirectoryKey]
                )

                // 디렉토리는 건너뛰기 (열거는 계속)
                guard resourceValues.isRegularFile == true else {
                    continue
                }

                let fileSize = Int64(resourceValues.fileSize ?? 0)

                // 임계값 미만 파일 건너뛰기
                guard fileSize >= threshold else {
                    continue
                }

                let lastAccessed = resourceValues.contentAccessDate ?? Date.distantPast

                let junkFile = JunkFile(
                    path: filePath,
                    size: fileSize,
                    category: .downloads, // 대용량 파일은 카테고리 구분 없이 downloads로 분류
                    lastAccessed: lastAccessed
                )
                largeFiles.append(junkFile)

            } catch {
                // 권한 오류 등 접근 불가 파일은 건너뛰고 계속 진행
                continue
            }
        }

        // 크기 내림차순 정렬
        largeFiles.sort { $0.size > $1.size }

        // 최대 결과 수 제한
        if largeFiles.count > maxLargeFileResults {
            largeFiles = Array(largeFiles.prefix(maxLargeFileResults))
        }

        return largeFiles
    }

    /// 주어진 경로가 제외 대상 시스템 경로인지 확인한다.
    /// - Parameter path: 확인할 파일 경로
    /// - Returns: 시스템 경로이면 true
    private func isSystemPath(_ path: String) -> Bool {
        for prefix in Self.excludedSystemPrefixes {
            if path.hasPrefix(prefix) {
                return true
            }
        }
        return false
    }

    /// 현재 실행 중인 앱 번들의 경로 집합을 반환한다.
    /// - Returns: 실행 중인 앱 번들 경로의 Set
    private nonisolated func getRunningAppBundlePaths() -> Set<String> {
        let runningApps = NSWorkspace.shared.runningApplications
        var bundlePaths = Set<String>()
        for app in runningApps {
            if let bundleURL = app.bundleURL {
                bundlePaths.insert(bundleURL.path)
            }
        }
        return bundlePaths
    }
}
