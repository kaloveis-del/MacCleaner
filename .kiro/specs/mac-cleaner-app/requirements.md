# Requirements Document

## Introduction

Mac Cleaner는 Mac Mini M2 (16GB RAM, 256GB 디스크) 환경에서 부족한 디스크 공간과 메모리를 효율적으로 관리하기 위한 네이티브 macOS 앱이다. 불필요한 파일을 탐지하고 정리하여 디스크 공간을 확보하고, 사용하지 않는 메모리를 안전하게 해제하며, 실행 중인 다른 앱에 영향을 주지 않는 것을 핵심 목표로 한다. 깔끔하고 가독성 좋은 UI를 통해 사용자가 시스템 상태를 한눈에 파악할 수 있도록 한다.

## Glossary

- **Cleaner_App**: 디스크 및 메모리 관리를 수행하는 네이티브 macOS 애플리케이션
- **Disk_Scanner**: 디스크를 스캔하여 불필요한 파일을 탐지하는 모듈
- **Memory_Manager**: 시스템 메모리 상태를 모니터링하고 미사용 메모리를 해제하는 모듈
- **Dashboard**: 디스크 및 메모리 사용 현황을 시각적으로 표시하는 메인 화면
- **Junk_Files**: 시스템 캐시, 로그, 임시 파일 등 삭제해도 안전한 불필요한 파일
- **Inactive_Memory**: 현재 활성 프로세스에서 사용하지 않는 메모리 영역
- **Safe_Mode_Operation**: 다른 실행 중인 앱에 영향을 주지 않도록 보장하는 동작 방식
- **Apple_Silicon**: Apple M 시리즈 칩 기반 아키텍처 (M2 포함)

## Requirements

### Requirement 1: 디스크 사용량 시각화

**User Story:** 사용자로서, 현재 디스크 사용 현황을 한눈에 파악하고 싶다. 그래야 어떤 항목이 공간을 많이 차지하는지 알 수 있다.

#### Acceptance Criteria

1. WHEN the Cleaner_App launches, THE Dashboard SHALL display the current disk usage as a percentage (rounded to one decimal place) and in GB (rounded to two decimal places) within 3 seconds
2. WHEN the Cleaner_App launches, THE Dashboard SHALL display a categorized breakdown of disk usage by file type (applications, documents, system, cache, other) with each category showing its size in the most appropriate human-readable unit
3. WHEN disk usage data changes after a cleaning operation, THE Dashboard SHALL update the displayed values within 1 second
4. IF the Cleaner_App fails to retrieve disk usage data at launch, THEN THE Dashboard SHALL display an error message indicating the failure reason and provide a retry option

### Requirement 2: 불필요한 파일 탐지

**User Story:** 사용자로서, 디스크에서 삭제해도 안전한 불필요한 파일을 자동으로 찾고 싶다. 그래야 수동으로 파일을 하나씩 찾지 않아도 된다.

#### Acceptance Criteria

1. WHEN the user initiates a disk scan, THE Disk_Scanner SHALL identify Junk_Files including system caches, application caches, log files older than 7 days, temporary files, and browser caches, completing the scan within 120 seconds for a 256GB disk
2. WHEN the scan completes, THE Disk_Scanner SHALL display each identified file category with its total size in the most appropriate human-readable unit (KB for sizes under 1MB, MB for sizes under 1GB, GB for sizes 1GB and above)
3. WHEN the scan completes, THE Disk_Scanner SHALL present a list of identified files grouped by category with individual file sizes, displaying up to 500 files per category
4. IF the Disk_Scanner encounters a file that is currently in use by another process or a directory that cannot be accessed due to insufficient permissions, THEN THE Disk_Scanner SHALL skip that file or directory, continue scanning remaining items, and include the count of skipped items in the scan summary
5. WHILE a disk scan is in progress, THE Disk_Scanner SHALL display a progress indicator showing the current scan status and the number of Junk_Files identified so far

### Requirement 3: 디스크 정리 실행

**User Story:** 사용자로서, 탐지된 불필요한 파일을 선택적으로 또는 일괄적으로 삭제하여 디스크 공간을 확보하고 싶다.

#### Acceptance Criteria

1. WHEN the user selects files for deletion, THE Cleaner_App SHALL display the total size to be freed in the most readable unit (KB, MB, or GB) before executing the deletion
2. WHEN the user initiates deletion, THE Cleaner_App SHALL present a confirmation prompt indicating the number of files and total size to be removed before proceeding
3. WHEN the user confirms deletion, THE Cleaner_App SHALL move selected Junk_Files to the system Trash
4. WHEN a deletion operation completes, THE Cleaner_App SHALL display the total amount of disk space freed and the number of files successfully removed
5. IF a file cannot be deleted due to permission restrictions, THEN THE Cleaner_App SHALL report the specific file and reason to the user without interrupting the overall operation
6. IF a selected file no longer exists at the time of deletion, THEN THE Cleaner_App SHALL skip that file, continue the operation, and include it in a summary of skipped files shown upon completion
7. THE Cleaner_App SHALL provide a select-all and deselect-all option for each file category
8. THE Cleaner_App SHALL allow the user to select or deselect individual files within each category

### Requirement 4: 메모리 사용량 모니터링

**User Story:** 사용자로서, 현재 메모리 사용 상태를 실시간으로 확인하고 싶다. 그래야 메모리 부족 상황을 인지할 수 있다.

#### Acceptance Criteria

1. WHEN the Cleaner_App launches, THE Dashboard SHALL display current memory usage including used, free, and Inactive_Memory amounts in GB (rounded to two decimal places) within 3 seconds
2. WHILE the Cleaner_App is running, THE Memory_Manager SHALL update the Dashboard memory usage display every 5 seconds
3. WHEN memory usage exceeds 80% of total physical RAM, THE Dashboard SHALL visually indicate the high memory usage state by changing the memory indicator to a warning color distinct from the normal state color
4. WHEN memory usage drops below 75% of total physical RAM after previously exceeding 80%, THE Dashboard SHALL return the memory indicator to the normal state color

### Requirement 5: 메모리 정리

**User Story:** 사용자로서, 사용하지 않는 메모리를 해제하여 시스템 성능을 개선하고 싶다. 단, 실행 중인 앱에는 영향이 없어야 한다.

#### Acceptance Criteria

1. WHEN the user initiates memory cleanup, THE Memory_Manager SHALL release Inactive_Memory that is not allocated to any active process and complete the operation within 30 seconds
2. WHEN memory cleanup completes, THE Memory_Manager SHALL display the amount of memory freed in MB
3. WHILE performing memory cleanup, THE Memory_Manager SHALL maintain Safe_Mode_Operation by not terminating or suspending any running process
4. WHILE performing memory cleanup, THE Memory_Manager SHALL keep CPU usage of the Cleaner_App below 10% of total CPU capacity
5. IF memory cleanup cannot free any additional memory, THEN THE Memory_Manager SHALL inform the user that no reclaimable memory is available
6. IF memory cleanup fails due to a system error or insufficient permissions, THEN THE Memory_Manager SHALL stop the cleanup operation, display an error message indicating the cause of failure, and preserve the current memory state without data loss

### Requirement 6: 안전한 동작 보장

**User Story:** 사용자로서, 이 앱을 실행해도 다른 앱이 영향을 받지 않기를 원한다. 그래야 안심하고 정리 작업을 수행할 수 있다.

#### Acceptance Criteria

1. WHILE performing any cleaning operation, THE Cleaner_App SHALL operate with a process priority lower than normal user applications (nice value of 10 or higher)
2. THE Cleaner_App SHALL limit its own memory usage to no more than 200MB during any operation, as measured by resident set size (RSS)
3. IF the Cleaner_App detects that available system memory drops below 500MB or system CPU usage exceeds 90% during a cleaning operation, THEN THE Cleaner_App SHALL pause the operation and notify the user with an option to resume or cancel
4. THE Cleaner_App SHALL request only the minimum required system permissions (Full Disk Access for file scanning, memory statistics access) and operate within macOS sandbox guidelines where applicable
5. WHILE performing disk cleanup, THE Cleaner_App SHALL verify that each target file is not currently open by another process before attempting deletion

### Requirement 7: 가독성 좋은 UI 디자인

**User Story:** 사용자로서, 깔끔하고 직관적인 인터페이스를 통해 시스템 상태와 정리 옵션을 쉽게 이해하고 싶다.

#### Acceptance Criteria

1. THE Dashboard SHALL use the macOS native design language (SwiftUI) with support for both Light and Dark mode, automatically following the system appearance setting
2. THE Dashboard SHALL display disk and memory status using visual indicators (progress bars or circular gauges) with numeric labels showing both percentage and absolute value (GB for disk, MB for memory)
3. THE Cleaner_App SHALL use a minimum font size of 13pt for all body text and a minimum interactive element size of 24x24pt to ensure readability and usability
4. THE Cleaner_App SHALL provide a single-window interface with a sidebar navigation for switching between disk and memory management views
5. WHILE a cleaning operation is in progress, THE Cleaner_App SHALL display a progress indicator with estimated remaining time, updating at least every 2 seconds
6. WHEN a cleaning operation completes or fails, THE Cleaner_App SHALL update the progress indicator to show the final status (success with summary or failure with error indication) within 1 second

### Requirement 8: Apple Silicon 최적화

**User Story:** 사용자로서, M2 칩에 최적화된 네이티브 앱을 사용하여 최상의 성능과 에너지 효율을 얻고 싶다.

#### Acceptance Criteria

1. THE Cleaner_App SHALL be compiled as a universal binary with native Apple_Silicon support (arm64 architecture) and SHALL execute natively without Rosetta 2 translation on Apple_Silicon hardware
2. WHEN the user launches the Cleaner_App from a cold start (application not previously running) under normal system load (CPU usage below 50%), THE Cleaner_App SHALL display the Dashboard within 2 seconds on Apple_Silicon hardware
3. WHILE idle (no active scan or cleanup), THE Cleaner_App SHALL consume less than 1% CPU and less than 50MB of memory as measured over a 30-second sampling period
4. WHILE performing any scan or cleanup operation, THE Cleaner_App SHALL not trigger the system's high energy usage notification (AppNap-eligible when in background)

### Requirement 9: 대용량 파일 탐지

**User Story:** 사용자로서, 디스크에서 큰 용량을 차지하는 파일을 쉽게 찾고 싶다. 그래야 256GB 디스크를 효율적으로 관리할 수 있다.

#### Acceptance Criteria

1. WHEN the user initiates a large file scan, THE Disk_Scanner SHALL scan all user-accessible directories and identify files larger than a user-configurable threshold (default: 100MB, configurable range: 1MB to 10GB)
2. WHEN the large file scan completes, THE Disk_Scanner SHALL display up to 1000 results sorted by file size in descending order with file name, path, size, and last accessed date
3. WHEN the user selects the open-folder action on an identified large file, THE Disk_Scanner SHALL open the containing folder of that file in Finder and highlight the file
4. WHILE performing a large file scan, THE Disk_Scanner SHALL exclude files located in /System, /Library/Apple, and directories owned by root, as well as application bundles (.app) that are currently running
5. IF the user sets the size threshold to a value outside the range of 1MB to 10GB, THEN THE Disk_Scanner SHALL reject the input and display an error message indicating the valid range
