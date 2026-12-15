import Photos
import UIKit
import UniformTypeIdentifiers

private enum PhotoLibraryWriteError: LocalizedError {
    case permissionDenied
    case imageEncodingFailed
    case saveFailed

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Allow photo access to save to your library."
        case .imageEncodingFailed:
            return "The selected frame could not be encoded."
        case .saveFailed:
            return "The item could not be saved to Photos."
        }
    }
}

@MainActor
enum PhotoLibraryWriter {
    static func saveVideo(
        _ url: URL,
        completion: @escaping @MainActor @Sendable (Result<Void, Error>) -> Void
    ) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized else {
                Task { @MainActor in
                    completion(.failure(PhotoLibraryWriteError.permissionDenied))
                }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            } completionHandler: { success, error in
                Task { @MainActor in
                    completion(success ? .success(()) : .failure(error ?? PhotoLibraryWriteError.saveFailed))
                }
            }
        }
    }

    /// Saves a PNG resource, preserving the extracted frame without JPEG re-compression.
    static func savePNG(
        _ image: UIImage,
        completion: @escaping @MainActor @Sendable (Result<Void, Error>) -> Void
    ) {
        // Encode before entering Photos callbacks so only Sendable Data crosses callback boundaries.
        guard let data = image.pngData() else {
            completion(.failure(PhotoLibraryWriteError.imageEncodingFailed))
            return
        }

        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized else {
                Task { @MainActor in
                    completion(.failure(PhotoLibraryWriteError.permissionDenied))
                }
                return
            }

            PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                let options = PHAssetResourceCreationOptions()
                options.uniformTypeIdentifier = UTType.png.identifier
                request.addResource(with: .photo, data: data, options: options)
            } completionHandler: { success, error in
                Task { @MainActor in
                    if success {
                        completion(.success(()))
                    } else {
                        completion(.failure(error ?? PhotoLibraryWriteError.saveFailed))
                    }
                }
            }
        }
    }
}
