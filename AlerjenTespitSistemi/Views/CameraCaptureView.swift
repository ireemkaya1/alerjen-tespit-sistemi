import AVFoundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct CameraCaptureView: UIViewControllerRepresentable {
    enum Outcome {
        case captured(UIImage)
        case cancelled
        case failed
    }

    let onResult: (Outcome) -> Void

    static let accessService = CameraAccessService(
        hasCamera: {
            #if targetEnvironment(simulator)
            false
            #else
            UIImagePickerController.isCameraDeviceAvailable(.rear)
                || UIImagePickerController.isCameraDeviceAvailable(.front)
            #endif
        },
        sourceIsAvailable: { UIImagePickerController.isSourceTypeAvailable(.camera) },
        authorizationStatus: { AVCaptureDevice.authorizationStatus(for: .video) },
        requestAccess: { await AVCaptureDevice.requestAccess(for: .video) }
    )

    func makeUIViewController(context: Context) -> UIViewController {
        // Availability can change between checking access and presenting the picker.
        guard AVAuthorizationStatus.authorized == AVCaptureDevice.authorizationStatus(for: .video),
              UIImagePickerController.isSourceTypeAvailable(.camera) else {
            return UIHostingController(rootView: ContentUnavailableView {
                Label("Kamera açılamadı", systemImage: "camera.fill")
            } description: {
                Text("Kamera şu anda kullanılamıyor. Galeriden fotoğraf seçebilirsiniz.")
            } actions: {
                Button("Kapat") { onResult(.cancelled) }
            })
        }

        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.mediaTypes = [UTType.image.identifier]
        picker.cameraCaptureMode = .photo
        // Keep the native review/retake screen and return the original, uncropped photo.
        picker.allowsEditing = false
        if !UIImagePickerController.isCameraDeviceAvailable(.rear),
           UIImagePickerController.isCameraDeviceAvailable(.front) {
            picker.cameraDevice = .front
        }
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onResult: onResult)
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onResult: (Outcome) -> Void

        init(onResult: @escaping (Outcome) -> Void) {
            self.onResult = onResult
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onResult(.cancelled)
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            guard let image = info[.originalImage] as? UIImage else {
                onResult(.failed)
                return
            }
            onResult(.captured(image))
        }
    }
}
