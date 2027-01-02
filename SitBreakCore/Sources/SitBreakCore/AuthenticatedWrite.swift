import Foundation

/// Command payload plus counter and truncated HMAC. Fits default ATT (20 bytes).
public struct AuthenticatedWrite: Equatable, Sendable {
    public var payload: Data
    public var counter: UInt32
    public var tag: Data

    public static let tagLength = MessageAuthenticator.tagLength
    public static let counterLength = 4
    public static var trailerLength: Int { tagLength + counterLength }

    public init(payload: Data, counter: UInt32, tag: Data) {
        self.payload = payload
        self.counter = counter
        self.tag = tag
    }

    public func encode() -> Data {
        var data = payload
        var little = counter.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        data.append(tag)
        return data
    }

    public static func decode(_ data: Data) throws -> AuthenticatedWrite {
        guard data.count > trailerLength else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        let payload = Data(data.dropLast(trailerLength))
        let trailer = data.suffix(trailerLength)
        let counterBytes = Array(trailer.prefix(counterLength))
        let counter = UInt32(counterBytes[0])
            | UInt32(counterBytes[1]) << 8
            | UInt32(counterBytes[2]) << 16
            | UInt32(counterBytes[3]) << 24
        let tag = Data(trailer.suffix(tagLength))
        return AuthenticatedWrite(payload: payload, counter: counter, tag: tag)
    }

    public static func seal(
        payload: Data,
        nonce: Data,
        counter: UInt32,
        authenticator: MessageAuthenticator
    ) -> Data {
        let packet = AuthenticatedWrite(
            payload: payload,
            counter: counter,
            tag: authenticator.tag(payload: payload, nonce: nonce, counter: counter)
        )
        return packet.encode()
    }

    public static func open(
        data: Data,
        nonce: Data,
        authenticator: MessageAuthenticator,
        replay: inout ReplayGuard
    ) throws -> Data {
        let packet = try decode(data)
        guard authenticator.verify(
            payload: packet.payload,
            nonce: nonce,
            counter: packet.counter,
            tag: packet.tag
        ) else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        guard replay.accept(packet.counter) else {
            throw SitBreakBLEProtocol.CodecError.replayed
        }
        return packet.payload
    }
}
