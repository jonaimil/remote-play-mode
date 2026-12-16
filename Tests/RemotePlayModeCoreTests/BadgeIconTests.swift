import CoreGraphics
import Testing
@testable import RemotePlayModeCore

@Suite struct BadgeIconTests {
    @Test func controllerMatchesDesignBounds() {
        let b = BadgeIcon.controller.boundingBoxOfPath
        #expect(abs(b.minX - 5.8) < 0.05)
        #expect(abs(b.maxX - 18.2) < 0.05)
        #expect(abs(b.minY - 7.6) < 0.05)
        // Sits optically high: geometric centre a touch below 11.5, well above the badge centre (12).
        #expect(b.midY < 12)
    }

    @Test func endStatesMatchDesign() {
        #expect(BadgeIcon.layers(progress: 0).count == 2)   // outline + solid controller
        #expect(BadgeIcon.layers(progress: 1).count == 1)   // solid badge with cut-out
        let onCutout = BadgeIcon.scaledController(1).boundingBoxOfPath
        #expect(abs(onCutout.width - 12.4) < 0.05)
    }

    @Test func everyFrameStaysInsideTheBadge() {
        let badge = CGRect(x: 2, y: 2, width: 20, height: 20).insetBy(dx: -0.01, dy: -0.01)
        for i in 0...40 {
            for layer in BadgeIcon.layers(progress: CGFloat(i) / 40) {
                #expect(badge.contains(layer.boundingBoxOfPath))
            }
        }
    }
}
