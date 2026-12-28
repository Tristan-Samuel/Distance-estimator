import Foundation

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
}
