import AppKit
import Foundation

@MainActor
final class IconCache: ObservableObject {
    private var icons: [String: NSImage] = [:]

    func icon(for app: AppInfo) -> NSImage {
        if let cached = icons[app.id] {
            return cached
        }

        let image = NSWorkspace.shared.icon(forFile: app.launchPath)
        image.size = NSSize(width: 64, height: 64)
        icons[app.id] = image
        return image
    }
}
