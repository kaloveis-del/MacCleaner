import Foundation

/// 디스크 스캔 결과를 나타내는 모델
/// 카테고리별 결과와 전체 통계를 제공한다.
struct ScanResult {
    /// 카테고리별 스캔 결과 목록
    let categories: [CategoryResult]
    /// 스캔 중 건너뛴 파일/디렉토리 수
    let skippedCount: Int

    /// 전체 탐지된 파일 크기 합계 (바이트)
    var totalSize: Int64 {
        categories.reduce(0) { $0 + $1.totalSize }
    }

    /// 전체 탐지된 파일 수
    var fileCount: Int {
        categories.reduce(0) { $0 + $1.files.count }
    }
}

/// 단일 카테고리의 스캔 결과
struct CategoryResult {
    /// 파일 카테고리
    let category: FileCategory
    /// 해당 카테고리에 속하는 파일 목록
    let files: [JunkFile]

    /// 해당 카테고리의 파일 크기 합계 (바이트)
    var totalSize: Int64 {
        files.reduce(0) { $0 + $1.size }
    }
}
