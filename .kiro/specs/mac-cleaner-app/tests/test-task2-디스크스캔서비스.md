# Test Plan: Task 2 - 디스크 스캔 서비스 구현

## 테스트 목적
DiskScannerService가 올바르게 파일을 탐지하고, 카테고리별 분류/정렬/필터링이 정확한지 검증한다.

## 사전 조건
- Task 1 완료 (프로젝트 빌드 가능)
- 테스트용 임시 파일 생성 가능한 환경
- XCTest 프레임워크 설정 완료

---

## Test 2.1: DiskScannerService 기본 동작

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | actor 정의 | DiskScannerService가 actor로 선언됨 | 코드 확인 |
| 2 | FileCategory 정의 | systemCache, appCache, logs, tempFiles, browserCache 포함 | enum 확인 |
| 3 | scanForJunkFiles() | ScanResult 반환, 카테고리별 파일 포함 | Unit Test |
| 4 | 비동기 실행 | async/await 패턴 사용 | 코드 확인 |
| 5 | 스캔 시간 | 256GB 디스크 기준 120초 이내 | Performance Test |
| 6 | 빈 디렉토리 처리 | 크래시 없이 빈 결과 반환 | Unit Test |

### Unit Test 코드
```swift
func testScanForJunkFiles() async throws {
    let scanner = DiskScannerService()
    let result = try await scanner.scanForJunkFiles()
    
    XCTAssertGreaterThanOrEqual(result.categories.count, 0)
    XCTAssertEqual(result.totalSize, result.categories.reduce(0) { $0 + $1.totalSize })
}

func testScanPerformance() async throws {
    let scanner = DiskScannerService()
    let start = CFAbsoluteTimeGetCurrent()
    _ = try await scanner.scanForJunkFiles()
    let elapsed = CFAbsoluteTimeGetCurrent() - start
    
    XCTAssertLessThan(elapsed, 120.0, "스캔이 120초를 초과함")
}
```

---

## Test 2.2: 파일 사용 중 확인 로직

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 사용 중인 파일 감지 | true 반환 | 파일 열어놓고 테스트 |
| 2 | 사용 중이 아닌 파일 | false 반환 | 닫힌 파일로 테스트 |
| 3 | 존재하지 않는 파일 | false 반환 (크래시 없음) | 없는 경로로 테스트 |
| 4 | 스캔 결과에서 제외 | 사용 중 파일이 결과에 없음 | 통합 테스트 |

### Unit Test 코드
```swift
func testIsFileInUse_openFile() async {
    let scanner = DiskScannerService()
    let tempFile = FileManager.default.temporaryDirectory.appendingPathComponent("test_open.tmp")
    FileManager.default.createFile(atPath: tempFile.path, contents: Data())
    
    let handle = try! FileHandle(forWritingTo: tempFile)
    let result = await scanner.isFileInUse(tempFile)
    XCTAssertTrue(result)
    
    handle.closeFile()
    try? FileManager.default.removeItem(at: tempFile)
}

func testIsFileInUse_closedFile() async {
    let scanner = DiskScannerService()
    let tempFile = FileManager.default.temporaryDirectory.appendingPathComponent("test_closed.tmp")
    FileManager.default.createFile(atPath: tempFile.path, contents: Data())
    
    let result = await scanner.isFileInUse(tempFile)
    XCTAssertFalse(result)
    
    try? FileManager.default.removeItem(at: tempFile)
}
```

---

## Test 2.3: 대용량 파일 스캔

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 임계값 필터링 | 모든 결과 >= threshold | Property Test |
| 2 | 기본 임계값 | 100MB | 기본값 테스트 |
| 3 | 시스템 경로 제외 | /System, /usr, /bin 파일 없음 | Property Test |
| 4 | 크기 내림차순 정렬 | results[i].size >= results[i+1].size | Property Test |
| 5 | 실행 중 앱 번들 제외 | 현재 실행 중인 .app 없음 | 통합 테스트 |
| 6 | 결과 수 제한 | 최대 1000개 | Unit Test |

### Property Test 코드
```swift
// Property 8: 임계값 필터링
func testLargeFileThresholdFiltering() async throws {
    let scanner = DiskScannerService()
    let threshold: Int64 = 50 * 1024 * 1024 // 50MB
    let results = try await scanner.scanForLargeFiles(threshold: threshold)
    
    for file in results {
        XCTAssertGreaterThanOrEqual(file.size, threshold,
            "파일 \(file.path)의 크기(\(file.size))가 임계값(\(threshold))보다 작음")
    }
}

// Property 9: 크기 내림차순 정렬
func testLargeFileSortOrder() async throws {
    let scanner = DiskScannerService()
    let results = try await scanner.scanForLargeFiles(threshold: 100 * 1024 * 1024)
    
    for i in 0..<(results.count - 1) {
        XCTAssertGreaterThanOrEqual(results[i].size, results[i + 1].size,
            "정렬 오류: index \(i)(\(results[i].size)) < index \(i+1)(\(results[i+1].size))")
    }
}

// Property 10: 시스템 파일 제외
func testSystemFilesExcluded() async throws {
    let scanner = DiskScannerService()
    let results = try await scanner.scanForLargeFiles(threshold: 1 * 1024 * 1024)
    let systemPaths = ["/System", "/usr", "/bin", "/sbin", "/Library/Apple"]
    
    for file in results {
        for sysPath in systemPaths {
            XCTAssertFalse(file.path.hasPrefix(sysPath),
                "시스템 파일이 결과에 포함됨: \(file.path)")
        }
    }
}
```

---

## Test 2.4-2.8: Property Tests 종합

### Property Test 실행 명령
```bash
# 전체 Property Test 실행
xcodebuild test -scheme MacCleaner -testPlan PropertyTests \
  -only-testing:MacCleanerTests/DiskScannerPropertyTests

# 개별 Property Test
xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/DiskScannerPropertyTests/testCategorySumConsistency
xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/DiskScannerPropertyTests/testFileCategoryCompleteness
xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/DiskScannerPropertyTests/testLargeFileThresholdFiltering
xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/DiskScannerPropertyTests/testLargeFileSortOrder
xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/DiskScannerPropertyTests/testSystemFilesExcluded
```

---

## 자동화 테스트 스크립트

```bash
#!/bin/bash
# test-task2.sh - Task 2 디스크 스캔 서비스 테스트

echo "=== Task 2: 디스크 스캔 서비스 테스트 ==="
PASS=0
FAIL=0

# actor 정의 확인
if grep -q "actor DiskScannerService" MacCleaner/Services/DiskScannerService.swift; then
    echo "✅ DiskScannerService actor 정의됨"; ((PASS++))
else
    echo "❌ DiskScannerService actor 미정의"; ((FAIL++))
fi

# FileCategory enum 확인
if grep -q "enum FileCategory" MacCleaner/Services/DiskScannerService.swift; then
    echo "✅ FileCategory enum 정의됨"; ((PASS++))
else
    echo "❌ FileCategory enum 미정의"; ((FAIL++))
fi

# isFileInUse 메서드 확인
if grep -q "func isFileInUse" MacCleaner/Services/DiskScannerService.swift; then
    echo "✅ isFileInUse 메서드 존재"; ((PASS++))
else
    echo "❌ isFileInUse 메서드 없음"; ((FAIL++))
fi

# Unit Test 실행
echo "\n--- Unit Tests ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/DiskScannerTests 2>/dev/null; then
    echo "✅ DiskScanner Unit Tests 통과"; ((PASS++))
else
    echo "❌ DiskScanner Unit Tests 실패"; ((FAIL++))
fi

# Property Tests 실행
echo "\n--- Property Tests ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/DiskScannerPropertyTests 2>/dev/null; then
    echo "✅ DiskScanner Property Tests 통과"; ((PASS++))
else
    echo "❌ DiskScanner Property Tests 실패"; ((FAIL++))
fi

echo "\n=== 결과: ✅ $PASS 통과 / ❌ $FAIL 실패 ==="
```
