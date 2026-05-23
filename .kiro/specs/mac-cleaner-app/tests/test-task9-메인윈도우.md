# Test Plan: Task 9 - 메인 윈도우 및 네비게이션 구현

## 테스트 목적
ContentView의 NavigationSplitView 레이아웃, 사이드바 네비게이션, Light/Dark mode 지원이 올바르게 동작하는지 검증한다.

## 사전 조건
- Task 1, 6, 7, 8 완료
- 모든 하위 View 구현 완료

---

## Test 9.1: ContentView 네비게이션 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | NavigationSplitView | 사이드바 + 디테일 구조 | UI Test |
| 2 | 사이드바 항목 - 대시보드 | 아이콘 + "대시보드" 라벨 | UI Test |
| 3 | 사이드바 항목 - 디스크 정리 | 아이콘 + "디스크 정리" 라벨 | UI Test |
| 4 | 사이드바 항목 - 대용량 파일 | 아이콘 + "대용량 파일" 라벨 | UI Test |
| 5 | 사이드바 항목 - 메모리 관리 | 아이콘 + "메모리 관리" 라벨 | UI Test |
| 6 | 네비게이션 전환 | 탭 시 올바른 View 표시 | UI Test |
| 7 | SF Symbols 아이콘 | 각 항목에 적절한 아이콘 | Visual Test |
| 8 | Light Mode 렌더링 | 정상 표시 | Visual Test |
| 9 | Dark Mode 렌더링 | 정상 표시 | Visual Test |
| 10 | 기본 선택 | 앱 실행 시 대시보드 선택됨 | UI Test |

### UI Test 코드
```swift
func testSidebarNavigation() throws {
    let app = XCUIApplication()
    app.launch()
    
    // 사이드바 항목 존재 확인
    let sidebarItems = ["대시보드", "디스크 정리", "대용량 파일", "메모리 관리"]
    for item in sidebarItems {
        XCTAssertTrue(app.buttons[item].exists || app.staticTexts[item].exists,
            "\(item) 사이드바 항목 없음")
    }
}

func testNavigationSwitching() throws {
    let app = XCUIApplication()
    app.launch()
    
    // 디스크 정리로 전환
    app.buttons["디스크 정리"].tap()
    XCTAssertTrue(app.buttons["스캔 시작"].waitForExistence(timeout: 2))
    
    // 메모리 관리로 전환
    app.buttons["메모리 관리"].tap()
    XCTAssertTrue(app.buttons["메모리 정리"].waitForExistence(timeout: 2))
    
    // 대시보드로 복귀
    app.buttons["대시보드"].tap()
    // 게이지가 표시되어야 함
}

func testDefaultSelection() throws {
    let app = XCUIApplication()
    app.launch()
    
    // 앱 실행 시 대시보드가 기본 선택
    // 대시보드 특유의 UI 요소 확인 (게이지 등)
    let gauge = app.otherElements["diskGauge"]
    XCTAssertTrue(gauge.waitForExistence(timeout: 3))
}
```

---

## Test 9.2: 앱 설정 및 마무리 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | 앱 아이콘 | Assets에 AppIcon 설정됨 | 파일 확인 |
| 2 | 윈도우 최소 크기 | 800x600 이상 | UI Test |
| 3 | 윈도우 리사이즈 | 최소 크기 이하로 줄어들지 않음 | UI Test |
| 4 | 메뉴바 | 불필요한 메뉴 제거됨 | UI Test |
| 5 | About 화면 | 앱 이름, 버전 표시 | UI Test |
| 6 | 시스템 외관 따름 | Light/Dark 자동 전환 | System Test |

### UI Test 코드
```swift
func testWindowMinimumSize() throws {
    let app = XCUIApplication()
    app.launch()
    
    let window = app.windows.firstMatch
    let frame = window.frame
    
    XCTAssertGreaterThanOrEqual(frame.width, 800)
    XCTAssertGreaterThanOrEqual(frame.height, 600)
}

func testAboutWindow() throws {
    let app = XCUIApplication()
    app.launch()
    
    // 메뉴에서 About 선택
    app.menuItems["About Mac Cleaner"].click()
    
    let aboutWindow = app.windows["About"]
    XCTAssertTrue(aboutWindow.waitForExistence(timeout: 2))
}
```

---

## 자동화 테스트 스크립트

```bash
#!/bin/bash
# test-task9.sh - Task 9 메인 윈도우 테스트

echo "=== Task 9: 메인 윈도우 및 네비게이션 테스트 ==="
PASS=0
FAIL=0

# ContentView 확인
if [ -f "MacCleaner/Views/ContentView.swift" ]; then
    echo "✅ ContentView.swift 존재"; ((PASS++))
else
    echo "❌ ContentView.swift 없음"; ((FAIL++))
fi

# NavigationSplitView 사용 확인
if grep -q "NavigationSplitView" MacCleaner/Views/ContentView.swift; then
    echo "✅ NavigationSplitView 사용"; ((PASS++))
else
    echo "❌ NavigationSplitView 미사용"; ((FAIL++))
fi

# SF Symbols 사용 확인
if grep -q "systemName\|Image(systemName:" MacCleaner/Views/ContentView.swift; then
    echo "✅ SF Symbols 사용"; ((PASS++))
else
    echo "❌ SF Symbols 미사용"; ((FAIL++))
fi

# 앱 아이콘 확인
if [ -d "MacCleaner/Resources/Assets.xcassets/AppIcon.appiconset" ]; then
    echo "✅ AppIcon 설정됨"; ((PASS++))
else
    echo "❌ AppIcon 미설정"; ((FAIL++))
fi

# 윈도우 크기 설정 확인
if grep -q "800\|minWidth\|minHeight\|600" MacCleaner/Views/ContentView.swift MacCleaner/MacCleanerApp.swift 2>/dev/null; then
    echo "✅ 윈도우 크기 설정 존재"; ((PASS++))
else
    echo "❌ 윈도우 크기 설정 없음"; ((FAIL++))
fi

# UI Tests
echo "\n--- UI Tests ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerUITests/NavigationTests 2>/dev/null; then
    echo "✅ Navigation UI Tests 통과"; ((PASS++))
else
    echo "❌ Navigation UI Tests 실패"; ((FAIL++))
fi

echo "\n=== 결과: ✅ $PASS 통과 / ❌ $FAIL 실패 ==="
```
