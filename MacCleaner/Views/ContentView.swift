import SwiftUI

/// 사이드바 네비게이션 항목을 정의하는 enum
enum NavigationItem: String, CaseIterable, Identifiable {
    case dashboard = "대시보드"
    case diskClean = "디스크 정리"
    case largeFiles = "대용량 파일"
    case memoryManage = "메모리 관리"

    var id: String { rawValue }

    /// SF Symbols 아이콘 이름
    var iconName: String {
        switch self {
        case .dashboard: return "house"
        case .diskClean: return "internaldrive"
        case .largeFiles: return "doc.text.magnifyingglass"
        case .memoryManage: return "memorychip"
        }
    }
}

/// 메인 윈도우 - NavigationSplitView 기반 사이드바 + 디테일 구조
struct ContentView: View {
    @State private var selectedItem: NavigationItem? = .dashboard

    var body: some View {
        NavigationSplitView {
            List(NavigationItem.allCases, selection: $selectedItem) { item in
                Label(item.rawValue, systemImage: item.iconName)
                    .tag(item)
            }
            .navigationTitle("Mac Cleaner")
        } detail: {
            detailView(for: selectedItem)
        }
    }

    /// 선택된 네비게이션 항목에 따른 디테일 뷰 반환
    @ViewBuilder
    private func detailView(for item: NavigationItem?) -> some View {
        switch item {
        case .dashboard:
            DashboardView()
        case .diskClean:
            DiskScanView()
        case .largeFiles:
            LargeFilesView()
        case .memoryManage:
            MemoryView()
        case nil:
            Text("항목을 선택하세요")
                .font(.title2)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    ContentView()
        .frame(width: 800, height: 600)
}
