import AppKit
import Foundation
import QuickLookUI

public final class PreviewProvider: NSViewController, QLPreviewingController {
    private let contentController = MinimalTimelinePreviewViewController()

    public override func loadView() {
        addChild(contentController)
        view = contentController.view
        preferredContentSize = NSSize(width: 800, height: 620)
    }

    public func preparePreviewOfFile(
        at url: URL,
        completionHandler handler: @escaping (Error?) -> Void
    ) {
        Task {
            do {
                let loadedFile = try await Task.detached(priority: .userInitiated) {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer {
                        if accessed {
                            url.stopAccessingSecurityScopedResource()
                        }
                    }
                    return try SubtitleEncodingDetector.loadFile(from: url)
                }.value

                await MainActor.run {
                    self.contentController.load(loadedFile: loadedFile, url: url)
                    handler(nil)
                }
            } catch {
                await MainActor.run {
                    handler(error)
                }
            }
        }
    }
}
