# Mac Cleaner

macOS 네이티브 디스크 및 메모리 관리 유틸리티. Mac Mini M2 (16GB RAM, 256GB 디스크) 환경에 최적화되어 있습니다.

## 주요 기능

- **디스크 사용량 시각화** — 원형 게이지로 디스크/메모리 사용률 한눈에 확인
- **불필요한 파일 탐지** — 시스템 캐시, 앱 캐시, 로그, 임시 파일, 브라우저 캐시 자동 스캔
- **대용량 파일 검색** — 설정 가능한 임계값(1MB~10GB)으로 큰 파일 탐색, Finder에서 바로 열기
- **메모리 정리** — 비활성 메모리 해제 (root 권한 불필요)
- **안전한 동작** — 사용 중인 파일 건너뛰기, 낮은 프로세스 우선순위, 리소스 모니터링

## 시스템 요구사항

- macOS 13.0 (Ventura) 이상
- Apple Silicon (M1/M2) 또는 Intel Mac
- Swift 5.9+

## 빌드 및 실행

```bash
# 빌드
swift build -c release

# 테스트
swift test

# .app 번들 생성 및 실행
./build-app.sh
```

## 설치

```bash
# .app 번들 생성
./build-app.sh

# Applications 폴더에 복사
cp -R "Mac Cleaner.app" /Applications/

# 보안 경고 해제 (서명되지 않은 앱)
xattr -cr /Applications/Mac\ Cleaner.app
```

설치 후 Spotlight(`Cmd + Space`)에서 "Mac Cleaner"로 검색하여 실행할 수 있습니다.

## 권한 설정 (선택)

디스크 스캔 기능을 완전히 사용하려면:

1. 시스템 설정 → 개인정보 보호 및 보안 → Full Disk Access
2. `+` 버튼 → `/Applications/Mac Cleaner.app` 추가

## 프로젝트 구조

```
MacCleaner/
├── Models/          # 데이터 모델 (DiskUsage, MemoryUsage, JunkFile 등)
├── Services/        # 비즈니스 로직 (DiskScanner, MemoryService, TrashService 등)
├── ViewModels/      # UI 상태 관리 (Dashboard, Disk, Memory ViewModel)
├── Views/           # SwiftUI 뷰 (Dashboard, DiskScan, LargeFiles, Memory)
│   └── Components/  # 재사용 컴포넌트 (UsageGaugeView, ProgressOverlay)
└── Utilities/       # 유틸리티
MacCleanerTests/     # 단위 테스트 및 Property Tests (51개)
```

## 아키텍처

- **Swift Concurrency** — actor 기반 서비스로 data race 방지
- **SwiftUI** — 네이티브 macOS UI, Light/Dark mode 자동 지원
- **MVVM** — ViewModel이 비즈니스 로직 담당, View는 표시만
- **Property-Based Testing** — 랜덤 입력으로 불변 조건 검증 (11개 property)

## 테스트

```bash
# 전체 테스트 (51개)
swift test

# 특정 테스트만 실행
swift test --filter "DiskScannerPropertyTests"
swift test --filter "MemoryServicePropertyTests"
swift test --filter "TrashServicePropertyTests"
swift test --filter "DiskViewModelPropertyTests"
```

## 라이선스

MIT
