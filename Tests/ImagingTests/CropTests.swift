import CoreGraphics
import Testing
@testable import Imaging

@Suite struct CropTests {
    @Test func cropFlipsOrigin() {
        #expect(Crop.pixelRect(selection: CGRect(x: 10, y: 20, width: 100, height: 50), pointSize: CGSize(width: 1512, height: 982), imageSize: CGSize(width: 3024, height: 1964))
            == CGRect(x: 20, y: (982 - 70) * 2, width: 200, height: 100))
    }

    @Test func cropUsesImageScale() {
        #expect(Crop.pixelRect(selection: CGRect(x: 0, y: 0, width: 100, height: 100), pointSize: CGSize(width: 1000, height: 600), imageSize: CGSize(width: 1500, height: 900))
            == CGRect(x: 0, y: 750, width: 150, height: 150))
    }

    @Test func cropClampsToImage() {
        let r = Crop.pixelRect(selection: CGRect(x: 1400, y: -10, width: 200, height: 40), pointSize: CGSize(width: 1512, height: 982), imageSize: CGSize(width: 3024, height: 1964))
        #expect(r == CGRect(x: 2800, y: 1904, width: 224, height: 60))
    }

    @Test func cropOutsideIsNil() {
        #expect(Crop.pixelRect(selection: CGRect(x: 2000, y: 0, width: 10, height: 10), pointSize: CGSize(width: 1512, height: 982), imageSize: CGSize(width: 3024, height: 1964)) == nil)
    }

    @Test func croppedImageHasPixelSize() {
        let frame = Frame(image: TestImages.solid(width: 400, height: 200), pointSize: CGSize(width: 200, height: 100), displayID: 1, screenFrame: CGRect(x: 0, y: 0, width: 200, height: 100))
        let image = Crop.image(frame, selection: CGRect(x: 30, y: 40, width: 10, height: 10))
        #expect(image?.width == 20)
        #expect(image?.height == 20)
    }
}
