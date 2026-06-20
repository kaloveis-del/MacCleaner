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
/// sysctl API를 사용하여 외부 프로세스 호출 없이 동작한다 (App Store 호환).
actor ProcessMonitor {

    /// 현재 실행 중인 프로세스 목록을 조회한다.
    /// sysctl API를 사용하여 커널에서 직접 프로세스 정보를 가져온다.
    /// - Returns: 실행 중인 프로세스 목록
    func getRunningProcesses() -> [RunningProcess] {
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0]
        var size: Int = 0

        // 먼저 필요한 버퍼 크기를 구함
        guard sysctl(&mib, UInt32(mib.count), nil, &size, nil, 0) == 0 else {
            return []
        }

        // 버퍼 할당
        let count = size / MemoryLayout<kinfo_proc>.stride
        var processes = [kinfo_proc](repeating: kinfo_proc(), count: count)

        guard sysctl(&mib, UInt32(mib.count), &processes, &size, nil, 0) == 0 else {
            return []
        }

        let actualCount = size / MemoryLayout<kinfo_proc>.stride

        return processes.prefix(actualCount).compactMap { proc -> RunningProcess? in
            let pid = proc.kp_proc.p_pid
            guard pid > 0 else { return nil }

            var name = proc.kp_proc.p_comm
            let processName = withUnsafePointer(to: &name) { ptr in
                ptr.withMemoryRebound(to: CChar.self, capacity: Int(MAXCOMLEN)) { cStr in
                    String(cString: cStr)
                }
            }

            guard !processName.isEmpty else { return nil }
            return RunningProcess(pid: pid, name: processName, path: nil)
        }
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
