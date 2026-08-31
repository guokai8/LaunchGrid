import AppKit
import XCTest
@testable import LaunchGrid

final class HotCornerGeometryTests: XCTestCase {
    func testDetectsPointerInsideConfiguredCornerThreshold() {
        let frame = NSRect(x: 0, y: 0, width: 100, height: 100)

        XCTAssertTrue(HotCornerGeometry.isMouse(NSPoint(x: 10, y: 95), in: .topLeft, screenFrame: frame, otherScreenFrames: []))
        XCTAssertTrue(HotCornerGeometry.isMouse(NSPoint(x: 95, y: 95), in: .topRight, screenFrame: frame, otherScreenFrames: []))
        XCTAssertTrue(HotCornerGeometry.isMouse(NSPoint(x: 10, y: 5), in: .bottomLeft, screenFrame: frame, otherScreenFrames: []))
        XCTAssertTrue(HotCornerGeometry.isMouse(NSPoint(x: 95, y: 5), in: .bottomRight, screenFrame: frame, otherScreenFrames: []))

        XCTAssertFalse(HotCornerGeometry.isMouse(NSPoint(x: 40, y: 95), in: .topLeft, screenFrame: frame, otherScreenFrames: []))
        XCTAssertFalse(HotCornerGeometry.isMouse(NSPoint(x: 10, y: 60), in: .topLeft, screenFrame: frame, otherScreenFrames: []))
    }

    func testFiltersCornersSharedWithAdjacentDisplays() {
        let main = NSRect(x: 0, y: 0, width: 100, height: 100)
        let leftDisplay = NSRect(x: -100, y: 0, width: 100, height: 100)
        let topDisplay = NSRect(x: 0, y: 100, width: 100, height: 100)

        XCTAssertFalse(HotCornerGeometry.isPhysicalCorner(.topLeft, screenFrame: main, otherScreenFrames: [leftDisplay]))
        XCTAssertFalse(HotCornerGeometry.isPhysicalCorner(.bottomLeft, screenFrame: main, otherScreenFrames: [leftDisplay]))
        XCTAssertFalse(HotCornerGeometry.isPhysicalCorner(.topRight, screenFrame: main, otherScreenFrames: [topDisplay]))
        XCTAssertFalse(HotCornerGeometry.isPhysicalCorner(.topLeft, screenFrame: main, otherScreenFrames: [topDisplay]))
        XCTAssertTrue(HotCornerGeometry.isPhysicalCorner(.bottomRight, screenFrame: main, otherScreenFrames: [leftDisplay, topDisplay]))
    }
}
