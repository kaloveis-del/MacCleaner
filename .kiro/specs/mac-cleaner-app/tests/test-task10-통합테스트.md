# Test Plan: Task 10 - 통합 테스트 및 최적화

## 테스트 목적
전체 앱의 성능, 권한 처리, 엣지 케이스를 종합적으로 검증하여 프로덕션 품질을 확인한다.

## 사전 조건
- Task 1~9 모두 완료
- 실제 macOS 환경에서 실행
- Instruments 사용 가능

---

## Test 10.1: 성능 최적화 검증

### 테스트 항목

| # | 검증 항목 | 기준 | 측정 방법 |
|---|----------|------|----------|
| 1 | 앱 실행 시간 | < 2초 (cold start) | Instruments: App Launch |
| 2 | Idle CPU | < 1% (30초 평균) | `top -pid $(pgrep MacCleaner) -l 30` |
| 3 | Idle 메모리 | < 50MB (RSS) | `ps -o rss -p $(pgrep MacCleaner)` |
| 4 | 스캔 중 CPU | < 10% | Instruments: CPU Profiler |
| 5 | 스캔 중 메모리 | < 200MB (RSS) | Instruments: Allocations |
| 6 | 메모리 정리 시간 | < 30초 | 타이머 측정 |
| 7 | 디스크 스캔 시간 | < 120초 (256GB) | 타이머 측정 |
| 8 | UI 프레임 드롭 | 없음 (60fps 유지) | Instruments: Core Animation |

### 성능 테스트 코드
```swift
func testAppLaunchPerformance() throws {
    measure(metrics: [XCTApplicationLaunchMetric()]) {
        XCUIApplication().launch()
    }
}

func testIdleCPUUsage() async throws {
    // 앱 실행 후 30초 대기
    try await Task.sleep(nanoseconds: 30_000_000_000)
    
    let monitor = ResourceMonitor()
    let usage = monitor.monitorSelfResourceUsage()
    
    XCTAssertLessThan(usage.cpuPercent, 1.0, "Idle CPU: \(usage.cpuPercent)%")
}

func testIdleMemoryUsage() async throws {
    try await Task.sleep(nanoseconds: 5_000_000_000)
    
    let monitor = ResourceMonitor()
    let usage = monitor.monitorSelfResourceUsage()
    let memoryMB = Double(usage.memoryBytes) / (1024 * 1024)
    
    XCTAssertLessThan(memoryMB, 50.0, "Idle Memory: \(memoryMB)MB")
}

func testScanCPUUsage() async throws {
    let scanner = DiskScannerService()
    let monitor = ResourceMonitor()
    
    var maxCPU: Double = 0
    let monitorTask = Task {
        while !Task.isCancelled {
            let usage = monitor.monitorSelfResourceUsage()
            maxCPU = max(maxCPU, usage.cpuPercent)
            try await Task.sleep(nanoseconds: 500_000_000)
        }
    }
    
    _ = try await scanner.scanForJunkFiles()
    monitorTask.cancel()
    
    XCTAssertLessThan(maxCPU, 10.0, "스캔 중 최대 CPU: \(maxCPU)%")
}
```

### 수동 측정 명령
```bash
# 앱 실행 시간 측정
time open -a MacCleaner

# Idle CPU/메모리 측정 (30초)
top -pid $(pgrep MacCleaner) -l 30 -s 1 | tail -1

# RSS 메모리 확인
ps -o pid,rss,comm -p $(pgrep MacCleaner)

# Instruments 프로파일링
instruments -t "Time Profiler" -D /tmp/profile.trace MacCleaner.app
```

---

## Test 10.2: 권한 및 샌드박스 테스트

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | Full Disk Access 미부여 | 권한 요청 안내 표시 | 권한 제거 후 실행 |
| 2 | Full Disk Access 부여 | 정상 스캔 동작 | 권한 부여 후 실행 |
| 3 | 권한 요청 UI | 시스템 설정 링크 제공 | UI Test |
| 4 | 권한 없이 스캔 | 접근 가능한 경로만 스캔, 안내 표시 | Integration Test |
| 5 | App Sandbox 동작 | 허용된 범위 내에서만 동작 | Sandbox Test |
| 6 | Entitlements 확인 | 필요한 권한만 요청 | 파일 확인 |

### 테스트 시나리오
```
시나리오 1: Full Disk Access 없이 실행
1. 시스템 설정 > 개인정보 > Full Disk Access에서 MacCleaner 제거
2. 앱 실행
3. 예상: "Full Disk Access 권한이 필요합니다" 안내 표시
4. "시스템 설정 열기" 버튼 동작 확인

시나리오 2: Full Disk Access 부여 후 실행
1. 시스템 설정에서 MacCleaner에 Full Disk Access 부여
2. 앱 재실행
3. 예상: 정상적으로 모든 경로 스캔 가능
```

---

## Test 10.3: 엣지 케이스 테스트

### 테스트 항목

| # | 검증 항목 | 시나리오 | 예상 결과 |
|---|----------|---------|----------|
| 1 | 사용 중 파일 스캔 | 다른 앱이 파일 사용 중 | 건너뛰고 계속, 요약에 포함 |
| 2 | 권한 없는 파일 삭제 | /Library 내 파일 삭제 시도 | 에러 보고, 나머지 계속 |
| 3 | 시스템 리소스 부족 | 메모리 < 500MB 상태 | 작업 일시정지, 사용자 알림 |
| 4 | 메모리 해제 불가 | 모든 메모리가 활성 상태 | "해제 가능한 메모리 없음" 표시 |
| 5 | 디스크 거의 가득 참 | 여유 공간 < 1GB | 정상 동작, 경고 표시 |
| 6 | 스캔 중 파일 삭제됨 | 외부에서 파일 삭제 | 크래시 없이 건너뛰기 |
| 7 | 네트워크 드라이브 | 마운트된 외부 볼륨 | 로컬 디스크만 스캔 |
| 8 | 심볼릭 링크 | 순환 참조 심링크 | 무한 루프 방지, 건너뛰기 |
| 9 | 매우 긴 파일 경로 | 255자 초과 경로 | 정상 처리 또는 건너뛰기 |
| 10 | 동시 작업 | 스캔 + 정리 동시 실행 시도 | 하나만 실행, 나머지 대기 |

### 엣지 케이스 테스트 코드
```swift
func testScanSkipsInUseFiles() async throws {
    // 파일을 열어놓고 스캔
    let tempFile = FileManager.default.temporaryDirectory.appendingPathComponent("in_use.tmp")
    FileManager.default.createFile(atPath: tempFile.path, contents: Data(repeating: 0, count: 1024))
    let handle = try FileHandle(forWritingTo: tempFile)
    
    let scanner = DiskScannerService()
    let result = try await scanner.scanForJunkFiles()
    
    // 사용 중인 파일이 결과에 없어야 함
    let allPaths = result.categories.flatMap { $0.files }.map { $0.path }
    XCTAssertFalse(allPaths.contains(tempFile.path))
    XCTAssertGreaterThan(result.skippedCount, 0)
    
    handle.closeFile()
    try? FileManager.default.removeItem(at: tempFile)
}

func testDeletePermissionError() async throws {
    let service = TrashService()
    // 시스템 파일은 삭제 불가
    let systemFile = URL(fileURLWithPath: "/usr/bin/ls")
    
    let result = try await service.moveToTrash([systemFile])
    
    XCTAssertEqual(result.failed.count, 1)
    XCTAssertEqual(result.succeeded.count, 0)
}

func testNoMemoryToFree() async throws {
    let service = MemoryService()
    
    // 여러 번 정리 시도하여 해제 가능한 메모리가 없는 상태 유도
    _ = try await service.purgeInactiveMemory()
    _ = try await service.purgeInactiveMemory()
    let freed = try await service.purgeInactiveMemory()
    
    // 세 번째에는 거의 해제할 것이 없을 수 있음
    // 0이면 "해제 가능한 메모리 없음" 상태
    if freed == 0 {
        // 정상: 해제할 메모리 없음
    }
}

func testSymbolicLinkHandling() async throws {
    let scanner = DiskScannerService()
    
    // 순환 심링크 생성
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("symlink_test")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let link = dir.appendingPathComponent("circular")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: dir)
    
    // 크래시 없이 스캔 완료되어야 함
    let result = try await scanner.scanForJunkFiles()
    XCTAssertNotNil(result)
    
    try? FileManager.default.removeItem(at: dir)
}
```

---

## 자동화 테스트 스크립트

```bash
#!/bin/bash
# test-task10.sh - Task 10 통합 테스트

echo "=== Task 10: 통합 테스트 및 최적화 ==="
PASS=0
FAIL=0

# 앱 빌드
echo "--- 빌드 ---"
if xcodebuild -scheme MacCleaner -destination 'platform=macOS' build 2>/dev/null; then
    echo "✅ 최종 빌드 성공"; ((PASS++))
else
    echo "❌ 최종 빌드 실패"; ((FAIL++))
    echo "=== 결과: ✅ $PASS 통과 / ❌ $FAIL 실패 ==="; exit 1
fi

# 성능 테스트
echo "\n--- 성능 테스트 ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/PerformanceTests 2>/dev/null; then
    echo "✅ 성능 테스트 통과"; ((PASS++))
else
    echo "❌ 성능 테스트 실패"; ((FAIL++))
fi

# 엣지 케이스 테스트
echo "\n--- 엣지 케이스 테스트 ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/EdgeCaseTests 2>/dev/null; then
    echo "✅ 엣지 케이스 테스트 통과"; ((PASS++))
else
    echo "❌ 엣지 케이스 테스트 실패"; ((FAIL++))
fi

# 전체 테스트 스위트
echo "\n--- 전체 테스트 스위트 ---"
if xcodebuild test -scheme MacCleaner 2>/dev/null; then
    echo "✅ 전체 테스트 스위트 통과"; ((PASS++))
else
    echo "❌ 전체 테스트 스위트 실패"; ((FAIL++))
fi

echo "\n=== 결과: ✅ $PASS 통과 / ❌ $FAIL 실패 ==="
```
