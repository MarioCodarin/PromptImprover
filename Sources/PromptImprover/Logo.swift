import SwiftUI
import PromptCore
import AppKit

/// The app mark: a prompt chevron and a block cursor, flat.
/// Used in-app and rendered to the .icns at build time (`--render-icon`).
struct LogoMark: View {
    var size: CGFloat = 64

    var body: some View {
        let tile = RoundedRectangle(cornerRadius: size * 0.235, style: .continuous)
        ZStack {
            tile.fill(Color.barSurface)
            tile.strokeBorder(Color.white.opacity(0.10), lineWidth: max(1, size * 0.012))

            Chevron()
                .stroke(Color.paper, style: StrokeStyle(lineWidth: size * 0.085, lineCap: .round, lineJoin: .round))
                .frame(width: size * 0.20, height: size * 0.32)
                .offset(x: -size * 0.13)

            RoundedRectangle(cornerRadius: size * 0.02)
                .fill(Color.spark)
                .frame(width: size * 0.17, height: size * 0.40)
                .offset(x: size * 0.16)
        }
        .frame(width: size, height: size)
    }
}

private struct Chevron: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        return p
    }
}

enum IconRenderer {
    /// macOS icon grid: 824pt artwork centered in a 1024 canvas, with a soft drop shadow.
    @MainActor
    static func render(iconset dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let art = ZStack {
            LogoMark(size: 824).shadow(color: .black.opacity(0.35), radius: 18, y: 10)
        }
        .frame(width: 1024, height: 1024)

        let specs: [(String, CGFloat)] = [
            ("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64),
            ("128x128", 128), ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512),
            ("512x512", 512), ("512x512@2x", 1024),
        ]
        for (name, px) in specs {
            let r = ImageRenderer(content: art)
            r.scale = px / 1024
            guard let cg = r.cgImage else { continue }
            let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])
            try? png?.write(to: URL(fileURLWithPath: "\(dir)/icon_\(name).png"))
        }
    }
}
