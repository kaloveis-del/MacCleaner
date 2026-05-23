import XCTest
@testable import MacCleaner

/// TrashService의 property-based tests
/// 임시 파일을 생성하여 파일 삭제 서비스의 정확성을 검증한다.
final class TrashServicePropertyTests: XCTestCase {

    private var tempDirectory: URL!
    private var trashService: TrashService!

    override func setUp() async throws {
        try await super.setUp()
        trashService = TrashService()

        // 임시 디렉토리 생성
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TrashServicePropertyTests_\(UUID().uuidString)")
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
        in directory: URL? = nil
    ) throws -> URL {
        let dir = directory ?? tempDirectory!
        let fileURL = dir.appendingPathComponent(name)

        // 지정된 크기의 데이터 생성
        let data = Data(count: Int(min(size, 10_000_000)))
        try data.write(to: fileURL)

        // 파일 크기를 정확히 설정 (truncate)
        let fileHandle = try FileHandle(forWritingTo: fileURL)
        fileHandle.truncateFile(atOffset: UInt64(size))
        fileHandle.closeFile()

        return fileURL
    }

    /// 랜덤 파일 크기를 생성한다.
    private func randomFileSize(min: Int64 = 100, max: Int64 = 100_000) -> Int64 {
        return Int64.random(in: min...max)
    }

    // MARK: - Property 3: 선택 합계 정확성 (calculateTotalSize)

    /// calculateTotalSize()가 정확한 합계를 반환하는지 랜덤 파일 조합으로 검증한다.
    /// **Validates: Requirements 3.1**
    func testCalculateTotalSizeAccuracy() async throws {
        for iteration in 0..<20 {
            // 랜덤한 수의 파일 생성
            let fileCount = Int.random(in: 1...10)
            var fileURLs: [URL] = []
            var expectedTotal: Int64 = 0

            for i in 0..<fileCount {
                let size = randomFileSize()
                let fileURL = try createTempFile(
                    name: "size_test_\(iteration)_\(i).dat",
                    size: size
                )
                fileURLs.append(fileURL)
                expectedTotal += size
            }

            // Property: calculateTotalSize가 정확한 합계를 반환
            let calculatedSize = await trashService.calculateTotalSize(fileURLs)
            XCTAssertEqual(
                calculatedSize,
                expectedTotal,
                "Iteration \(iteration): calculateTotalSize(\(calculatedSize))가 예상 합계(\(expectedTotal))와 일치해야 합니다"
            )

            // 정리
            for url in fileURLs {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    /// 빈 배열 입력 시 calculateTotalSize가 0을 반환하는지 검증한다.
    func testCalculateTotalSizeEmptyArray() async throws {
        let result = await trashService.calculateTotalSize([])
        XCTAssertEqual(result, 0, "빈 배열 입력 시 0을 반환해야 합니다")
    }

    /// 존재하지 않는 파일 포함 시 해당 파일 크기가 제외되는지 검증한다.
    func testCalculateTotalSizeExcludesNonExistentFiles() async throws {
        for iteration in 0..<20 {
            // 실제 파일 생성
            let existingFileCount = Int.random(in: 1...5)
            var fileURLs: [URL] = []
            var expectedTotal: Int64 = 0

            for i in 0..<existingFileCount {
                let size = randomFileSize()
                let fileURL = try createTempFile(
                    name: "exist_\(iteration)_\(i).dat",
                    size: size
                )
                fileURLs.append(fileURL)
                expectedTotal += size
            }

            // 존재하지 않는 파일 URL 추가
            let nonExistentCount = Int.random(in: 1...3)
            for i in 0..<nonExistentCount {
                let fakeURL = tempDirectory.appendingPathComponent("nonexistent_\(iteration)_\(i).dat")
                fileURLs.append(fakeURL)
            }

            // 배열 셔플
            fileURLs.shuffle()

            // Property: 존재하지 않는 파일은 크기에 포함되지 않음
            let calculatedSize = await trashService.calculateTotalSize(fileURLs)
            XCTAssertEqual(
                calculatedSize,
                expectedTotal,
                "Iteration \(iteration): 존재하지 않는 파일 제외 후 합계(\(calculatedSize))가 예상(\(expectedTotal))과 일치해야 합니다"
            )

            // 정리
            for url in fileURLs {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    // MARK: - moveToTrash Tests

    /// 임시 파일 생성 후 휴지통 이동 성공을 검증한다.
    func testMoveToTrashSuccess() async throws {
        // 임시 파일 생성
        let fileCount = 3
        var fileURLs: [URL] = []
        var expectedTotalSize: Int64 = 0

        for i in 0..<fileCount {
            let size = randomFileSize(min: 100, max: 10_000)
            let fileURL = try createTempFile(name: "trash_test_\(i).dat", size: size)
            fileURLs.append(fileURL)
            expectedTotalSize += size
        }

        // 휴지통으로 이동
        let result = try await trashService.moveToTrash(fileURLs)

        // Property: 모든 파일이 성공적으로 이동됨
        XCTAssertEqual(
            result.succeeded.count,
            fileCount,
            "모든 파일이 성공적으로 휴지통으로 이동되어야 합니다"
        )
        XCTAssertTrue(result.failed.isEmpty, "실패한 파일이 없어야 합니다")
        XCTAssertTrue(result.skipped.isEmpty, "건너뛴 파일이 없어야 합니다")

        // Property: freedBytes가 파일 크기 합과 일치
        XCTAssertEqual(
            result.freedBytes,
            expectedTotalSize,
            "freedBytes(\(result.freedBytes))가 파일 크기 합(\(expectedTotalSize))과 일치해야 합니다"
        )

        // Property: 파일이 원래 위치에 더 이상 존재하지 않음
        for url in fileURLs {
            XCTAssertFalse(
                FileManager.default.fileExists(atPath: url.path),
                "휴지통으로 이동된 파일이 원래 위치에 존재하면 안 됩니다: \(url.path)"
            )
        }
    }

    /// freedBytes가 파일 크기 합과 일치하는지 랜덤 파일로 검증한다.
    func testMoveToTrashFreedBytesAccuracy() async throws {
        for iteration in 0..<5 {
            let fileCount = Int.random(in: 1...5)
            var fileURLs: [URL] = []
            var expectedTotalSize: Int64 = 0

            for i in 0..<fileCount {
                let size = randomFileSize(min: 100, max: 50_000)
                let fileURL = try createTempFile(
                    name: "freed_\(iteration)_\(i).dat",
                    size: size
                )
                fileURLs.append(fileURL)
                expectedTotalSize += size
            }

            let result = try await trashService.moveToTrash(fileURLs)

            // Property: freedBytes == 성공한 파일들의 크기 합
            XCTAssertEqual(
                result.freedBytes,
                expectedTotalSize,
                "Iteration \(iteration): freedBytes(\(result.freedBytes))가 예상 크기(\(expectedTotalSize))와 일치해야 합니다"
            )
        }
    }

    /// 존재하지 않는 파일은 skipped에 포함되는지 검증한다.
    func testMoveToTrashNonExistentFilesSkipped() async throws {
        // 존재하지 않는 파일 URL 생성
        let nonExistentURLs = (0..<5).map { i in
            tempDirectory.appendingPathComponent("does_not_exist_\(i).dat")
        }

        let result = try await trashService.moveToTrash(nonExistentURLs)

        // Property: 모든 존재하지 않는 파일이 skipped에 포함
        XCTAssertEqual(
            result.skipped.count,
            nonExistentURLs.count,
            "존재하지 않는 파일은 모두 skipped에 포함되어야 합니다"
        )
        XCTAssertTrue(result.succeeded.isEmpty, "성공한 파일이 없어야 합니다")
        XCTAssertTrue(result.failed.isEmpty, "실패한 파일이 없어야 합니다")
        XCTAssertEqual(result.freedBytes, 0, "해제된 용량이 0이어야 합니다")

        // Property: skipped에 포함된 URL이 입력과 일치
        for url in nonExistentURLs {
            XCTAssertTrue(
                result.skipped.contains(url),
                "존재하지 않는 파일 \(url)이 skipped에 포함되어야 합니다"
            )
        }
    }

    /// 빈 배열 입력 시 빈 결과를 반환하는지 검증한다.
    func testMoveToTrashEmptyArray() async throws {
        let result = try await trashService.moveToTrash([])

        XCTAssertTrue(result.succeeded.isEmpty, "빈 입력 시 succeeded가 비어야 합니다")
        XCTAssertTrue(result.failed.isEmpty, "빈 입력 시 failed가 비어야 합니다")
        XCTAssertTrue(result.skipped.isEmpty, "빈 입력 시 skipped가 비어야 합니다")
        XCTAssertEqual(result.freedBytes, 0, "빈 입력 시 freedBytes가 0이어야 합니다")
    }

    /// 혼합 시나리오: 존재하는 파일과 존재하지 않는 파일이 섞인 경우를 검증한다.
    func testMoveToTrashMixedFiles() async throws {
        // 존재하는 파일 생성
        let existingCount = 3
        var fileURLs: [URL] = []
        var expectedFreedBytes: Int64 = 0

        for i in 0..<existingCount {
            let size = randomFileSize(min: 100, max: 10_000)
            let fileURL = try createTempFile(name: "mixed_exist_\(i).dat", size: size)
            fileURLs.append(fileURL)
            expectedFreedBytes += size
        }

        // 존재하지 않는 파일 추가
        let nonExistentCount = 2
        var nonExistentURLs: [URL] = []
        for i in 0..<nonExistentCount {
            let fakeURL = tempDirectory.appendingPathComponent("mixed_fake_\(i).dat")
            fileURLs.append(fakeURL)
            nonExistentURLs.append(fakeURL)
        }

        // 셔플하여 순서 무관하게 동작하는지 확인
        fileURLs.shuffle()

        let result = try await trashService.moveToTrash(fileURLs)

        // Property: 존재하는 파일은 succeeded, 존재하지 않는 파일은 skipped
        XCTAssertEqual(
            result.succeeded.count,
            existingCount,
            "존재하는 파일 \(existingCount)개가 succeeded에 포함되어야 합니다"
        )
        XCTAssertEqual(
            result.skipped.count,
            nonExistentCount,
            "존재하지 않는 파일 \(nonExistentCount)개가 skipped에 포함되어야 합니다"
        )
        XCTAssertTrue(result.failed.isEmpty, "실패한 파일이 없어야 합니다")

        // Property: freedBytes는 존재했던 파일의 크기 합
        XCTAssertEqual(
            result.freedBytes,
            expectedFreedBytes,
            "freedBytes(\(result.freedBytes))가 존재했던 파일 크기 합(\(expectedFreedBytes))과 일치해야 합니다"
        )
    }

    /// 개별 파일 실패가 전체 작업을 중단하지 않는지 검증한다.
    func testMoveToTrashPartialFailureDoesNotAbort() async throws {
        // 정상 파일 생성
        let normalFile1 = try createTempFile(name: "normal_1.dat", size: 1000)
        let normalFile2 = try createTempFile(name: "normal_2.dat", size: 2000)

        // 존재하지 않는 파일 (skipped 될 것)
        let nonExistentFile = tempDirectory.appendingPathComponent("ghost.dat")

        // 순서: 정상 -> 존재하지 않음 -> 정상
        let files = [normalFile1, nonExistentFile, normalFile2]

        let result = try await trashService.moveToTrash(files)

        // Property: 중간에 skipped 파일이 있어도 나머지 파일은 정상 처리됨
        XCTAssertEqual(result.succeeded.count, 2, "정상 파일 2개가 성공해야 합니다")
        XCTAssertEqual(result.skipped.count, 1, "존재하지 않는 파일 1개가 skipped되어야 합니다")
        XCTAssertEqual(result.freedBytes, 3000, "freedBytes가 3000이어야 합니다")
    }
}
