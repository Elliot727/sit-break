import Foundation

extension UUID {
    /// 16-byte wire form for the Mac ID characteristic.
    public var sitBreakBytes: Data {
        let bytes = uuid
        return Data([
            bytes.0, bytes.1, bytes.2, bytes.3,
            bytes.4, bytes.5, bytes.6, bytes.7,
            bytes.8, bytes.9, bytes.10, bytes.11,
            bytes.12, bytes.13, bytes.14, bytes.15,
        ])
    }

    public init?(sitBreakBytes data: Data) {
        guard data.count == 16 else { return nil }
        self = UUID(uuid: (
            data[0], data[1], data[2], data[3],
            data[4], data[5], data[6], data[7],
            data[8], data[9], data[10], data[11],
            data[12], data[13], data[14], data[15]
        ))
    }
}
