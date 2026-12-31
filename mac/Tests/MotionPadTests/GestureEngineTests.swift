import Foundation
@testable import MotionPad

#if canImport(XCTest)
import XCTest
#elseif canImport(Testing)
import Testing
#endif

/// Minimal, fast core logic checks (no SwiftUI/AppKit window hosting).
private enum MotionPadCoreChecks {
    static func runEdgeAndCorner() {
        precondition(GestureEngine.classifyEdge(x: 0.05, y: 0.4, edgeWidth: 0.12, activeArea: .whole, leftEnabled: true, rightEnabled: true, topEnabled: true, bottomEnabled: true) == .left)
        precondition(GestureEngine.classifyEdge(x: 0.94, y: 0.70, edgeWidth: 0.12, activeArea: .bottomHalf, leftEnabled: true, rightEnabled: true, topEnabled: true, bottomEnabled: true) == nil)
        precondition(GestureEngine.classifyEdge(x: 0.50, y: 0.50, edgeWidth: 0.12, activeArea: .whole, leftEnabled: true, rightEnabled: true, topEnabled: true, bottomEnabled: true) == nil)

        precondition(GestureEngine.classifyCorner(x: 0.05, y: 0.95) == .topLeft)
        precondition(GestureEngine.classifyCorner(x: 0.95, y: 0.05) == .bottomRight)
        precondition(GestureEngine.classifyCorner(x: 0.50, y: 0.50) == nil)

        // Media strip corner margins prevent collisions with corner double-tap actions
        precondition(GestureEngine.classifyMediaStripZone(x: 0.10, cornersEnabled: true) == nil)
        precondition(GestureEngine.classifyMediaStripZone(x: 0.17, cornersEnabled: true) == nil)
        precondition(GestureEngine.classifyMediaStripZone(x: 0.25, cornersEnabled: true) == .previous)
        precondition(GestureEngine.classifyMediaStripZone(x: 0.50, cornersEnabled: true) == .playPause)
        precondition(GestureEngine.classifyMediaStripZone(x: 0.75, cornersEnabled: true) == .next)
        precondition(GestureEngine.classifyMediaStripZone(x: 0.85, cornersEnabled: true) == nil)
        precondition(GestureEngine.classifyMediaStripZone(x: 0.10, cornersEnabled: false) == .previous)

        // Double-tap gating for media strip zones + cross-zone reset
        let firstPrev = GestureEngine.evaluateMediaStripTap(zone: .previous, now: 10.0, previousTap: nil, requireDoubleTap: true)
        precondition(!firstPrev.shouldTrigger && firstPrev.nextTap?.zone == .previous)
        let secondPrev = GestureEngine.evaluateMediaStripTap(zone: .previous, now: 10.25, previousTap: firstPrev.nextTap, requireDoubleTap: true)
        precondition(secondPrev.shouldTrigger && secondPrev.nextTap == nil)
        let crossZone = GestureEngine.evaluateMediaStripTap(zone: .next, now: 10.20, previousTap: firstPrev.nextTap, requireDoubleTap: true)
        precondition(!crossZone.shouldTrigger && crossZone.nextTap?.zone == .next)
        let lateTap = GestureEngine.evaluateMediaStripTap(zone: .previous, now: 10.60, previousTap: firstPrev.nextTap, requireDoubleTap: true)
        precondition(!lateTap.shouldTrigger && lateTap.nextTap?.zone == .previous)
    }

    static func runGestureMath() {
        precondition(GestureEngine.tickInterval == 0.07)
        precondition(GestureEngine.stepMultiplier(preciseSliding: false, fineControlEnabled: true, shiftHeld: false, optionHeld: false) == 1.0)
        precondition(GestureEngine.stepMultiplier(preciseSliding: true, fineControlEnabled: false, shiftHeld: false, optionHeld: false) == 0.5)
        precondition(GestureEngine.stepMultiplier(preciseSliding: true, fineControlEnabled: true, shiftHeld: true, optionHeld: true) == 0.25)

        precondition(GestureEngine.passesModifierGuard(.none, flags: []))
        precondition(!GestureEngine.passesModifierGuard(.option, flags: [.command]))
        precondition(GestureEngine.passesModifierGuard(.fnOrOption, flags: [.function]))

        precondition(GestureEngine.evaluateSlideGate(edge: .top, dx: 0.004, dy: 0.004, strictness: .strict) == .pending)
        precondition(GestureEngine.evaluateSlideGate(edge: .left, dx: 0.0222, dy: 0.0611, strictness: .balanced) == .engage)
        precondition(GestureEngine.evaluateSlideGate(edge: .right, dx: 0.0373, dy: 0.0532, strictness: .balanced) == .cancel)
    }

    static func runShortcutsAndURLs() throws {
        precondition(AppSettings.normalizeURLString("github.com")?.absoluteString == "https://github.com")
        precondition(AppSettings.normalizeURLString("shortcuts://run-shortcut?name=Test")?.absoluteString == "shortcuts://run-shortcut?name=Test")
        precondition(!AppSettings.isValidURLInput("not a domain"))
        precondition(!AppSettings.isValidURLInput("https://"))

        let fourMod = CustomShortcut.from(keyCode: 21, modifierFlags: [.control, .option, .shift, .command], fallbackSymbol: "4")
        precondition(fourMod?.displayString == "⌃⌥⇧⌘4")
        let data = try JSONEncoder().encode(fourMod)
        let decoded = try JSONDecoder().decode(CustomShortcut.self, from: data)
        precondition(decoded == fourMod)
    }

    static func runPresetsAndUpdater() {
        let s = AppSettings()
        let initial = s.captureSnapshot()
        defer { s.restoreSnapshot(initial) }

        s.applyPreset(.bingeWatcher, recordUndo: false)
        s.setCustomURL("https://example.org", for: .topLeft)
        s.markCustomized()
        precondition(s.isCustomPreset)

        s.applyPreset(.study, recordUndo: true)
        precondition(s.customURL(for: .topLeft) == "https://www.youtube.com")
        s.undoLastPresetChange()
        precondition(s.isCustomPreset && s.customURL(for: .topLeft) == "https://example.org")

        precondition(UpdateChecker.isNewer(remote: "v2.1.0", current: "2.0.2"))
        precondition(!UpdateChecker.isNewer(remote: "2.1.0", current: "2.1.0"))
        precondition(!UpdateChecker.canReplaceInPlace(appURL: URL(fileURLWithPath: "/Volumes/Motion Pad/Motion Pad.app")))
    }
}

#if canImport(XCTest)
final class GestureEngineTests: XCTestCase {
    func testEdgeAndCorner() { MotionPadCoreChecks.runEdgeAndCorner() }
    func testGestureMath() { MotionPadCoreChecks.runGestureMath() }
    func testShortcutsAndURLs() throws { try MotionPadCoreChecks.runShortcutsAndURLs() }
    func testPresetsAndUpdater() { MotionPadCoreChecks.runPresetsAndUpdater() }
}
#elseif canImport(Testing)
struct GestureEngineSwiftTests {
    @Test func edgeAndCorner() { MotionPadCoreChecks.runEdgeAndCorner() }
    @Test func gestureMath() { MotionPadCoreChecks.runGestureMath() }
    @Test func shortcutsAndURLs() throws { try MotionPadCoreChecks.runShortcutsAndURLs() }
    @Test func presetsAndUpdater() { MotionPadCoreChecks.runPresetsAndUpdater() }
}
#endif
