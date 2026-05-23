# Test Plan: Task 6 - Dashboard UI 구현

## 테스트 목적
DashboardViewModel과 DashboardView가 디스크/메모리 상태를 정확하게 표시하고, 실시간 업데이트가 동작하는지 검증한다.

## 사전 조건
- Task 1, 2, 3 완료
- SwiftUI Preview 또는 시뮬레이터 사용 가능

---

## Test 6.1: DashboardViewModel 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 디스크 사용량 로드 | 3초 이내 데이터 표시 | Unit Test |
| 2 | 메모리 사용량 로드 | 3초 이내 데이터 표시 | Unit Test |
| 3 | 5초 주기 업데이트 | Timer 동작, 값 갱신 | Unit Test |
| 4 | 카테고리별 계산 | 합계 == 전체 사용량 | Unit Test |
| 5 | 퍼센트 계산 정확성 | (used/total) * 100 | Unit Test |
| 6 | GB 단위 변환 | 소수점 2자리 반올림 | Unit Test |
| 7 | 80% 경고 상태 | isMemoryWarning = true | Unit Test |
| 8 | 75% 이하 정상 복귀 | isMemoryWarning = false | Unit Test |

### Unit Test 코드
```swift
func testDashboardLoadsWithin3Seconds() async {
    let viewModel = DashboardViewModel()
    let start = CFAbsoluteTimeGetCurrent()
    
    await viewModel.loadInitialData()
    
    let elapsed = CFAbsoluteTimeGetCurrent() - start
    XCTAssertLessThan(elapsed, 3.0, "초기 로드가 3초를 초과함")
    XCTAssertGreaterThan(viewModel.diskUsagePercent, 0)
    XCTAssertGreaterThan(viewModel.memoryUsedGB, 0)
}

func testMemoryWarningState() {
    let viewModel = DashboardViewModel()
    
    // 80% 초과 시뮬레이션
    viewModel.updateMemoryState(used: 13.0, total: 16.0) // 81.25%
    XCTAssertTrue(viewModel.isMemoryWarning)
    
    // 75% 이하로 복귀
    viewModel.updateMemoryState(used: 11.0, total: 16.0) // 68.75%
    XCTAssertFalse(viewModel.isMemoryWarning)
}

func testDiskPercentCalculation() {
    let viewModel = DashboardViewModel()
    viewModel.updateDiskState(used: 180_000_000_000, total: 256_000_000_000)
    
    let expected = 70.3 // (180/256) * 100, 소수점 1자리
    XCTAssertEqual(viewModel.diskUsagePercent, expected, accuracy: 0.1)
}
```

---

## Test 6.2: DashboardView UI 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 디스크 게이지 표시 | 원형 게이지 + 퍼센트 라벨 | UI Test |
| 2 | 메모리 게이지 표시 | 원형 게이지 + GB 라벨 | UI Test |
| 3 | 카테고리 리스트 | 5개 카테고리 표시 | UI Test |
| 4 | 경고 색상 | 80% 초과 시 빨강/주황 | Visual Test |
| 5 | Light Mode | 정상 렌더링 | Preview |
| 6 | Dark Mode | 정상 렌더링 | Preview |
| 7 | 데이터 갱신 | 정리 후 1초 이내 업데이트 | Integration Test |

### UI Test 코드
```swift
func testDashboardViewDisplaysGauges() throws {
    let app = XCUIApplication()
    app.launch()
    
    // 대시보드가 기본 화면
    XCTAssertTrue(app.staticTexts["디스크"].exists)
    XCTAssertTrue(app.staticTexts["메모리"].exists)
    
    // 퍼센트 표시 확인 (숫자 + % 패턴)
    let diskPercent = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "\\d+\\.\\d%")).firstMatch
    XCTAssertTrue(diskPercent.exists)
}

func testDashboardCategoryList() throws {
    let app = XCUIApplication()
    app.launch()
    
    let categories = ["앱", "문서", "시스템", "캐시", "기타"]
    for category in categories {
        XCTAssertTrue(app.staticTexts[category].waitForExistence(timeout: 5))
    }
}
```

---

## Test 6.3: UsageGaugeView 컴포넌트 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 0% 표시 | 빈 게이지, "0%" 라벨 | Preview |
| 2 | 50% 표시 | 반원 채움, "50%" 라벨 | Preview |
| 3 | 100% 표시 | 완전 채움, "100%" 라벨 | Preview |
| 4 | 정상 색상 (< 80%) | 파랑/초록 그라데이션 | Preview |
| 5 | 경고 색상 (>= 80%) | 주황/빨강 그라데이션 | Preview |
| 6 | 중앙 퍼센트 텍스트 | 정확한 값 표시 | Unit Test |

---

## 자동화 테스트 스크립트

```bash
#!/bin/bash
# test-task6.sh - Task 6 Dashboard UI 테스트

echo "=== Task 6: Dashboard UI 테스트 ==="
PASS=0
FAIL=0

# ViewModel 파일 확인
if [ -f "MacCleaner/ViewModels/DashboardViewModel.swift" ]; then
    echo "✅ DashboardViewModel.swift 존재"; ((PASS++))
else
    echo "❌ DashboardViewModel.swift 없음"; ((FAIL++))
fi

# View 파일 확인
if [ -f "MacCleaner/Views/DashboardView.swift" ]; then
    echo "✅ DashboardView.swift 존재"; ((PASS++))
else
    echo "❌ DashboardView.swift 없음"; ((FAIL++))
fi

# UsageGaugeView 확인
if [ -f "MacCleaner/Views/Components/UsageGaugeView.swift" ]; then
    echo "✅ UsageGaugeView.swift 존재"; ((PASS++))
else
    echo "❌ UsageGaugeView.swift 없음"; ((FAIL++))
fi

# @Published 프로퍼티 확인
if grep -q "@Published" MacCleaner/ViewModels/DashboardViewModel.swift; then
    echo "✅ @Published 프로퍼티 사용"; ((PASS++))
else
    echo "❌ @Published 프로퍼티 미사용"; ((FAIL++))
fi

# Unit Tests
echo "\n--- Unit Tests ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/DashboardViewModelTests 2>/dev/null; then
    echo "✅ DashboardViewModel Tests 통과"; ((PASS++))
else
    echo "❌ DashboardViewModel Tests 실패"; ((FAIL++))
fi

echo "\n=== 결과: ✅ $PASS 통과 / ❌ $FAIL 실패 ==="
```
