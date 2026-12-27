import Foundation
import IOKit.hid

struct Sample: Equatable {
    let down: Bool
    let delta: Int

    static func decode(_ b: [UInt8], id: UInt32) -> Sample? {
        guard id == 1 else { return nil }
        let start: Int
        switch b.count {
        case 9 where b[0] == 1: start = 1
        case 8: start = 0
        default: return nil
        }
        let word = UInt16(b[start+1]) | UInt16(b[start+2]) << 8
        return Sample(down: b[start] & 1 != 0, delta: Int(Int16(bitPattern: word)))
    }
}

struct Encoder {
    var remainder = 0
    var pressed = false
    enum Event: Equatable { case press, release, turn(Int) }
    mutating func feed(_ sample: Sample, ticks: Int) -> [Event] {
        var events = [Event]()
        if sample.down && !pressed { events.append(.press) }
        let unit = max(1, ticks)
        remainder += sample.delta
        let steps = remainder / unit
        remainder %= unit
        if steps != 0 { events.append(.turn(steps)) }
        if pressed && !sample.down { events.append(.release) }
        pressed = sample.down
        return events
    }
}

final class Dial {
    let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
    var status = "Waiting for Surface Dial"
    var receive: (Sample) -> Void = { _ in }
    var reset: () -> Void = {}
    var count = 0
    var lastDelta = 0
    var resolution = 0
    var automaticTicks: Int { max(1, resolution / 24) }

    func start() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerSetDeviceMatching(manager, ["VendorID": 0x045e, "ProductID": 0x091b] as CFDictionary)
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { ptr, _, _, device in
            let dial = Unmanaged<Dial>.fromOpaque(ptr!).takeUnretainedValue()
            dial.status = "Surface Dial connected"
            dial.resolution = 0
            let match = ["UsagePage": 1, "Usage": 0x48] as CFDictionary
            if let elements = IOHIDDeviceCopyMatchingElements(device, match, 0) as? [IOHIDElement] {
                for element in elements where IOHIDElementGetType(element) == kIOHIDElementTypeFeature {
                    let value = UnsafeMutablePointer<Unmanaged<IOHIDValue>>.allocate(capacity: 1)
                    defer { value.deallocate() }
                    if IOHIDDeviceGetValue(device, element, value) == 0 {
                        let n = IOHIDValueGetIntegerValue(value.pointee.takeUnretainedValue())
                        if (1...3600).contains(n) { dial.resolution = n }
                    }
                }
            }
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { ptr, _, _, _ in
            let dial = Unmanaged<Dial>.fromOpaque(ptr!).takeUnretainedValue()
            dial.status = "Waiting for Surface Dial"
            dial.reset()
        }, context)
        IOHIDManagerRegisterInputReportCallback(manager, { ptr, result, _, type, id, bytes, n in
            guard result == 0, type == kIOHIDReportTypeInput else { return }
            let dial = Unmanaged<Dial>.fromOpaque(ptr!).takeUnretainedValue()
            dial.count += 1
            guard let sample = Sample.decode(Array(UnsafeBufferPointer(start: bytes, count: n)), id: id) else {
                if id == 1 { dial.status = "Unexpected report length · \(n)" }
                return
            }
            if sample.delta != 0 { dial.lastDelta = sample.delta }
            dial.receive(sample)
        }, context)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let code = IOHIDManagerOpen(manager, 0)
        if code != 0 { status = "HID unavailable · \(String(UInt32(bitPattern: code), radix: 16))" }
    }
}
