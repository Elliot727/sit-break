import CoreBluetooth
import CryptoKit
import Foundation
import SitBreakCore

extension BreakPeripheral {
    nonisolated func handleWrite(_ request: CBATTRequest, on peripheral: CBPeripheralManager) -> MacBLEWriteEvent? {
        let uuid = request.characteristic.uuid
        let data = request.value ?? Data()
        let central = request.central.identifier
        if uuid == CBUUID(nsuuid: SitBreakBLEProtocol.pairingCharacteristicUUID) {
            let result = auth.withLock { $0.handlePairingWrite(data, central: central, now: Date()) }
            peripheral.respond(to: request, withResult: result)
            return nil
        }
        guard uuid == CBUUID(nsuuid: SitBreakBLEProtocol.unlockCharacteristicUUID) else {
            peripheral.respond(to: request, withResult: .requestNotSupported)
            return nil
        }
        let opened: Result<Data, CBATTError.Code> = auth.withLock { state in
            state.openCommand(data, central: central)
        }
        switch opened {
        case .failure(let code):
            peripheral.respond(to: request, withResult: code)
            return nil
        case .success(let payload):
            return dispatchCommand(payload, request: request, peripheral: peripheral)
        }
    }

    nonisolated func handleRead(_ request: CBATTRequest, on peripheral: CBPeripheralManager) {
        if request.offset > 0 {
            peripheral.respond(to: request, withResult: .invalidOffset)
            return
        }
        let uuid = request.characteristic.uuid
        let central = request.central.identifier
        if uuid == CBUUID(nsuuid: SitBreakBLEProtocol.statusCharacteristicUUID) {
            request.value = statusBytes.withLock { $0 }
            peripheral.respond(to: request, withResult: .success)
            return
        }
        if uuid == CBUUID(nsuuid: SitBreakBLEProtocol.identityCharacteristicUUID) {
            request.value = auth.withLock { $0.identity(now: Date()).encode() }
            peripheral.respond(to: request, withResult: .success)
            return
        }
        if uuid == CBUUID(nsuuid: SitBreakBLEProtocol.challengeCharacteristicUUID) {
            request.value = auth.withLock { $0.rotateNonce(for: central) }
            peripheral.respond(to: request, withResult: .success)
            return
        }
        if uuid == CBUUID(nsuuid: SitBreakBLEProtocol.pairingCharacteristicUUID) {
            request.value = auth.withLock { $0.pairingRead(for: central, now: Date()) }
            peripheral.respond(to: request, withResult: .success)
            return
        }
        peripheral.respond(to: request, withResult: .requestNotSupported)
    }

    nonisolated private func dispatchCommand(
        _ data: Data,
        request: CBATTRequest,
        peripheral: CBPeripheralManager
    ) -> MacBLEWriteEvent? {
        guard let kind = data.first, let packet = SitBreakBLEProtocol.Kind(rawValue: kind) else {
            peripheral.respond(to: request, withResult: .requestNotSupported)
            return nil
        }
        switch packet {
        case .unlock:
            if let payload = try? SitBreakBLEProtocol.decodeUnlock(data) {
                let accepted = writePolicy.withLock { $0.acceptsUnlock(payload) }
                peripheral.respond(to: request, withResult: accepted ? .success : .unlikelyError)
                return .unlock(payload)
            }
            peripheral.respond(to: request, withResult: .unlikelyError)
            return nil
        case .config:
            if let payload = try? SitBreakBLEProtocol.decodeConfig(data) {
                peripheral.respond(to: request, withResult: .success)
                return .config(payload)
            }
            peripheral.respond(to: request, withResult: .unlikelyError)
            return nil
        case .start:
            if (try? SitBreakBLEProtocol.decodeStart(data)) != nil {
                peripheral.respond(to: request, withResult: .success)
                return .start
            }
            peripheral.respond(to: request, withResult: .unlikelyError)
            return nil
        case .end:
            if (try? SitBreakBLEProtocol.decodeEnd(data)) != nil {
                peripheral.respond(to: request, withResult: .success)
                return .end
            }
            peripheral.respond(to: request, withResult: .unlikelyError)
            return nil
        case .steps:
            if let count = try? SitBreakBLEProtocol.decodeSteps(data) {
                peripheral.respond(to: request, withResult: .success)
                return .steps(count)
            }
            peripheral.respond(to: request, withResult: .unlikelyError)
            return nil
        case .status, .pair:
            peripheral.respond(to: request, withResult: .requestNotSupported)
            return nil
        }
    }
}

extension PeripheralAuthState {
    mutating func handlePairingWrite(_ data: Data, central: UUID, now: Date) -> CBATTError.Code {
        pairing.refresh(now: now)
        guard case .listening(let code, _, _) = pairing.phase else {
            return .insufficientAuthorization
        }
        guard let session = centrals[central] else {
            return .insufficientAuthentication
        }
        guard let decoded = try? PairingProof.decodeWrite(data) else {
            _ = pairing.submit(valid: false, now: now)
            return .unlikelyError
        }
        guard let handshakeRaw = session.handshakePrivateRaw,
              let privateKey = try? PairingHandshake.privateKey(raw: handshakeRaw) else {
            _ = pairing.submit(valid: false, now: now)
            return .unlikelyError
        }
        let valid = PairingHandshake.verifyConfirm(
            privateKey: privateKey,
            peerPublic: decoded.phonePublicKey,
            confirm: decoded.confirm,
            code: code,
            macID: macID,
            nonce: session.nonce
        )
        switch pairing.submit(valid: valid, now: now) {
        case .accepted:
            guard let sealed = try? PairingHandshake.sealSecret(
                secret,
                privateKey: privateKey,
                peerPublic: decoded.phonePublicKey,
                macID: macID,
                nonce: session.nonce
            ) else {
                return .unlikelyError
            }
            var next = session
            next.sealedSecret = sealed
            centrals[central] = next
            return .success
        case .rejected:
            return .insufficientAuthentication
        case .lockedOut, .expired, .idle:
            return .insufficientAuthorization
        }
    }

    mutating func openCommand(_ data: Data, central: UUID) -> Result<Data, CBATTError.Code> {
        guard let session = centrals[central] else {
            return .failure(.insufficientAuthentication)
        }
        var replay = session.replay
        do {
            let payload = try AuthenticatedWrite.open(
                data: data,
                nonce: session.nonce,
                authenticator: MessageAuthenticator(secret: secret),
                replay: &replay
            )
            centrals[central]?.replay = replay
            return .success(payload)
        } catch SitBreakBLEProtocol.CodecError.replayed {
            return .failure(.insufficientAuthentication)
        } catch {
            return .failure(.insufficientAuthentication)
        }
    }

    mutating func pairingRead(for central: UUID, now: Date) -> Data {
        if var session = centrals[central], let sealed = session.sealedSecret {
            session.sealedSecret = nil
            centrals[central] = session
            return PairingProof.encodeSealed(sealed)
        }
        pairing.refresh(now: now)
        guard pairing.isListening else {
            return PairingProof.encodeFailure()
        }
        var session = centrals[central] ?? CentralAuthSession(
            nonce: SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) },
            replay: ReplayGuard(),
            handshakePrivateRaw: nil,
            sealedSecret: nil
        )
        if session.handshakePrivateRaw == nil {
            session.handshakePrivateRaw = PairingHandshake.makePrivateKey().rawRepresentation
        }
        centrals[central] = session
        guard let privateKey = try? PairingHandshake.privateKey(raw: session.handshakePrivateRaw ?? Data()) else {
            return PairingProof.encodeFailure()
        }
        return PairingProof.encodeOffer(publicKey: PairingHandshake.publicKey(privateKey))
    }
}
