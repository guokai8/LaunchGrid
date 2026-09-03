import AppKit
import Foundation

enum HotCornerGeometry {
    static let threshold: CGFloat = 34
    private static let sharedInset: CGFloat = 2

    static func isMouse(
        _ point: NSPoint,
        in corner: HotCorner,
        screenFrame: NSRect,
        otherScreenFrames: [NSRect]
    ) -> Bool {
        guard isInsideThreshold(point, corner: corner, screenFrame: screenFrame) else {
            return false
        }
        return isPhysicalCorner(corner, screenFrame: screenFrame, otherScreenFrames: otherScreenFrames)
    }

    static func isPhysicalCorner(
        _ corner: HotCorner,
        screenFrame: NSRect,
        otherScreenFrames: [NSRect]
    ) -> Bool {
        !otherScreenFrames.contains { otherFrame in
            switch corner {
            case .topLeft:
                let leftPoint = NSPoint(x: screenFrame.minX - 1, y: screenFrame.maxY - sharedInset)
                let topPoint = NSPoint(x: screenFrame.minX + sharedInset, y: screenFrame.maxY + 1)
                return otherFrame.contains(leftPoint) || otherFrame.contains(topPoint)
            case .topRight:
                let rightPoint = NSPoint(x: screenFrame.maxX + 1, y: screenFrame.maxY - sharedInset)
                let topPoint = NSPoint(x: screenFrame.maxX - sharedInset, y: screenFrame.maxY + 1)
                return otherFrame.contains(rightPoint) || otherFrame.contains(topPoint)
            case .bottomLeft:
                let leftPoint = NSPoint(x: screenFrame.minX - 1, y: screenFrame.minY + sharedInset)
                let bottomPoint = NSPoint(x: screenFrame.minX + sharedInset, y: screenFrame.minY - 1)
                return otherFrame.contains(leftPoint) || otherFrame.contains(bottomPoint)
            case .bottomRight:
                let rightPoint = NSPoint(x: screenFrame.maxX + 1, y: screenFrame.minY + sharedInset)
                let bottomPoint = NSPoint(x: screenFrame.maxX - sharedInset, y: screenFrame.minY - 1)
                return otherFrame.contains(rightPoint) || otherFrame.contains(bottomPoint)
            }
        }
    }

    private static func isInsideThreshold(_ point: NSPoint, corner: HotCorner, screenFrame: NSRect) -> Bool {
        switch corner {
        case .topLeft:
            return point.x <= screenFrame.minX + threshold && point.y >= screenFrame.maxY - threshold
        case .topRight:
            return point.x >= screenFrame.maxX - threshold && point.y >= screenFrame.maxY - threshold
        case .bottomLeft:
            return point.x <= screenFrame.minX + threshold && point.y <= screenFrame.minY + threshold
        case .bottomRight:
            return point.x >= screenFrame.maxX - threshold && point.y <= screenFrame.minY + threshold
        }
    }
}

@MainActor
final class HotCornerMonitor {
    static let shared = HotCornerMonitor()

    private enum Timing {
        static let fallbackPollInterval: TimeInterval = 0.05
        static let triggerCooldown: TimeInterval = 0.25
        static let immediateThreshold: TimeInterval = 0.005
    }

    private var fallbackTimer: Timer?
    private var triggerTimer: Timer?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var lastOpenTriggerAt = Date.distantPast
    private var lastCloseTriggerAt = Date.distantPast
    private var openEnabled = false
    private var closeEnabled = false
    private var openCorner: HotCorner = .topLeft
    private var closeCorner: HotCorner = .bottomLeft
    private var triggerDelay: TimeInterval = 0.04
    private var activeCandidate: CornerCandidate?
    private var triggeredPhysicalKey: String?
    var openHandler: (() -> Void)?
    var closeHandler: (() -> Void)?
    var prefersCloseAction: (() -> Bool)?

    private init() {}

    func update(
        openEnabled: Bool,
        openCorner: HotCorner,
        closeEnabled: Bool,
        closeCorner: HotCorner,
        triggerDelay: TimeInterval
    ) {
        self.openEnabled = openEnabled
        self.openCorner = openCorner
        self.closeEnabled = closeEnabled
        self.closeCorner = closeCorner
        self.triggerDelay = min(max(triggerDelay, 0.0), 1.20)
        activeCandidate = nil
        triggerTimer?.invalidate()
        triggerTimer = nil

        if openEnabled || closeEnabled {
            start()
            handlePointerActivity()
        } else {
            stop()
        }
    }

    private func start() {
        installMouseMonitorsIfNeeded()

        guard fallbackTimer == nil else {
            return
        }

        let timer = Timer(timeInterval: Timing.fallbackPollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.handlePointerActivity()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        fallbackTimer = timer
    }

    private func stop() {
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        triggerTimer?.invalidate()
        triggerTimer = nil
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
        activeCandidate = nil
        triggeredPhysicalKey = nil
    }

    private func installMouseMonitorsIfNeeded() {
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]

        if globalMouseMonitor == nil {
            globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
                Task { @MainActor in
                    self?.handlePointerActivity()
                }
            }
        }

        if localMouseMonitor == nil {
            localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
                Task { @MainActor in
                    self?.handlePointerActivity()
                }
                return event
            }
        }
    }

    private func handlePointerActivity() {
        guard openEnabled || closeEnabled else {
            return
        }

        let mouse = NSEvent.mouseLocation
        let activeScreen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let screen = activeScreen,
              let candidate = candidate(at: mouse, on: screen) else {
            activeCandidate = nil
            triggeredPhysicalKey = nil
            triggerTimer?.invalidate()
            triggerTimer = nil
            return
        }

        guard triggeredPhysicalKey != candidate.physicalKey else {
            return
        }

        let now = Date()
        if activeCandidate?.key != candidate.key {
            activeCandidate = CornerCandidate(
                action: candidate.action,
                corner: candidate.corner,
                screenID: candidate.screenID,
                enteredAt: now
            )
            scheduleTrigger(for: candidate, at: now)
            return
        }

        guard let activeCandidate,
              now.timeIntervalSince(activeCandidate.enteredAt) >= triggerDelay else {
            return
        }

        fire(activeCandidate, at: now)
    }

    private func scheduleTrigger(for candidate: CornerCandidate, at now: Date) {
        triggerTimer?.invalidate()
        triggerTimer = nil

        guard triggerDelay > Timing.immediateThreshold else {
            fire(candidate, at: now)
            return
        }

        let timer = Timer(timeInterval: triggerDelay, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.fireActiveCandidateIfStillValid(candidate)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        triggerTimer = timer
    }

    private func fireActiveCandidateIfStillValid(_ expected: CornerCandidate) {
        guard let activeCandidate,
              activeCandidate.key == expected.key else {
            return
        }

        let mouse = NSEvent.mouseLocation
        let activeScreen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let screen = activeScreen,
              let currentCandidate = candidate(at: mouse, on: screen),
              currentCandidate.key == expected.key else {
            self.activeCandidate = nil
            triggeredPhysicalKey = nil
            return
        }

        fire(activeCandidate, at: Date())
    }

    private func fire(_ candidate: CornerCandidate, at now: Date) {
        triggerTimer?.invalidate()
        triggerTimer = nil

        switch candidate.action {
        case .open:
            guard now.timeIntervalSince(lastOpenTriggerAt) > Timing.triggerCooldown else {
                return
            }
            lastOpenTriggerAt = now
            self.activeCandidate = nil
            triggeredPhysicalKey = candidate.physicalKey
            openHandler?()
        case .close:
            guard now.timeIntervalSince(lastCloseTriggerAt) > Timing.triggerCooldown else {
                return
            }
            lastCloseTriggerAt = now
            self.activeCandidate = nil
            triggeredPhysicalKey = candidate.physicalKey
            closeHandler?()
        }
    }

    private func candidate(at point: NSPoint, on screen: NSScreen) -> CornerCandidate? {
        let frame = screen.frame
        let screenID = screen.displayID

        let isOpenCorner = openEnabled && isMouse(point, in: openCorner, screenFrame: frame, screen: screen)
        let isCloseCorner = closeEnabled && isMouse(point, in: closeCorner, screenFrame: frame, screen: screen)

        if isOpenCorner && isCloseCorner {
            return CornerCandidate(
                action: prefersCloseAction?() == true ? .close : .open,
                corner: openCorner,
                screenID: screenID,
                enteredAt: Date()
            )
        }

        if isOpenCorner {
            return CornerCandidate(action: .open, corner: openCorner, screenID: screenID, enteredAt: Date())
        }

        if isCloseCorner {
            return CornerCandidate(action: .close, corner: closeCorner, screenID: screenID, enteredAt: Date())
        }

        return nil
    }

    private func isMouse(_ point: NSPoint, in corner: HotCorner, screenFrame: NSRect, screen: NSScreen) -> Bool {
        HotCornerGeometry.isMouse(
            point,
            in: corner,
            screenFrame: screenFrame,
            otherScreenFrames: NSScreen.screens.filter { $0 !== screen }.map(\.frame)
        )
    }
}

private enum HotCornerAction {
    case open
    case close
}

private struct CornerCandidate {
    let action: HotCornerAction
    let corner: HotCorner
    let screenID: UInt32?
    let enteredAt: Date

    var key: String {
        "\(action)-\(corner.rawValue)-\(screenID ?? 0)"
    }

    var physicalKey: String {
        "\(corner.rawValue)-\(screenID ?? 0)"
    }
}
