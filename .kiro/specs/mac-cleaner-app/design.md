# Design Document

## Overview

Mac Cleaner는 SwiftUI 기반 네이티브 macOS 앱으로, MVVM 아키텍처를 사용하여 디스크 및 메모리 관리 기능을 제공한다. Apple Silicon(arm64)에 최적화된 유니버설 바이너리로 빌드되며, macOS의 시스템 API를 활용하여 안전하고 효율적인 정리 작업을 수행한다.

## Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────┐
│                  Presentation Layer               │
│  ┌───────────┐  ┌──────────┐  ┌──────────────┐  │
│  │ Dashboard │  │ DiskView │  │ MemoryView   │  │
│  │   View    │  │          │  │              │  │
│  └───────────┘  └──────────┘  └──────────────┘  │
├─────────────────────────────────────────────────┤
│                  ViewModel Layer                  │
│  ┌───────────┐  ┌──────────┐  ┌──────────────┐  │
│  │ Dashboard │  │  Disk    │  │   Memory     │  │
│  │ ViewModel │  │ViewModel │  │  ViewModel   │  │
│  └───────────┘  └──────────┘  └──────────────┘  │
├─────────────────────────────────────────────────┤
│                  Service Layer                    │
│  ┌───────────┐  ┌──────────┐  ┌──────────────┐  │
│  │   Disk    │  │  Memory  │  │   Process    │  │
│  │  Scanner  │  │  Manager │  │   Monitor    │  │
│  └───────────┘  └──────────┘  └──────────────┘  │
├─────────────────────────────────────────────────┤
│                  System Layer                     │
│  ┌───────────┐  ┌──────────┐  ┌──────────────┐  │
│  │FileManager│  │  mach_*  │  │   NSTask /   │  │
│  │   API     │  │  APIs    │  │   Process    │  │
│  └───────────┘  └──────────┘  └──────────────┘  │
└─────────────────────────────────────────────────┘
```

### Technology Stack

- **Language**: Swift 5.9+
- **UI Framework**: SwiftUI
- **Architecture**: MVVM (Model-View-ViewModel)
- **Minimum Target**: macOS 13.0 (Ventura)
- **Build System**: Xcode / Swift Package Manager
- **Concurrency**: Swift Concurrency (async/await, actors)

### Project Structure

```
MacCleaner/
├── MacCleanerApp.swift          # App entry point
├── Models/
│   ├── DiskUsage.swift          # Disk usage data models
│   ├── MemoryUsage.swift        # Memory usage data models
│   ├── JunkFile.swift           # Junk file model
│   └── ScanResult.swift         # Scan result model
├── ViewModels/
│   ├── DashboardViewModel.swift # Dashboard state management
│   ├── DiskViewModel.swift      # Disk scan/clean logic
│   └── MemoryViewModel.swift    # Memory monitor/clean logic
├── Views/
│   ├── ContentView.swift        # Main window with sidebar
│   ├── DashboardView.swift      # Overview dashboard
│   ├── DiskScanView.swift       # Disk scan interface
│   ├── DiskCleanView.swift      # File selection & deletion
│   ├── LargeFilesView.swift     # Large file finder
│   ├── MemoryView.swift         # Memory monitor & cleanup
│   └── Components/
│       ├── UsageGaugeView.swift  # Circular gauge component
│       ├── CategoryRowView.swift # File category row
│       └── ProgressOverlay.swift # Operation progress
├── Services/
│   ├── DiskScannerService.swift # File system scanning
│   ├── MemoryService.swift      # Memory management
│   ├── ProcessMonitor.swift     # Process safety checks
│   └── TrashService.swift       # Safe file deletion
├── Utilities/
│   ├── FileSize+Extensions.swift # Size formatting
│   ├── ResourceMonitor.swift    # Self-resource monitoring
│   └── Permissions.swift        # Permission handling
└── Resources/
    └── Assets.xcassets          # App icons, colors
```

## Component Design

### 1. DiskScannerService

디스크를 스캔하여 불필요한 파일을 카테고리별로 탐지한다.

```swift
actor DiskScannerService {
    enum FileCategory: String, CaseIterable {
        case systemCache    // ~/Library/Caches/
        case appCache       // App-specific caches
        case logs           // ~/Library/Logs/
        case tempFiles      // /tmp/, /var/folders/
        case browserCache   // Browser cache directories
        case downloads      // Old downloads
    }
    
    func scanForJunkFiles() async throws -> ScanResult
    func scanForLargeFiles(threshold: Int64) async throws -> [JunkFile]
    func isFileInUse(_ path: URL) -> Bool
}
```

**스캔 대상 경로:**
- `~/Library/Caches/` - 시스템 및 앱 캐시
- `~/Library/Logs/` - 로그 파일
- `/tmp/` - 임시 파일
- `/var/folders/` - 시스템 임시 폴더
- `~/Library/Application Support/*/Cache*` - 앱별 캐시
- 브라우저별 캐시 경로 (Safari, Chrome, Firefox)

### 2. MemoryService

시스템 메모리 상태를 모니터링하고 비활성 메모리를 해제한다.

```swift
actor MemoryService {
    struct MemoryInfo {
        let total: UInt64
        let used: UInt64
        let free: UInt64
        let inactive: UInt64
        let wired: UInt64
    }
    
    func getCurrentMemoryUsage() -> MemoryInfo
    func purgeInactiveMemory() async throws -> UInt64  // Returns bytes freed
}
```

**메모리 해제 방식:**
- macOS `purge` 명령과 동일한 `mach_vm_*` API 사용
- `vm_statistics64`를 통한 메모리 상태 조회
- 비활성 페이지만 대상으로 하여 활성 프로세스에 영향 없음

### 3. ProcessMonitor

실행 중인 프로세스를 모니터링하여 안전한 동작을 보장한다.

```swift
class ProcessMonitor {
    func isFileOpenByProcess(_ path: URL) -> Bool
    func getRunningProcesses() -> [ProcessInfo]
    func setLowPriority()  // nice value 조정
    func monitorSelfResourceUsage() -> ResourceUsage
}
```

### 4. TrashService

파일을 안전하게 시스템 휴지통으로 이동한다.

```swift
class TrashService {
    func moveToTrash(_ files: [URL]) async throws -> TrashResult
    func moveToTrash(_ file: URL) throws
}
```

**안전 장치:**
- `FileManager.trashItem(at:resultingItemURL:)` API 사용
- 삭제 전 `ProcessMonitor.isFileOpenByProcess()` 확인
- 권한 오류 시 해당 파일 건너뛰고 계속 진행

## UI Design

### Main Window Layout

```
┌──────────────────────────────────────────────┐
│  Mac Cleaner                          [─][□][×]│
├────────────┬─────────────────────────────────┤
│            │                                  │
│  🏠 대시보드 │   ┌─────────┐  ┌─────────┐     │
│            │   │  Disk   │  │ Memory  │     │
│  💾 디스크   │   │  72%    │  │  85%    │     │
│    정리     │   │ ○○○○○○  │  │ ○○○○○○  │     │
│            │   └─────────┘  └─────────┘     │
│  🔍 대용량   │                                  │
│    파일     │   카테고리별 사용량                  │
│            │   ├── 앱: 45GB                   │
│  🧠 메모리   │   ├── 문서: 30GB                  │
│    관리     │   ├── 시스템: 25GB                 │
│            │   ├── 캐시: 15GB                  │
│            │   └── 기타: 10GB                  │
│            │                                  │
├────────────┴─────────────────────────────────┤
│  마지막 정리: 2024-01-15  |  확보 가능: 8.5GB    │
└──────────────────────────────────────────────┘
```

### Design Principles

- **NavigationSplitView** 사용하여 사이드바 + 디테일 구조
- **Circular Gauge** (SwiftUI Gauge) 로 디스크/메모리 사용률 표시
- **List with sections** 로 파일 카테고리 그룹핑
- **ProgressView** 로 스캔/정리 진행 상태 표시
- 최소 폰트 13pt, SF Pro 시스템 폰트 사용
- Light/Dark mode 자동 지원 (시스템 설정 따름)

## Data Flow

### Disk Scan Flow

```
User taps "Scan" 
  → DiskViewModel.startScan()
    → DiskScannerService.scanForJunkFiles()
      → Iterate FileCategory paths
      → For each file: check isFileInUse()
      → Group results by category
    → Update @Published scanResult
  → View re-renders with results
```

### Memory Cleanup Flow

```
User taps "Clean Memory"
  → MemoryViewModel.cleanMemory()
    → ProcessMonitor.setLowPriority()
    → MemoryService.getCurrentMemoryUsage() [before]
    → MemoryService.purgeInactiveMemory()
    → MemoryService.getCurrentMemoryUsage() [after]
    → Calculate freed = before.inactive - after.inactive
  → Update @Published memoryFreed
  → View shows result
```

### Disk Cleanup Flow

```
User selects files → taps "Clean"
  → DiskViewModel.cleanSelectedFiles()
    → For each file:
      → ProcessMonitor.isFileOpenByProcess(file)
      → If not in use: TrashService.moveToTrash(file)
      → If in use or error: add to skippedFiles
    → Calculate total freed
  → Update @Published cleanResult
  → View shows summary (freed / skipped)
```

## Concurrency Model

- **Swift Actors** 사용하여 data race 방지
- **DiskScannerService**: actor로 구현, 스캔 작업의 thread safety 보장
- **MemoryService**: actor로 구현, 메모리 조회/해제의 순차 실행 보장
- **Task priorities**: `.utility` 또는 `.background` 사용하여 UI 블로킹 방지
- **ResourceMonitor**: 별도 Task로 자체 리소스 사용량 주기적 체크

## Security & Permissions

- **App Sandbox**: 활성화 (Mac App Store 배포 고려)
- **Entitlements**:
  - `com.apple.security.temporary-exception.files.home-relative-path.read-write` (캐시/로그 접근)
  - 또는 Full Disk Access 권한 요청 (사용자 승인 필요)
- **권한 부족 시**: 접근 불가 경로를 사용자에게 안내하고 시스템 설정으로 유도

## Correctness Properties

### Property 1: 디스크 카테고리 합계 일관성 (Invariant)
- **Requirement**: 1.2, 2.2
- **Property**: 모든 카테고리의 파일 크기 합계는 스캔된 전체 Junk Files 크기와 동일해야 한다
- **Test**: `sum(category.totalSize for each category) == scanResult.totalSize`

### Property 2: 파일 카테고리 분류 완전성 (Invariant)
- **Requirement**: 2.3
- **Property**: 스캔된 모든 파일은 정확히 하나의 카테고리에 속해야 한다
- **Test**: For any scanned file, it belongs to exactly one FileCategory

### Property 3: 선택 합계 정확성 (Invariant)
- **Requirement**: 3.1
- **Property**: 표시되는 삭제 예정 크기는 선택된 파일들의 크기 합과 동일해야 한다
- **Test**: `displayedTotalSize == sum(file.size for file in selectedFiles)`

### Property 4: Select-All 동작 (Idempotence)
- **Requirement**: 3.5
- **Property**: Select-all 후 모든 항목이 선택 상태이며, 다시 select-all 해도 동일한 상태
- **Test**: `selectAll(); assert(allSelected); selectAll(); assert(allSelected)`

### Property 5: 메모리 합계 일관성 (Invariant)
- **Requirement**: 4.1
- **Property**: used + free + inactive 합계는 전체 RAM 용량과 근사해야 한다 (wired 포함)
- **Test**: `abs(info.used + info.free - info.total) < tolerance`

### Property 6: 메모리 경고 임계값 (Metamorphic)
- **Requirement**: 4.3
- **Property**: 메모리 사용률이 80% 이상이면 경고 표시, 미만이면 정상 표시
- **Test**: For any memoryUsage, `(usage >= 0.8) == warningDisplayed`

### Property 7: 프로세스 안전성 (Invariant)
- **Requirement**: 5.3
- **Property**: 메모리 정리 전후로 실행 중인 프로세스 목록이 동일해야 한다
- **Test**: `processesBefore == processesAfter` (cleanup 전후 비교)

### Property 8: 대용량 파일 임계값 필터링 (Metamorphic)
- **Requirement**: 9.1
- **Property**: 반환된 모든 파일의 크기는 설정된 임계값 이상이어야 한다
- **Test**: `for all file in results: file.size >= threshold`

### Property 9: 대용량 파일 정렬 (Invariant)
- **Requirement**: 9.2
- **Property**: 결과 목록은 파일 크기 내림차순으로 정렬되어야 한다
- **Test**: `for i in 0..<results.count-1: results[i].size >= results[i+1].size`

### Property 10: 시스템 파일 제외 (Invariant)
- **Requirement**: 9.4
- **Property**: 대용량 파일 결과에 시스템 경로(/System, /usr, /bin)의 파일이 포함되지 않아야 한다
- **Test**: `for all file in results: !isSystemPath(file.path)`

### Property 11: 사용 중 파일 제외 (Invariant)
- **Requirement**: 6.5
- **Property**: 삭제 대상으로 확정된 파일 중 다른 프로세스가 사용 중인 파일은 없어야 한다
- **Test**: `for all file in deletionTargets: !isFileOpenByProcess(file)`

## Performance Targets

| Metric | Target | Measurement |
|--------|--------|-------------|
| App launch to Dashboard | < 2 seconds | Time from process start to first frame |
| Disk scan (256GB) | < 30 seconds | Full junk file scan |
| Memory cleanup | < 5 seconds | Purge inactive memory |
| Idle CPU usage | < 1% | When no operation active |
| Idle memory usage | < 50MB | When no operation active |
| Active memory usage | < 200MB | During scan/cleanup |
| Active CPU usage | < 10% | During cleanup operations |

