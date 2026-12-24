import AppKit
import CMultitouch
import EdgeSlideCore
import IOKit

/// Streams touches from every connected trackpad, following connects,
/// disconnects and wake. Everything except the raw callback runs on the main thread.
final class TrackpadMonitor {
    struct Trackpad {
        let device: MTDevice
        let width: Double
        let height: Double
    }

    var onFrame: ((Trackpad, [Contact]) -> Void)?
    /// Called with the new list just before touches start arriving from it.
    var onDevicesChanged: (([Trackpad]) -> Void)?

    private(set) var trackpads: [Trackpad] = []
    private var devices: CFArray?
    private var running = false
    private var pendingReload: DispatchWorkItem?
    private var notificationPort: IONotificationPortRef?

    /// The C callback carries no context, so it needs a global route back.
    private static weak var shared: TrackpadMonitor?

    private static let callback: MTFrameCallback = { device, touches, count, _, _ in
        let raw = UnsafeBufferPointer(start: touches, count: count)
        // 3 and 4 are fingers in contact; other states are hovering or lifting.
        let contacts = raw.filter { $0.state == 3 || $0.state == 4 }.map {
            Contact(id: Int($0.identifier), x: Double($0.normalized.position.x), y: Double($0.normalized.position.y))
        }
        let key = UInt(bitPattern: device)
        DispatchQueue.main.async { TrackpadMonitor.shared?.receive(key, contacts) }
    }

    init() {
        Self.shared = self
        watchForDevices()
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.scheduleReload() }
    }

    func start() {
        guard !running else { return }
        running = true
        reload()
    }

    func stop() {
        running = false
        pendingReload?.cancel()
        closeDevices()
        onDevicesChanged?([])
    }

    private func receive(_ key: UInt, _ contacts: [Contact]) {
        guard let trackpad = trackpads.first(where: { UInt(bitPattern: $0.device) == key }) else { return }
        onFrame?(trackpad, contacts.map {
            Contact(id: $0.id, x: $0.x * trackpad.width, y: $0.y * trackpad.height)
        })
    }

    private func reload() {
        closeDevices()
        guard running, let list = es_devices_create() else { return }
        devices = list
        for index in 0..<CFArrayGetCount(list) {
            guard let device = CFArrayGetValueAtIndex(list, index) else { continue }
            var width: Int32 = 0, height: Int32 = 0
            // Magic Mouse is a multitouch device too, but far narrower than any trackpad.
            guard es_device_surface(device, &width, &height), width >= 10_000 else { continue }
            trackpads.append(Trackpad(device: device, width: Double(width) / 100, height: Double(height) / 100))
        }
        onDevicesChanged?(trackpads)
        for trackpad in trackpads where !es_device_start(trackpad.device, Self.callback) {
            NSLog("EdgeSlide: could not start a trackpad")
        }
    }

    private func closeDevices() {
        for trackpad in trackpads { es_device_stop(trackpad.device, Self.callback) }
        trackpads = []
        // The framework's thread may still be finishing a frame, so release late.
        if let old = devices {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withExtendedLifetime(old) {} }
        }
        devices = nil
    }

    /// Waits for the hardware to settle, and merges bursts of notifications.
    private func scheduleReload() {
        guard running else { return }
        pendingReload?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.reload() }
        pendingReload = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
    }

    private func watchForDevices() {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        notificationPort = port
        IONotificationPortSetDispatchQueue(port, .main)
        let changed: IOServiceMatchingCallback = { context, iterator in
            TrackpadMonitor.drain(iterator)
            Unmanaged<TrackpadMonitor>.fromOpaque(context!).takeUnretainedValue().scheduleReload()
        }
        for event in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator: io_iterator_t = 0
            IOServiceAddMatchingNotification(
                port, event, IOServiceMatching("AppleMultitouchDevice"), changed,
                Unmanaged.passUnretained(self).toOpaque(), &iterator)
            // Draining arms the notification.
            Self.drain(iterator)
        }
    }

    private static func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
    }
}
