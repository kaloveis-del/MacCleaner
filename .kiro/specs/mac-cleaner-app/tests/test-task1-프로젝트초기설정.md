# Test Plan: Task 1 - 프로젝트 초기 설정

## 테스트 목적
Xcode 프로젝트가 올바르게 생성되고, 기본 앱 구조와 공통 모델이 정상적으로 정의되었는지 검증한다.

## 사전 조건
- Xcode 15.0+ 설치됨
- macOS 13.0+ 개발 환경
- Apple Developer 계정 (선택)

---

## Test 1.1: Xcode 프로젝트 생성 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 실행 명령/방법 |
|---|----------|----------|--------------|
| 1 | 프로젝트 빌드 | 에러 없이 빌드 성공 | `xcodebuild -scheme MacCleaner -destination 'platform=macOS'` |
| 2 | 타겟 OS 버전 | macOS 13.0+ | `grep MACOSX_DEPLOYMENT_TARGET project.pbxproj` |
| 3 | Universal Binary | arm64 + x86_64 포함 | `lipo -info build/MacCleaner.app/Contents/MacOS/MacCleaner` |
| 4 | Bundle ID | 올바른 형식 | `defaults read build/MacCleaner.app/Contents/Info.plist CFBundleIdentifier` |
| 5 | App Sandbox | 활성화됨 | Entitlements 파일에 `com.apple.security.app-sandbox = true` 확인 |
| 6 | 폴더 구조 | Models, Views, ViewModels, Services, Utilities 존재 | `find MacCleaner -type d` |

### 실행 방법
```bash
# 빌드 테스트
xcodebuild -project MacCleaner.xcodeproj -scheme MacCleaner -destination 'platform=macOS' build

# 아키텍처 확인
lipo -info "$(find build -name MacCleaner -type f | head -1)"

# 폴더 구조 확인
find MacCleaner -type d | sort
```

---

## Test 1.2: 기본 앱 구조 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 실행 명령/방법 |
|---|----------|----------|--------------|
| 1 | MacCleanerApp.swift 존재 | @main App 구조체 포함 | 파일 내용 확인 |
| 2 | ContentView.swift 존재 | NavigationSplitView 사용 | 파일 내용 확인 |
| 3 | 사이드바 항목 | 대시보드, 디스크 정리, 대용량 파일, 메모리 관리 | UI 실행 확인 |
| 4 | 앱 실행 | 크래시 없이 메인 윈도우 표시 | 앱 실행 후 확인 |

### 실행 방법
```bash
# 파일 존재 확인
ls MacCleaner/MacCleanerApp.swift
ls MacCleaner/Views/ContentView.swift

# @main 어노테이션 확인
grep "@main" MacCleaner/MacCleanerApp.swift

# NavigationSplitView 사용 확인
grep "NavigationSplitView" MacCleaner/Views/ContentView.swift
```

---

## Test 1.3: 공통 모델 정의 검증

### 테스트 항목

| # | 검증 항목 | 예상 결과 | 실행 명령/방법 |
|---|----------|----------|--------------|
| 1 | DiskUsage.swift | 구조체 정의, total/used/free 프로퍼티 | 파일 내용 확인 |
| 2 | MemoryUsage.swift | 구조체 정의, total/used/free/inactive/wired | 파일 내용 확인 |
| 3 | JunkFile.swift | path, size, category, lastAccessed 포함 | 파일 내용 확인 |
| 4 | ScanResult.swift | categories, totalSize, fileCount 포함 | 파일 내용 확인 |
| 5 | FileCategory enum | CaseIterable, 모든 카테고리 정의 | 파일 내용 확인 |
| 6 | 모델 컴파일 | 모든 모델 파일 에러 없이 컴파일 | 빌드 실행 |

### 실행 방법
```bash
# 모델 파일 존재 확인
ls MacCleaner/Models/DiskUsage.swift
ls MacCleaner/Models/MemoryUsage.swift
ls MacCleaner/Models/JunkFile.swift
ls MacCleaner/Models/ScanResult.swift

# FileCategory enum 확인
grep -n "enum FileCategory" MacCleaner/Models/*.swift

# 전체 빌드로 컴파일 검증
xcodebuild -scheme MacCleaner build
```

---

## 자동화 테스트 스크립트

```bash
#!/bin/bash
# test-task1.sh - Task 1 자동 검증 스크립트

echo "=== Task 1: 프로젝트 초기 설정 테스트 ==="
PASS=0
FAIL=0

# Test 1.1
echo "\n--- Test 1.1: 프로젝트 빌드 ---"
if xcodebuild -scheme MacCleaner -destination 'platform=macOS' build 2>/dev/null; then
    echo "✅ 빌드 성공"; ((PASS++))
else
    echo "❌ 빌드 실패"; ((FAIL++))
fi

# 폴더 구조 확인
for dir in Models Views ViewModels Services Utilities; do
    if [ -d "MacCleaner/$dir" ]; then
        echo "✅ $dir 폴더 존재"; ((PASS++))
    else
        echo "❌ $dir 폴더 없음"; ((FAIL++))
    fi
done

# Test 1.2
echo "\n--- Test 1.2: 앱 구조 ---"
for file in MacCleanerApp.swift Views/ContentView.swift; do
    if [ -f "MacCleaner/$file" ]; then
        echo "✅ $file 존재"; ((PASS++))
    else
        echo "❌ $file 없음"; ((FAIL++))
    fi
done

# Test 1.3
echo "\n--- Test 1.3: 모델 파일 ---"
for file in DiskUsage.swift MemoryUsage.swift JunkFile.swift ScanResult.swift; do
    if [ -f "MacCleaner/Models/$file" ]; then
        echo "✅ $file 존재"; ((PASS++))
    else
        echo "❌ $file 없음"; ((FAIL++))
    fi
done

echo "\n=== 결과: ✅ $PASS 통과 / ❌ $FAIL 실패 ==="
```
