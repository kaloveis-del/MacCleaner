import Foundation
import Darwin

/// 실행 중인 프로세스 정보를 나타내는 모델
struct RunningProcess: Identifiable, Equatable {
    /// 프로세스 ID
    let pid: Int32
    /// 프로세스 이름
    let name: String
    /// 프로세스 실행 경로 (없을 수 있음)
    let path: String?

    var id: Int32 { pid }
}

/// 프로세스 모니터링 및 안전 장치를 제공하는 서비스
/// Actor로 구현하여 동시 접근 시 data race를 방지한다.
actor ProcessMonitor {

    /// 현재 실행 중인 프로세스 목록을 조회한다.
    /// `ps` 명령을 사용하여 프로세스 목록을 파싱한다.
    /// - Returns: 실행 중인 프로세스 목록
    func getRunningProcesses() -> [RunningProcess] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = ["-axo", "pid,comm"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return []
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let output = String(data: data, encoding: .utf8) else {
            return []
        }

        var processes: [RunningProcess] = []
        let lines = output.components(separatedBy: "\n")

        for line in lines.dropFirst() { // 헤더 건너뛰기
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }

            // PID와 COMM 파싱
            let components = trimmed.split(maxSplits: 1, omittingEmptySubsequences: true) { $0.isWhitespace }
            guard components.count >= 2,
                  let pid = Int32(components[0]) else {
                continue
            }

            let comm = String(components[1])
            let name = URL(fileURLWithPath: comm).lastPathComponent
            let path: String? = comm.contains("/") ? comm : nil

            let runningProcess = RunningProcess(pid: pid, name: name, path: path)
            processes.append(runningProcess)
        }

        return processes
    }

    /// 지정된 파일이 다른 프로세스에 의해 열려있는지 확인한다.
    /// fcntl을 사용하여 파일에 배타적 잠금이 있는지 확인한다.
    /// - Parameter path: 확인할 파일의 URL
    /// - Returns: 파일이 다른 프로세스에 의해 잠겨있으면 true
    func isFileOpenByProcess(_ path: URL) -> Bool {
        let filePath = path.path

        // 파일이 존재하지 않으면 false
        guard FileManager.default.fileExists(atPath: filePath) else {
            return false
        }

        // fcntl로 배타적 잠금 확인
        let fd = open(filePath, O_RDONLY | O_NONBLOCK)
        guard fd != -1 else {
            return false
        }
        defer { close(fd) }

        var lockInfo = flock()
        lockInfo.l_type = Int16(F_WRLCK)
        lockInfo.l_whence = Int16(SEEK_SET)
        lockInfo.l_start = 0
        lockInfo.l_len = 0

        let result = fcntl(fd, F_GETLK, &lockInfo)
        if result == -1 {
            return false
        }

        // 다른 프로세스가 잠금을 보유하고 있으면 사용 중
        return lockInfo.l_type != Int16(F_UNLCK)
    }

    /// 현재 프로세스의 우선순위를 낮춘다.
    /// nice value를 10으로 설정하여 시스템 리소스를 양보한다.
    func setLowPriority() {
        _ = setpriority(PRIO_PROCESS, 0, 10)
    }
}
