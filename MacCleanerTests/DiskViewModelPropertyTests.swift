import XCTest
@testable import MacCleaner

/// DiskViewModel의 selectAll/deselectAll 동작을 property-based 방식으로 검증한다.
/// 랜덤 파일 조합으로 20회 반복하여 선택 로직의 정확성을 보장한다.
@MainActor
final class DiskViewModelPropertyTests: XCTestCase {

    private var viewModel: DiskViewModel!

    override func setUp() async throws {
        try await super.setUp()
        viewModel = DiskViewModel()
    }

    override func tearDown() async throws {
        viewModel = nil
        try await super.tearDown()
    }

    // MARK: - Helper Methods

    /// 랜덤 JunkFile을 생성한다.
    private func randomJunkFile(category: FileCategory) -> JunkFile {
        JunkFile(
            id: UUID(),
            path: "/tmp/test_\(UUID().uuidString).dat",
            size: Int64.random(in: 100...10_000_000),
            category: category,
            lastAccessed: Date().addingTimeInterval(-Double.random(in: 0...86400 * 30))
        )
    }

    /// 랜덤 ScanResult를 생성한다.
    /// 각 카테고리에 0~10개의 랜덤 파일을 포함한다.
    private func randomScanResult() -> ScanResult {
        let categories = FileCategory.allCases.map { category in
            let fileCount = Int.random(in: 0...10)
            let files = (0..<fileCount).map { _ in randomJunkFile(category: category) }
            return CategoryResult(category: category, files: files)
        }
        return ScanResult(categories: categories, skippedCount: Int.random(in: 0...5))
    }

    /// 특정 카테고리의 파일 ID 집합을 반환한다.
    private func fileIds(for category: FileCategory, in result: ScanResult) -> Set<UUID> {
        guard let categoryResult = result.categories.first(where: { $0.category == category }) else {
            return []
        }
        return Set(categoryResult.files.map { $0.id })
    }

    // MARK: - Property Tests

    /// selectAll 후 해당 카테고리의 모든 파일이 selectedFiles에 포함되는지 검증한다.
    func testSelectAllIncludesAllFilesInCategory() async throws {
        for iteration in 0..<20 {
            let result = randomScanResult()
            viewModel.scanResult = result
            viewModel.selectedFiles = []

            // 랜덤 카테고리 선택
            let category = FileCategory.allCases.randomElement()!

            viewModel.selectAll(for: category)

            let expectedIds = fileIds(for: category, in: result)

            // Property: selectAll 후 해당 카테고리의 모든 파일 ID가 selectedFiles에 포함
            for id in expectedIds {
                XCTAssertTrue(
                    viewModel.selectedFiles.contains(id),
                    "Iteration \(iteration): selectAll(\(category.displayName)) 후 파일 ID \(id)가 selectedFiles에 포함되어야 합니다"
                )
            }
        }
    }

    /// deselectAll 후 해당 카테고리의 모든 파일이 selectedFiles에서 제거되는지 검증한다.
    func testDeselectAllRemovesAllFilesInCategory() async throws {
        for iteration in 0..<20 {
            let result = randomScanResult()
            viewModel.scanResult = result

            // 먼저 모든 파일을 선택
            let allIds = Set(result.categories.flatMap { $0.files.map { $0.id } })
            viewModel.selectedFiles = allIds

            // 랜덤 카테고리 해제
            let category = FileCategory.allCases.randomElement()!

            viewModel.deselectAll(for: category)

            let categoryIds = fileIds(for: category, in: result)

            // Property: deselectAll 후 해당 카테고리의 모든 파일 ID가 selectedFiles에서 제거
            for id in categoryIds {
                XCTAssertFalse(
                    viewModel.selectedFiles.contains(id),
                    "Iteration \(iteration): deselectAll(\(category.displayName)) 후 파일 ID \(id)가 selectedFiles에 없어야 합니다"
                )
            }
        }
    }

    /// selectAll/deselectAll이 다른 카테고리의 선택 상태에 영향을 주지 않는지 검증한다.
    func testSelectAllDoesNotAffectOtherCategories() async throws {
        for iteration in 0..<20 {
            let result = randomScanResult()
            viewModel.scanResult = result

            // 랜덤으로 일부 파일을 미리 선택
            let allFiles = result.categories.flatMap { $0.files }
            let preSelectedIds = Set(allFiles.filter { _ in Bool.random() }.map { $0.id })
            viewModel.selectedFiles = preSelectedIds

            // 랜덤 카테고리 선택
            let targetCategory = FileCategory.allCases.randomElement()!

            // 다른 카테고리의 선택 상태 기록
            let otherCategoryStates: [FileCategory: Set<UUID>] = Dictionary(
                uniqueKeysWithValues: FileCategory.allCases
                    .filter { $0 != targetCategory }
                    .map { category in
                        let ids = fileIds(for: category, in: result)
                        let selectedInCategory = viewModel.selectedFiles.intersection(ids)
                        return (category, selectedInCategory)
                    }
            )

            // selectAll 실행
            viewModel.selectAll(for: targetCategory)

            // Property: 다른 카테고리의 선택 상태가 변경되지 않음
            for (category, previouslySelected) in otherCategoryStates {
                let currentIds = fileIds(for: category, in: result)
                let currentSelected = viewModel.selectedFiles.intersection(currentIds)
                XCTAssertEqual(
                    currentSelected,
                    previouslySelected,
                    "Iteration \(iteration): selectAll(\(targetCategory.displayName)) 후 \(category.displayName) 카테고리의 선택 상태가 변경되면 안 됩니다"
                )
            }

            // deselectAll도 동일하게 검증
            let statesBeforeDeselect: [FileCategory: Set<UUID>] = Dictionary(
                uniqueKeysWithValues: FileCategory.allCases
                    .filter { $0 != targetCategory }
                    .map { category in
                        let ids = fileIds(for: category, in: result)
                        let selectedInCategory = viewModel.selectedFiles.intersection(ids)
                        return (category, selectedInCategory)
                    }
            )

            viewModel.deselectAll(for: targetCategory)

            for (category, previouslySelected) in statesBeforeDeselect {
                let currentIds = fileIds(for: category, in: result)
                let currentSelected = viewModel.selectedFiles.intersection(currentIds)
                XCTAssertEqual(
                    currentSelected,
                    previouslySelected,
                    "Iteration \(iteration): deselectAll(\(targetCategory.displayName)) 후 \(category.displayName) 카테고리의 선택 상태가 변경되면 안 됩니다"
                )
            }
        }
    }

    /// 빈 카테고리에 대한 selectAll/deselectAll이 안전하게 동작하는지 검증한다.
    func testSelectAllDeselectAllSafeOnEmptyCategory() async throws {
        for iteration in 0..<20 {
            // 빈 카테고리가 포함된 ScanResult 생성
            let categories = FileCategory.allCases.map { category -> CategoryResult in
                // 50% 확률로 빈 카테고리
                if Bool.random() {
                    return CategoryResult(category: category, files: [])
                } else {
                    let fileCount = Int.random(in: 1...5)
                    let files = (0..<fileCount).map { _ in randomJunkFile(category: category) }
                    return CategoryResult(category: category, files: files)
                }
            }
            let result = ScanResult(categories: categories, skippedCount: 0)
            viewModel.scanResult = result

            // 랜덤으로 일부 파일 선택
            let allFiles = result.categories.flatMap { $0.files }
            let preSelectedIds = Set(allFiles.filter { _ in Bool.random() }.map { $0.id })
            viewModel.selectedFiles = preSelectedIds

            let previousCount = viewModel.selectedFiles.count

            // 빈 카테고리 찾기
            let emptyCategories = result.categories.filter { $0.files.isEmpty }.map { $0.category }

            for emptyCategory in emptyCategories {
                // Property: 빈 카테고리에 selectAll/deselectAll 해도 크래시 없이 상태 유지
                viewModel.selectAll(for: emptyCategory)
                XCTAssertEqual(
                    viewModel.selectedFiles.count,
                    previousCount,
                    "Iteration \(iteration): 빈 카테고리 selectAll 후 선택 수가 변경되면 안 됩니다"
                )

                viewModel.deselectAll(for: emptyCategory)
                XCTAssertEqual(
                    viewModel.selectedFiles.count,
                    previousCount,
                    "Iteration \(iteration): 빈 카테고리 deselectAll 후 선택 수가 변경되면 안 됩니다"
                )
            }
        }
    }

    /// selectedTotalSize가 선택된 파일 크기 합과 정확히 일치하는지 검증한다.
    func testSelectedTotalSizeMatchesSum() async throws {
        for iteration in 0..<20 {
            let result = randomScanResult()
            viewModel.scanResult = result

            // 랜덤으로 파일 선택
            let allFiles = result.categories.flatMap { $0.files }
            let selectedFiles = allFiles.filter { _ in Bool.random() }
            viewModel.selectedFiles = Set(selectedFiles.map { $0.id })

            // 기대 크기 계산
            let expectedSize = selectedFiles.reduce(Int64(0)) { $0 + $1.size }

            // Property: selectedTotalSize == 선택된 파일 크기 합
            XCTAssertEqual(
                viewModel.selectedTotalSize,
                expectedSize,
                "Iteration \(iteration): selectedTotalSize(\(viewModel.selectedTotalSize))가 예상 합계(\(expectedSize))와 일치해야 합니다"
            )
        }
    }

    /// allSelected가 카테고리 전체 선택 상태를 정확히 반영하는지 검증한다.
    func testAllSelectedReflectsFullCategorySelection() async throws {
        for iteration in 0..<20 {
            let result = randomScanResult()
            viewModel.scanResult = result
            viewModel.selectedFiles = []

            let category = FileCategory.allCases.randomElement()!
            let categoryIds = fileIds(for: category, in: result)

            // 빈 카테고리는 allSelected가 false
            if categoryIds.isEmpty {
                XCTAssertFalse(
                    viewModel.allSelected(for: category),
                    "Iteration \(iteration): 빈 카테고리의 allSelected는 false여야 합니다"
                )
                continue
            }

            // 일부만 선택 시 allSelected는 false
            if categoryIds.count > 1 {
                let partialIds = Set(categoryIds.prefix(categoryIds.count - 1))
                viewModel.selectedFiles = partialIds
                XCTAssertFalse(
                    viewModel.allSelected(for: category),
                    "Iteration \(iteration): 일부만 선택 시 allSelected는 false여야 합니다"
                )
            }

            // 전체 선택 시 allSelected는 true
            viewModel.selectedFiles = categoryIds
            XCTAssertTrue(
                viewModel.allSelected(for: category),
                "Iteration \(iteration): 전체 선택 시 allSelected는 true여야 합니다"
            )
        }
    }

    /// toggleFileSelection이 선택 상태를 정확히 토글하는지 검증한다.
    func testToggleFileSelection() async throws {
        for iteration in 0..<20 {
            let result = randomScanResult()
            viewModel.scanResult = result
            viewModel.selectedFiles = []

            let allFiles = result.categories.flatMap { $0.files }
            guard let file = allFiles.randomElement() else { continue }

            // 선택되지 않은 상태에서 토글 → 선택됨
            XCTAssertFalse(viewModel.isSelected(file))
            viewModel.toggleFileSelection(file)
            XCTAssertTrue(
                viewModel.isSelected(file),
                "Iteration \(iteration): 토글 후 파일이 선택되어야 합니다"
            )

            // 선택된 상태에서 토글 → 선택 해제됨
            viewModel.toggleFileSelection(file)
            XCTAssertFalse(
                viewModel.isSelected(file),
                "Iteration \(iteration): 두 번째 토글 후 파일이 선택 해제되어야 합니다"
            )
        }
    }

    /// scanResult가 nil일 때 selectAll/deselectAll이 안전하게 동작하는지 검증한다.
    func testSelectAllDeselectAllSafeWithNilScanResult() async throws {
        viewModel.scanResult = nil
        viewModel.selectedFiles = []

        // Property: scanResult가 nil이어도 크래시 없이 동작
        for category in FileCategory.allCases {
            viewModel.selectAll(for: category)
            viewModel.deselectAll(for: category)
        }

        XCTAssertTrue(viewModel.selectedFiles.isEmpty, "scanResult가 nil일 때 selectedFiles는 비어야 합니다")
    }
}
