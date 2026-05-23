import Foundation

/// 시스템 메모리 사용량 정보를 나타내는 모델
/// mach VM API에서 조회한 메모리 상태를 저장하며
/// GB 단위 변환 및 경고 상태 판단 기능을 제공한다.
struct MemoryUsage {
    /// 전체 물리 메모리 (바이트)
    let total: UInt64
    /// 사용 중인 메모리 (바이트)
    let used: UInt64
    /// 여유 메모리 (바이트)
    let free: UInt64
    /// 비활성 메모리 (바이트)
    let inactive: UInt64
    /// Wired 메모리 (바이트) - 해제 불가
    let wired: UInt64

    /// 메모리 사용률 (0.0 ~ 100.0)
    var percentUsed: Double {
        guard total > 0 else { return 0.0 }
        return Double(used) / Double(total) * 100.0
    }

    /// 사용 중인 메모리 (GB)
    var usedGB: Double {
        Double(used) / 1_073_741_824.0
    }

    /// 여유 메모리 (GB)
    var freeGB: Double {
        Double(free) / 1_073_741_824.0
    }

    /// 비활성 메모리 (GB)
    var inactiveGB: Double {
        Double(inactive) / 1_073_741_824.0
    }

    /// 메모리 사용률이 80% 이상이면 경고 상태
    var isWarning: Bool {
        percentUsed >= 80.0
    }
}
