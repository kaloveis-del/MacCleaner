# Test Plan: Task 7 - 디스크 관리 UI 구현

## 테스트 목적
DiskViewModel, DiskScanView, LargeFilesView가 파일 스캔/선택/삭제 플로우를 올바르게 처리하는지 검증한다.

## 사전 조건
- Task 1, 2, 4, 5 완료
- UI 테스트 환경 설정

---

## Test 7.1: DiskViewModel 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | startScan() 호출 | 스캔 시작, isScanning = true | Unit Test |
| 2 | 스캔 완료 | isScanning = false, scanResult 채워짐 | Unit Test |
| 3 | 파일 선택 | selectedFiles에 추가 | Unit Test |
| 4 | 파일 해제 | selectedFiles에서 제거 | Unit Test |
| 5 | selectAll (카테고리) | 해당 카테고리 전체 선택 | Unit Test |
| 6 | deselectAll (카테고리) | 해당 카테고리 전체 해제 | Unit Test |
| 7 | cleanSelectedFiles() | TrashService 호출, 결과 반환 | Unit Test |
| 8 | 진행 상태 관리 | progress 0.0 ~ 1.0 업데이트 | Unit Test |

### Unit Test 코드
```swift
func testSelectAll() {
    let viewModel = DiskViewModel()
    let files = (0..<10).map {
        JunkFile(path: "/tmp/file_\($0)", size: 100, category: .tempFiles)
    }
    viewModel.scanResult = ScanResult(files: files)
    
    viewModel.selectAll(category: .tempFiles)
    
    XCTAssertEqual(viewModel.selectedFiles.count, 10)
    for file in files {
        XCTAssertTrue(viewModel.selectedFiles.contains(file))
    }
}

func testDeselectAll() {
    let viewModel = DiskViewModel()
    let files = (0..<10).map {
        JunkFile(path: "/tmp/file_\($0)", size: 100, category: .tempFiles)
    }
    viewModel.scanResult = ScanResult(files: files)
    viewModel.selectAll(category: .tempFiles)
    
    viewModel.deselectAll(category: .tempFiles)
    
    XCTAssertEqual(viewModel.selectedFiles.count, 0)
}

// Property 4: Select-All 멱등성
func testSelectAllIdempotence() {
    let viewModel = DiskViewModel()
    let files = (0..<20).map {
        JunkFile(path: "/tmp/file_\($0)", size: Int64.random(in: 1...1000), category: .tempFiles)
    }
    viewModel.scanResult = ScanResult(files: files)
    
    viewModel.selectAll(category: .tempFiles)
    let firstSelection = viewModel.selectedFiles
    
    viewModel.selectAll(category: .tempFiles)
    let secondSelection = viewModel.selectedFiles
    
    XCTAssertEqual(firstSelection, secondSelection, "Select-All이 멱등하지 않음")
}
```

---

## Test 7.2: DiskScanView UI 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 스캔 버튼 존재 | "스캔 시작" 버튼 표시 | UI Test |
| 2 | 스캔 중 상태 | 프로그레스 표시, 버튼 비활성화 | UI Test |
| 3 | 카테고리별 섹션 | 각 카테고리 헤더 표시 | UI Test |
| 4 | 파일 체크박스 | 탭 시 선택/해제 토글 | UI Test |
| 5 | 카테고리 토글 | 전체 선택/해제 동작 | UI Test |
| 6 | 선택 크기 표시 | 실시간 합계 업데이트 | UI Test |
| 7 | 삭제 버튼 | 선택 시에만 활성화 | UI Test |
| 8 | 확인 다이얼로그 | 삭제 전 확인 표시 | UI Test |

### UI Test 코드
```swift
func testDiskScanView_scanButton() throws {
    let app = XCUIApplication()
    app.launch()
    
    // 디스크 정리 탭 선택
    app.buttons["디스크 정리"].tap()
    
    let scanButton = app.buttons["스캔 시작"]
    XCTAssertTrue(scanButton.exists)
    XCTAssertTrue(scanButton.isEnabled)
}

func testDiskScanView_fileSelection() throws {
    let app = XCUIApplication()
    app.launch()
    app.buttons["디스크 정리"].tap()
    app.buttons["스캔 시작"].tap()
    
    // 스캔 완료 대기
    let firstFile = app.cells.firstMatch
    XCTAssertTrue(firstFile.waitForExistence(timeout: 130))
    
    // 파일 선택
    firstFile.tap()
    // 선택된 크기가 0보다 큰지 확인
    let sizeLabel = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "선택됨")).firstMatch
    XCTAssertTrue(sizeLabel.exists)
}
```

---

## Test 7.3: LargeFilesView 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 임계값 설정 UI | Slider/TextField 존재 | UI Test |
| 2 | 기본 임계값 | 100MB | Unit Test |
| 3 | 임계값 범위 제한 | 1MB ~ 10GB | Unit Test |
| 4 | 범위 초과 입력 | 에러 메시지 표시 | UI Test |
| 5 | 결과 리스트 | 파일명, 경로, 크기, 접근일 표시 | UI Test |
| 6 | Finder에서 열기 | NSWorkspace 호출 | Integration Test |
| 7 | 최대 1000개 제한 | 결과 수 <= 1000 | Unit Test |

### Unit Test 코드
```swift
func testLargeFileThresholdValidation() {
    let viewModel = DiskViewModel()
    
    // 유효 범위 내
    XCTAssertTrue(viewModel.setLargeFileThreshold(100 * 1024 * 1024))
    XCTAssertTrue(viewModel.setLargeFileThreshold(1 * 1024 * 1024))
    XCTAssertTrue(viewModel.setLargeFileThreshold(10 * 1024 * 1024 * 1024))
    
    // 범위 초과
    XCTAssertFalse(viewModel.setLargeFileThreshold(500 * 1024)) // 500KB < 1MB
    XCTAssertFalse(viewModel.setLargeFileThreshold(11 * 1024 * 1024 * 1024)) // 11GB > 10GB
}

func testLargeFileResultLimit() async throws {
    let viewModel = DiskViewModel()
    await viewModel.scanLargeFiles(threshold: 1 * 1024 * 1024) // 1MB
    
    XCTAssertLessThanOrEqual(viewModel.largeFileResults.count, 1000)
}
```

---

## Test 7.5: ProgressOverlay 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 진행률 표시 | 0% ~ 100% 업데이트 | UI Test |
| 2 | 남은 시간 표시 | "약 X분 남음" 형식 | UI Test |
| 3 | 취소 버튼 | 탭 시 작업 중단 | UI Test |
| 4 | 2초 간격 업데이트 | 최소 2초마다 갱신 | Unit Test |

---

## 자동화 테스트 스크립트

```bash
#!/bin/bash
# test-task7.sh - Task 7 디스크 관리 UI 테스트

echo "=== Task 7: 디스크 관리 UI 테스트 ==="
PASS=0
FAIL=0

# ViewModel 확인
if [ -f "MacCleaner/ViewModels/DiskViewModel.swift" ]; then
    echo "✅ DiskViewModel.swift 존재"; ((PASS++))
else
    echo "❌ DiskViewModel.swift 없음"; ((FAIL++))
fi

# View 파일 확인
for file in DiskScanView.swift LargeFilesView.swift; do
    if [ -f "MacCleaner/Views/$file" ]; then
        echo "✅ $file 존재"; ((PASS++))
    else
        echo "❌ $file 없음"; ((FAIL++))
    fi
done

# ProgressOverlay 확인
if [ -f "MacCleaner/Views/Components/ProgressOverlay.swift" ]; then
    echo "✅ ProgressOverlay.swift 존재"; ((PASS++))
else
    echo "❌ ProgressOverlay.swift 없음"; ((FAIL++))
fi

# selectAll/deselectAll 메서드 확인
if grep -q "func selectAll\|func deselectAll" MacCleaner/ViewModels/DiskViewModel.swift; then
    echo "✅ selectAll/deselectAll 메서드 존재"; ((PASS++))
else
    echo "❌ selectAll/deselectAll 메서드 없음"; ((FAIL++))
fi

# Unit Tests
echo "\n--- Unit & Property Tests ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/DiskViewModelTests 2>/dev/null; then
    echo "✅ DiskViewModel Tests 통과"; ((PASS++))
else
    echo "❌ DiskViewModel Tests 실패"; ((FAIL++))
fi

echo "\n=== 결과: ✅ $PASS 통과 / ❌ $FAIL 실패 ==="
```
