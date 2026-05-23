import Foundation

/// 불필요한 파일의 카테고리 분류
/// 각 카테고리는 스캔 대상 경로와 한국어 표시 이름을 포함한다.
enum FileCategory: String, CaseIterable, Identifiable {
    case systemCache
    case appCache
    case logs
    case tempFiles
    case browserCache
    case downloads

    var id: String { rawValue }

    /// 사용자에게 표시되는 한국어 카테고리 이름
    var displayName: String {
        switch self {
        case .systemCache:
            return "시스템 캐시"
        case .appCache:
            return "앱 캐시"
        case .logs:
            return "로그 파일"
        case .tempFiles:
            return "임시 파일"
        case .browserCache:
            return "브라우저 캐시"
        case .downloads:
            return "다운로드"
        }
    }

    /// 해당 카테고리의 스캔 대상 경로 목록
    var scanPaths: [String] {
        let home = NSHomeDirectory()
        switch self {
        case .systemCache:
            return ["\(home)/Library/Caches"]
        case .appCache:
            return ["\(home)/Library/Application Support"]
        case .logs:
            return ["\(home)/Library/Logs", "/var/log"]
        case .tempFiles:
            return ["/tmp", "/var/folders"]
        case .browserCache:
            return [
                "\(home)/Library/Caches/com.apple.Safari",
                "\(home)/Library/Caches/Google/Chrome",
                "\(home)/Library/Caches/Firefox"
            ]
        case .downloads:
            return ["\(home)/Downloads"]
        }
    }
}
