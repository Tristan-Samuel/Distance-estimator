import Foundation

/// Magnifies the preview only. Marker fractions stay on the unzoomed frame.
public struct ViewZoom: Equatable, Sendable {
    public var scale: Double
    public var offsetX: Double
    public var offsetY: Double

    public static let identity = ViewZoom(scale: 1, offsetX: 0, offsetY: 0)
    public static let minimumScale = 1.0
    public static let maximumScale = 6.0

    public init(scale: Double, offsetX: Double, offsetY: Double) {
        self.scale = scale
        self.offsetX = offsetX
        self.offsetY = offsetY
    }

    public var label: String {
        if abs(scale - scale.rounded()) < 0.05 {
            return "\(Int(scale.rounded()))×"
        }
        return String(format: "%.1f×", scale)
    }

    public func viewPoint(
        contentX: Double,
        contentY: Double,
        viewWidth: Double,
        viewHeight: Double
    ) -> (x: Double, y: Double) {
        let centerX = viewWidth / 2
        let centerY = viewHeight / 2
        return (
            (contentX - centerX) * scale + centerX + offsetX,
            (contentY - centerY) * scale + centerY + offsetY
        )
    }

    public func contentPoint(
        viewX: Double,
        viewY: Double,
        viewWidth: Double,
        viewHeight: Double
    ) -> (x: Double, y: Double) {
        let centerX = viewWidth / 2
        let centerY = viewHeight / 2
        let safeScale = max(scale, Self.minimumScale)
        return (
            (viewX - centerX - offsetX) / safeScale + centerX,
            (viewY - centerY - offsetY) / safeScale + centerY
        )
    }

    public func clamped(viewWidth: Double, viewHeight: Double) -> ViewZoom {
        let nextScale = min(Self.maximumScale, max(Self.minimumScale, scale))
        if nextScale <= 1.001 {
            return .identity
        }
        let maxX = (viewWidth * (nextScale - 1)) / 2
        let maxY = (viewHeight * (nextScale - 1)) / 2
        return ViewZoom(
            scale: nextScale,
            offsetX: min(maxX, max(-maxX, offsetX)),
            offsetY: min(maxY, max(-maxY, offsetY))
        )
    }

    /// Keep the content under `around` fixed while changing scale.
    public func scaled(
        by magnification: Double,
        aroundX: Double,
        aroundY: Double,
        viewWidth: Double,
        viewHeight: Double
    ) -> ViewZoom {
        let content = contentPoint(
            viewX: aroundX,
            viewY: aroundY,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        let nextScale = min(Self.maximumScale, max(Self.minimumScale, scale * magnification))
        let centerX = viewWidth / 2
        let centerY = viewHeight / 2
        return ViewZoom(
            scale: nextScale,
            offsetX: aroundX - centerX - (content.x - centerX) * nextScale,
            offsetY: aroundY - centerY - (content.y - centerY) * nextScale
        ).clamped(viewWidth: viewWidth, viewHeight: viewHeight)
    }
}

public enum PreviewMapping {
    /// Convert a point in an aspect-fill preview to buffer pixels.
    public static func bufferPixel(
        viewX: Double,
        viewY: Double,
        viewWidth: Double,
        viewHeight: Double,
        bufferWidth: Double,
        bufferHeight: Double
    ) -> Pixel? {
        guard viewWidth > 1, viewHeight > 1, bufferWidth > 1, bufferHeight > 1 else { return nil }
        let scale = max(viewWidth / bufferWidth, viewHeight / bufferHeight)
        let drawnWidth = bufferWidth * scale
        let drawnHeight = bufferHeight * scale
        let offsetX = (viewWidth - drawnWidth) / 2
        let offsetY = (viewHeight - drawnHeight) / 2
        let x = (viewX - offsetX) / scale
        let y = (viewY - offsetY) / scale
        return Pixel(x: x, y: y)
    }

    public static func viewY(
        bufferY: Double,
        viewWidth: Double,
        viewHeight: Double,
        bufferWidth: Double,
        bufferHeight: Double
    ) -> Double? {
        guard viewWidth > 1, viewHeight > 1, bufferWidth > 1, bufferHeight > 1 else { return nil }
        let scale = max(viewWidth / bufferWidth, viewHeight / bufferHeight)
        let drawnHeight = bufferHeight * scale
        let offsetY = (viewHeight - drawnHeight) / 2
        return offsetY + bufferY * scale
    }

    /// Marker rows stay on the full frame. The sampled column is whatever sits at screen center after a pan.
    public static func markerPixel(
        contentYFraction: Double,
        zoom: ViewZoom,
        viewWidth: Double,
        viewHeight: Double,
        bufferWidth: Double,
        bufferHeight: Double
    ) -> Pixel? {
        let contentY = contentYFraction * viewHeight
        let displayed = zoom.viewPoint(
            contentX: viewWidth / 2,
            contentY: contentY,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        let column = zoom.contentPoint(
            viewX: viewWidth / 2,
            viewY: displayed.y,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        return bufferPixel(
            viewX: column.x,
            viewY: contentY,
            viewWidth: viewWidth,
            viewHeight: viewHeight,
            bufferWidth: bufferWidth,
            bufferHeight: bufferHeight
        )
    }
}
