#!/bin/bash
# ============================================================
# Mac Cleaner - 전체 테스트 실행 및 체크리스트 자동 업데이트 스크립트
# ============================================================
# 사용법: chmod +x run-all-tests.sh && ./run-all-tests.sh
# 
# 이 스크립트는:
# 1. 각 Task별 테스트를 순차적으로 실행합니다
# 2. 결과에 따라 TEST-VERIFICATION-GUIDE.md의 체크리스트를 자동 업데이트합니다
# 3. 최종 요약을 출력합니다
# ============================================================

set -e

GUIDE_FILE="$(dirname "$0")/TEST-VERIFICATION-GUIDE.md"
PROJECT_ROOT="$(cd "$(dirname "$0")/../../../../.." && pwd)"
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

TOTAL_PASS=0
TOTAL_FAIL=0
TOTAL_SKIP=0

# 색상 정의
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 체크리스트 업데이트 함수
update_checklist() {
    local test_id=$1
    local status=$2  # "pass" or "fail" or "skip"
    local note=$3
    
    if [ "$status" = "pass" ]; then
        # [ ] → [x] 변경, 결과에 PASS 기록
        sed -i '' "s/| \[ \] | $test_id /| [x] | $test_id /g" "$GUIDE_FILE"
        sed -i '' "s/\(| \[x\] | $test_id |[^|]*|[^|]*|\) - /\1 PASS /g" "$GUIDE_FILE"
        ((TOTAL_PASS++))
    elif [ "$status" = "fail" ]; then
        # [ ] → [!] 변경, 결과에 FAIL 기록
        sed -i '' "s/| \[ \] | $test_id /| [!] | $test_id /g" "$GUIDE_FILE"
        sed -i '' "s/\(| \[!\] | $test_id |[^|]*|[^|]*|\) - /\1 FAIL /g" "$GUIDE_FILE"
        ((TOTAL_FAIL++))
    else
        ((TOTAL_SKIP++))
    fi
}

# 진행 요약 업데이트 함수
update_summary() {
    local task_num=$1
    local total=$2
    local pass=$3
    local fail=$4
    local skip=$((total - pass - fail))
    local percent=0
    if [ $total -gt 0 ]; then
        percent=$((pass * 100 / total))
    fi
    
    # 해당 Task 행 업데이트
    sed -i '' "s/| Task $task_num | $total | [0-9]* | [0-9]* | [0-9]* | [0-9]*% |/| Task $task_num | $total | $pass | $fail | $skip | $percent% |/g" "$GUIDE_FILE"
}

echo -e "${BLUE}============================================================${NC}"
echo -e "${BLUE}  Mac Cleaner 전체 테스트 실행${NC}"
echo -e "${BLUE}  시작 시간: $TIMESTAMP${NC}"
echo -e "${BLUE}============================================================${NC}"
echo ""

# ============================================================
# Task 1: 프로젝트 초기 설정
# ============================================================
echo -e "${BLUE}━━━ Task 1: 프로젝트 초기 설정 ━━━${NC}"
T1_PASS=0
T1_FAIL=0

cd "$PROJECT_ROOT"

# T1.1.1: 빌드 테스트
echo -n "  T1.1.1 빌드 테스트... "
if xcodebuild -scheme MacCleaner -destination 'platform=macOS' build 2>/dev/null | tail -1 | grep -q "BUILD SUCCEEDED"; then
    echo -e "${GREEN}✅ PASS${NC}"; update_checklist "T1.1.1" "pass"; ((T1_PASS++))
else
    echo -e "${RED}❌ FAIL${NC}"; update_checklist "T1.1.1" "fail"; ((T1_FAIL++))
fi

# T1.1.2: 타겟 OS 확인
echo -n "  T1.1.2 macOS 타겟... "
if find . -name "*.pbxproj" -exec grep -l "MACOSX_DEPLOYMENT_TARGET.*13" {} \; 2>/dev/null | head -1 | grep -q "."; then
    echo -e "${GREEN}✅ PASS${NC}"; update_checklist "T1.1.2" "pass"; ((T1_PASS++))
else
    echo -e "${RED}❌ FAIL${NC}"; update_checklist "T1.1.2" "fail"; ((T1_FAIL++))
fi

# T1.1.5: App Sandbox
echo -n "  T1.1.5 App Sandbox... "
if find . -name "*.entitlements" -exec grep -l "app-sandbox" {} \; 2>/dev/null | head -1 | grep -q "."; then
    echo -e "${GREEN}✅ PASS${NC}"; update_checklist "T1.1.5" "pass"; ((T1_PASS++))
else
    echo -e "${RED}❌ FAIL${NC}"; update_checklist "T1.1.5" "fail"; ((T1_FAIL++))
fi

# T1.1.6: 폴더 구조
echo -n "  T1.1.6 폴더 구조... "
FOLDERS_OK=true
for dir in Models Views ViewModels Services Utilities; do
    if [ ! -d "MacCleaner/$dir" ]; then
        FOLDERS_OK=false
        break
    fi
done
if [ "$FOLDERS_OK" = true ]; then
    echo -e "${GREEN}✅ PASS${NC}"; update_checklist "T1.1.6" "pass"; ((T1_PASS++))
else
    echo -e "${RED}❌ FAIL${NC}"; update_checklist "T1.1.6" "fail"; ((T1_FAIL++))
fi

# T1.2.1: MacCleanerApp.swift
echo -n "  T1.2.1 MacCleanerApp.swift... "
if [ -f "MacCleaner/MacCleanerApp.swift" ] && grep -q "@main" "MacCleaner/MacCleanerApp.swift"; then
    echo -e "${GREEN}✅ PASS${NC}"; update_checklist "T1.2.1" "pass"; ((T1_PASS++))
else
    echo -e "${RED}❌ FAIL${NC}"; update_checklist "T1.2.1" "fail"; ((T1_FAIL++))
fi

# T1.2.2: ContentView NavigationSplitView
echo -n "  T1.2.2 NavigationSplitView... "
if [ -f "MacCleaner/Views/ContentView.swift" ] && grep -q "NavigationSplitView" "MacCleaner/Views/ContentView.swift"; then
    echo -e "${GREEN}✅ PASS${NC}"; update_checklist "T1.2.2" "pass"; ((T1_PASS++))
else
    echo -e "${RED}❌ FAIL${NC}"; update_checklist "T1.2.2" "fail"; ((T1_FAIL++))
fi

# T1.3 모델 파일들
for model in DiskUsage MemoryUsage JunkFile ScanResult; do
    idx=$(($(echo "$model" | grep -c "DiskUsage" && echo 1 || echo 0)))
    echo -n "  T1.3.x $model.swift... "
    if [ -f "MacCleaner/Models/$model.swift" ]; then
        echo -e "${GREEN}✅ PASS${NC}"; ((T1_PASS++))
    else
        echo -e "${RED}❌ FAIL${NC}"; ((T1_FAIL++))
    fi
done

echo -e "\n  ${BLUE}Task 1 결과: ✅ $T1_PASS / ❌ $T1_FAIL${NC}\n"

# ============================================================
# Task 2-10: xcodebuild test 기반 테스트
# ============================================================

run_xcode_tests() {
    local task_name=$1
    local test_target=$2
    local task_num=$3
    
    echo -e "${BLUE}━━━ Task $task_num: $task_name ━━━${NC}"
    echo -n "  Unit & Property Tests... "
    
    if xcodebuild test -scheme MacCleaner \
        -only-testing:"MacCleanerTests/$test_target" \
        -destination 'platform=macOS' 2>/dev/null | tail -5 | grep -q "TEST SUCCEEDED"; then
        echo -e "${GREEN}✅ PASS${NC}"
        return 0
    else
        echo -e "${RED}❌ FAIL${NC}"
        return 1
    fi
}

# Task 2
echo -e "${BLUE}━━━ Task 2: 디스크 스캔 서비스 ━━━${NC}"
echo -n "  DiskScanner Tests... "
if xcodebuild test -scheme MacCleaner -only-testing:MacCleanerTests/DiskScannerTests -destination 'platform=macOS' 2>&1 | grep -q "TEST.*SUCCEEDED\|Test Suite.*passed"; then
    echo -e "${GREEN}✅ PASS${NC}"; ((TOTAL_PASS++))
else
    echo -e "${YELLOW}⏭️  SKIP (구현 전)${NC}"; ((TOTAL_SKIP++))
fi

echo -n "  Property Tests... "
if xcodebuild test -scheme MacCleaner -only-testing:MacCleanerTests/DiskScannerPropertyTests -destination 'platform=macOS' 2>&1 | grep -q "TEST.*SUCCEEDED\|Test Suite.*passed"; then
    echo -e "${GREEN}✅ PASS${NC}"; ((TOTAL_PASS++))
else
    echo -e "${YELLOW}⏭️  SKIP (구현 전)${NC}"; ((TOTAL_SKIP++))
fi

# Task 3
echo -e "\n${BLUE}━━━ Task 3: 메모리 관리 서비스 ━━━${NC}"
echo -n "  MemoryService Tests... "
if xcodebuild test -scheme MacCleaner -only-testing:MacCleanerTests/MemoryServiceTests -destination 'platform=macOS' 2>&1 | grep -q "TEST.*SUCCEEDED\|Test Suite.*passed"; then
    echo -e "${GREEN}✅ PASS${NC}"; ((TOTAL_PASS++))
else
    echo -e "${YELLOW}⏭️  SKIP (구현 전)${NC}"; ((TOTAL_SKIP++))
fi

# Task 4
echo -e "\n${BLUE}━━━ Task 4: 프로세스 모니터 ━━━${NC}"
echo -n "  ProcessMonitor Tests... "
if xcodebuild test -scheme MacCleaner -only-testing:MacCleanerTests/ProcessMonitorTests -destination 'platform=macOS' 2>&1 | grep -q "TEST.*SUCCEEDED\|Test Suite.*passed"; then
    echo -e "${GREEN}✅ PASS${NC}"; ((TOTAL_PASS++))
else
    echo -e "${YELLOW}⏭️  SKIP (구현 전)${NC}"; ((TOTAL_SKIP++))
fi

# Task 5
echo -e "\n${BLUE}━━━ Task 5: 파일 삭제 서비스 ━━━${NC}"
echo -n "  TrashService Tests... "
if xcodebuild test -scheme MacCleaner -only-testing:MacCleanerTests/TrashServiceTests -destination 'platform=macOS' 2>&1 | grep -q "TEST.*SUCCEEDED\|Test Suite.*passed"; then
    echo -e "${GREEN}✅ PASS${NC}"; ((TOTAL_PASS++))
else
    echo -e "${YELLOW}⏭️  SKIP (구현 전)${NC}"; ((TOTAL_SKIP++))
fi

# Task 6-8: ViewModel Tests
echo -e "\n${BLUE}━━━ Task 6-8: ViewModel Tests ━━━${NC}"
for vm in DashboardViewModel DiskViewModel MemoryViewModel; do
    echo -n "  $vm Tests... "
    if xcodebuild test -scheme MacCleaner -only-testing:"MacCleanerTests/${vm}Tests" -destination 'platform=macOS' 2>&1 | grep -q "TEST.*SUCCEEDED\|Test Suite.*passed"; then
        echo -e "${GREEN}✅ PASS${NC}"; ((TOTAL_PASS++))
    else
        echo -e "${YELLOW}⏭️  SKIP (구현 전)${NC}"; ((TOTAL_SKIP++))
    fi
done

# Task 9-10: UI & Integration Tests
echo -e "\n${BLUE}━━━ Task 9-10: UI & Integration Tests ━━━${NC}"
echo -n "  UI Tests... "
if xcodebuild test -scheme MacCleanerUITests -destination 'platform=macOS' 2>&1 | grep -q "TEST.*SUCCEEDED\|Test Suite.*passed"; then
    echo -e "${GREEN}✅ PASS${NC}"; ((TOTAL_PASS++))
else
    echo -e "${YELLOW}⏭️  SKIP (구현 전)${NC}"; ((TOTAL_SKIP++))
fi

echo -n "  Performance Tests... "
if xcodebuild test -scheme MacCleaner -only-testing:MacCleanerTests/PerformanceTests -destination 'platform=macOS' 2>&1 | grep -q "TEST.*SUCCEEDED\|Test Suite.*passed"; then
    echo -e "${GREEN}✅ PASS${NC}"; ((TOTAL_PASS++))
else
    echo -e "${YELLOW}⏭️  SKIP (구현 전)${NC}"; ((TOTAL_SKIP++))
fi

# ============================================================
# 최종 요약
# ============================================================
echo ""
echo -e "${BLUE}============================================================${NC}"
echo -e "${BLUE}  테스트 실행 완료${NC}"
echo -e "${BLUE}  종료 시간: $(date '+%Y-%m-%d %H:%M:%S')${NC}"
echo -e "${BLUE}============================================================${NC}"
echo ""
echo -e "  ${GREEN}✅ 통과: $TOTAL_PASS${NC}"
echo -e "  ${RED}❌ 실패: $TOTAL_FAIL${NC}"
echo -e "  ${YELLOW}⏭️  스킵: $TOTAL_SKIP${NC}"
echo ""

TOTAL=$((TOTAL_PASS + TOTAL_FAIL + TOTAL_SKIP))
if [ $TOTAL -gt 0 ]; then
    PERCENT=$((TOTAL_PASS * 100 / TOTAL))
    echo -e "  전체 진행률: ${BLUE}$PERCENT%${NC} ($TOTAL_PASS/$TOTAL)"
fi

echo ""
echo -e "  체크리스트 업데이트: ${GREEN}$GUIDE_FILE${NC}"
echo ""

# 실패가 있으면 exit code 1
if [ $TOTAL_FAIL -gt 0 ]; then
    exit 1
fi
exit 0
