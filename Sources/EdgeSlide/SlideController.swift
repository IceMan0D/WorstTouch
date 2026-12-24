import AppKit
import CMultitouch
import EdgeSlideCore

/// Turns slides on any trackpad into level changes.
final class SlideController {
    private struct Slide {
        let device: MTDevice
        let edge: Edge
        let control: LevelControl
        var level: Level
    }

    let monitor = TrackpadMonitor()
    var vibrates = true

    private let tuning = Tuning()
    private let controls: [Edge: LevelControl] = [.left: BrightnessControl(), .right: VolumeControl()]
    private let cursor = CursorFreezer()
    private let hud = LevelHUD()
    private var recognizers: [MTDevice: SlideRecognizer] = [:]
    private var actuators: [MTDevice: CFTypeRef] = [:]
    /// Only one trackpad controls at a time: the first to start a slide.
    private var slide: Slide?
    /// The trackpad whose finger is holding the cursor still.
    private var cursorHolder: MTDevice?
    private var lastHolderFrame: TimeInterval = 0
    private var watchdog: Timer?

    init() {
        monitor.onDevicesChanged = { [weak self] in self?.devicesChanged($0) }
        monitor.onFrame = { [weak self] in self?.handle($0, $1) }
    }

    private func devicesChanged(_ trackpads: [TrackpadMonitor.Trackpad]) {
        endSlide()
        releaseCursor()
        actuators.values.forEach(es_actuator_close)
        actuators = [:]
        recognizers = [:]
        for trackpad in trackpads {
            recognizers[trackpad.device] = SlideRecognizer(width: trackpad.width, tuning: tuning)
            actuators[trackpad.device] = es_actuator_open(trackpad.device)
        }
    }

    private func handle(_ trackpad: TrackpadMonitor.Trackpad, _ contacts: [Contact]) {
        let device = trackpad.device
        defer { updateCursor(for: device) }
        // A held button means the user is clicking or dragging something.
        if slide == nil, NSEvent.pressedMouseButtons != 0 { recognizers[device]?.cancel() }
        let event = recognizers[device]?.update(contacts, at: now)
        let isOwner = slide?.device == device

        switch event {
        case .began(let edge):
            guard slide == nil, let control = controls[edge], let value = control.read() else {
                recognizers[device]?.cancel()
                return
            }
            begin(Slide(device: device, edge: edge, control: control,
                        level: Level(value, tuning: tuning)))
        case .moved(let distance) where isOwner:
            move(by: distance)
        case .ended where isOwner:
            endSlide()
        default:
            break
        }
    }

    private func begin(_ new: Slide) {
        slide = new
        vibrate(new.device)
        hud.show(new.level.value, symbols: new.control.symbols, edge: new.edge)
    }

    /// Holds the cursor from the moment a finger lands at an edge, and lets go
    /// as soon as the finger lifts or turns out not to be sliding.
    private func updateCursor(for device: MTDevice) {
        if recognizers[device]?.isTracking == true {
            if cursorHolder == nil { holdCursor(for: device) }
            guard cursorHolder == device else { return }
            lastHolderFrame = now
            cursor.hold()
            if slide?.device == device { cursor.hide() }
        } else if cursorHolder == device {
            releaseCursor()
        }
    }

    private func holdCursor(for device: MTDevice) {
        cursorHolder = device
        cursor.freeze()
        // Never leave the cursor frozen if touches stop arriving.
        watchdog = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, self.now - self.lastHolderFrame > 1 else { return }
            self.recognizers[device]?.cancel()
            if self.slide?.device == device { self.endSlide() }
            self.releaseCursor()
        }
    }

    private func releaseCursor() {
        watchdog?.invalidate()
        watchdog = nil
        cursorHolder = nil
        cursor.release()
    }

    private func move(by distance: Double) {
        guard distance != 0, var current = slide else { return }
        let old = current.level.value
        let feedback = current.level.slide(by: distance)
        slide = current
        // Sliding up at 100% still writes, so that it unmutes.
        if current.level.value != old || distance > 0 {
            current.control.write(current.level.value, rising: distance > 0)
        }
        hud.show(current.level.value, symbols: current.control.symbols, edge: current.edge)
        if feedback != nil { vibrate(current.device) }
    }

    private func vibrate(_ device: MTDevice) {
        guard vibrates, let actuator = actuators[device] else { return }
        // 6 is a strong click; lighter patterns are hard to feel while the finger moves.
        _ = es_actuator_tick(actuator, 6)
    }

    private func endSlide() {
        guard slide != nil else { return }
        slide = nil
        hud.hideSoon()
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
}
