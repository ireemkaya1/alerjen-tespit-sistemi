import AVFoundation

@MainActor
struct CameraAccessService {
    enum Outcome: Equatable {
        case ready
        case unavailable
        case denied
        case restricted
    }

    let hasCamera: () -> Bool
    let sourceIsAvailable: () -> Bool
    let authorizationStatus: () -> AVAuthorizationStatus
    let requestAccess: () async -> Bool

    func prepare() async -> Outcome {
        guard hasCamera() else { return .unavailable }

        switch authorizationStatus() {
        case .authorized:
            break
        case .notDetermined:
            guard sourceIsAvailable() else { return .unavailable }
            guard await requestAccess() else {
                return authorizationStatus() == .restricted ? .restricted : .denied
            }
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .unavailable
        }

        return sourceIsAvailable() ? .ready : .unavailable
    }
}
