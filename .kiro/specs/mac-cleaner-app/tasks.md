# Tasks

## Task 1: 프로젝트 초기 설정

- [x] 1.1 Xcode 프로젝트 생성 (macOS App, SwiftUI, Swift)
  - macOS 13.0+ 타겟, Universal Binary (arm64 + x86_64)
  - Bundle ID 설정, App Sandbox 활성화
  - 프로젝트 폴더 구조 생성 (Models, Views, ViewModels, Services, Utilities)
- [x] 1.2 기본 앱 구조 설정
  - MacCleanerApp.swift (App entry point)
  - ContentView.swift (NavigationSplitView 기반 메인 윈도우)
  - 사이드바 네비게이션 항목 (대시보드, 디스크 정리, 대용량 파일, 메모리 관리)
- [x] 1.3 공통 모델 정의
  - DiskUsage.swift (디스크 사용량 모델)
  - MemoryUsage.swift (메모리 사용량 모델)
  - JunkFile.swift (파일 정보 모델: path, size, category, lastAccessed)
  - ScanResult.swift (스캔 결과 모델: categories, totalSize, fileCount)
  - FileCategory enum 정의

## Task 2: 디스크 스캔 서비스 구현

- [x] 2.1 DiskScannerService actor 구현
  - FileCategory별 스캔 경로 정의
  - scanForJunkFiles() 메서드: 카테고리별 파일 탐색
  - 파일 크기 계산 및 카테고리별 그룹핑
  - async/await 기반 비동기 스캔
- [x] 2.2 파일 사용 중 확인 로직 구현
  - isFileInUse(_ path: URL) -> Bool 메서드
  - fcntl 또는 flock 기반 파일 잠금 확인
  - 사용 중인 파일은 스캔 결과에서 제외
- [x] 2.3 대용량 파일 스캔 구현
  - scanForLargeFiles(threshold: Int64) 메서드
  - 사용자 설정 가능한 임계값 (기본 100MB)
  - 시스템 경로 제외 필터 (/System, /usr, /bin, /sbin)
  - 실행 중인 앱 번들 제외
  - 결과를 크기 내림차순 정렬
- [x] 2.4 Write property test: 카테고리 합계 일관성 (Property 1)
  - 생성된 파일 구조에 대해 카테고리별 합계 == 전체 합계 검증
- [x] 2.5 Write property test: 파일 카테고리 분류 완전성 (Property 2)
  - 모든 파일이 정확히 하나의 카테고리에 속하는지 검증
- [x] 2.6 Write property test: 대용량 파일 임계값 필터링 (Property 8)
  - 반환된 모든 파일 크기 >= threshold 검증
- [x] 2.7 Write property test: 대용량 파일 정렬 (Property 9)
  - 결과가 크기 내림차순으로 정렬되어 있는지 검증
- [x] 2.8 Write property test: 시스템 파일 제외 (Property 10)
  - 결과에 시스템 경로 파일이 포함되지 않는지 검증

## Task 3: 메모리 관리 서비스 구현

- [x] 3.1 MemoryService actor 구현
  - getCurrentMemoryUsage() -> MemoryInfo 메서드
  - vm_statistics64 API를 통한 메모리 상태 조회
  - total, used, free, inactive, wired 값 계산
- [x] 3.2 메모리 정리 기능 구현
  - purgeInactiveMemory() async throws -> UInt64 메서드
  - 비활성 메모리 페이지 해제 (mach VM API 활용)
  - 정리 전후 메모리 차이 계산하여 해제량 반환
- [x] 3.3 Write property test: 메모리 합계 일관성 (Property 5)
  - used + free 합계가 total과 근사한지 검증 (허용 오차 내)
- [x] 3.4 Write property test: 메모리 경고 임계값 (Property 6)
  - 80% 이상일 때만 경고 표시되는지 검증

## Task 4: 프로세스 모니터 및 안전 장치 구현

- [x] 4.1 ProcessMonitor 구현
  - getRunningProcesses() -> [ProcessInfo] 메서드
  - isFileOpenByProcess(_ path: URL) -> Bool 메서드 (lsof 기반)
  - setLowPriority() 메서드 (nice value 설정)
- [x] 4.2 ResourceMonitor 구현
  - 자체 프로세스 CPU/메모리 사용량 모니터링
  - 메모리 200MB 초과 시 경고
  - CPU 10% 초과 시 작업 속도 조절
  - 시스템 리소스 임계 상태 감지 및 작업 일시정지
- [x] 4.3 Write property test: 프로세스 안전성 (Property 7)
  - 정리 작업 전후 프로세스 목록 동일 검증
- [x] 4.4 Write property test: 사용 중 파일 제외 (Property 11)
  - 삭제 대상에 사용 중인 파일이 없는지 검증

## Task 5: 파일 삭제 서비스 구현

- [x] 5.1 TrashService 구현
  - moveToTrash(_ files: [URL]) async throws -> TrashResult 메서드
  - FileManager.trashItem(at:resultingItemURL:) API 사용
  - 삭제 전 isFileOpenByProcess() 확인
  - 권한 오류 시 해당 파일 건너뛰고 계속 진행
  - TrashResult: succeeded, failed, skipped 파일 목록 및 해제 용량
- [x] 5.2 Write property test: 선택 합계 정확성 (Property 3)
  - 선택된 파일 크기 합 == 표시되는 삭제 예정 크기 검증

## Task 6: Dashboard UI 구현

- [x] 6.1 DashboardViewModel 구현
  - 디스크 사용량 조회 및 @Published 프로퍼티
  - 메모리 사용량 조회 및 5초 주기 업데이트 Timer
  - 카테고리별 디스크 사용량 계산
- [x] 6.2 DashboardView 구현
  - 디스크/메모리 사용률 원형 게이지 (SwiftUI Gauge)
  - 퍼센트 및 GB/MB 수치 라벨
  - 카테고리별 사용량 리스트
  - 80% 초과 시 경고 색상 표시
- [x] 6.3 UsageGaugeView 컴포넌트 구현
  - 원형 프로그레스 게이지
  - 중앙에 퍼센트 표시
  - 색상 그라데이션 (정상: 파랑/초록, 경고: 주황/빨강)

## Task 7: 디스크 관리 UI 구현

- [x] 7.1 DiskViewModel 구현
  - startScan() 메서드 (DiskScannerService 호출)
  - 파일 선택/해제 상태 관리
  - selectAll/deselectAll per category
  - cleanSelectedFiles() 메서드 (TrashService 호출)
  - 스캔/정리 진행 상태 관리
- [x] 7.2 DiskScanView 구현
  - 스캔 시작 버튼
  - 카테고리별 파일 목록 (List with sections)
  - 각 파일: 체크박스, 이름, 크기 표시
  - 카테고리별 select-all/deselect-all 토글
  - 선택된 파일 총 크기 표시
  - 삭제 확인 및 실행 버튼
- [x] 7.3 LargeFilesView 구현
  - 임계값 설정 UI (Slider 또는 TextField)
  - 스캔 시작 버튼
  - 결과 리스트: 파일명, 경로, 크기, 마지막 접근일
  - Finder에서 열기 버튼 (NSWorkspace.shared.activateFileViewerSelecting)
- [x] 7.4 Write property test: Select-All 동작 (Property 4)
  - selectAll 후 모든 항목 선택 상태, deselectAll 후 모두 해제 검증
- [x] 7.5 ProgressOverlay 컴포넌트 구현
  - 작업 진행률 표시 (ProgressView)
  - 예상 남은 시간 표시
  - 취소 버튼

## Task 8: 메모리 관리 UI 구현

- [x] 8.1 MemoryViewModel 구현
  - 5초 주기 메모리 상태 업데이트
  - cleanMemory() 메서드 (MemoryService 호출)
  - 정리 결과 (해제된 MB) 표시 상태 관리
- [x] 8.2 MemoryView 구현
  - 메모리 사용량 게이지 (used/free/inactive 구분)
  - 실시간 업데이트 표시
  - 메모리 정리 버튼
  - 정리 결과 표시 (해제된 용량)
  - 80% 초과 시 경고 UI

## Task 9: 메인 윈도우 및 네비게이션 구현

- [x] 9.1 ContentView 완성
  - NavigationSplitView 기반 레이아웃
  - 사이드바: 대시보드, 디스크 정리, 대용량 파일, 메모리 관리
  - 아이콘 및 라벨 (SF Symbols 사용)
  - Light/Dark mode 자동 지원
- [x] 9.2 앱 설정 및 마무리
  - 앱 아이콘 설정
  - 윈도우 최소 크기 설정 (800x600)
  - 메뉴바 커스터마이징 (불필요한 메뉴 제거)
  - About 화면

## Task 10: 통합 테스트 및 최적화

- [x] 10.1 성능 최적화
  - 앱 실행 시간 2초 이내 확인
  - Idle 상태 CPU < 1%, 메모리 < 50MB 확인
  - 스캔 중 CPU < 10% 확인
  - Instruments로 프로파일링
- [x] 10.2 권한 및 샌드박스 테스트
  - Full Disk Access 권한 요청 플로우
  - 권한 없을 때 적절한 안내 메시지
  - 권한 부여 후 정상 동작 확인
- [x] 10.3 엣지 케이스 테스트
  - 사용 중인 파일 스캔 시 건너뛰기 확인
  - 권한 없는 파일 삭제 시 에러 처리 확인
  - 시스템 리소스 부족 시 작업 일시정지 확인
  - 해제 가능한 메모리 없을 때 사용자 안내 확인

