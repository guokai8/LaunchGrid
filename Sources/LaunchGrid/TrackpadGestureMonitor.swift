import AppKit
import Foundation

@MainActor
final class TrackpadGestureMonitor {
    static let shared = TrackpadGestureMonitor()

    private var localMonitor: Any?
    private var globalMonitor: Any?
    private var accumulatedMagnification: CGFloat = 0
    private var lastTriggerAt = Date.distantPast
    private var isEnabled = false
    private var sensitivity: CGFloat = 0.34

    var openHandler: (() -> Void)?
    var closeHandler: (() -> Void)?

    private init() {}

    func update(isEnabled: Bool, sensitivity: Double) {
        self.isEnabled = isEnabled
        self.sensitivity = CGFloat(min(max(sensitivity, 0.18), 0.70))

        if isEnabled {
            install()
        } else {
            stop()
        }
    }

    private func install() {
        guard localMonitor == nil, globalMonitor == nil else {
            return
        }

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.beginGesture, .endGesture, .magnify]) { [weak self] event in
            Task { @MainActor in
                self?.handle(event)
            }
            return event
        }

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.beginGesture, .endGesture, .magnify]) { [weak self] event in
            Task { @MainActor in
                self?.handle(event)
            }
        }
    }

    private func stop() {
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
        }
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
        }
        localMonitor = nil
        globalMonitor = nil
        accumulatedMagnification = 0
    }

    private func handle(_ event: NSEvent) {
        guard isEnabled else {
            return
        }

        switch event.type {
        case .beginGesture:
            accumulatedMagnification = 0
        case .magnify:
            accumulatedMagnification += event.magnification
            triggerIfNeeded()
        case .endGesture:
            accumulatedMagnification = 0
        default:
            break
        }
    }

    private func triggerIfNeeded() {
        let now = Date()
        guard now.timeIntervalSince(lastTriggerAt) > 0.8 else {
            return
        }

        if accumulatedMagnification <= -sensitivity {
            lastTriggerAt = now
            accumulatedMagnification = 0
            openHandler?()
        } else if accumulatedMagnification >= sensitivity {
            lastTriggerAt = now
            accumulatedMagnification = 0
            closeHandler?()
        }
    }
}
