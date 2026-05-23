# Test Plan: Task 5 - 파일 삭제 서비스 구현

## 테스트 목적
TrashService가 파일을 안전하게 휴지통으로 이동하고, 에러 상황을 적절히 처리하는지 검증한다.

## 사전 조건
- Task 1, 4 완료 (ProcessMonitor 사용)
- 테스트용 임시 파일 생성/삭제 가능
- 시스템 휴지통 접근 가능

---

## Test 5.1: TrashService 기본 동작

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 단일 파일 휴지통 이동 | 원본 경로에서 사라짐, 휴지통에 존재 | Unit Test |
| 2 | 다중 파일 휴지통 이동 | 모든 파일 이동 성공 | Unit Test |
| 3 | TrashResult 반환 | succeeded, failed, skipped 목록 정확 | Unit Test |
| 4 | 해제 용량 계산 | 이동된 파일 크기 합계와 일치 | Unit Test |
| 5 | 사용 중 파일 건너뛰기 | skipped에 포함, 에러 없음 | Unit Test |
| 6 | 권한 없는 파일 | failed에 포함, 전체 작업 계속 | Unit Test |
| 7 | 존재하지 않는 파일 | skipped에 포함, 크래시 없음 | Unit Test |
| 8 | 빈 배열 입력 | 빈 TrashResult 반환 | Unit Test |

### Unit Test 코드
```swift
func testMoveToTrash_singleFile() async throws {
    let service = TrashService()
    let tempFile = createTempFile(size: 1024) // 1KB 테스트 파일
    
    let result = try await service.moveToTrash([tempFile])
    
    XCTAssertEqual(result.succeeded.count, 1)
    XCTAssertEqual(result.failed.count, 0)
    XCTAssertEqual(result.skipped.count, 0)
    XCTAssertFalse(FileManager.default.fileExists(atPath: tempFile.path))
}

func testMoveToTrash_multipleFiles() async throws {
    let service = TrashService()
    let files = (0..<5).map { createTempFile(size: 1024, name: "test_\($0).tmp") }
    
    let result = try await service.moveToTrash(files)
    
    XCTAssertEqual(result.succeeded.count, 5)
    XCTAssertEqual(result.totalFreed, 5 * 1024)
}

func testMoveToTrash_fileInUse() async throws {
    let service = TrashService()
    let tempFile = createTempFile(size: 1024)
    let handle = try FileHandle(forWritingTo: tempFile)
    
    let result = try await service.moveToTrash([tempFile])
    
    XCTAssertEqual(result.skipped.count, 1)
    XCTAssertTrue(FileManager.default.fileExists(atPath: tempFile.path))
    
    handle.closeFile()
    try? FileManager.default.removeItem(at: tempFile)
}

func testMoveToTrash_nonExistentFile() async throws {
    let service = TrashService()
    let fakeURL = URL(fileURLWithPath: "/tmp/nonexistent_\(UUID().uuidString).tmp")
    
    let result = try await service.moveToTrash([fakeURL])
    
    XCTAssertEqual(result.skipped.count, 1)
    XCTAssertEqual(result.succeeded.count, 0)
}
```

---

## Test 5.2: Property Test - 선택 합계 정확성

### Property Test 코드
```swift
// Property 3: 선택 합계 정확성
func testSelectionSizeAccuracy() async throws {
    let viewModel = DiskViewModel()
    
    // 테스트 파일 생성
    let files = [
        JunkFile(path: "/tmp/a.tmp", size: 1000, category: .tempFiles),
        JunkFile(path: "/tmp/b.tmp", size: 2000, category: .tempFiles),
        JunkFile(path: "/tmp/c.tmp", size: 3000, category: .tempFiles),
    ]
    viewModel.scanResult = ScanResult(files: files)
    
    // 일부 선택
    viewModel.selectFile(files[0])
    viewModel.selectFile(files[2])
    
    let expectedSize: Int64 = 1000 + 3000
    XCTAssertEqual(viewModel.selectedTotalSize, expectedSize,
        "표시 크기(\(viewModel.selectedTotalSize)) != 선택 파일 합계(\(expectedSize))")
}

// 랜덤 선택 조합 테스트
func testSelectionSizeAccuracy_randomCombinations() {
    let viewModel = DiskViewModel()
    let files = (0..<100).map {
        JunkFile(path: "/tmp/file_\($0).tmp", size: Int64.random(in: 1...10000), category: .tempFiles)
    }
    viewModel.scanResult = ScanResult(files: files)
    
    // 랜덤하게 파일 선택
    var expectedTotal: Int64 = 0
    for file in files {
        if Bool.random() {
            viewModel.selectFile(file)
            expectedTotal += file.size
        }
    }
    
    XCTAssertEqual(viewModel.selectedTotalSize, expectedTotal)
}
```

---

## 자동화 테스트 스크립트

```bash
#!/bin/bash
# test-task5.sh - Task 5 파일 삭제 서비스 테스트

echo "=== Task 5: 파일 삭제 서비스 테스트 ==="
PASS=0
FAIL=0

# TrashService 클래스 확인
if grep -q "class TrashService" MacCleaner/Services/TrashService.swift; then
    echo "✅ TrashService 클래스 정의됨"; ((PASS++))
else
    echo "❌ TrashService 클래스 미정의"; ((FAIL++))
fi

# moveToTrash 메서드 확인
if grep -q "func moveToTrash" MacCleaner/Services/TrashService.swift; then
    echo "✅ moveToTrash 메서드 존재"; ((PASS++))
else
    echo "❌ moveToTrash 메서드 없음"; ((FAIL++))
fi

# FileManager.trashItem 사용 확인
if grep -q "trashItem" MacCleaner/Services/TrashService.swift; then
    echo "✅ FileManager.trashItem API 사용"; ((PASS++))
else
    echo "❌ FileManager.trashItem API 미사용"; ((FAIL++))
fi

# Unit Tests
echo "\n--- Unit & Property Tests ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/TrashServiceTests 2>/dev/null; then
    echo "✅ TrashService Tests 통과"; ((PASS++))
else
    echo "❌ TrashService Tests 실패"; ((FAIL++))
fi

echo "\n=== 결과: ✅ $PASS 통과 / ❌ $FAIL 실패 ==="
```
