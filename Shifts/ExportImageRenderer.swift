import SwiftUI
import UIKit

@MainActor
enum ExportImageRenderer {
    static func render(
        periodData: PeriodData,
        options: ExportOptions,
        colorScheme: ColorScheme
    ) -> UIImage? {
        let view = ExportImageCard(data: periodData, options: options, colorScheme: colorScheme)
            .environment(\.colorScheme, colorScheme)

        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        renderer.isOpaque = true
        renderer.proposedSize = ProposedViewSize(width: 360, height: nil)
        return renderer.uiImage
    }

    static func writePNG(_ image: UIImage) -> URL? {
        guard let data = image.pngData() else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Смены-\(formatter.string(from: Date())).png")
        do {
            try data.write(to: url)
            return url
        } catch {
            return nil
        }
    }
}
