import CMultitouch
import CoreGraphics
import Foundation

/// Holds the cursor still while a finger is sliding, or may be about to.
final class CursorFreezer {
    private var tap: CFMachPort?
    private var anchor: CGPoint?
    private var isHidden = false

    init() {
        // Freezing the cursor is otherwise reserved for the frontmost app.
        if !es_allow_background_cursor_control() { NSLog("EdgeSlide: background cursor control unavailable") }
    }

    func freeze() {
        guard anchor == nil, let position = CGEvent(source: nil)?.location else { return }
        anchor = position
        CGAssociateMouseAndMouseCursorPosition(0)
        // Without Accessibility permission there is no tap: the cursor is still
        // held, but apps under it may see small movements.
        if tap == nil { tap = makeTap() }
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    }

    /// Puts the cursor back where it was. Call on every touch frame.
    ///
    /// Always warps: while the tap is dropping events, the reported position
    /// can stay put even though the cursor on screen is moving.
    func hold() {
        if let anchor { CGWarpMouseCursorPosition(anchor) }
    }

    /// Hides the frozen cursor until `release()`.
    func hide() {
        guard anchor != nil, !isHidden else { return }
        isHidden = CGDisplayHideCursor(CGMainDisplayID()) == .success
    }

    func release() {
        guard anchor != nil else { return }
        hold()
        anchor = nil
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        // Must follow any warp: it also cancels the brief freeze a warp causes.
        CGAssociateMouseAndMouseCursorPosition(1)
        if isHidden {
            CGDisplayShowCursor(CGMainDisplayID())
            isHidden = false
        }
    }

    private func makeTap() -> CFMachPort? {
        let types: [CGEventType] = [.mouseMoved, .leftMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | 1 << $1.rawValue }
        let callback: CGEventTapCallBack = { _, type, event, context in
            let freezer = Unmanaged<CursorFreezer>.fromOpaque(context!).takeUnretainedValue()
            guard freezer.anchor != nil else { return Unmanaged.passUnretained(event) }
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let tap = freezer.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                return Unmanaged.passUnretained(event)
            }
            return nil
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        return tap
    }
}
