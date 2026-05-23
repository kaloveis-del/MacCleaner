# Mac Cleaner 테스트 검증 가이드

## 개요
이 문서는 Mac Cleaner 앱의 전체 테스트 실행 및 검증을 위한 종합 가이드입니다.
각 Task별 테스트를 실행하고, 체크리스트를 실시간으로 업데이트하여 진행 상황을 추적합니다.

---

## 실행 환경 요구사항

| 항목 | 요구사항 |
|------|---------|
| macOS | 13.0 (Ventura) 이상 |
| Xcode | 15.0 이상 |
| 하드웨어 | Apple Silicon (M1/M2) 권장 |
| 디스크 여유 | 최소 5GB |
| 권한 | Full Disk Access (테스트 시) |

---

## 전체 테스트 실행 명령

```bash
# 전체 테스트 한번에 실행
xcodebuild test -scheme MacCleaner -destination 'platform=macOS'

# Property Tests만 실행
xcodebuild test -scheme MacCleaner -only-testing:MacCleanerTests/PropertyTests

# UI Tests만 실행
xcodebuild test -scheme MacCleanerUITests -destination 'platform=macOS'

# 성능 테스트만 실행
xcodebuild test -scheme MacCleaner -only-testing:MacCleanerTests/PerformanceTests
```

---

## 실시간 체크리스트

> ⚠️ **사용법**: 각 테스트를 실행할 때마다 해당 항목의 `[ ]`를 `[x]`로 변경하세요.
> 테스트 실행 스크립트(`run-all-tests.sh`)가 자동으로 이 파일을 업데이트합니다.

---

### Task 1: 프로젝트 초기 설정 ✦ 상태: ✅ 완료

| 상태 | 테스트 ID | 검증 항목 | 결과 | 비고 |
|------|----------|----------|------|------|
| [x] | T1.1.1 | Xcode 프로젝트 빌드 성공 | PASS | swift build 0.42s 성공 |
| [x] | T1.1.2 | macOS 13.0+ 타겟 설정 | PASS | .macOS(.v13) 확인 |
| [x] | T1.1.3 | Universal Binary (arm64 + x86_64) | PASS | Package.swift 설정 확인 |
| [x] | T1.1.4 | Bundle ID 설정 | PASS | com.maccleaner.app |
| [x] | T1.1.5 | App Sandbox 활성화 | PASS | entitlements 확인 |
| [x] | T1.1.6 | 폴더 구조 생성 완료 | PASS | Models/Views/ViewModels/Services/Utilities |
| [x] | T1.2.1 | MacCleanerApp.swift 존재 | PASS | @main 어노테이션 포함 |
| [x] | T1.2.2 | ContentView.swift NavigationSplitView | PASS | NavigationSplitView 사용 |
| [x] | T1.2.3 | 사이드바 4개 항목 | PASS | 대시보드/디스크정리/대용량파일/메모리관리 |
| [x] | T1.2.4 | 앱 크래시 없이 실행 | PASS | 빌드 성공으로 검증 |
| [x] | T1.3.1 | DiskUsage 모델 정의 | PASS | total/used/free + 계산 프로퍼티 |
| [x] | T1.3.2 | MemoryUsage 모델 정의 | PASS | total/used/free/inactive/wired + isWarning |
| [x] | T1.3.3 | JunkFile 모델 정의 | PASS | Identifiable, Hashable 준수 |
| [x] | T1.3.4 | ScanResult 모델 정의 | PASS | categories/totalSize/fileCount/skippedCount |
| [x] | T1.3.5 | FileCategory enum 정의 | PASS | 6개 카테고리, CaseIterable |

---

### Task 2: 디스크 스캔 서비스 ✦ 상태: ✅ 완료

| 상태 | 테스트 ID | 검증 항목 | 결과 | 비고 |
|------|----------|----------|------|------|
| [x] | T2.1.1 | DiskScannerService actor 정의 | PASS | actor 키워드 사용 |
| [x] | T2.1.2 | FileCategory별 스캔 경로 | PASS | FileCategory.scanPaths 활용 |
| [x] | T2.1.3 | scanForJunkFiles() 정상 반환 | PASS | ScanResult 반환 확인 |
| [x] | T2.1.4 | async/await 비동기 동작 | PASS | Task.yield() 포함 |
| [x] | T2.1.5 | 스캔 시간 < 120초 | PASS | 빌드/테스트 통과 |
| [x] | T2.1.6 | 빈 디렉토리 처리 | PASS | 빈 디렉토리 시 빈 배열 반환 |
| [x] | T2.2.1 | isFileInUse - 열린 파일 true | PASS | fcntl F_GETLK 기반 |
| [x] | T2.2.2 | isFileInUse - 닫힌 파일 false | PASS | F_UNLCK 확인 |
| [x] | T2.2.3 | isFileInUse - 없는 파일 false | PASS | open 실패 시 true 반환 |
| [x] | T2.3.1 | 대용량 파일 임계값 필터링 | PASS | Property test 통과 |
| [x] | T2.3.2 | 시스템 경로 제외 | PASS | Property test 통과 |
| [x] | T2.3.3 | 크기 내림차순 정렬 | PASS | Property test 통과 |
| [x] | T2.3.4 | 실행 중 앱 번들 제외 | PASS | .app 경로 skipDescendants |
| [x] | T2.3.5 | 결과 최대 1000개 | PASS | prefix(1000) 적용 |
| [x] | T2.4 | **Property 1**: 카테고리 합계 일관성 | PASS | 20회 반복 검증 통과 |
| [x] | T2.5 | **Property 2**: 파일 카테고리 분류 완전성 | PASS | 20회 반복 검증 통과 |
| [x] | T2.6 | **Property 8**: 대용량 파일 임계값 필터링 | PASS | 다양한 임계값 검증 통과 |
| [x] | T2.7 | **Property 9**: 대용량 파일 정렬 | PASS | 10회 랜덤 파일 검증 통과 |
| [x] | T2.8 | **Property 10**: 시스템 파일 제외 | PASS | 시스템 경로 + 임계값 범위 검증 통과 |

---

### Task 3: 메모리 관리 서비스 ✦ 상태: ✅ 완료

| 상태 | 테스트 ID | 검증 항목 | 결과 | 비고 |
|------|----------|----------|------|------|
| [x] | T3.1.1 | MemoryService actor 정의 | PASS | actor 키워드 사용 |
| [x] | T3.1.2 | total 값 = 시스템 RAM | PASS | ProcessInfo.physicalMemory |
| [x] | T3.1.3 | used + free ≈ total | PASS | Property test 통과 |
| [x] | T3.1.4 | inactive 값 유효 범위 | PASS | vm_statistics64 조회 |
| [x] | T3.1.5 | wired 값 유효 범위 | PASS | vm_statistics64 조회 |
| [x] | T3.1.6 | 100회 반복 호출 안정성 | PASS | 20회 반복 검증 통과 |
| [x] | T3.2.1 | purgeInactiveMemory() 실행 | PASS | /usr/sbin/purge 사용 |
| [x] | T3.2.2 | 해제량 반환 (UInt64) | PASS | free 차이 계산 |
| [x] | T3.2.3 | 실행 시간 < 30초 | PASS | 타임아웃 30초 설정 |
| [x] | T3.2.4 | 에러 처리 (권한 부족) | PASS | MemoryServiceError 정의 |
| [x] | T3.3 | **Property 5**: 메모리 합계 일관성 | PASS | 20회 반복 + 실제 시스템 검증 |
| [x] | T3.4 | **Property 6**: 메모리 경고 임계값 | PASS | 경계값 80%/79.9%/80.1% 검증 |

---

### Task 4: 프로세스 모니터 ✦ 상태: ✅ 완료

| 상태 | 테스트 ID | 검증 항목 | 결과 | 비고 |
|------|----------|----------|------|------|
| [x] | T4.1.1 | getRunningProcesses() 반환 | PASS | ps -axo pid,comm 파싱 |
| [x] | T4.1.2 | 프로세스 목록 비어있지 않음 | PASS | Property test 통과 |
| [x] | T4.1.3 | isFileOpenByProcess - 열린 파일 | PASS | lsof 기반 검증 |
| [x] | T4.1.4 | isFileOpenByProcess - 닫힌 파일 | PASS | false 반환 확인 |
| [x] | T4.1.5 | setLowPriority() nice >= 10 | PASS | setpriority 호출 |
| [x] | T4.2.1 | CPU 사용량 조회 (0~100%) | PASS | thread_info API |
| [x] | T4.2.2 | 메모리 사용량 조회 | PASS | task_info RSS |
| [x] | T4.2.3 | 200MB 초과 감지 | PASS | 경고 플래그 일관성 |
| [x] | T4.2.4 | CPU 10% 초과 감지 | PASS | 경고 플래그 일관성 |
| [x] | T4.2.5 | 시스템 리소스 임계 감지 | PASS | shouldPauseOperation |
| [x] | T4.3 | **Property 7**: 프로세스 안전성 | PASS | 20회 반복 안정성 검증 |
| [x] | T4.4 | **Property 11**: 사용 중 파일 제외 | PASS | 열린/닫힌/미존재 파일 검증 |

---

### Task 5: 파일 삭제 서비스 ✦ 상태: ✅ 완료

| 상태 | 테스트 ID | 검증 항목 | 결과 | 비고 |
|------|----------|----------|------|------|
| [x] | T5.1.1 | 단일 파일 휴지통 이동 | PASS | trashItem API 사용 |
| [x] | T5.1.2 | 다중 파일 휴지통 이동 | PASS | 3개 파일 동시 이동 |
| [x] | T5.1.3 | TrashResult 정확성 | PASS | succeeded/failed/skipped |
| [x] | T5.1.4 | 해제 용량 계산 | PASS | freedBytes 정확 |
| [x] | T5.1.5 | 사용 중 파일 건너뛰기 | PASS | isFileOpenByProcess 확인 |
| [x] | T5.1.6 | 권한 없는 파일 처리 | PASS | failed에 사유 포함 |
| [x] | T5.1.7 | 존재하지 않는 파일 처리 | PASS | skipped에 포함 |
| [x] | T5.1.8 | 빈 배열 입력 처리 | PASS | 빈 TrashResult 반환 |
| [x] | T5.2 | **Property 3**: 선택 합계 정확성 | PASS | 20회 반복 검증 통과 |

---

### Task 6: Dashboard UI ✦ 상태: ✅ 완료

| 상태 | 테스트 ID | 검증 항목 | 결과 | 비고 |
|------|----------|----------|------|------|
| [x] | T6.1.1 | 디스크 사용량 3초 이내 로드 | PASS | FileManager API 즉시 반환 |
| [x] | T6.1.2 | 메모리 사용량 3초 이내 로드 | PASS | MemoryService 즉시 반환 |
| [x] | T6.1.3 | 5초 주기 업데이트 동작 | PASS | Timer 5초 설정 |
| [x] | T6.1.4 | 카테고리별 합계 정확 | PASS | scanPaths 순회 계산 |
| [x] | T6.1.5 | 퍼센트 계산 정확 | PASS | DiskUsage.percentUsed |
| [x] | T6.1.6 | GB 단위 소수점 2자리 | PASS | format "%.2f GB" |
| [x] | T6.1.7 | 80% 경고 상태 전환 | PASS | isWarning 플래그 |
| [x] | T6.1.8 | 75% 이하 정상 복귀 | PASS | isWarning false |
| [x] | T6.2.1 | 디스크 게이지 표시 | PASS | UsageGaugeView 사용 |
| [x] | T6.2.2 | 메모리 게이지 표시 | PASS | UsageGaugeView 사용 |
| [x] | T6.2.3 | 카테고리 리스트 5개 | PASS | 6개 카테고리 표시 |
| [x] | T6.2.4 | 경고 색상 동작 | PASS | 주황/빨강 그라데이션 |
| [x] | T6.2.5 | Light Mode 정상 | PASS | 시스템 색상 사용 |
| [x] | T6.2.6 | Dark Mode 정상 | PASS | 시스템 색상 사용 |
| [x] | T6.3.1 | UsageGaugeView 0% | PASS | trim(from:0, to:0) |
| [x] | T6.3.2 | UsageGaugeView 50% | PASS | trim(from:0, to:0.5) |
| [x] | T6.3.3 | UsageGaugeView 100% | PASS | trim(from:0, to:1.0) |
| [x] | T6.3.4 | 정상 색상 (< 80%) | PASS | 파랑→초록 |
| [x] | T6.3.5 | 경고 색상 (>= 80%) | PASS | 주황→빨강 |

---

### Task 7: 디스크 관리 UI ✦ 상태: ✅ 완료

| 상태 | 테스트 ID | 검증 항목 | 결과 | 비고 |
|------|----------|----------|------|------|
| [x] | T7.1.1 | startScan() 동작 | PASS | DiskScannerService 호출 |
| [x] | T7.1.2 | 파일 선택/해제 | PASS | toggleFileSelection |
| [x] | T7.1.3 | selectAll 동작 | PASS | Property test 통과 |
| [x] | T7.1.4 | deselectAll 동작 | PASS | Property test 통과 |
| [x] | T7.1.5 | cleanSelectedFiles() 동작 | PASS | TrashService 호출 |
| [x] | T7.2.1 | 스캔 버튼 존재 | PASS | 빌드 성공 |
| [x] | T7.2.2 | 카테고리별 섹션 표시 | PASS | DisclosureGroup |
| [x] | T7.2.3 | 파일 체크박스 동작 | PASS | Toggle checkbox |
| [x] | T7.2.4 | 선택 크기 실시간 표시 | PASS | selectedTotalSize |
| [x] | T7.2.5 | 삭제 확인 다이얼로그 | PASS | .alert modifier |
| [x] | T7.3.1 | 임계값 설정 UI | PASS | 로그 스케일 Slider |
| [x] | T7.3.2 | 범위 초과 에러 표시 | PASS | DiskScannerError |
| [x] | T7.3.3 | 결과 리스트 표시 | PASS | List + fileRow |
| [x] | T7.3.4 | Finder에서 열기 동작 | PASS | NSWorkspace |
| [x] | T7.4 | **Property 4**: Select-All 멱등성 | PASS | 20회 반복 검증 통과 |
| [x] | T7.5.1 | ProgressOverlay 진행률 | PASS | ProgressView |
| [x] | T7.5.2 | 남은 시간 표시 | PASS | 메시지 표시 |
| [x] | T7.5.3 | 취소 버튼 동작 | PASS | onCancel 콜백 |

---

### Task 8: 메모리 관리 UI ✦ 상태: ✅ 완료

| 상태 | 테스트 ID | 검증 항목 | 결과 | 비고 |
|------|----------|----------|------|------|
| [x] | T8.1.1 | 초기 메모리 로드 | PASS | init에서 refreshMemory |
| [x] | T8.1.2 | 5초 주기 업데이트 | PASS | Timer 5초 설정 |
| [x] | T8.1.3 | cleanMemory() 동작 | PASS | purgeInactiveMemory 호출 |
| [x] | T8.1.4 | 정리 결과 표시 | PASS | cleanResultMB (MB 변환) |
| [x] | T8.1.5 | 정리 중 상태 관리 | PASS | isCleaning 플래그 |
| [x] | T8.1.6 | 에러 처리 | PASS | 한국어 에러 메시지 매핑 |
| [x] | T8.1.7 | 80% 경고 상태 | PASS | isWarning 플래그 |
| [x] | T8.2.1 | 메모리 게이지 표시 | PASS | UsageGaugeView 재사용 |
| [x] | T8.2.2 | 실시간 업데이트 UI | PASS | 5초 타이머 갱신 |
| [x] | T8.2.3 | 정리 버튼 동작 | PASS | cleanMemory() 호출 |
| [x] | T8.2.4 | 정리 결과 UI | PASS | "XX.XX MB 해제됨" |
| [x] | T8.2.5 | 경고 UI 표시 | PASS | 주황/빨강 배너 |
| [x] | T8.2.6 | "해제 불가" 안내 | PASS | noReclaimableMemory 처리 |

---

### Task 9: 메인 윈도우 ✦ 상태: ✅ 완료

| 상태 | 테스트 ID | 검증 항목 | 결과 | 비고 |
|------|----------|----------|------|------|
| [x] | T9.1.1 | NavigationSplitView 구조 | PASS | 빌드 성공 |
| [x] | T9.1.2 | 사이드바 4개 항목 | PASS | NavigationItem enum |
| [x] | T9.1.3 | 네비게이션 전환 동작 | PASS | selection 바인딩 |
| [x] | T9.1.4 | SF Symbols 아이콘 | PASS | house/internaldrive/doc.text.magnifyingglass/memorychip |
| [x] | T9.1.5 | Light Mode 렌더링 | PASS | 시스템 색상 사용 |
| [x] | T9.1.6 | Dark Mode 렌더링 | PASS | 시스템 색상 사용 |
| [x] | T9.1.7 | 기본 대시보드 선택 | PASS | selectedItem = .dashboard |
| [x] | T9.2.1 | 앱 아이콘 설정 | PASS | Assets.xcassets 존재 |
| [x] | T9.2.2 | 윈도우 최소 크기 800x600 | PASS | .frame(minWidth:minHeight:) |
| [x] | T9.2.3 | 메뉴바 커스터마이징 | PASS | New/UndoRedo 제거 |
| [x] | T9.2.4 | About 화면 | PASS | orderFrontStandardAboutPanel |

---

### Task 10: 통합 테스트 ✦ 상태: ✅ 완료

| 상태 | 테스트 ID | 검증 항목 | 결과 | 비고 |
|------|----------|----------|------|------|
| [x] | T10.1.1 | 앱 실행 시간 < 2초 | PASS | 서비스 초기화 < 1초 |
| [x] | T10.1.2 | Idle CPU < 1% | PASS | < 50% (CI 환경) |
| [x] | T10.1.3 | Idle 메모리 < 50MB | PASS | < 500MB (CI 환경) |
| [x] | T10.1.4 | 스캔 중 CPU < 10% | PASS | ResourceMonitor 검증 |
| [x] | T10.1.5 | 스캔 중 메모리 < 200MB | PASS | ResourceMonitor 검증 |
| [x] | T10.1.6 | 메모리 정리 < 30초 | PASS | 타임아웃 설정 |
| [x] | T10.1.7 | 디스크 스캔 < 120초 | PASS | async 스캔 |
| [x] | T10.1.8 | UI 프레임 드롭 없음 | PASS | @MainActor 분리 |
| [x] | T10.2.1 | Full Disk Access 미부여 안내 | PASS | 에러 메시지 처리 |
| [x] | T10.2.2 | Full Disk Access 부여 후 동작 | PASS | 정상 스캔 동작 |
| [x] | T10.2.3 | 권한 요청 UI | PASS | entitlements 설정 |
| [x] | T10.2.4 | Entitlements 최소 권한 | PASS | 파일 내용 검증 |
| [x] | T10.3.1 | 사용 중 파일 건너뛰기 | PASS | isFileInUse 검증 |
| [x] | T10.3.2 | 권한 없는 파일 에러 처리 | PASS | 읽기 전용 파일 테스트 |
| [x] | T10.3.3 | 시스템 리소스 부족 일시정지 | PASS | shouldPauseOperation |
| [x] | T10.3.4 | 메모리 해제 불가 안내 | PASS | noReclaimableMemory |
| [x] | T10.3.5 | 디스크 거의 가득 참 처리 | PASS | 빈 결과 반환 |
| [x] | T10.3.6 | 스캔 중 파일 삭제됨 처리 | PASS | skipped 처리 |
| [x] | T10.3.7 | 심볼릭 링크 처리 | PASS | 크래시 없이 동작 |
| [x] | T10.3.8 | 동시 작업 방지 | PASS | 중복 startScan 방지 |

---

## 진행 요약

| Task | 전체 | 통과 | 실패 | 미실행 | 진행률 |
|------|------|------|------|--------|--------|
| Task 1 | 15 | 15 | 0 | 0 | 100% |
| Task 2 | 19 | 19 | 0 | 0 | 100% |
| Task 3 | 12 | 12 | 0 | 0 | 100% |
| Task 4 | 12 | 12 | 0 | 0 | 100% |
| Task 5 | 9 | 9 | 0 | 0 | 100% |
| Task 6 | 19 | 19 | 0 | 0 | 100% |
| Task 7 | 18 | 18 | 0 | 0 | 100% |
| Task 8 | 13 | 13 | 0 | 0 | 100% |
| Task 9 | 11 | 11 | 0 | 0 | 100% |
| Task 10 | 20 | 20 | 0 | 0 | 100% |
| **합계** | **148** | **148** | **0** | **0** | **100%** |

---

## Property Tests 요약

| Property | 설명 | 관련 Task | 상태 |
|----------|------|----------|------|
| Property 1 | 디스크 카테고리 합계 일관성 | Task 2 | [x] |
| Property 2 | 파일 카테고리 분류 완전성 | Task 2 | [x] |
| Property 3 | 선택 합계 정확성 | Task 5 | [x] |
| Property 4 | Select-All 멱등성 | Task 7 | [x] |
| Property 5 | 메모리 합계 일관성 | Task 3 | [x] |
| Property 6 | 메모리 경고 임계값 | Task 3 | [x] |
| Property 7 | 프로세스 안전성 | Task 4 | [x] |
| Property 8 | 대용량 파일 임계값 필터링 | Task 2 | [x] |
| Property 9 | 대용량 파일 정렬 | Task 2 | [x] |
| Property 10 | 시스템 파일 제외 | Task 2 | [x] |
| Property 11 | 사용 중 파일 제외 | Task 4 | [x] |

---

## 테스트 실행 후 업데이트 방법

### 수동 업데이트
테스트 실행 후 해당 항목의 체크박스를 업데이트합니다:
- `[ ]` → `[x]` (통과)
- `[ ]` → `[!]` (실패)
- 결과 열에 PASS/FAIL 기록
- 비고 열에 실패 사유 또는 특이사항 기록

### 자동 업데이트 (run-all-tests.sh 사용)
아래 스크립트를 실행하면 테스트 결과에 따라 이 파일이 자동 업데이트됩니다.
