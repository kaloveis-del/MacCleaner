import Foundation

/// 스캔으로 탐지된 불필요한 파일 정보를 나타내는 모델
/// Identifiable, Hashable을 준수하여 SwiftUI List 및 Set에서 사용 가능하다.
struct JunkFile: Identifiable, Hashable {
    /// 고유 식별자
    let id: UUID
    /// 파일 경로 (문자열)
    let path: String
    /// 파일 크기 (바이트)
    let size: Int64
    /// 파일 카테고리
    let category: FileCategory
    /// 마지막 접근 일시
    let lastAccessed: Date

    /// 파일 경로의 URL 표현
    var url: URL {
        URL(fileURLWithPath: path)
    }

    init(
        id: UUID = UUID(),
        path: String,
        size: Int64,
        category: FileCategory,
        lastAccessed: Date
    ) {
        self.id = id
        self.path = path
        self.size = size
        self.category = category
        self.lastAccessed = lastAccessed
    }
}
