# Test Plan: Task 4 - 프로세스 모니터 및 안전 장치 구현

## 테스트 목적
ProcessMonitor와 ResourceMonitor가 시스템 안전성을 보장하며, 다른 프로세스에 영향을 주지 않는지 검증한다.

## 사전 조건
- Task 1 완료
- lsof 명령 사용 가능
- nice 값 변경 권한

---

## Test 4.1: ProcessMonitor 구현 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | getRunningProcesses() | 현재 실행 중인 프로세스 목록 반환 | Unit Test |
| 2 | 프로세스 목록 비어있지 않음 | count > 0 | Unit Test |
| 3 | isFileOpenByProcess() - 열린 파일 | true 반환 | Unit Test |
| 4 | isFileOpenByProcess() - 닫힌 파일 | false 반환 | Unit Test |
| 5 | isFileOpenByProcess() - 없는 파일 | false 반환, 크래시 없음 | Unit Test |
| 6 | setLowPriority() | nice value >= 10 설정됨 | Unit Test |

### Unit Test 코드
```swift
func testGetRunningProcesses() {
    let monitor = ProcessMonitor()
    let processes = monitor.getRunningProcesses()
    
    XCTAssertGreaterThan(processes.count, 0, "실행 중인 프로세스가 없음")
    // 최소한 현재 테스트 프로세스는 있어야 함
}

func testIsFileOpenByProcess_openFile() {
    let monitor = ProcessMonitor()
    let tempFile = FileManager.default.temporaryDirectory.appendingPathComponent("monitor_test.tmp")
    FileManager.default.createFile(atPath: tempFile.path, contents: Data())
    
    let handle = try! FileHandle(forWritingTo: tempFile)
    XCTAssertTrue(monitor.isFileOpenByProcess(tempFile))
    
    handle.closeFile()
    try? FileManager.default.removeItem(at: tempFile)
}

func testSetLowPriority() {
    let monitor = ProcessMonitor()
    monitor.setLowPriority()
    
    let currentNice = getpriority(PRIO_PROCESS, 0)
    XCTAssertGreaterThanOrEqual(currentNice, 10, "nice value가 10 미만: \(currentNice)")
}
```

---

## Test 4.2: ResourceMonitor 구현 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | CPU 사용량 조회 | 0~100% 범위 값 반환 | Unit Test |
| 2 | 메모리 사용량 조회 | 0 이상 값 반환 (bytes) | Unit Test |
| 3 | 200MB 초과 감지 | 경고 콜백 호출됨 | Mock Test |
| 4 | CPU 10% 초과 감지 | 속도 조절 트리거 | Mock Test |
| 5 | 시스템 리소스 임계 감지 | 메모리 < 500MB 또는 CPU > 90% 시 일시정지 | Integration Test |
| 6 | 주기적 모니터링 | 설정된 간격으로 체크 | Unit Test |

### Unit Test 코드
```swift
func testResourceMonitorCPU() {
    let monitor = ResourceMonitor()
    let usage = monitor.monitorSelfResourceUsage()
    
    XCTAssertGreaterThanOrEqual(usage.cpuPercent, 0.0)
    XCTAssertLessThanOrEqual(usage.cpuPercent, 100.0)
}

func testResourceMonitorMemory() {
    let monitor = ResourceMonitor()
    let usage = monitor.monitorSelfResourceUsage()
    
    XCTAssertGreaterThan(usage.memoryBytes, 0)
    XCTAssertLessThan(usage.memoryBytes, 200 * 1024 * 1024, "자체 메모리 200MB 초과")
}

func testMemoryLimitWarning() {
    let monitor = ResourceMonitor()
    var warningTriggered = false
    monitor.onMemoryLimitExceeded = { warningTriggered = true }
    
    // 시뮬레이션: 실제로는 메모리 할당으로 테스트
    monitor.checkResourceLimits()
    // 현재 테스트 환경에서는 200MB 미만이므로 경고 없어야 함
    XCTAssertFalse(warningTriggered)
}
```

---

## Test 4.3-4.4: Property Tests

### Property Test 코드
```swift
// Property 7: 프로세스 안전성
func testProcessSafety() async throws {
    let monitor = ProcessMonitor()
    let memoryService = MemoryService()
    
    let processesBefore = monitor.getRunningProcesses().map { $0.pid }.sorted()
    _ = try await memoryService.purgeInactiveMemory()
    let processesAfter = monitor.getRunningProcesses().map { $0.pid }.sorted()
    
    // 정리 작업으로 인해 프로세스가 종료되지 않아야 함
    for pid in processesBefore {
        XCTAssertTrue(processesAfter.contains(pid),
            "프로세스 \(pid)가 메모리 정리 후 사라짐")
    }
}

// Property 11: 사용 중 파일 제외
func testInUseFilesExcludedFromDeletion() async throws {
    let monitor = ProcessMonitor()
    let scanner = DiskScannerService()
    
    let result = try await scanner.scanForJunkFiles()
    let allFiles = result.categories.flatMap { $0.files }
    
    for file in allFiles {
        if monitor.isFileOpenByProcess(file.url) {
            // 사용 중인 파일은 삭제 대상에서 제외되어야 함
            XCTFail("사용 중인 파일이 스캔 결과에 포함됨: \(file.path)")
        }
    }
}
```

---

## 자동화 테스트 스크립트

```bash
#!/bin/bash
# test-task4.sh - Task 4 프로세스 모니터 테스트

echo "=== Task 4: 프로세스 모니터 및 안전 장치 테스트 ==="
PASS=0
FAIL=0

# ProcessMonitor 클래스 확인
if grep -q "class ProcessMonitor" MacCleaner/Services/ProcessMonitor.swift; then
    echo "✅ ProcessMonitor 클래스 정의됨"; ((PASS++))
else
    echo "❌ ProcessMonitor 클래스 미정의"; ((FAIL++))
fi

# ResourceMonitor 확인
if grep -q "class ResourceMonitor\|struct ResourceMonitor" MacCleaner/Utilities/ResourceMonitor.swift; then
    echo "✅ ResourceMonitor 정의됨"; ((PASS++))
else
    echo "❌ ResourceMonitor 미정의"; ((FAIL++))
fi

# 필수 메서드 확인
for method in "isFileOpenByProcess" "getRunningProcesses" "setLowPriority"; do
    if grep -q "func $method" MacCleaner/Services/ProcessMonitor.swift; then
        echo "✅ $method 메서드 존재"; ((PASS++))
    else
        echo "❌ $method 메서드 없음"; ((FAIL++))
    fi
done

# Unit Tests
echo "\n--- Unit & Property Tests ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/ProcessMonitorTests 2>/dev/null; then
    echo "✅ ProcessMonitor Tests 통과"; ((PASS++))
else
    echo "❌ ProcessMonitor Tests 실패"; ((FAIL++))
fi

echo "\n=== 결과: ✅ $PASS 통과 / ❌ $FAIL 실패 ==="
```
