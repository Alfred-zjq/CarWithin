import Foundation
import XCTest
@testable import TDSCarKitCore

final class Cfmoto450CLCTests: XCTestCase {
    func testAlignNegotiatedSizeRespectsPostAlignmentBounds() {
        XCTAssertEqual(Cfmoto450CLCPolicy.alignNegotiatedSize(width: 480, height: 480), .init(width: 480, height: 480))
        // Odd dimensions round down to even so 1918x1081 stays within 1920x1080 area.
        XCTAssertEqual(Cfmoto450CLCPolicy.alignNegotiatedSize(width: 1918, height: 1081), .init(width: 1918, height: 1080))
        XCTAssertEqual(Cfmoto450CLCPolicy.alignNegotiatedSize(width: 461, height: 751), .init(width: 460, height: 750))
        XCTAssertEqual(Cfmoto450CLCPolicy.alignNegotiatedSize(width: 240, height: 240), .init(width: 240, height: 240))
        XCTAssertNil(Cfmoto450CLCPolicy.alignNegotiatedSize(width: 239, height: 480))
        XCTAssertNil(Cfmoto450CLCPolicy.alignNegotiatedSize(width: 1921, height: 480))
        XCTAssertNil(Cfmoto450CLCPolicy.alignNegotiatedSize(width: 1920, height: 1082))
        XCTAssertNil(Cfmoto450CLCPolicy.alignNegotiatedSize(width: 1200, height: 1920))
        XCTAssertNil(Cfmoto450CLCPolicy.alignNegotiatedSize(width: 0, height: 480))
    }

    func testNormalizedCarPlaySourceAndIdempotence() {
        let square = Cfmoto450CLCPolicy.normalizedCarPlaySource(for: .init(width: 480, height: 480))
        XCTAssertEqual(square, .init(sourceSize: .init(width: 480, height: 480), isExactAspectRatio: true, autoSyncEligible: true))

        let smallSquare = Cfmoto450CLCPolicy.normalizedCarPlaySource(for: .init(width: 280, height: 280))
        XCTAssertEqual(smallSquare.sourceSize, .init(width: 320, height: 320))
        XCTAssertTrue(smallSquare.isExactAspectRatio)
        XCTAssertTrue(smallSquare.autoSyncEligible)

        let smallPortrait = Cfmoto450CLCPolicy.normalizedCarPlaySource(for: .init(width: 240, height: 360))
        XCTAssertEqual(smallPortrait.sourceSize, .init(width: 320, height: 480))
        XCTAssertTrue(smallPortrait.isExactAspectRatio)
        XCTAssertTrue(smallPortrait.autoSyncEligible)

        // Extreme aspect ratio: 1920x240 would need 2560x320 to preserve aspect ratio, exceeding 1920.
        let extreme = Cfmoto450CLCPolicy.normalizedCarPlaySource(for: .init(width: 1920, height: 240))
        XCTAssertGreaterThanOrEqual(extreme.sourceSize.width, 320)
        XCTAssertGreaterThanOrEqual(extreme.sourceSize.height, 320)
        XCTAssertLessThanOrEqual(extreme.sourceSize.width, 1920)
        XCTAssertLessThanOrEqual(extreme.sourceSize.height, 1920)
        XCTAssertLessThanOrEqual(extreme.sourceSize.area, 1920 * 1080)
        XCTAssertFalse(extreme.isExactAspectRatio)
        XCTAssertFalse(extreme.autoSyncEligible)

        // Idempotence: normalizing an already-normalized canvas is a fixed point.
        for sample in [
            Cfmoto450CLCPolicy.PixelSize(width: 480, height: 480),
            .init(width: 280, height: 280),
            .init(width: 240, height: 360),
            .init(width: 800, height: 386),
            .init(width: 460, height: 750),
            .init(width: 1920, height: 240)
        ] {
            let first = Cfmoto450CLCPolicy.normalizedCarPlaySource(for: sample)
            let second = Cfmoto450CLCPolicy.normalizedCarPlaySource(for: first.sourceSize)
            XCTAssertEqual(second.sourceSize, first.sourceSize)
            XCTAssertEqual(second.sourceSize.width % 2, 0)
            XCTAssertEqual(second.sourceSize.height % 2, 0)
        }
    }

    func testPhysicalWidthScalingHonorsUserBounds() {
        XCTAssertEqual(Cfmoto450CLCPolicy.physicalWidthMM(baseWidthMM: 200, canvas: .init(width: 800, height: 480)), 200)
        XCTAssertEqual(Cfmoto450CLCPolicy.physicalWidthMM(baseWidthMM: 200, canvas: .init(width: 480, height: 480)), 170)
        XCTAssertEqual(Cfmoto450CLCPolicy.physicalWidthMM(baseWidthMM: 125, canvas: .init(width: 480, height: 480)), 106)
        XCTAssertEqual(Cfmoto450CLCPolicy.physicalWidthMM(baseWidthMM: 100, canvas: .init(width: 320, height: 640)), 100)
        XCTAssertEqual(Cfmoto450CLCPolicy.physicalWidthMM(baseWidthMM: 500, canvas: .init(width: 800, height: 480)), 400)
    }

    func testAutoSyncBudgetAndThresholds() {
        let current = Cfmoto450CLCPolicy.PixelSize(width: 480, height: 480)
        // Budget exhausted -> never sync.
        XCTAssertNil(Cfmoto450CLCPolicy.shouldAutoSyncCanvas(currentSource: current, negotiated: .init(width: 800, height: 480), remainingBudget: 0))
        // Identical canvas -> no sync.
        XCTAssertNil(Cfmoto450CLCPolicy.shouldAutoSyncCanvas(currentSource: current, negotiated: .init(width: 480, height: 480), remainingBudget: 1))
        // Single-axis change <= 12% aspect difference (528/480 = 1.10 -> 10% diff) -> stay stable.
        XCTAssertNil(Cfmoto450CLCPolicy.shouldAutoSyncCanvas(currentSource: current, negotiated: .init(width: 528, height: 480), remainingBudget: 1))
        // Single-axis change > 12% aspect difference (640/480 = 1.33 -> 33% diff) -> sync.
        let wide = Cfmoto450CLCPolicy.shouldAutoSyncCanvas(currentSource: current, negotiated: .init(width: 640, height: 480), remainingBudget: 1)
        XCTAssertEqual(wide?.sourceSize, .init(width: 640, height: 480))
        // Both axes changed -> sync.
        let scaled = Cfmoto450CLCPolicy.shouldAutoSyncCanvas(currentSource: current, negotiated: .init(width: 600, height: 600), remainingBudget: 1)
        XCTAssertEqual(scaled?.sourceSize, .init(width: 600, height: 600))
        // Extreme non-sync-eligible ratio -> rejected.
        XCTAssertNil(Cfmoto450CLCPolicy.shouldAutoSyncCanvas(currentSource: current, negotiated: .init(width: 1920, height: 240), remainingBudget: 1))
    }

    func testAdaptMarginsFromFixedReferenceAvoidsDrift() {
        let base = Cfmoto450CLCPolicy.ViewAreaMargins(left: 40, right: 40, top: 30, bottom: 50)
        let ref = Cfmoto450CLCPolicy.PixelSize(width: 600, height: 600)
        let smaller = Cfmoto450CLCPolicy.PixelSize(width: 480, height: 480)
        let adaptedSmall = Cfmoto450CLCPolicy.adaptMargins(base, from: ref, to: smaller)
        XCTAssertEqual(adaptedSmall, .init(left: 32, right: 32, top: 24, bottom: 40))
        // Switching back to reference size from the same fixed base restores exact margins without drift.
        let backToRef = Cfmoto450CLCPolicy.adaptMargins(base, from: ref, to: ref)
        XCTAssertEqual(backToRef, base)
        // Clamps so drawable side stays >= 320.
        let cramped = Cfmoto450CLCPolicy.adaptMargins(.init(left: 200, right: 200, top: 200, bottom: 200),
                                                      from: ref, to: .init(width: 360, height: 360))
        XCTAssertLessThanOrEqual(cramped.left + cramped.right, 40)
        XCTAssertLessThanOrEqual(cramped.top + cramped.bottom, 40)
        XCTAssertEqual(Cfmoto450CLCPolicy.adaptMargins(.full, from: ref, to: smaller), .full)
    }

    func testCircularSafeMarginsAvailability() {
        // 400x400 inscribed square is ~282 px (< 320 px minimum) -> must return nil.
        XCTAssertNil(Cfmoto450CLCPolicy.circularSafeMargins(for: .init(width: 400, height: 400)))
        XCTAssertNil(Cfmoto450CLCPolicy.circularSafeMargins(for: .init(width: 450, height: 450)))
        // 480x480 inscribed square is 338 px; symmetric even margins 72x72 yield 336x336
        // whose farthest corner distance sqrt(168^2 + 168^2) ~= 237.59 <= 240.0.
        let preset480 = Cfmoto450CLCPolicy.circularSafeMargins(for: .init(width: 480, height: 480))
        XCTAssertEqual(preset480, .init(left: 72, right: 72, top: 72, bottom: 72))
        for size in [Cfmoto450CLCPolicy.PixelSize(width: 480, height: 480), .init(width: 600, height: 600), .init(width: 800, height: 480)] {
            guard let p = Cfmoto450CLCPolicy.circularSafeMargins(for: size) else {
                XCTFail("Expected circular preset for \(size)")
                continue
            }
            let drawW = size.width - p.left - p.right
            let drawH = size.height - p.top - p.bottom
            XCTAssertGreaterThanOrEqual(drawW, 320)
            XCTAssertGreaterThanOrEqual(drawH, 320)
            XCTAssertEqual(p.left, p.right)
            XCTAssertEqual(p.top, p.bottom)
            XCTAssertEqual(p.left % 2, 0)
            XCTAssertEqual(p.top % 2, 0)
            let r = Double(min(size.width, size.height)) / 2.0
            let cx = Double(size.width) / 2.0
            let cy = Double(size.height) / 2.0
            for x in [Double(p.left), Double(size.width - p.right)] {
                for y in [Double(p.top), Double(size.height - p.bottom)] {
                    let dist = hypot(x - cx, y - cy)
                    XCTAssertLessThanOrEqual(dist, r + 1e-6, "Corner (\(x),\(y)) exceeds circle radius \(r) for \(size)")
                }
            }
        }
    }

    func testStrictButtonPayloadParsing() {
        let jsonOK = Data("{\"code\":4357,\"type\":2}".utf8)
        let parsedJSON = Cfmoto450CLCPolicy.strictParseButtonPayload(jsonOK)
        XCTAssertEqual(parsedJSON?.code, Cfmoto450CLCPolicy.ButtonCode.dpadUp)
        XCTAssertEqual(parsedJSON?.type, Cfmoto450CLCPolicy.KeyEventType.click)

        // Missing type, booleans, fractional floats, out-of-16-bit codes, and Int.max+1 doubles must be rejected without trapping.
        XCTAssertNil(Cfmoto450CLCPolicy.strictParseButtonPayload(Data("{\"code\":4357}".utf8)))
        XCTAssertNil(Cfmoto450CLCPolicy.strictParseButtonPayload(Data("{\"code\":4357,\"type\":9}".utf8)))
        XCTAssertNil(Cfmoto450CLCPolicy.strictParseButtonPayload(Data("{\"code\":4357,\"type\":2.5}".utf8)))
        XCTAssertNil(Cfmoto450CLCPolicy.strictParseButtonPayload(Data("{\"code\":4357,\"type\":true}".utf8)))
        XCTAssertNil(Cfmoto450CLCPolicy.strictParseButtonPayload(Data("{\"code\":true,\"type\":2}".utf8)))
        XCTAssertNil(Cfmoto450CLCPolicy.strictParseButtonPayload(Data("{\"code\":9223372036854775808,\"type\":2}".utf8)))
        XCTAssertNil(Cfmoto450CLCPolicy.strictParseButtonPayload(Data("{\"code\":1e30,\"type\":2}".utf8)))
        XCTAssertNil(Cfmoto450CLCPolicy.strictParseButtonPayload(Data("{\"code\":65536,\"type\":2}".utf8)))
        XCTAssertNil(Cfmoto450CLCPolicy.strictParseButtonPayload(Data("{\"code\":-1,\"type\":2}".utf8)))

        // Exact 4-byte LE binary (0x1107, type=4 longPress).
        let binOK = Data([0x07, 0x11, 0x04, 0x00])
        let parsedBin = Cfmoto450CLCPolicy.strictParseButtonPayload(binOK)
        XCTAssertEqual(parsedBin?.code, Cfmoto450CLCPolicy.ButtonCode.dpadCenter)
        XCTAssertEqual(parsedBin?.type, Cfmoto450CLCPolicy.KeyEventType.longPress)

        // 2-byte or arbitrary 8-byte binary must be rejected.
        XCTAssertNil(Cfmoto450CLCPolicy.strictParseButtonPayload(Data([0x05, 0x11])))
        XCTAssertNil(Cfmoto450CLCPolicy.strictParseButtonPayload(Data([1, 0, 100, 0, 200, 0, 0, 0])))
    }

    func testHandlebarFilterObserveOnlyBackProtectionAndLongPressDedup() {
        var filter = Cfmoto450CLCPolicy.HandlebarFilter()
        // Default disabled (observe-only): never emits any action.
        XCTAssertNil(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadUp, type: Cfmoto450CLCPolicy.KeyEventType.click, enabled: false))
        XCTAssertNil(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadCenter, type: Cfmoto450CLCPolicy.KeyEventType.longPress, enabled: false))

        // Enabled: back (0x2012) and unknown codes are permanently rejected.
        for eventType in 0...4 {
            XCTAssertNil(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.back, type: eventType, enabled: true))
            XCTAssertNil(filter.process(code: 0x1103, type: eventType, enabled: true))
            XCTAssertNil(filter.process(code: 0x9999, type: eventType, enabled: true))
        }

        // Whitelisted navigation actions.
        XCTAssertEqual(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadUp, type: Cfmoto450CLCPolicy.KeyEventType.click, enabled: true), .knobPrevious)
        XCTAssertEqual(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadDown, type: Cfmoto450CLCPolicy.KeyEventType.click, enabled: true), .knobNext)
        XCTAssertEqual(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadCenter, type: Cfmoto450CLCPolicy.KeyEventType.click, enabled: true), .select)

        // Case 1: DOWN -> LONG -> UP -> trailing CLICK -> next CLICK.
        XCTAssertNil(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadCenter, type: Cfmoto450CLCPolicy.KeyEventType.down, enabled: true))
        XCTAssertEqual(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadCenter, type: Cfmoto450CLCPolicy.KeyEventType.longPress, enabled: true), .siri)
        XCTAssertNil(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadCenter, type: Cfmoto450CLCPolicy.KeyEventType.up, enabled: true))
        XCTAssertNil(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadCenter, type: Cfmoto450CLCPolicy.KeyEventType.click, enabled: true))
        XCTAssertEqual(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadCenter, type: Cfmoto450CLCPolicy.KeyEventType.click, enabled: true), .select)

        // Case 2: LONG -> CLICK -> LONG (no UP) must stay latched and never re-fire Siri or Select.
        XCTAssertEqual(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadCenter, type: Cfmoto450CLCPolicy.KeyEventType.longPress, enabled: true), .siri)
        XCTAssertNil(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadCenter, type: Cfmoto450CLCPolicy.KeyEventType.click, enabled: true))
        XCTAssertNil(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadCenter, type: Cfmoto450CLCPolicy.KeyEventType.longPress, enabled: true))

        // Reset clears held state on reconnect.
        filter.reset()
        XCTAssertEqual(filter.process(code: Cfmoto450CLCPolicy.ButtonCode.dpadCenter, type: Cfmoto450CLCPolicy.KeyEventType.click, enabled: true), .select)
    }

    func testDiagnosticHexFormattingAndRedaction() {
        XCTAssertEqual(Cfmoto450CLCPolicy.formatDiagnosticHex(Data()), "")
        XCTAssertEqual(Cfmoto450CLCPolicy.formatDiagnosticHex(Data([0x0a, 0xff])), "0a ff")
        let long = Data(repeating: 0xab, count: 80)
        let formatted = Cfmoto450CLCPolicy.formatDiagnosticHex(long, maxBytes: 4)
        XCTAssertEqual(formatted, "ab ab ab ab …(80 B)")
        XCTAssertEqual(Cfmoto450CLCPolicy.redactedIdentifier("CRCP-1234567890"), "CRCP…(15)")
        XCTAssertEqual(Cfmoto450CLCPolicy.redactedIdentifier("1234"), "***(4)")
        XCTAssertEqual(Cfmoto450CLCPolicy.redactedIdentifier(""), "-")
    }
}
