import Foundation

/// Pure-value display adaptation and handlebar safety policy for CFMOTO 450CL-C.
/// Kept in TDSCarKitCore (Foundation-only) so SwiftPM tests on macOS CI exercise
/// every boundary condition without UIKit.
public enum Cfmoto450CLCPolicy {
    public static let defaultCanvas = PixelSize(width: 480, height: 480)
    public static let minimumInstrumentSide = 240
    public static let minimumCarPlaySide = 320
    public static let maximumSide = 1920
    public static let maximumArea = 1920 * 1080
    public static let minimumPhysicalWidthMM = 100
    public static let maximumPhysicalWidthMM = 400
    public static let autoSyncAspectTolerance = 0.12

    public struct PixelSize: Equatable, Hashable, Sendable {
        public let width: Int
        public let height: Int

        public init(width: Int, height: Int) {
            self.width = width
            self.height = height
        }

        public var area: Int { width * height }
        public var aspectRatio: Double {
            guard width > 0, height > 0 else { return 0 }
            return Double(width) / Double(height)
        }
    }

    public struct ViewAreaMargins: Equatable, Sendable {
        public var left: Int
        public var right: Int
        public var top: Int
        public var bottom: Int

        public static let full = ViewAreaMargins(left: 0, right: 0, top: 0, bottom: 0)

        public init(left: Int = 0, right: Int = 0, top: Int = 0, bottom: Int = 0) {
            self.left = left
            self.right = right
            self.top = top
            self.bottom = bottom
        }

        public var isFull: Bool { self == .full }
    }

    public struct NormalizedCanvas: Equatable, Sendable {
        public let sourceSize: PixelSize
        public let isExactAspectRatio: Bool
        public let autoSyncEligible: Bool

        public init(sourceSize: PixelSize, isExactAspectRatio: Bool, autoSyncEligible: Bool) {
            self.sourceSize = sourceSize
            self.isExactAspectRatio = isExactAspectRatio
            self.autoSyncEligible = autoSyncEligible
        }
    }

    /// Validates raw `CONFIG_CAPTURE` dimensions and aligns down to even pixels.
    /// Checking bounds AFTER alignment prevents odd values like 1918x1081 from rounding
    /// past the 1920x1080 pixel budget.
    public static func alignNegotiatedSize(width: Int, height: Int) -> PixelSize? {
        guard (minimumInstrumentSide...maximumSide).contains(width),
              (minimumInstrumentSide...maximumSide).contains(height) else {
            return nil
        }
        let alignedWidth = width & ~1
        let alignedHeight = height & ~1
        guard alignedWidth >= minimumInstrumentSide,
              alignedHeight >= minimumInstrumentSide,
              alignedWidth <= maximumSide,
              alignedHeight <= maximumSide,
              alignedWidth * alignedHeight <= maximumArea else {
            return nil
        }
        return PixelSize(width: alignedWidth, height: alignedHeight)
    }

    /// Maps an instrument-negotiated size to a CarPlay-legal source canvas.
    /// CarPlay requires even sides in 320...1920 and total pixels <= 1920x1080.
    /// Extreme aspect ratios (e.g. 1920x240) cannot preserve exact aspect ratio within
    /// 1920 per side when scaled up to 320; those fall back to a clamped legal canvas
    /// with `isExactAspectRatio == false` and `autoSyncEligible == false`.
    public static func normalizedCarPlaySource(for negotiated: PixelSize) -> NormalizedCanvas {
        guard negotiated.width > 0, negotiated.height > 0 else {
            return NormalizedCanvas(sourceSize: defaultCanvas, isExactAspectRatio: false, autoSyncEligible: false)
        }
        let rawW = negotiated.width & ~1
        let rawH = negotiated.height & ~1
        if (minimumCarPlaySide...maximumSide).contains(rawW),
           (minimumCarPlaySide...maximumSide).contains(rawH),
           rawW * rawH <= maximumArea {
            return NormalizedCanvas(sourceSize: PixelSize(width: rawW, height: rawH),
                                    isExactAspectRatio: true, autoSyncEligible: true)
        }

        let targetAspect = Double(negotiated.width) / Double(negotiated.height)
        let minAspect = Double(minimumCarPlaySide) / Double(maximumSide)
        let maxAspect = Double(maximumSide) / Double(minimumCarPlaySide)
        if targetAspect < minAspect || targetAspect > maxAspect {
            let clampedW = min(maximumSide, max(minimumCarPlaySide, rawW)) & ~1
            let clampedH = min(maximumSide, max(minimumCarPlaySide, rawH)) & ~1
            let bounded = clampAreaEven(width: clampedW, height: clampedH)
            return NormalizedCanvas(sourceSize: bounded, isExactAspectRatio: false, autoSyncEligible: false)
        }

        var scale = 1.0
        if Double(negotiated.width) < Double(minimumCarPlaySide) || Double(negotiated.height) < Double(minimumCarPlaySide) {
            scale = max(Double(minimumCarPlaySide) / Double(negotiated.width),
                        Double(minimumCarPlaySide) / Double(negotiated.height))
        }
        let maxSideScale = min(Double(maximumSide) / Double(negotiated.width),
                               Double(maximumSide) / Double(negotiated.height))
        let maxAreaScale = (Double(maximumArea) / Double(negotiated.width * negotiated.height)).squareRoot()
        let upperScale = min(maxSideScale, maxAreaScale)
        if scale > upperScale {
            let clampedW = min(maximumSide, max(minimumCarPlaySide, Int((Double(negotiated.width) * upperScale).rounded(.down)) & ~1))
            let clampedH = min(maximumSide, max(minimumCarPlaySide, Int((Double(negotiated.height) * upperScale).rounded(.down)) & ~1))
            let bounded = clampAreaEven(width: clampedW, height: clampedH)
            return NormalizedCanvas(sourceSize: bounded, isExactAspectRatio: false, autoSyncEligible: false)
        }
        if upperScale < 1.0 {
            scale = upperScale
        }

        let candidateW = min(maximumSide, max(minimumCarPlaySide, Int((Double(negotiated.width) * scale).rounded()) & ~1))
        let candidateH = min(maximumSide, max(minimumCarPlaySide, Int((Double(negotiated.height) * scale).rounded()) & ~1))
        let finalSize = clampAreaEven(width: candidateW, height: candidateH)
        let actualAspect = finalSize.aspectRatio
        let relativeDiff = abs(actualAspect - targetAspect) / max(targetAspect, 0.0001)
        let exact = relativeDiff <= 0.03
        return NormalizedCanvas(sourceSize: finalSize, isExactAspectRatio: exact, autoSyncEligible: exact)
    }

    private static func clampAreaEven(width: Int, height: Int) -> PixelSize {
        var w = min(maximumSide, max(minimumCarPlaySide, width & ~1))
        var h = min(maximumSide, max(minimumCarPlaySide, height & ~1))
        if w * h > maximumArea {
            let factor = (Double(maximumArea) / Double(w * h)).squareRoot()
            w = max(minimumCarPlaySide, Int((Double(w) * factor).rounded(.down)) & ~1)
            h = max(minimumCarPlaySide, Int((Double(h) * factor).rounded(.down)) & ~1)
        }
        while w * h > maximumArea {
            if w >= h && w > minimumCarPlaySide { w -= 2 }
            else if h > minimumCarPlaySide { h -= 2 }
            else { break }
        }
        return PixelSize(width: w, height: h)
    }

    /// Computes physical width (mm) declared at CarPlay handshake while honoring the user's
    /// chosen icon size preset (`baseWidthMM`). Landscape keeps `baseWidthMM`; portrait/square
    /// scales proportionally by width/height so icons stay legible on a compact circular panel.
    public static func physicalWidthMM(baseWidthMM: Int, canvas: PixelSize) -> Int {
        guard canvas.width > 0, canvas.height > 0 else {
            return min(maximumPhysicalWidthMM, max(minimumPhysicalWidthMM, baseWidthMM))
        }
        if canvas.width > canvas.height {
            return min(maximumPhysicalWidthMM, max(minimumPhysicalWidthMM, baseWidthMM))
        }
        let ratio = canvas.width == canvas.height
            ? 0.85
            : Double(canvas.width) / Double(canvas.height)
        let scaled = Int((Double(baseWidthMM) * ratio).rounded())
        return min(maximumPhysicalWidthMM, max(minimumPhysicalWidthMM, scaled))
    }

    /// Decides whether a one-shot CarPlay canvas sync restart should run for a newly negotiated size.
    /// Compares the *normalized* candidate source against the actual active CarPlay source.
    public static func shouldAutoSyncCanvas(currentSource: PixelSize, negotiated: PixelSize,
                                            remainingBudget: Int) -> NormalizedCanvas? {
        guard remainingBudget > 0 else { return nil }
        let candidate = normalizedCarPlaySource(for: negotiated)
        guard candidate.autoSyncEligible, candidate.sourceSize != currentSource else { return nil }
        let currentAspect = currentSource.aspectRatio
        let candidateAspect = candidate.sourceSize.aspectRatio
        let aspectDiff = currentAspect > 0
            ? abs(candidateAspect - currentAspect) / currentAspect
            : 1.0
        let bothAxesChanged = candidate.sourceSize.width != currentSource.width
            && candidate.sourceSize.height != currentSource.height
        guard aspectDiff > autoSyncAspectTolerance || bothAxesChanged else { return nil }
        return candidate
    }

    /// Proportionally adapts margins saved against a fixed `reference` source canvas to a new
    /// `target` source canvas in a single step (avoiding cumulative rounding drift on A -> B -> A).
    public static func adaptMargins(_ base: ViewAreaMargins, from reference: PixelSize,
                                    to target: PixelSize, minimumSide: Int = minimumCarPlaySide) -> ViewAreaMargins {
        guard !base.isFull else { return .full }
        guard reference.width > 0, reference.height > 0, target.width > 0, target.height > 0 else {
            return clampMargins(base, for: target, minimumSide: minimumSide)
        }
        if reference == target {
            return clampMargins(base, for: target, minimumSide: minimumSide)
        }
        let scaleX = Double(target.width) / Double(reference.width)
        let scaleY = Double(target.height) / Double(reference.height)
        let scaled = ViewAreaMargins(
            left: Int((Double(max(0, base.left)) * scaleX).rounded()),
            right: Int((Double(max(0, base.right)) * scaleX).rounded()),
            top: Int((Double(max(0, base.top)) * scaleY).rounded()),
            bottom: Int((Double(max(0, base.bottom)) * scaleY).rounded())
        )
        return clampMargins(scaled, for: target, minimumSide: minimumSide)
    }

    public static func clampMargins(_ margins: ViewAreaMargins, for size: PixelSize,
                                    minimumSide: Int = minimumCarPlaySide) -> ViewAreaMargins {
        func fit(_ start: Int, _ end: Int, _ total: Int) -> (Int, Int) {
            let room = max(0, total - min(minimumSide, total))
            let s = min(max(0, start), room) & ~1
            let e = min(max(0, end), max(0, room - s)) & ~1
            return (s, e)
        }
        let (l, r) = fit(margins.left, margins.right, size.width)
        let (t, b) = fit(margins.top, margins.bottom, size.height)
        return ViewAreaMargins(left: l, right: r, top: t, bottom: b)
    }

    /// Computes symmetric even margins whose 4 corners are mathematically verified to lie inside
    /// the inscribed circle of diameter `min(width, height)` while preserving `>= minimumSide` (320 px).
    /// Returns `nil` when no inscribed rectangle can simultaneously fit inside the circle and keep >= 320 px.
    public static func circularSafeMargins(for canvas: PixelSize,
                                           minimumSide: Int = minimumCarPlaySide) -> ViewAreaMargins? {
        guard canvas.width >= minimumSide, canvas.height >= minimumSide else { return nil }
        let radius = Double(min(canvas.width, canvas.height)) / 2.0
        let centerX = Double(canvas.width) / 2.0
        let centerY = Double(canvas.height) / 2.0
        let inscribed = Int((Double(min(canvas.width, canvas.height)) / 2.0.squareRoot()).rounded(.down)) & ~1
        guard inscribed >= minimumSide else { return nil }

        // Round symmetric margins UP to even so corners never protrude outside the circle.
        func roundUpEven(_ value: Int) -> Int {
            let nonNegative = max(0, value)
            return nonNegative % 2 == 0 ? nonNegative : nonNegative + 1
        }
        var horizontal = roundUpEven((canvas.width - inscribed + 1) / 2)
        var vertical = roundUpEven((canvas.height - inscribed + 1) / 2)

        func cornersInsideCircle(h: Int, v: Int) -> Bool {
            let w = canvas.width - 2 * h
            let ht = canvas.height - 2 * v
            guard w >= minimumSide, ht >= minimumSide else { return false }
            let x0 = Double(h), x1 = Double(canvas.width - h)
            let y0 = Double(v), y1 = Double(canvas.height - v)
            let maxR2 = radius * radius + 1e-6
            for x in [x0, x1] {
                for y in [y0, y1] {
                    let dx = x - centerX
                    let dy = y - centerY
                    if dx * dx + dy * dy > maxR2 { return false }
                }
            }
            return true
        }

        while !cornersInsideCircle(h: horizontal, v: vertical) {
            let nextW = canvas.width - 2 * (horizontal + 2)
            let nextH = canvas.height - 2 * (vertical + 2)
            if nextW >= minimumSide && (nextW >= nextH || nextH < minimumSide) {
                horizontal += 2
            } else if nextH >= minimumSide {
                vertical += 2
            } else {
                return nil
            }
        }

        guard max(horizontal, vertical) >= 8 else { return nil }
        return ViewAreaMargins(left: horizontal, right: horizontal, top: vertical, bottom: vertical)
    }

    // MARK: - Handlebar Safety & Diagnostics

    public enum ButtonCode {
        public static let dpadUp = 0x1105
        public static let dpadDown = 0x1106
        public static let dpadCenter = 0x1107
        public static let back = 0x2012
    }

    public enum KeyEventType {
        public static let up = 0
        public static let down = 1
        public static let click = 2
        public static let doubleClick = 3
        public static let longPress = 4
    }

    public enum HandlebarAction: Equatable, Sendable {
        case knobPrevious
        case knobNext
        case select
        case siri
    }

    /// Returns true only for the three navigation keys explicitly eligible for 450CL-C mapping.
    /// Factory `back` (`0x2012`) and all unknown codes always return `false`.
    public static func isWhitelistedButtonCode(_ code: Int) -> Bool {
        code == ButtonCode.dpadUp || code == ButtonCode.dpadDown || code == ButtonCode.dpadCenter
    }

    /// Strict parser for 450CL-C `0x10350` payloads:
    /// - JSON object must explicitly provide integer `code`/`btnCode`/`key` AND integer `type` (0...4);
    ///   rejects booleans and fractional floating-point numbers (e.g. `2.5` or `true`).
    /// - Or exact 4-byte little-endian `(uint16 code, uint16 type)` with `type` in `0...4`.
    public static func strictParseButtonPayload(_ payload: Data) -> (code: Int, type: Int)? {
        var trimmed = payload
        while trimmed.last == 0 { trimmed.removeLast() }
        guard !trimmed.isEmpty else { return nil }
        if let object = try? JSONSerialization.jsonObject(with: trimmed) as? [String: Any] {
            let rawCode = object["code"] ?? object["btnCode"] ?? object["key"]
            let rawType = object["type"]
            guard let code = strictIntValue(rawCode), (0...0xFFFF).contains(code),
                  let type = strictIntValue(rawType), (0...4).contains(type) else {
                return nil
            }
            return (code, type)
        }
        guard payload.count == 4 else { return nil }
        let code = Int(UInt16(payload[payload.startIndex]) | (UInt16(payload[payload.startIndex + 1]) << 8))
        let type = Int(UInt16(payload[payload.startIndex + 2]) | (UInt16(payload[payload.startIndex + 3]) << 8))
        guard (0...4).contains(type) else { return nil }
        return (code, type)
    }

    private static func strictIntValue(_ any: Any?) -> Int? {
        if let number = any as? NSNumber {
            // Reject JSON booleans (CFBoolean bridges to NSNumber).
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return nil }
            let d = number.doubleValue
            guard d.isFinite else { return nil }
            // Int(exactly:) rejects fractional values AND out-of-range doubles (including 2^63) without trapping.
            return Int(exactly: d)
        }
        if let text = any as? String {
            let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if clean.hasPrefix("0x") || clean.hasPrefix("0X") {
                return Int(clean.dropFirst(2), radix: 16)
            }
            return Int(clean)
        }
        return nil
    }

    /// Stateful per-connection handlebar filter managing one physical press at a time:
    /// - Observe-only when `enabled == false` (default).
    /// - Permanently refuses `back` (`0x2012`) and all non-whitelisted codes.
    /// - Handles `LONG -> UP -> CLICK` (suppresses trailing click after release) AND
    ///   `LONG -> CLICK -> LONG` (does not re-trigger Siri on repeated long-press during the same hold).
    public struct HandlebarFilter: Equatable, Sendable {
        private enum ConfirmPressState: Equatable, Sendable {
            case idle
            case longPressed
            case awaitingTrailingClickAfterLongRelease
        }

        private var confirmState: ConfirmPressState = .idle

        public init() {}

        public mutating func reset() {
            confirmState = .idle
        }

        public mutating func process(code: Int, type: Int, enabled: Bool) -> HandlebarAction? {
            if code == ButtonCode.dpadCenter {
                if type == KeyEventType.down {
                    confirmState = .idle
                    return nil
                }
                if type == KeyEventType.up {
                    confirmState = confirmState == .longPressed ? .awaitingTrailingClickAfterLongRelease : .idle
                    return nil
                }
            }
            guard enabled, isWhitelistedButtonCode(code) else { return nil }

            switch (code, type) {
            case (ButtonCode.dpadUp, KeyEventType.click):
                return .knobPrevious
            case (ButtonCode.dpadDown, KeyEventType.click):
                return .knobNext
            case (ButtonCode.dpadCenter, KeyEventType.click):
                switch confirmState {
                case .idle:
                    return .select
                case .longPressed:
                    // Stay latched in `.longPressed` so `LONG -> CLICK -> LONG` never re-fires Siri.
                    return nil
                case .awaitingTrailingClickAfterLongRelease:
                    // Consume the single trailing click after `LONG -> UP`, then return to `.idle`.
                    confirmState = .idle
                    return nil
                }
            case (ButtonCode.dpadCenter, KeyEventType.longPress):
                switch confirmState {
                case .idle, .awaitingTrailingClickAfterLongRelease:
                    confirmState = .longPressed
                    return .siri
                case .longPressed:
                    return nil
                }
            default:
                return nil
            }
        }
    }

    /// Bounded hex formatting for diagnostic logging (never dumps unbounded payloads).
    public static func formatDiagnosticHex(_ data: Data, maxBytes: Int = 64) -> String {
        guard !data.isEmpty, maxBytes > 0 else { return "" }
        let prefix = data.prefix(maxBytes)
        let hex = prefix.map { String(format: "%02x", $0) }.joined(separator: " ")
        return data.count > maxBytes ? "\(hex) …(\(data.count) B)" : hex
    }

    /// Redacts sensitive device identifiers (e.g. HUID / SN) for diagnostic logs while
    /// preserving the firmware family prefix (e.g. `CRCP`) for troubleshooting.
    public static func redactedIdentifier(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "-" }
        if trimmed.count <= 4 { return "***(\(trimmed.count))" }
        return "\(trimmed.prefix(4))…(\(trimmed.count))"
    }
}
