import AppKit
import Carbon.HIToolbox
import Foundation

@MainActor
final class GlobalHotKeyManager {
    static let shared = GlobalHotKeyManager()

    private var eventHandler: EventHandlerRef?
    private var hotKeyRefs: [EventHotKeyRef?] = []
    private var didInstallHandler = false
    var toggleHandler: (() -> Void)?

    private init() {}

    func registerDefaultHotKeys() {
        registerHotKeys(enableF4: true, enableCommandOptionSpace: true)
    }

    func registerHotKeys(enableF4: Bool, enableCommandOptionSpace: Bool) {
        installHandlerIfNeeded()
        unregisterHotKeys()

        if enableCommandOptionSpace {
            registerHotKey(keyCode: UInt32(kVK_Space), modifiers: UInt32(cmdKey | optionKey), id: 1)
        }

        if enableF4 {
            registerHotKey(keyCode: UInt32(kVK_F4), modifiers: 0, id: 2)
        }
    }

    private func installHandlerIfNeeded() {
        guard !didInstallHandler else {
            return
        }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ -> OSStatus in
                guard let event else {
                    return noErr
                }

                var hotKeyID = EventHotKeyID()
                GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )

                DispatchQueue.main.async {
                    GlobalHotKeyManager.shared.toggleLaunchGrid()
                }

                return noErr
            },
            1,
            &eventType,
            nil,
            &eventHandler
        )

        guard status == noErr else {
            NSLog("LaunchGrid failed to install hotkey handler: \(status)")
            return
        }

        didInstallHandler = true
    }

    private func unregisterHotKeys() {
        for hotKeyRef in hotKeyRefs {
            if let hotKeyRef {
                UnregisterEventHotKey(hotKeyRef)
            }
        }
        hotKeyRefs = []
    }

    private func registerHotKey(keyCode: UInt32, modifiers: UInt32, id: UInt32) {
        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(
            signature: OSType(UInt32(bigEndianFourCharCode("LGrd"))),
            id: id
        )

        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        if status == noErr {
            hotKeyRefs.append(hotKeyRef)
        } else {
            NSLog("LaunchGrid failed to register hotkey \(id): \(status)")
        }
    }

    func toggleLaunchGrid() {
        if let toggleHandler {
            toggleHandler()
            return
        }

        let visibleWindows = NSApp.windows.filter { $0.isVisible }

        if NSApp.isActive, !visibleWindows.isEmpty {
            NSApp.hide(nil)
            return
        }

        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)

        guard let window = NSApp.windows.first else {
            return
        }

        window.makeKeyAndOrderFront(nil)
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
    }
}

private func bigEndianFourCharCode(_ string: String) -> FourCharCode {
    var result: FourCharCode = 0
    for scalar in string.unicodeScalars.prefix(4) {
        result = (result << 8) + FourCharCode(scalar.value)
    }
    return result
}
