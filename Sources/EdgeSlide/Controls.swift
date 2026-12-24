import CMultitouch
import CoreAudio
import CoreGraphics

/// Something a slide can adjust. To add an action, conform to this and assign
/// it to an edge in `SlideController`.
protocol LevelControl {
    var symbols: (low: String, high: String) { get }
    /// The current 0...1 level, or nil if it can't be adjusted right now.
    func read() -> Double?
    /// `rising` is true when the finger is sliding up.
    func write(_ value: Double, rising: Bool)
}

struct BrightnessControl: LevelControl {
    let symbols = (low: "sun.min.fill", high: "sun.max.fill")

    func read() -> Double? {
        guard let display = builtInDisplay() else { return nil }
        var value: Float = 0
        return es_brightness_get(display, &value) ? Double(value) : nil
    }

    func write(_ value: Double, rising: Bool) {
        guard let display = builtInDisplay() else { return }
        _ = es_brightness_set(display, Float(value))
    }

    /// Nil when the built-in display is off, such as with the lid closed.
    private func builtInDisplay() -> CGDirectDisplayID? {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(16, &displays, &count) == .success else { return nil }
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 && CGDisplayIsAsleep($0) == 0 }
    }
}

struct VolumeControl: LevelControl {
    let symbols = (low: "speaker.fill", high: "speaker.wave.3.fill")

    // 'vmvc': the same combined volume the system's own slider uses.
    private static let volume = address(0x766D_7663)
    private static let mute = address(kAudioDevicePropertyMute)

    func read() -> Double? {
        guard let device = outputDevice(), isSettable(device, Self.volume) else { return nil }
        var value: Float32 = 0
        return get(device, Self.volume, &value) ? Double(value) : nil
    }

    func write(_ value: Double, rising: Bool) {
        guard let device = outputDevice() else { return }
        if rising, isSettable(device, Self.mute) {
            var muted: UInt32 = 0
            if get(device, Self.mute, &muted), muted != 0 { set(device, Self.mute, UInt32(0)) }
        }
        set(device, Self.volume, Float32(value))
    }

    private func outputDevice() -> AudioObjectID? {
        var device = AudioObjectID(kAudioObjectUnknown)
        let selector = Self.address(kAudioHardwarePropertyDefaultOutputDevice, scope: kAudioObjectPropertyScopeGlobal)
        guard get(AudioObjectID(kAudioObjectSystemObject), selector, &device),
              device != kAudioObjectUnknown else { return nil }
        return device
    }

    private static func address(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeOutput
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private func isSettable(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> Bool {
        var address = address
        var settable: DarwinBoolean = false
        return AudioObjectHasProperty(object, &address)
            && AudioObjectIsPropertySettable(object, &address, &settable) == noErr && settable.boolValue
    }

    private func get<T: BitwiseCopyable>(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, _ value: inout T) -> Bool {
        var address = address
        var size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr
    }

    private func set<T: BitwiseCopyable>(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, _ value: T) {
        var address = address
        var value = value
        AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<T>.size), &value)
    }
}
