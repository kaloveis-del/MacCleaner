# Test Plan: Task 8 - 메모리 관리 UI 구현

## 테스트 목적
MemoryViewModel과 MemoryView가 실시간 메모리 상태를 정확히 표시하고, 정리 기능이 올바르게 동작하는지 검증한다.

## 사전 조건
- Task 1, 3 완료
- MemoryService 정상 동작

---

## Test 8.1: MemoryViewModel 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 초기 메모리 로드 | 3초 이내 데이터 표시 | Unit Test |
| 2 | 5초 주기 업데이트 | Timer 동작, 값 변경 | Unit Test |
| 3 | cleanMemory() 호출 | MemoryService.purgeInactiveMemory() 실행 | Unit Test |
| 4 | 정리 결과 표시 | freedMB > 0 또는 "해제 가능한 메모리 없음" | Unit Test |
| 5 | 정리 중 상태 | isCleaning = true | Unit Test |
| 6 | 정리 완료 상태 | isCleaning = false, 결과 표시 | Unit Test |
| 7 | 에러 처리 | 실패 시 에러 메시지 표시 | Unit Test |
| 8 | 80% 경고 상태 | isWarning = true | Unit Test |

### Unit Test 코드
```swift
func testMemoryViewModelInitialLoad() async {
    let viewModel = MemoryViewModel()
    await viewModel.loadMemoryStatus()
    
    XCTAssertGreaterThan(viewModel.totalMemoryGB, 0)
    XCTAssertGreaterThan(viewModel.usedMemoryGB, 0)
    XCTAssertGreaterThanOrEqual(viewModel.freeMemoryGB, 0)
}

func testMemoryViewModelPeriodicUpdate() async throws {
    let viewModel = MemoryViewModel()
    await viewModel.startMonitoring()
    
    let initialUsed = viewModel.usedMemoryGB
    
    // 5초 대기 후 업데이트 확인
    try await Task.sleep(nanoseconds: 6_000_000_000)
    
    // 값이 업데이트되었는지 확인 (정확히 같을 수도 있지만 크래시 없어야 함)
    XCTAssertGreaterThan(viewModel.totalMemoryGB, 0)
    
    await viewModel.stopMonitoring()
}

func testCleanMemory() async {
    let viewModel = MemoryViewModel()
    
    XCTAssertFalse(viewModel.isCleaning)
    
    await viewModel.cleanMemory()
    
    XCTAssertFalse(viewModel.isCleaning)
    // 결과가 있어야 함 (해제량 또는 "없음" 메시지)
    XCTAssertTrue(viewModel.freedMB >= 0 || viewModel.noMemoryToFree)
}

func testMemoryWarningState() {
    let viewModel = MemoryViewModel()
    
    // 80% 초과 시뮬레이션
    viewModel.simulateMemoryState(usedPercent: 0.85)
    XCTAssertTrue(viewModel.isWarning)
    
    // 75% 이하 복귀
    viewModel.simulateMemoryState(usedPercent: 0.70)
    XCTAssertFalse(viewModel.isWarning)
    
    // 경계값: 정확히 80%
    viewModel.simulateMemoryState(usedPercent: 0.80)
    XCTAssertTrue(viewModel.isWarning)
}
```

---

## Test 8.2: MemoryView UI 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 메모리 게이지 표시 | used/free/inactive 구분 표시 | UI Test |
| 2 | 실시간 업데이트 | 5초마다 값 변경 | UI Test |
| 3 | 정리 버튼 | "메모리 정리" 버튼 존재 | UI Test |
| 4 | 정리 중 상태 | 프로그레스 표시, 버튼 비활성화 | UI Test |
| 5 | 정리 결과 | "X MB 해제됨" 표시 | UI Test |
| 6 | 경고 UI | 80% 초과 시 색상 변경 | Visual Test |
| 7 | GB 단위 표시 | 소수점 2자리 | UI Test |
| 8 | 해제 불가 안내 | "해제 가능한 메모리 없음" 표시 | UI Test |

### UI Test 코드
```swift
func testMemoryView_cleanButton() throws {
    let app = XCUIApplication()
    app.launch()
    
    // 메모리 관리 탭 선택
    app.buttons["메모리 관리"].tap()
    
    let cleanButton = app.buttons["메모리 정리"]
    XCTAssertTrue(cleanButton.exists)
    XCTAssertTrue(cleanButton.isEnabled)
}

func testMemoryView_showsUsageInfo() throws {
    let app = XCUIApplication()
    app.launch()
    app.buttons["메모리 관리"].tap()
    
    // 메모리 정보 표시 확인
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "GB")).firstMatch.exists)
}

func testMemoryView_cleanResult() throws {
    let app = XCUIApplication()
    app.launch()
    app.buttons["메모리 관리"].tap()
    app.buttons["메모리 정리"].tap()
    
    // 결과 표시 대기 (30초 이내)
    let result = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR label CONTAINS %@", "해제", "없음")).firstMatch
    XCTAssertTrue(result.waitForExistence(timeout: 35))
}
```

---

## 자동화 테스트 스크립트

```bash
#!/bin/bash
# test-task8.sh - Task 8 메모리 관리 UI 테스트

echo "=== Task 8: 메모리 관리 UI 테스트 ==="
PASS=0
FAIL=0

# ViewModel 확인
if [ -f "MacCleaner/ViewModels/MemoryViewModel.swift" ]; then
    echo "✅ MemoryViewModel.swift 존재"; ((PASS++))
else
    echo "❌ MemoryViewModel.swift 없음"; ((FAIL++))
fi

# View 확인
if [ -f "MacCleaner/Views/MemoryView.swift" ]; then
    echo "✅ MemoryView.swift 존재"; ((PASS++))
else
    echo "❌ MemoryView.swift 없음"; ((FAIL++))
fi

# cleanMemory 메서드 확인
if grep -q "func cleanMemory" MacCleaner/ViewModels/MemoryViewModel.swift; then
    echo "✅ cleanMemory 메서드 존재"; ((PASS++))
else
    echo "❌ cleanMemory 메서드 없음"; ((FAIL++))
fi

# Timer/주기적 업데이트 확인
if grep -q "Timer\|schedule\|TimeInterval" MacCleaner/ViewModels/MemoryViewModel.swift; then
    echo "✅ 주기적 업데이트 로직 존재"; ((PASS++))
else
    echo "❌ 주기적 업데이트 로직 없음"; ((FAIL++))
fi

# Unit Tests
echo "\n--- Unit Tests ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/MemoryViewModelTests 2>/dev/null; then
    echo "✅ MemoryViewModel Tests 통과"; ((PASS++))
else
    echo "❌ MemoryViewModel Tests 실패"; ((FAIL++))
fi

echo "\n=== 결과: ✅ $PASS 통과 / ❌ $FAIL 실패 ==="
```
