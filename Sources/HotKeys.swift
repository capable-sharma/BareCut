import AppKit
import Carbon.HIToolbox

/// Shortcuts that work in every app, but only while a recording runs. They need no extra permission.
enum HotKeys {
    static var actions: [UInt32: () -> Void] = [:]
    private static var active: [UInt32: EventHotKeyRef] = [:]
    private static var ready = false

    static func add(_ id: UInt32, key: Int, parts: Int = controlKey | cmdKey, action: @escaping () -> Void) {
        if !ready {
            var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
                var pressed = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &pressed)
                let id = pressed.id
                DispatchQueue.main.async { HotKeys.actions[id]?() }
                return noErr
            }, 1, &kind, nil, nil)
            ready = true
        }
        actions[id] = action
        var ref: EventHotKeyRef?
        let result = RegisterEventHotKey(UInt32(key), UInt32(parts), EventHotKeyID(signature: OSType(0x4243_7574), id: id), GetApplicationEventTarget(), 0, &ref)
        if let ref { active[id] = ref } else { Log.write("shortcut \(id) is taken by another app (\(result))") }
    }
    static func remove(_ id: UInt32) {
        if let ref = active.removeValue(forKey: id) { UnregisterEventHotKey(ref) }
        actions[id] = nil
    }
    static func removeAll() {
        active.values.forEach { UnregisterEventHotKey($0) }
        active = [:]; actions = [:]
    }
}
