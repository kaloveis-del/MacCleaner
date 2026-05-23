import Foundation

/// 디스크 사용량 정보를 나타내는 모델
/// 전체, 사용 중, 여유 공간을 바이트 단위로 저장하며
/// GB 단위 및 퍼센트 변환 계산 프로퍼티를 제공한다.
struct DiskUsage {
    /// 전체 디스크 용량 (바이트)
    let total: UInt64
    /// 사용 중인 디스크 용량 (바이트)
    let used: UInt64
    /// 여유 디스크 용량 (바이트)
    let free: UInt64

    /// 디스크 사용률 (0.0 ~ 100.0)
    var percentUsed: Double {
        guard total > 0 else { return 0.0 }
        return Double(used) / Double(total) * 100.0
    }

    /// 사용 중인 용량 (GB)
    var usedGB: Double {
        Double(used) / 1_073_741_824.0
    }

    /// 여유 용량 (GB)
    var freeGB: Double {
        Double(free) / 1_073_741_824.0
    }

    /// 전체 용량 (GB)
    var totalGB: Double {
        Double(total) / 1_073_741_824.0
    }
}
