import XCTest
@testable import MacCleaner

/// ProcessMonitor 및 ResourceMonitor의 property-based tests
final class ProcessMonitorPropertyTests: XCTestCase {

    private var resourceMonitor: ResourceMonitor!
    private var tempDirectory: URL!

    override func setUp() async throws {
        try await super.setUp()
        resourceMonitor = ResourceMonitor()

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ProcessMonitorTests_\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        tempDirectory = tempDir
    }

    override func tearDown() async throws {
        if let tempDir = tempDirectory {
            try? FileManager.default.removeItem(at: tempDir)
        }
        try await super.tearDown()
    }

    // MARK: - Property 7: 프로세스 안전성

    /// ProcessMonitor가 정상적으로 초기화되고 setLowPriority가 동작하는지 검증한다.
    func testProcessMonitorBasicFunctionality() async throws {
        let monitor = ProcessMonitor()
        // setLowPriority가 크래시 없이 동작
        await monitor.setLowPriority()
    }

    // MARK: - Property 11: 사용 중 파일 제외

    /// 존재하지 않는 파일에 대해 isFileOpenByProcess()가 false를 반환하는지 검증한다.
    func testNonExistentFileDetection() async throws {
        let monitor = ProcessMonitor()
        let nonExistentURL = tempDirectory.appendingPathComponent("non_existent.txt")
        let isOpen = await monitor.isFileOpenByProcess(nonExistentURL)
        XCTAssertFalse(isOpen, "존재하지 않는 파일에 대해 false를 반환해야 합니다")
    }

    // MARK: - ResourceMonitor Tests

    /// ResourceMonitor의 CPU 사용량이 유효한 범위인지 검증한다.
    func testResourceStatusCPURange() async throws {
        let status = await resourceMonitor.getCurrentResourceStatus()
        XCTAssertGreaterThanOrEqual(status.cpuUsage, 0.0, "CPU 사용량이 0% 이상이어야 합니다")
        XCTAssertLessThanOrEqual(status.cpuUsage, 100.0, "CPU 사용량이 100% 이하여야 합니다")
    }

    /// ResourceMonitor의 메모리 사용량이 양수인지 검증한다.
    func testResourceStatusMemoryPositive() async throws {
        let status = await resourceMonitor.getCurrentResourceStatus()
        XCTAssertGreaterThan(status.memoryUsageMB, 0.0, "메모리 사용량이 0MB보다 커야 합니다")
    }

    /// 경고 플래그가 임계값과 일관성 있는지 검증한다.
    func testResourceStatusWarningConsistency() async throws {
        let status = await resourceMonitor.getCurrentResourceStatus()

        if status.memoryUsageMB > 200.0 {
            XCTAssertTrue(status.isMemoryWarning)
        } else {
            XCTAssertFalse(status.isMemoryWarning)
        }

        if status.cpuUsage > 10.0 {
            XCTAssertTrue(status.isCPUWarning)
        } else {
            XCTAssertFalse(status.isCPUWarning)
        }
    }

    /// shouldPauseOperation과 shouldThrottleOperation의 일관성을 검증한다.
    func testPauseAndThrottleConsistency() async throws {
        let status = await resourceMonitor.getCurrentResourceStatus()
        let shouldPause = await resourceMonitor.shouldPauseOperation()
        let shouldThrottle = await resourceMonitor.shouldThrottleOperation()

        XCTAssertEqual(shouldPause, status.isSystemCritical)
        XCTAssertEqual(shouldThrottle, status.isCPUWarning)
    }
}
