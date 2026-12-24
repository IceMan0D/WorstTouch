import AppKit
import EdgeSlideCore

/// A slim vertical level bar shown beside the screen edge being controlled.
final class LevelHUD {
    private static let size = NSSize(width: 44, height: 200)
    private static let margin: CGFloat = 24

    private let panel: NSPanel
    private let bar = BarView(frame: NSRect(origin: .zero, size: LevelHUD.size))
    private var hideWork: DispatchWorkItem?

    init() {
        panel = NSPanel(contentRect: bar.frame, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .screenSaver
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let background = NSVisualEffectView(frame: bar.frame)
        background.material = .hudWindow
        background.state = .active
        background.blendingMode = .behindWindow
        background.maskImage = NSImage(size: Self.size, flipped: false) {
            NSBezierPath(roundedRect: $0, xRadius: 14, yRadius: 14).fill()
            return true
        }
        background.addSubview(bar)
        panel.contentView = background
    }

    func show(_ value: Double, symbols: (low: String, high: String), edge: Edge) {
        hideWork?.cancel()
        bar.value = value
        bar.symbol = value < 0.5 ? symbols.low : symbols.high
        if !panel.isVisible || panel.alphaValue < 1 {
            place(at: edge)
            NSAnimationContext.runAnimationGroup {
                $0.duration = 0
                panel.animator().alphaValue = 1
            }
            panel.orderFrontRegardless()
        }
    }

    func hideSoon() {
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.fadeOut() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    private func fadeOut() {
        NSAnimationContext.runAnimationGroup({
            $0.duration = 0.2
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            // A new slide may have started during the fade.
            if let panel = self?.panel, panel.alphaValue == 0 { panel.orderOut(nil) }
        })
    }

    private func place(at edge: Edge) {
        let mouse = NSEvent.mouseLocation
        guard let frame = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame else { return }
        let x = edge == .left ? frame.minX + Self.margin : frame.maxX - Self.margin - Self.size.width
        panel.setFrameOrigin(NSPoint(x: x, y: frame.midY - Self.size.height / 2))
    }
}

private final class BarView: NSView {
    var value = 0.0 { didSet { needsDisplay = true } }
    var symbol = "" { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        let track = NSRect(x: bounds.midX - 4, y: 44, width: 8, height: bounds.height - 60)
        NSColor.labelColor.withAlphaComponent(0.18).setFill()
        NSBezierPath(roundedRect: track, xRadius: 4, yRadius: 4).fill()

        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: track, xRadius: 4, yRadius: 4).addClip()
        NSColor.labelColor.setFill()
        NSRect(x: track.minX, y: track.minY, width: track.width, height: track.height * value).fill()
        NSGraphicsContext.restoreGraphicsState()

        let configuration = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            .applying(.init(paletteColors: [.labelColor]))
        if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration) {
            image.draw(at: NSPoint(x: bounds.midX - image.size.width / 2, y: 24 - image.size.height / 2),
                       from: .zero, operation: .sourceOver, fraction: 1)
        }
    }
}
