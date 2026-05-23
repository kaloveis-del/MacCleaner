import Foundation
import SwiftUI

/// 메모리 관리 화면의 비즈니스 로직을 담당하는 ViewModel
/// 메모리 사용량 조회 및 비활성 메모리 정리 기능을 제공한다.
/// 5초 주기로 메모리 사용량을 자동 갱신한다.
@MainActor
class MemoryViewModel: ObservableObject {
    /// 현재 메모리 사용량 정보
    @Published var memoryUsage: MemoryUsage?
    /// 메모리 정리 진행 중 여부
    @Published var isCleaning: Bool = false
    /// 정리 결과 (해제된 MB, nil이면 결과 없음)
    @Published var cleanResultMB: Double?
    /// 에러 메시지 (nil이면 에러 없음)
    @Published var errorMessage: String?
    /// 데이터 로딩 중 여부
    @Published var isLoading: Bool = true

    private let memoryService = MemoryService()
    private var timer: Timer?

    init() {
        Task {
            await refreshMemory()
            isLoading = false
        }
        startTimer()
    }

    deinit {
        timer?.invalidate()
    }

    /// 메모리 사용량을 갱신한다.
    func refreshMemory() async {
        let usage = await memoryService.getCurrentMemoryUsage()
        memoryUsage = usage
    }

    /// 비활성 메모리를 정리한다.
    /// purgeInactiveMemory()를 호출하고 결과를 MB로 변환하여 저장한다.
    func cleanMemory() {
        guard !isCleaning else { return }
        isCleaning = true
        errorMessage = nil
        cleanResultMB = nil

        Task {
            do {
                let freedBytes = try await memoryService.purgeInactiveMemory()
                let freedMB = Double(freedBytes) / 1_048_576.0
                cleanResultMB = freedMB
                await refreshMemory()
            } catch let error as MemoryServiceError {
                switch error {
                case .noReclaimableMemory:
                    errorMessage = "해제 가능한 메모리가 없습니다"
                case .insufficientPermissions:
                    errorMessage = "권한이 부족합니다"
                case .timeout:
                    errorMessage = "시간 초과"
                case .systemError(let message):
                    errorMessage = "시스템 오류: \(message)"
                }
            } catch {
                errorMessage = "알 수 없는 오류: \(error.localizedDescription)"
            }
            isCleaning = false
        }
    }

    /// 5초 주기로 메모리 사용량을 갱신하는 타이머를 시작한다.
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor in
                await self.refreshMemory()
            }
        }
    }
}
