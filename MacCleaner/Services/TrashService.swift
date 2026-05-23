import Foundation

/// 파일 휴지통 이동 결과를 나타내는 모델
struct TrashResult {
    /// 성공적으로 휴지통으로 이동된 파일 URL 목록
    let succeeded: [URL]
    /// 실패한 파일과 사유 목록
    let failed: [(url: URL, reason: String)]
    /// 건너뛴 파일 목록 (사용 중이거나 존재하지 않음)
    let skipped: [URL]
    /// 해제된 총 용량 (바이트)
    let freedBytes: Int64
}

/// 파일 삭제(휴지통 이동) 서비스
/// Actor로 구현하여 동시 접근 시 data race를 방지한다.
actor TrashService {

    /// 프로세스 모니터 의존성
    private let processMonitor: ProcessMonitor

    /// 파일 매니저
    private let fileManager = FileManager.default

    /// 초기화
    /// - Parameter processMonitor: 프로세스 모니터 (기본값: 새 인스턴스)
    init(processMonitor: ProcessMonitor = ProcessMonitor()) {
        self.processMonitor = processMonitor
    }

    /// 파일 목록을 휴지통으로 이동한다.
    /// 개별 파일 실패가 전체 작업을 중단하지 않는다.
    /// - Parameter files: 휴지통으로 이동할 파일 URL 목록
    /// - Returns: 이동 결과 (성공, 실패, 건너뛴 파일 및 해제 용량)
    func moveToTrash(_ files: [URL]) async throws -> TrashResult {
        // 빈 배열 입력 시 빈 결과 반환
        guard !files.isEmpty else {
            return TrashResult(succeeded: [], failed: [], skipped: [], freedBytes: 0)
        }

        var succeeded: [URL] = []
        var failed: [(url: URL, reason: String)] = []
        var skipped: [URL] = []
        var freedBytes: Int64 = 0

        for fileURL in files {
            // 1. 파일 존재 여부 확인
            guard fileManager.fileExists(atPath: fileURL.path) else {
                skipped.append(fileURL)
                continue
            }

            // 2. 파일이 다른 프로세스에 의해 사용 중인지 확인
            let isOpen = await processMonitor.isFileOpenByProcess(fileURL)
            if isOpen {
                skipped.append(fileURL)
                continue
            }

            // 3. 파일 크기 조회
            let fileSize: Int64
            do {
                let attributes = try fileManager.attributesOfItem(atPath: fileURL.path)
                fileSize = attributes[.size] as? Int64 ?? 0
            } catch {
                fileSize = 0
            }

            // 4. 휴지통으로 이동
            do {
                try fileManager.trashItem(at: fileURL, resultingItemURL: nil)
                // 5. 성공 시 succeeded에 추가, freedBytes에 크기 합산
                succeeded.append(fileURL)
                freedBytes += fileSize
            } catch {
                // 6. 실패 시 failed에 추가
                failed.append((url: fileURL, reason: error.localizedDescription))
            }
        }

        return TrashResult(
            succeeded: succeeded,
            failed: failed,
            skipped: skipped,
            freedBytes: freedBytes
        )
    }

    /// 파일 목록의 총 크기를 계산한다.
    /// 존재하는 파일만 크기를 합산한다.
    /// - Parameter files: 크기를 계산할 파일 URL 목록
    /// - Returns: 총 크기 (바이트)
    func calculateTotalSize(_ files: [URL]) -> Int64 {
        var totalSize: Int64 = 0

        for fileURL in files {
            guard fileManager.fileExists(atPath: fileURL.path) else {
                continue
            }

            do {
                let attributes = try fileManager.attributesOfItem(atPath: fileURL.path)
                let size = attributes[.size] as? Int64 ?? 0
                totalSize += size
            } catch {
                continue
            }
        }

        return totalSize
    }
}
