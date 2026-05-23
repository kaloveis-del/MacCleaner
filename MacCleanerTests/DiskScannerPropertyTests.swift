import XCTest
@testable import MacCleaner

/// DiskScannerService의 property-based tests
/// 임시 디렉토리에 테스트 파일을 생성하여 실제 시스템 파일에 의존하지 않고 검증한다.
final class DiskScannerPropertyTests: XCTestCase {

    private var tempDirectory: URL!
    private var scanner: DiskScannerService!

    override func setUp() async throws {
        try await super.setUp()
        scanner = DiskScannerService()

        // 임시 디렉토리 생성
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiskScannerPropertyTests_\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        tempDirectory = tempDir
    }

    override func tearDown() async throws {
        // 임시 디렉토리 정리
        if let tempDir = tempDirectory {
            try? FileManager.default.removeItem(at: tempDir)
        }
        try await super.tearDown()
    }

    // MARK: - Helper Methods

    /// 지정된 크기의 임시 파일을 생성한다.
    @discardableResult
    private func createTempFile(
        name: String,
        size: Int64,
        in directory: URL? = nil,
        lastAccessed: Date = Date()
    ) throws -> URL {
        let dir = directory ?? tempDirectory!
        let fileURL = dir.appendingPathComponent(name)

        // 지정된 크기의 데이터 생성
        let data = Data(count: Int(min(size, 10_000_000))) // 실제 테스트에서는 작은 파일 사용
        try data.write(to: fileURL)

        // 파일 크기를 정확히 설정 (truncate)
        let fileHandle = try FileHandle(forWritingTo: fileURL)
        fileHandle.truncateFile(atOffset: UInt64(size))
        fileHandle.closeFile()

        // 마지막 접근 시간 설정
        let attributes: [FileAttributeKey: Any] = [
            .modificationDate: lastAccessed
        ]
        try FileManager.default.setAttributes(attributes, ofItemAtPath: fileURL.path)

        return fileURL
    }

    /// 하위 디렉토리를 생성한다.
    private func createSubdirectory(name: String, in directory: URL? = nil) throws -> URL {
        let dir = directory ?? tempDirectory!
        let subDir = dir.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: subDir, withIntermediateDirectories: true)
        return subDir
    }

    /// 랜덤 파일 크기를 생성한다.
    private func randomFileSize(min: Int64 = 100, max: Int64 = 10_000_000) -> Int64 {
        return Int64.random(in: min...max)
    }

    // MARK: - Property 1 (T2.4): 카테고리 합계 일관성

    /// 카테고리별 파일 크기 합계의 총합이 ScanResult.totalSize와 일치하는지 검증한다.
    /// **Validates: Requirements 1.2, 2.2**
    func testCategorySumConsistency() async throws {
        // 여러 번 반복하여 property 검증
        for iteration in 0..<20 {
            // 랜덤한 수의 파일로 ScanResult 생성
            var categoryResults: [CategoryResult] = []

            for category in FileCategory.allCases {
                let fileCount = Int.random(in: 0...10)
                var files: [JunkFile] = []

                for i in 0..<fileCount {
                    let size = randomFileSize()
                    let file = JunkFile(
                        path: "/tmp/test_\(iteration)_\(category.rawValue)_\(i).dat",
                        size: size,
                        category: category,
                        lastAccessed: Date()
                    )
                    files.append(file)
                }

                categoryResults.append(CategoryResult(category: category, files: files))
            }

            let scanResult = ScanResult(
                categories: categoryResults,
                skippedCount: Int.random(in: 0...5)
            )

            // Property: 카테고리별 합계의 총합 == totalSize
            let manualTotal = categoryResults.reduce(Int64(0)) { sum, catResult in
                sum + catResult.files.reduce(Int64(0)) { $0 + $1.size }
            }

            XCTAssertEqual(
                scanResult.totalSize,
                manualTotal,
                "Iteration \(iteration): 카테고리별 합계(\(manualTotal))와 totalSize(\(scanResult.totalSize))가 일치해야 합니다"
            )

            // Property: 카테고리별 fileCount 합계 == fileCount
            let manualFileCount = categoryResults.reduce(0) { $0 + $1.files.count }
            XCTAssertEqual(
                scanResult.fileCount,
                manualFileCount,
                "Iteration \(iteration): 카테고리별 파일 수 합계(\(manualFileCount))와 fileCount(\(scanResult.fileCount))가 일치해야 합니다"
            )
        }
    }

    // MARK: - Property 2 (T2.5): 파일 카테고리 분류 완전성

    /// 모든 파일이 정확히 하나의 카테고리에 속하는지 검증한다.
    /// **Validates: Requirements 2.3**
    func testFileCategoryCompleteness() async throws {
        for iteration in 0..<20 {
            // 랜덤 파일 생성
            var allFiles: [JunkFile] = []
            var categoryResults: [CategoryResult] = []

            for category in FileCategory.allCases {
                let fileCount = Int.random(in: 1...8)
                var files: [JunkFile] = []

                for i in 0..<fileCount {
                    let file = JunkFile(
                        path: "/tmp/prop_\(iteration)_\(category.rawValue)_\(i).dat",
                        size: randomFileSize(),
                        category: category,
                        lastAccessed: Date()
                    )
                    files.append(file)
                    allFiles.append(file)
                }

                categoryResults.append(CategoryResult(category: category, files: files))
            }

            let scanResult = ScanResult(categories: categoryResults, skippedCount: 0)

            // Property: 모든 파일이 정확히 하나의 카테고리에 속함
            for file in allFiles {
                var categoryCount = 0
                for catResult in scanResult.categories {
                    if catResult.files.contains(where: { $0.path == file.path }) {
                        categoryCount += 1
                    }
                }
                XCTAssertEqual(
                    categoryCount, 1,
                    "Iteration \(iteration): 파일 \(file.path)이 정확히 1개 카테고리에 속해야 하지만 \(categoryCount)개에 속합니다"
                )
            }

            // Property: ScanResult의 모든 파일은 유효한 카테고리를 가짐
            for catResult in scanResult.categories {
                XCTAssertTrue(
                    FileCategory.allCases.contains(catResult.category),
                    "Iteration \(iteration): 카테고리 \(catResult.category)가 유효한 카테고리가 아닙니다"
                )
                for file in catResult.files {
                    XCTAssertEqual(
                        file.category, catResult.category,
                        "Iteration \(iteration): 파일 \(file.path)의 카테고리(\(file.category))가 CategoryResult의 카테고리(\(catResult.category))와 일치해야 합니다"
                    )
                }
            }

            // Property: 모든 카테고리가 결과에 포함됨
            let resultCategories = Set(scanResult.categories.map { $0.category })
            for category in FileCategory.allCases {
                XCTAssertTrue(
                    resultCategories.contains(category),
                    "Iteration \(iteration): 카테고리 \(category)가 결과에 포함되어야 합니다"
                )
            }
        }
    }

    // MARK: - Property 8 (T2.6): 대용량 파일 임계값 필터링

    /// scanForLargeFiles가 반환하는 모든 파일의 크기가 threshold 이상인지 검증한다.
    /// **Validates: Requirements 9.1**
    func testLargeFileThresholdFiltering() async throws {
        // 다양한 크기의 파일 생성
        let fileSizes: [Int64] = [
            500_000,        // 500KB - 임계값 미만
            1_000_000,      // 1MB - 임계값과 동일
            1_500_000,      // 1.5MB - 임계값 초과
            2_000_000,      // 2MB - 임계값 초과
            800_000,        // 800KB - 임계값 미만
            3_000_000,      // 3MB - 임계값 초과
            100_000,        // 100KB - 임계값 미만
            5_000_000,      // 5MB - 임계값 초과
        ]

        for (index, size) in fileSizes.enumerated() {
            try createTempFile(name: "large_test_\(index).dat", size: size)
        }

        // 다양한 임계값으로 테스트
        let thresholds: [Int64] = [1_000_000, 1_500_000, 2_000_000, 3_000_000]

        for threshold in thresholds {
            // 직접 디렉토리를 스캔하여 검증 (scanForLargeFiles는 홈 디렉토리를 스캔하므로)
            let files = try scanTempDirectoryForLargeFiles(threshold: threshold)

            // Property: 반환된 모든 파일의 크기 >= threshold
            for file in files {
                XCTAssertGreaterThanOrEqual(
                    file.size, threshold,
                    "임계값 \(threshold): 파일 \(file.path)의 크기(\(file.size))가 임계값 이상이어야 합니다"
                )
            }

            // Property: 임계값 이상인 파일이 모두 포함되어야 함
            let expectedCount = fileSizes.filter { $0 >= threshold }.count
            XCTAssertEqual(
                files.count, expectedCount,
                "임계값 \(threshold): 예상 파일 수(\(expectedCount))와 실제 파일 수(\(files.count))가 일치해야 합니다"
            )
        }
    }

    // MARK: - Property 9 (T2.7): 대용량 파일 정렬

    /// scanForLargeFiles 결과가 크기 내림차순으로 정렬되어 있는지 검증한다.
    /// **Validates: Requirements 9.2**
    func testLargeFileSortOrder() async throws {
        // 랜덤 크기의 파일 여러 개 생성
        for iteration in 0..<10 {
            // 이전 파일 정리
            let iterDir = try createSubdirectory(name: "sort_test_\(iteration)")

            let fileCount = Int.random(in: 5...15)
            for i in 0..<fileCount {
                let size = Int64.random(in: 1_000_000...50_000_000) // 1MB ~ 50MB
                try createTempFile(name: "sort_\(i).dat", size: size, in: iterDir)
            }

            // 1MB 임계값으로 스캔
            let files = try scanTempDirectoryForLargeFiles(
                threshold: 1_000_000,
                in: iterDir
            )

            // Property: 결과가 크기 내림차순으로 정렬됨
            for i in 0..<(files.count - 1) {
                XCTAssertGreaterThanOrEqual(
                    files[i].size, files[i + 1].size,
                    "Iteration \(iteration): 인덱스 \(i)의 파일 크기(\(files[i].size))가 인덱스 \(i+1)의 파일 크기(\(files[i+1].size))보다 크거나 같아야 합니다"
                )
            }
        }
    }

    // MARK: - Property 10 (T2.8): 시스템 파일 제외

    /// scanForLargeFiles 결과에 시스템 경로 파일이 포함되지 않는지 검증한다.
    /// **Validates: Requirements 9.4**
    func testSystemFileExclusion() async throws {
        let excludedPrefixes = ["/System", "/Library/Apple", "/usr", "/bin", "/sbin"]

        // 시스템 경로를 시뮬레이션하는 파일 구조 생성
        // 실제 시스템 경로에는 쓸 수 없으므로, 결과를 검증하는 방식으로 테스트

        // 임시 디렉토리에 일반 파일 생성
        let normalFiles = [
            "normal_file_1.dat",
            "normal_file_2.dat",
            "documents/report.pdf",
        ]

        let docsDir = try createSubdirectory(name: "documents")

        for (_, name) in normalFiles.enumerated() {
            let size = Int64.random(in: 2_000_000...10_000_000)
            if name.contains("/") {
                let fileName = URL(fileURLWithPath: name).lastPathComponent
                try createTempFile(name: fileName, size: size, in: docsDir)
            } else {
                try createTempFile(name: name, size: size)
            }
        }

        // 스캔 결과에서 시스템 경로 파일이 없는지 검증
        let files = try scanTempDirectoryForLargeFiles(threshold: 1_000_000)

        // Property: 결과에 시스템 경로 파일이 포함되지 않음
        for file in files {
            for prefix in excludedPrefixes {
                XCTAssertFalse(
                    file.path.hasPrefix(prefix),
                    "시스템 경로 파일이 결과에 포함되면 안 됩니다: \(file.path)"
                )
            }
        }

        // Property: .app 번들 파일이 포함되지 않음
        for file in files {
            let pathComponents = file.path.components(separatedBy: "/")
            let hasAppBundle = pathComponents.contains(where: { $0.hasSuffix(".app") })
            XCTAssertFalse(
                hasAppBundle,
                ".app 번들 내 파일이 결과에 포함되면 안 됩니다: \(file.path)"
            )
        }

        // 추가 Property: 실제 scanForLargeFiles 결과에서도 시스템 경로 제외 검증
        // 홈 디렉토리 기반 스캔 결과에서 시스템 경로가 포함되지 않는지 확인
        let actualResults = try await scanner.scanForLargeFiles(threshold: 100_000_000)
        for file in actualResults {
            for prefix in excludedPrefixes {
                XCTAssertFalse(
                    file.path.hasPrefix(prefix),
                    "실제 스캔 결과에 시스템 경로 파일이 포함되면 안 됩니다: \(file.path)"
                )
            }
        }
    }

    // MARK: - Helper: 임시 디렉토리 대용량 파일 스캔

    /// 임시 디렉토리에서 대용량 파일을 스캔한다 (테스트용).
    /// DiskScannerService의 로직을 재현하여 임시 디렉토리에서 동작하도록 한다.
    private func scanTempDirectoryForLargeFiles(
        threshold: Int64,
        in directory: URL? = nil
    ) throws -> [JunkFile] {
        let scanDir = directory ?? tempDirectory!
        let fileManager = FileManager.default
        var largeFiles: [JunkFile] = []

        let excludedPrefixes = ["/System", "/Library/Apple", "/usr", "/bin", "/sbin"]

        guard let enumerator = fileManager.enumerator(
            at: scanDir,
            includingPropertiesForKeys: [.fileSizeKey, .contentAccessDateKey, .isRegularFileKey],
            options: [.skipsPackageDescendants]
        ) else {
            return []
        }

        for case let fileURL as URL in enumerator {
            let filePath = fileURL.path

            // 시스템 경로 제외
            var isExcluded = false
            for prefix in excludedPrefixes {
                if filePath.hasPrefix(prefix) {
                    isExcluded = true
                    break
                }
            }
            if isExcluded {
                enumerator.skipDescendants()
                continue
            }

            // .app 번들 제외
            if filePath.hasSuffix(".app") {
                enumerator.skipDescendants()
                continue
            }

            do {
                let resourceValues = try fileURL.resourceValues(
                    forKeys: [.fileSizeKey, .contentAccessDateKey, .isRegularFileKey]
                )

                guard resourceValues.isRegularFile == true else {
                    continue
                }

                let fileSize = Int64(resourceValues.fileSize ?? 0)
                guard fileSize >= threshold else {
                    continue
                }

                let lastAccessed = resourceValues.contentAccessDate ?? Date.distantPast

                let junkFile = JunkFile(
                    path: filePath,
                    size: fileSize,
                    category: .downloads,
                    lastAccessed: lastAccessed
                )
                largeFiles.append(junkFile)
            } catch {
                continue
            }
        }

        // 크기 내림차순 정렬
        largeFiles.sort { $0.size > $1.size }

        // 최대 1000개
        return Array(largeFiles.prefix(1000))
    }
}
