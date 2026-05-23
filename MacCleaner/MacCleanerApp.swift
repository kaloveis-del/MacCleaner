import SwiftUI

/// Mac Cleaner - 디스크 및 메모리 관리를 위한 네이티브 macOS 앱
/// macOS 13.0+ (Ventura) 타겟, Universal Binary (arm64 + x86_64)
@main
struct MacCleanerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 800, minHeight: 600)
        }
        .windowStyle(.titleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1000, height: 700)
        .commands {
            // "New" 메뉴 항목 제거 (파일 생성 기능 불필요)
            CommandGroup(replacing: .newItem) {}
            // Undo/Redo 메뉴 제거 (편집 기능 불필요)
            CommandGroup(replacing: .undoRedo) {}
            // About 메뉴 커스터마이징
            CommandGroup(replacing: .appInfo) {
                Button("Mac Cleaner에 관하여") {
                    NSApplication.shared.orderFrontStandardAboutPanel(
                        options: [
                            .applicationName: "Mac Cleaner",
                            .applicationVersion: "1.0.0",
                            .version: "1",
                            .credits: NSAttributedString(
                                string: "macOS 디스크 및 메모리 관리 유틸리티\n불필요한 파일 정리, 대용량 파일 탐색, 메모리 최적화를 제공합니다.",
                                attributes: [
                                    .font: NSFont.systemFont(ofSize: 11),
                                    .foregroundColor: NSColor.secondaryLabelColor
                                ]
                            )
                        ]
                    )
                }
            }
        }
    }
}
