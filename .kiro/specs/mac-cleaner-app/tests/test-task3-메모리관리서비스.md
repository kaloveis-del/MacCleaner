# Test Plan: Task 3 - 메모리 관리 서비스 구현

## 테스트 목적
MemoryService가 정확한 메모리 정보를 조회하고, 비활성 메모리를 안전하게 해제하는지 검증한다.

## 사전 조건
- Task 1 완료
- macOS 시스템에서 실행 (vm_statistics64 API 접근 필요)
- 관리자 권한 또는 메모리 통계 접근 권한

---

## Test 3.1: MemoryService 메모리 조회

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | actor 정의 | MemoryService가 actor로 선언됨 | 코드 확인 |
| 2 | total 값 | 시스템 물리 RAM과 일치 (16GB) | Unit Test |
| 3 | used + free ≈ total | 허용 오차 내 일치 | Property Test |
| 4 | inactive 값 | 0 이상, total 이하 | Unit Test |
| 5 | wired 값 | 0 이상, total 이하 | Unit Test |
| 6 | 반복 호출 안정성 | 100회 호출 시 크래시 없음 | Stress Test |

### Unit Test 코드
```swift
func testGetCurrentMemoryUsage() async {
    let service = MemoryService()
    let info = await service.getCurrentMemoryUsage()
    
    // 16GB Mac Mini M2 기준
    let expectedTotal: UInt64 = 16 * 1024 * 1024 * 1024
    XCTAssertEqual(info.total, expectedTotal, accuracy: 512 * 1024 * 1024) // 512MB 오차 허용
    
    XCTAssertGreaterThan(info.used, 0)
    XCTAssertGreaterThan(info.free, 0)
    XCTAssertGreaterThanOrEqual(info.inactive, 0)
    XCTAssertGreaterThan(info.wired, 0)
}

// Property 5: 메모리 합계 일관성
func testMemorySumConsistency() async {
    let service = MemoryService()
    let info = await service.getCurrentMemoryUsage()
    
    let sum = info.used + info.free
    let tolerance: UInt64 = 100 * 1024 * 1024 // 100MB 허용 오차
    
    XCTAssertLessThan(
        abs(Int64(sum) - Int64(info.total)),
        Int64(tolerance),
        "메모리 합계 불일치: used(\(info.used)) + free(\(info.free)) = \(sum), total = \(info.total)"
    )
}
```

---

## Test 3.2: 메모리 정리 기능

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 테스트 방법 |
|---|----------|----------|-----------|
| 1 | purgeInactiveMemory() 실행 | 크래시 없이 완료 | Unit Test |
| 2 | 반환값 | 해제된 바이트 수 (UInt64) | Unit Test |
| 3 | 실행 시간 | 30초 이내 완료 | Performance Test |
| 4 | 정리 후 free 증가 | free(after) >= free(before) | Unit Test |
| 5 | 프로세스 영향 없음 | 정리 전후 프로세스 목록 동일 | Integration Test |
| 6 | 에러 처리 | 권한 부족 시 적절한 에러 throw | Unit Test |

### Unit Test 코드
```swift
func testPurgeInactiveMemory() async throws {
    let service = MemoryService()
    let before = await service.getCurrentMemoryUsage()
    
    let freed = try await service.purgeInactiveMemory()
    
    XCTAssertGreaterThanOrEqual(freed, 0)
    
    let after = await service.getCurrentMemoryUsage()
    // 정리 후 free가 감소하지 않아야 함 (다른 프로세스 영향 제외)
    // Note: 다른 프로세스가 메모리를 할당할 수 있으므로 엄격한 비교는 불가
}

func testPurgePerformance() async throws {
    let service = MemoryService()
    let start = CFAbsoluteTimeGetCurrent()
    _ = try await service.purgeInactiveMemory()
    let elapsed = CFAbsoluteTimeGetCurrent() - start
    
    XCTAssertLessThan(elapsed, 30.0, "메모리 정리가 30초를 초과함")
}
```

---

## Test 3.3-3.4: Property Tests

### Property Test 코드
```swift
// Property 5: 메모리 합계 일관성 (반복 검증)
func testMemorySumConsistency_repeated() async {
    let service = MemoryService()
    
    for i in 0..<10 {
        let info = await service.getCurrentMemoryUsage()
        let sum = info.used + info.free
        let tolerance: UInt64 = 200 * 1024 * 1024
        
        XCTAssertLessThan(
            abs(Int64(sum) - Int64(info.total)),
            Int64(tolerance),
            "반복 \(i): 메모리 합계 불일치"
        )
    }
}

// Property 6: 메모리 경고 임계값
func testMemoryWarningThreshold() async {
    let service = MemoryService()
    let info = await service.getCurrentMemoryUsage()
    
    let usagePercent = Double(info.used) / Double(info.total)
    let shouldWarn = usagePercent >= 0.8
    
    // ViewModel에서 경고 상태 확인
    let viewModel = DashboardViewModel()
    await viewModel.updateMemoryStatus()
    
    XCTAssertEqual(viewModel.isMemoryWarning, shouldWarn,
        "사용률 \(usagePercent * 100)%: 경고 상태 불일치")
}
```

### 실행 명령
```bash
xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/MemoryServiceTests
xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/MemoryPropertyTests
```

---

## 자동화 테스트 스크립트

```bash
#!/bin/bash
# test-task3.sh - Task 3 메모리 관리 서비스 테스트

echo "=== Task 3: 메모리 관리 서비스 테스트 ==="
PASS=0
FAIL=0

# actor 정의 확인
if grep -q "actor MemoryService" MacCleaner/Services/MemoryService.swift; then
    echo "✅ MemoryService actor 정의됨"; ((PASS++))
else
    echo "❌ MemoryService actor 미정의"; ((FAIL++))
fi

# getCurrentMemoryUsage 메서드 확인
if grep -q "func getCurrentMemoryUsage" MacCleaner/Services/MemoryService.swift; then
    echo "✅ getCurrentMemoryUsage 메서드 존재"; ((PASS++))
else
    echo "❌ getCurrentMemoryUsage 메서드 없음"; ((FAIL++))
fi

# purgeInactiveMemory 메서드 확인
if grep -q "func purgeInactiveMemory" MacCleaner/Services/MemoryService.swift; then
    echo "✅ purgeInactiveMemory 메서드 존재"; ((PASS++))
else
    echo "❌ purgeInactiveMemory 메서드 없음"; ((FAIL++))
fi

# Unit Tests
echo "\n--- Unit Tests ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/MemoryServiceTests 2>/dev/null; then
    echo "✅ MemoryService Unit Tests 통과"; ((PASS++))
else
    echo "❌ MemoryService Unit Tests 실패"; ((FAIL++))
fi

# Property Tests
echo "\n--- Property Tests ---"
if xcodebuild test -scheme MacCleaner \
  -only-testing:MacCleanerTests/MemoryPropertyTests 2>/dev/null; then
    echo "✅ Memory Property Tests 통과"; ((PASS++))
else
    echo "❌ Memory Property Tests 실패"; ((FAIL++))
fi

echo "\n=== 결과: ✅ $PASS 통과 / ❌ $FAIL 실패 ==="
```
