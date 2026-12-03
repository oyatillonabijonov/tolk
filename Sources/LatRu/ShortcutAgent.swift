import AppKit
import Carbon
import Foundation
import LatRuCore
import OSLog

final class ShortcutAgent {
    // Device-specific Shift flags from IOKit's IOLLEvent.h.
    private static let leftShiftMask: UInt64 = 0x0000_0002
    private static let rightShiftMask: UInt64 = 0x0000_0004
    private static let otherModifiers: CGEventFlags = [
        .maskControl, .maskAlternate, .maskCommand, .maskSecondaryFn
    ]
    private static let eventTypes: [CGEventType] = [
        .flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown
    ]

    private let sourceID: String
    private var previousSource: TISInputSource?
    private var gesture = DoubleTap()
    private var tap: CFMachPort?
    private var retry: Timer?
    private var permissionSignal: DispatchSourceSignal?
    private var status: ShortcutStatus?
    private let logger = Logger(subsystem: "org.latru.inputmethod.LatRu", category: "Shortcut")


    init(sourceID: String) {
        self.sourceID = sourceID
    }

    func run() {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        signal(SIGUSR1, SIG_IGN)
        let request = DispatchSource.makeSignalSource(signal: SIGUSR1, queue: .main)
        request.setEventHandler { [weak self] in
            guard let self, self.tap == nil else { return }
            if !CGPreflightListenEventAccess() { _ = CGRequestListenEventAccess() }
            self.connect()
        }
        permissionSignal = request
        request.resume()
        connect()
        app.run()
    }

    private func connect() {
        retry?.invalidate()
        retry = nil
        guard tap == nil else { return }
        guard CGPreflightListenEventAccess() else {
            report(.waitingForPermission)
            retryConnection()
            return
        }

        let mask = Self.eventTypes.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
            eventsOfInterest: mask, callback: { _, type, event, pointer in
                if let pointer {
                    Unmanaged<ShortcutAgent>.fromOpaque(pointer).takeUnretainedValue().receive(type, event: event)
                }
                return Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ), let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0) else {
            report(.unavailable)
            retryConnection()
            return
        }

        tap = eventTap
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: eventTap, enable: true)
        report(.ready)
    }

    private func report(_ nextStatus: ShortcutStatus) {
        guard status != nextStatus else { return }
        do {
            try nextStatus.save()
            status = nextStatus
        } catch {
            logger.error("Could not save shortcut status: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func retryConnection() {
        retry = Timer.scheduledTimer(withTimeInterval: 5, repeats: false) { [weak self] _ in
            self?.connect()
        }
        retry?.tolerance = 1
    }

    private func receive(_ type: CGEventType, event: CGEvent) {
        let timestamp = Double(event.timestamp) / 1_000_000_000
        let gestureEvent: DoubleTap.Event
        if type == .flagsChanged, event.getIntegerValueField(.keyboardEventKeycode) == kVK_RightShift,
           event.flags.intersection(Self.otherModifiers).isEmpty, event.flags.rawValue & Self.leftShiftMask == 0 {
            let isDown = event.flags.rawValue & Self.rightShiftMask != 0 || event.flags.contains(.maskShift)
            gestureEvent = isDown ? .press : .release
        } else {
            gestureEvent = .interrupt
        }
        if gesture.receive(gestureEvent, at: timestamp) { toggle() }

        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput, let tap {
            if CGPreflightListenEventAccess() {
                CGEvent.tapEnable(tap: tap, enable: true)
            } else {
                CFMachPortInvalidate(tap)
                self.tap = nil
                connect()
            }
        }
    }

    private func toggle() {
        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return }
        if Self.identifier(of: current) == sourceID {
            if let previousSource, TISSelectInputSource(previousSource) == noErr { return }
            if let latin = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue() {
                TISSelectInputSource(latin)
            }
        } else if let russian = installedSource(),
                  TISEnableInputSource(russian) == noErr,
                  TISSelectInputSource(russian) == noErr {
            previousSource = current
        }
    }

    private func installedSource() -> TISInputSource? {
        let filter = [kTISPropertyInputSourceID as String: sourceID] as CFDictionary
        guard let sources = TISCreateInputSourceList(filter, true)?.takeRetainedValue(),
              CFArrayGetCount(sources) > 0, let source = CFArrayGetValueAtIndex(sources, 0) else { return nil }
        return Unmanaged<TISInputSource>.fromOpaque(source).takeUnretainedValue()
    }

    private static func identifier(of source: TISInputSource) -> String? {
        guard let value = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return nil }
        return Unmanaged<CFString>.fromOpaque(value).takeUnretainedValue() as String
    }
}
