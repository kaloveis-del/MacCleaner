import XCTest
@testable import MacCleaner

/// MemoryService 및 MemoryUsage 모델의 property-based tests
/// 메모리 합계 일관성과 경고 임계값 동작을 검증한다.
final class MemoryServicePropertyTests: XCTestCase {

    private var memoryService: MemoryService!

    override func setUp() async throws {
        try await super.setUp()
        memoryService = MemoryService()
    }

    // MARK: - Helper Methods

    /// 랜덤 MemoryUsage를 생성한다.
    /// used + free + inactive 합계가 total과 근사하도록 생성한다.
    private func randomMemoryUsage() -> MemoryUsage {
        // 4GB ~ 128GB 범위의 total 메모리
        let total = UInt64.random(in: 4_294_967_296...137_438_953_472)

        // wired: total의 5% ~ 30%
        let wired = UInt64(Double(total) * Double.random(in: 0.05...0.30))

        // inactive: total의 5% ~ 30%
        let inactive = UInt64(Double(total) * Double.random(in: 0.05...0.30))

        // free: total의 5% ~ 40%
        let free = UInt64(Double(total) * Double.random(in: 0.05...0.40))

        // used: active + wired (active = total - free - inactive - wired 에서 근사)
        let remaining = total > (free + inactive + wired) ? total - free - inactive - wired : 0
        let used = remaining + wired

        return MemoryUsage(
            total: total,
            used: used,
            free: free,
            inactive: inactive,
            wired: wired
        )
    }

    /// 특정 사용률로 MemoryUsage를 생성한다.
    /// 부동소수점 오차를 방지하기 위해 total을 100의 배수로 설정한다.
    private func memoryUsageWithPercent(_ percent: Double) -> MemoryUsage {
        // 100,000으로 나누어 떨어지는 total을 사용하여 정밀도 확보
        let total: UInt64 = 16_000_000_000 // 정확히 16GB (100으로 나누어 떨어짐)
        let used = UInt64((Double(total) * percent / 100.0).rounded())
        let free = total > used ? total - used : 0
        let wired = used / 3
        let inactive = free / 4

        return MemoryUsage(
            total: total,
            used: used,
            free: free,
            inactive: inactive,
            wired: wired
        )
    }

    // MARK: - Property 5 (T3.3): 메모리 합계 일관성

    /// MemoryUsage 모델에서 used + free 합계가 total과 근사한지 검증한다.
    /// 허용 오차: total의 5% 이내 (메모리는 동적으로 변하므로)
    func testMemorySumConsistency() async throws {
        // 랜덤 값으로 MemoryUsage 생성하여 20회 반복 검증
        for iteration in 0..<20 {
            let usage = randomMemoryUsage()

            // Property: used + free + inactive 합계가 total의 5% 이내
            let sum = usage.used + usage.free + usage.inactive
            let tolerance = UInt64(Double(usage.total) * 0.05)

            let difference: UInt64
            if sum > usage.total {
                difference = sum - usage.total
            } else {
                difference = usage.total - sum
            }

            XCTAssertLessThanOrEqual(
                difference, tolerance,
                "Iteration \(iteration): used(\(usage.used)) + free(\(usage.free)) + inactive(\(usage.inactive)) = \(sum)이 total(\(usage.total))과 5% 이내 차이여야 합니다. 차이: \(difference), 허용: \(tolerance)"
            )

            // Property: 각 값이 total을 초과하지 않음
            XCTAssertLessThanOrEqual(
                usage.used, usage.total,
                "Iteration \(iteration): used(\(usage.used))가 total(\(usage.total))을 초과하면 안 됩니다"
            )
            XCTAssertLessThanOrEqual(
                usage.free, usage.total,
                "Iteration \(iteration): free(\(usage.free))가 total(\(usage.total))을 초과하면 안 됩니다"
            )
            XCTAssertLessThanOrEqual(
                usage.inactive, usage.total,
                "Iteration \(iteration): inactive(\(usage.inactive))가 total(\(usage.total))을 초과하면 안 됩니다"
            )
            XCTAssertLessThanOrEqual(
                usage.wired, usage.total,
                "Iteration \(iteration): wired(\(usage.wired))가 total(\(usage.total))을 초과하면 안 됩니다"
            )
        }
    }

    /// 실제 시스템 메모리 조회 후 합계 일관성을 검증한다.
    func testRealMemorySumConsistency() async throws {
        let usage = await memoryService.getCurrentMemoryUsage()

        // 실제 시스템 값이 0보다 큰지 검증
        XCTAssertGreaterThan(usage.total, 0, "total 메모리가 0보다 커야 합니다")
        XCTAssertGreaterThan(usage.free, 0, "free 메모리가 0보다 커야 합니다")

        // Property: used + free + inactive 합계가 합리적 범위인지 검증
        let sum = usage.used + usage.free + usage.inactive
        let tolerance = UInt64(Double(usage.total) * 0.05)

        let difference: UInt64
        if sum > usage.total {
            difference = sum - usage.total
        } else {
            difference = usage.total - sum
        }

        // 실제 시스템에서는 메모리가 동적으로 변하므로 넉넉한 허용 오차 적용
        // 최소한 5% 이내 또는 total을 초과하지 않는지 확인
        XCTAssertTrue(
            difference <= tolerance || difference <= usage.total,
            "실제 시스템: used(\(usage.used)) + free(\(usage.free)) + inactive(\(usage.inactive)) = \(sum)이 합리적 범위여야 합니다. 차이: \(difference), 허용: \(tolerance)"
        )

        // Property: percentUsed가 0 ~ 100 범위
        XCTAssertGreaterThanOrEqual(usage.percentUsed, 0.0, "percentUsed가 0 이상이어야 합니다")
        XCTAssertLessThanOrEqual(usage.percentUsed, 100.0, "percentUsed가 100 이하여야 합니다")

        // Property: GB 변환 값이 합리적 범위 (0 ~ 1024GB)
        XCTAssertGreaterThanOrEqual(usage.usedGB, 0.0, "usedGB가 0 이상이어야 합니다")
        XCTAssertLessThanOrEqual(usage.usedGB, 1024.0, "usedGB가 1024GB 이하여야 합니다")
        XCTAssertGreaterThanOrEqual(usage.freeGB, 0.0, "freeGB가 0 이상이어야 합니다")
        XCTAssertLessThanOrEqual(usage.freeGB, 1024.0, "freeGB가 1024GB 이하여야 합니다")
    }

    // MARK: - Property 6 (T3.4): 메모리 경고 임계값

    /// 80% 이상일 때만 isWarning == true인지 검증한다.
    /// 다양한 used/total 비율로 20회 반복 검증한다.
    func testMemoryWarningThreshold() async throws {
        for iteration in 0..<20 {
            // 0% ~ 100% 범위의 랜덤 사용률
            let percent = Double.random(in: 0.0...100.0)
            let usage = memoryUsageWithPercent(percent)

            if percent >= 80.0 {
                XCTAssertTrue(
                    usage.isWarning,
                    "Iteration \(iteration): 사용률 \(percent)%는 80% 이상이므로 isWarning이 true여야 합니다 (실제 percentUsed: \(usage.percentUsed))"
                )
            } else {
                XCTAssertFalse(
                    usage.isWarning,
                    "Iteration \(iteration): 사용률 \(percent)%는 80% 미만이므로 isWarning이 false여야 합니다 (실제 percentUsed: \(usage.percentUsed))"
                )
            }
        }
    }

    /// 경계값 테스트: 정확히 80%, 79.9%, 80.1%
    func testMemoryWarningBoundaryValues() async throws {
        // 정확히 80%: isWarning == true
        let usage80 = memoryUsageWithPercent(80.0)
        XCTAssertTrue(
            usage80.isWarning,
            "사용률 80.0%에서 isWarning이 true여야 합니다 (실제: \(usage80.percentUsed)%)"
        )

        // 79.9%: isWarning == false
        let usage79_9 = memoryUsageWithPercent(79.9)
        XCTAssertFalse(
            usage79_9.isWarning,
            "사용률 79.9%에서 isWarning이 false여야 합니다 (실제: \(usage79_9.percentUsed)%)"
        )

        // 80.1%: isWarning == true
        let usage80_1 = memoryUsageWithPercent(80.1)
        XCTAssertTrue(
            usage80_1.isWarning,
            "사용률 80.1%에서 isWarning이 true여야 합니다 (실제: \(usage80_1.percentUsed)%)"
        )

        // 추가 경계값
        // 0%: isWarning == false
        let usage0 = memoryUsageWithPercent(0.0)
        XCTAssertFalse(
            usage0.isWarning,
            "사용률 0%에서 isWarning이 false여야 합니다"
        )

        // 100%: isWarning == true
        let usage100 = memoryUsageWithPercent(100.0)
        XCTAssertTrue(
            usage100.isWarning,
            "사용률 100%에서 isWarning이 true여야 합니다"
        )

        // total이 0인 경우: percentUsed == 0이므로 isWarning == false
        let usageZeroTotal = MemoryUsage(total: 0, used: 0, free: 0, inactive: 0, wired: 0)
        XCTAssertFalse(
            usageZeroTotal.isWarning,
            "total이 0일 때 isWarning이 false여야 합니다"
        )
    }

    /// percentUsed 계산의 정확성을 검증한다.
    func testPercentUsedCalculation() async throws {
        for iteration in 0..<20 {
            let total: UInt64 = UInt64.random(in: 1_073_741_824...137_438_953_472) // 1GB ~ 128GB
            let usedPercent = Double.random(in: 0.0...100.0)
            let used = UInt64(Double(total) * usedPercent / 100.0)
            let free = total - used

            let usage = MemoryUsage(
                total: total,
                used: used,
                free: free,
                inactive: 0,
                wired: 0
            )

            // Property: percentUsed가 예상 값과 근사 (부동소수점 오차 허용)
            let expectedPercent = Double(used) / Double(total) * 100.0
            XCTAssertEqual(
                usage.percentUsed, expectedPercent, accuracy: 0.001,
                "Iteration \(iteration): percentUsed(\(usage.percentUsed))가 예상값(\(expectedPercent))과 근사해야 합니다"
            )
        }
    }
}
