import AVFoundation

@main
struct CameraAccessServiceTests {
    @MainActor
    static func main() async {
        await check(.notDetermined, hasCamera: false, expected: .unavailable, prompts: 0)
        await check(.notDetermined, sourceAvailable: false, expected: .unavailable, prompts: 0)
        await check(.authorized, expected: .ready, prompts: 0)
        await check(.authorized, sourceAvailable: false, expected: .unavailable, prompts: 0)
        await check(.denied, sourceAvailable: false, expected: .denied, prompts: 0)
        await check(.restricted, sourceAvailable: false, expected: .restricted, prompts: 0)
        await check(.notDetermined, response: .authorized, expected: .ready, prompts: 1)
        await check(.notDetermined, response: .denied, expected: .denied, prompts: 1)
        await check(.notDetermined, response: .restricted, expected: .restricted, prompts: 1)
        await check(.notDetermined, response: .authorized, disappearsAfterPrompt: true,
                    expected: .unavailable, prompts: 1)
        print("PASS: 10 camera availability and permission cases")
    }

    @MainActor
    private static func check(
        _ initialStatus: AVAuthorizationStatus,
        hasCamera: Bool = true,
        sourceAvailable: Bool = true,
        response: AVAuthorizationStatus = .denied,
        disappearsAfterPrompt: Bool = false,
        expected: CameraAccessService.Outcome,
        prompts: Int
    ) async {
        var status = initialStatus
        var available = sourceAvailable
        var requestCount = 0
        let service = CameraAccessService(
            hasCamera: { hasCamera },
            sourceIsAvailable: { available },
            authorizationStatus: { status },
            requestAccess: {
                requestCount += 1
                status = response
                if disappearsAfterPrompt { available = false }
                return response == .authorized
            }
        )
        let outcome = await service.prepare()
        precondition(outcome == expected && requestCount == prompts,
                     "Camera scenario returned \(outcome), expected \(expected); prompts: \(requestCount)")
    }
}
