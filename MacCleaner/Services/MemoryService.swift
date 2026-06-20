import Foundation
import Darwin

/// MemoryService에서 발생할 수 있는 에러
enum MemoryServiceError: Error, Equatable {
    /// 권한 부족 (purge 명령 실행 불가)
    case insufficientPermissions
    /// 해제 가능한 메모리 없음
    case noReclaimableMemory
    /// 작업 시간 초과 (30초)
    case timeout
    /// 앱 메모리 사용량 초과
    case appMemoryLimitExceeded
    /// 기타 시스템 에러
    case systemError(String)
}

/// 시스템 메모리 상태를 조회하고 메모리 정리를 수행하는 서비스
/// Actor로 구현하여 동시 접근 시 data race를 방지한다.
actor MemoryService {

    /// 메모리 정리 타임아웃 (30초)
    private let purgeTimeout: TimeInterval = 30.0

    /// 앱 자체 메모리 사용 제한 (200MB)
    private let appMemoryLimitBytes: UInt64 = 200 * 1024 * 1024

    /// 현재 시스템 메모리 사용량을 조회한다.
    /// - Returns: 현재 메모리 사용량 정보
    func getCurrentMemoryUsage() -> MemoryUsage {
        let total = ProcessInfo.processInfo.physicalMemory

        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)

        let result = withUnsafeMutablePointer(to: &stats) { statsPtr in
            statsPtr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(
                    mach_host_self(),
                    HOST_VM_INFO64,
                    intPtr,
                    &count
                )
            }
        }

        guard result == KERN_SUCCESS else {
            // API 호출 실패 시 기본값 반환
            return MemoryUsage(total: total, used: 0, free: total, inactive: 0, wired: 0)
        }

        let pageSize = UInt64(vm_kernel_page_size)

        let freeCount = UInt64(stats.free_count) * pageSize
        let activeCount = UInt64(stats.active_count) * pageSize
        let inactiveCount = UInt64(stats.inactive_count) * pageSize
        let wiredCount = UInt64(stats.wire_count) * pageSize

        // used = active + wired (inactive와 free는 사용 가능한 메모리로 간주)
        let used = activeCount + wiredCount
        let free = freeCount

        return MemoryUsage(
            total: total,
            used: used,
            free: free,
            inactive: inactiveCount,
            wired: wiredCount
        )
    }

    /// 비활성 메모리를 정리한다.
    /// 메모리 압박(memory pressure)을 유발하여 시스템이 비활성 메모리를 해제하도록 한다.
    /// root 권한 없이 동작한다.
    /// - Returns: 해제된 메모리 양 (바이트)
    /// - Throws: MemoryServiceError
    func purgeInactiveMemory() async throws -> UInt64 {
        // 앱 자체 메모리 사용량 확인 (200MB 초과 시 중단)
        let currentAppMemory = getAppMemoryUsage()
        if currentAppMemory > appMemoryLimitBytes {
            throw MemoryServiceError.appMemoryLimitExceeded
        }

        // 정리 전 메모리 상태 조회
        let beforeUsage = getCurrentMemoryUsage()

        // 비활성 메모리가 거의 없으면 정리 불필요
        if beforeUsage.inactive < 10_485_760 { // 10MB 미만
            throw MemoryServiceError.noReclaimableMemory
        }

        // 메모리 압박 방식: 보수적으로 최대 128MB까지만 할당
        // 32MB 단위로 할당하여 시스템에 점진적 압박 유발
        let pressureSize = min(beforeUsage.inactive, UInt64(128 * 1024 * 1024)) // 최대 128MB
        let chunkSize = 32 * 1024 * 1024 // 32MB 단위
        let iterations = Int(pressureSize) / chunkSize

        // 타임아웃 체크
        let deadline = Date().addingTimeInterval(purgeTimeout)

        for _ in 0..<max(iterations, 2) {
            if Date() > deadline {
                throw MemoryServiceError.timeout
            }

            // Task 취소 확인
            if Task.isCancelled {
                throw MemoryServiceError.systemError("작업이 취소되었습니다")
            }

            // 앱 메모리 사용량 재확인 (안전 장치)
            let appMemory = getAppMemoryUsage()
            if appMemory > appMemoryLimitBytes {
                throw MemoryServiceError.appMemoryLimitExceeded
            }

            // 메모리 할당 후 즉시 해제 (시스템에 메모리 압박 유발)
            autoreleasepool {
                let chunk = UnsafeMutableRawPointer.allocate(
                    byteCount: chunkSize,
                    alignment: MemoryLayout<UInt8>.alignment
                )
                // 페이지를 실제로 사용하여 시스템이 비활성 페이지를 회수하도록 함
                memset(chunk, 0, chunkSize)
                chunk.deallocate()
            }

            // 시스템이 메모리를 정리할 시간을 줌 (더 여유롭게)
            try? await Task.sleep(nanoseconds: 100_000_000) // 100ms
        }

        // 시스템이 메모리를 정리할 추가 시간
        try? await Task.sleep(nanoseconds: 500_000_000) // 500ms

        // 정리 후 메모리 상태 조회
        let afterUsage = getCurrentMemoryUsage()

        // 해제량 계산
        let freedMemory: UInt64
        if afterUsage.free > beforeUsage.free {
            freedMemory = afterUsage.free - beforeUsage.free
        } else if beforeUsage.inactive > afterUsage.inactive {
            freedMemory = beforeUsage.inactive - afterUsage.inactive
        } else {
            // 메모리 압박으로 인해 약간의 변화라도 있으면 보고
            let totalFreeBefore = beforeUsage.free + beforeUsage.inactive
            let totalFreeAfter = afterUsage.free + afterUsage.inactive
            if totalFreeAfter > totalFreeBefore {
                freedMemory = totalFreeAfter - totalFreeBefore
            } else {
                throw MemoryServiceError.noReclaimableMemory
            }
        }

        if freedMemory == 0 {
            throw MemoryServiceError.noReclaimableMemory
        }

        return freedMemory
    }

    // MARK: - Private Methods

    /// 앱 자체의 메모리 사용량(RSS)을 조회한다.
    /// - Returns: 앱 메모리 사용량 (바이트)
    private func getAppMemoryUsage() -> UInt64 {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info_data_t>.size / MemoryLayout<natural_t>.size)

        let result = withUnsafeMutablePointer(to: &info) { infoPtr in
            infoPtr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), intPtr, &count)
            }
        }

        guard result == KERN_SUCCESS else {
            return 0
        }

        return UInt64(info.resident_size)
    }
}
