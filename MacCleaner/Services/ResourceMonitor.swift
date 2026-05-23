import Foundation
import Darwin

/// 시스템 및 자체 프로세스의 리소스 사용 상태를 나타내는 모델
struct ResourceStatus {
    /// 자체 프로세스 CPU 사용량 (0.0 ~ 100.0)
    let cpuUsage: Double
    /// 자체 프로세스 메모리 사용량 (MB)
    let memoryUsageMB: Double
    /// 메모리 경고 (자체 프로세스 메모리 > 200MB)
    let isMemoryWarning: Bool
    /// CPU 경고 (자체 프로세스 CPU > 10%)
    let isCPUWarning: Bool
    /// 시스템 위험 상태 (시스템 가용 메모리 < 500MB 또는 시스템 CPU > 90%)
    let isSystemCritical: Bool
}

/// 리소스 모니터링을 제공하는 서비스
/// 자체 프로세스와 시스템 전체의 CPU/메모리 사용량을 추적한다.
/// Actor로 구현하여 동시 접근 시 data race를 방지한다.
actor ResourceMonitor {

    /// 메모리 경고 임계값 (200MB)
    private let memoryWarningThresholdMB: Double = 200.0

    /// CPU 경고 임계값 (10%)
    private let cpuWarningThreshold: Double = 10.0

    /// 시스템 가용 메모리 위험 임계값 (500MB)
    private let systemMemoryCriticalMB: Double = 500.0

    /// 시스템 CPU 위험 임계값 (90%)
    private let systemCPUCriticalThreshold: Double = 90.0

    /// 현재 리소스 사용 상태를 조회한다.
    /// - Returns: 현재 리소스 상태
    func getCurrentResourceStatus() -> ResourceStatus {
        let cpuUsage = getProcessCPUUsage()
        let memoryUsageMB = getProcessMemoryMB()
        let systemFreeMemoryMB = getSystemFreeMemoryMB()
        let systemCPU = getSystemCPUUsage()

        let isMemoryWarning = memoryUsageMB > memoryWarningThresholdMB
        let isCPUWarning = cpuUsage > cpuWarningThreshold
        let isSystemCritical = systemFreeMemoryMB < systemMemoryCriticalMB || systemCPU > systemCPUCriticalThreshold

        return ResourceStatus(
            cpuUsage: cpuUsage,
            memoryUsageMB: memoryUsageMB,
            isMemoryWarning: isMemoryWarning,
            isCPUWarning: isCPUWarning,
            isSystemCritical: isSystemCritical
        )
    }

    /// 시스템 리소스가 위험 수준이어서 작업을 일시 중지해야 하는지 판단한다.
    /// - Returns: 시스템 메모리 < 500MB 또는 시스템 CPU > 90% 이면 true
    func shouldPauseOperation() -> Bool {
        let systemFreeMemoryMB = getSystemFreeMemoryMB()
        let systemCPU = getSystemCPUUsage()
        return systemFreeMemoryMB < systemMemoryCriticalMB || systemCPU > systemCPUCriticalThreshold
    }

    /// 자체 프로세스의 CPU 사용량이 높아서 작업을 조절해야 하는지 판단한다.
    /// - Returns: 자체 CPU > 10% 이면 true
    func shouldThrottleOperation() -> Bool {
        let cpuUsage = getProcessCPUUsage()
        return cpuUsage > cpuWarningThreshold
    }

    // MARK: - Private Methods

    /// 자체 프로세스의 CPU 사용량을 조회한다.
    /// task_info API를 사용하여 사용자 시간 + 시스템 시간 기반으로 계산한다.
    /// - Returns: CPU 사용량 (0.0 ~ 100.0)
    private func getProcessCPUUsage() -> Double {
        var threadList: thread_act_array_t?
        var threadCount: mach_msg_type_number_t = 0

        let result = task_threads(mach_task_self_, &threadList, &threadCount)
        guard result == KERN_SUCCESS, let threads = threadList else {
            return 0.0
        }

        defer {
            let size = vm_size_t(MemoryLayout<thread_t>.size * Int(threadCount))
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: threads), size)
        }

        var totalCPU: Double = 0.0

        for i in 0..<Int(threadCount) {
            var threadInfo = thread_basic_info()
            var count = mach_msg_type_number_t(MemoryLayout<thread_basic_info_data_t>.size / MemoryLayout<natural_t>.size)

            let infoResult = withUnsafeMutablePointer(to: &threadInfo) { infoPtr in
                infoPtr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                    thread_info(threads[i], thread_flavor_t(THREAD_BASIC_INFO), intPtr, &count)
                }
            }

            guard infoResult == KERN_SUCCESS else { continue }

            if threadInfo.flags & TH_FLAGS_IDLE == 0 {
                totalCPU += Double(threadInfo.cpu_usage) / Double(TH_USAGE_SCALE) * 100.0
            }
        }

        // 0 ~ 100 범위로 클램핑
        return min(max(totalCPU, 0.0), 100.0)
    }

    /// 자체 프로세스의 메모리 사용량(RSS)을 조회한다.
    /// task_info API를 사용하여 resident_size를 조회한다.
    /// - Returns: 메모리 사용량 (MB)
    private func getProcessMemoryMB() -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info_data_t>.size / MemoryLayout<natural_t>.size)

        let result = withUnsafeMutablePointer(to: &info) { infoPtr in
            infoPtr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), intPtr, &count)
            }
        }

        guard result == KERN_SUCCESS else {
            return 0.0
        }

        return Double(info.resident_size) / (1024.0 * 1024.0)
    }

    /// 시스템 가용 메모리를 조회한다.
    /// vm_statistics64를 사용하여 free + inactive 메모리를 계산한다.
    /// - Returns: 가용 메모리 (MB)
    private func getSystemFreeMemoryMB() -> Double {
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
            return 0.0
        }

        let pageSize = UInt64(vm_kernel_page_size)
        let freeMemory = UInt64(stats.free_count) * pageSize
        let inactiveMemory = UInt64(stats.inactive_count) * pageSize

        // 가용 메모리 = free + inactive
        let availableBytes = freeMemory + inactiveMemory
        return Double(availableBytes) / (1024.0 * 1024.0)
    }

    /// 시스템 전체 CPU 사용량을 조회한다.
    /// host_processor_info를 사용하여 전체 CPU 사용률을 계산한다.
    /// - Returns: 시스템 CPU 사용량 (0.0 ~ 100.0)
    private func getSystemCPUUsage() -> Double {
        var cpuCount: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var cpuInfoCount: mach_msg_type_number_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &cpuCount,
            &cpuInfo,
            &cpuInfoCount
        )

        guard result == KERN_SUCCESS, let info = cpuInfo else {
            return 0.0
        }

        defer {
            let size = vm_size_t(cpuInfoCount) * vm_size_t(MemoryLayout<integer_t>.size)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), size)
        }

        var totalUser: Int64 = 0
        var totalSystem: Int64 = 0
        var totalIdle: Int64 = 0

        for i in 0..<Int(cpuCount) {
            let offset = Int(CPU_STATE_MAX) * i
            totalUser += Int64(info[offset + Int(CPU_STATE_USER)])
            totalSystem += Int64(info[offset + Int(CPU_STATE_SYSTEM)])
            totalIdle += Int64(info[offset + Int(CPU_STATE_IDLE)])
        }

        let totalTicks = totalUser + totalSystem + totalIdle
        guard totalTicks > 0 else { return 0.0 }

        let usedTicks = totalUser + totalSystem
        let usage = Double(usedTicks) / Double(totalTicks) * 100.0

        return min(max(usage, 0.0), 100.0)
    }
}
