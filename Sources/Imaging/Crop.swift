import CoreGraphics

public enum Crop {
    public static func pixelRect(selection: CGRect, pointSize: CGSize, imageSize: CGSize) -> CGRect? {
        guard pointSize.width > 0, pointSize.height > 0 else { return nil }
        let sx = imageSize.width / pointSize.width
        let sy = imageSize.height / pointSize.height
        let flipped = CGRect(
            x: selection.minX * sx,
            y: (pointSize.height - selection.maxY) * sy,
            width: selection.width * sx,
            height: selection.height * sy
        ).integral
        let clamped = flipped.intersection(CGRect(origin: .zero, size: imageSize))
        guard !clamped.isNull, !clamped.isEmpty else { return nil }
        return clamped
    }

    public static func image(_ frame: Frame, selection: CGRect) -> CGImage? {
        let size = CGSize(width: frame.image.width, height: frame.image.height)
        guard let rect = pixelRect(selection: selection, pointSize: frame.pointSize, imageSize: size) else { return nil }
        return frame.image.cropping(to: rect)
    }
}
