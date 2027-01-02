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
            let now = Date()
            let result = auth.withLock { $0.handlePairingWrite(data, central: central, now: now) }
            peripheral.respond(to: request, withResult: result.code)
            if let sas = result.sas {
                Task { @MainActor in
                    self.presentPairingApproval(central: central, sas: sas)
                }
            }
            return nil
        }
        guard uuid == CBUUID(nsuuid: SitBreakBLEProtocol.unlockCharacteristicUUID) else {
            peripheral.respond(to: request, withResult: .requestNotSupported)
            return nil
        }
        guard let payload = auth.withLock({ state in
            state.openCommand(data, central: central)
        }) else {
            peripheral.respond(to: request, withResult: .insufficientAuthentication)
            return nil
        }
        return dispatchCommand(payload, request: request, peripheral: peripheral)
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
            let maxLength = request.central.maximumUpdateValueLength
            let payload = auth.withLock { $0.pairingRead(for: central, now: Date(), maxLength: maxLength) }
            if payload.count > maxLength {
                peripheral.respond(to: request, withResult: .invalidAttributeValueLength)
                return
            }
            request.value = payload
            peripheral.respond(to: request, withResult: .success)
            return
        }
        peripheral.respond(to: request, withResult: .requestNotSupported)
    }

    func presentPairingApproval(central: UUID, sas: ShortAuthString) {
        guard !pairingAlertPresented else { return }
        let snapshot = auth.withLock { state -> (deadline: Date, pending: Bool)? in
            guard let pending = state.pairing.pendingApproval,
                  pending.central == central,
                  pending.sas == sas,
                  let deadline = state.pairing.windowEnd
            else {
                return nil
            }
            return (deadline, true)
        }
        guard let snapshot else { return }
        pairingAlertPresented = true
        defer { pairingAlertPresented = false }
        let auth = self.auth
        let allowed = MacPairingApprovalAlert.run(
            deviceName: "Unknown device",
            sas: sas,
            deadline: snapshot.deadline,
            isCancelled: { @Sendable in
                auth.withLock { state in
                    state.pairing.pendingApproval?.central != central
                }
            }
        )
        auth.withLock { state in
            guard state.pairing.pendingApproval?.central == central else { return }
            if allowed {
                state.allowPairing(central: central, now: Date())
            } else {
                state.denyPairing(central: central, now: Date())
            }
        }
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

struct PairingWriteATTResult {
    var code: CBATTError.Code
    var sas: ShortAuthString?
}

extension PeripheralAuthState {
    mutating func handlePairingWrite(_ data: Data, central: UUID, now: Date) -> PairingWriteATTResult {
        expirePairingIfNeeded(now: now)
        guard pairing.isListening else {
            return PairingWriteATTResult(code: .insufficientAuthorization, sas: nil)
        }
        if let commitment = try? PairingProof.decodeCommit(data) {
            let outcome = pairing.noteCommit(central: central, commitment: commitment, now: now)
            if outcome == .committed, !pairing.offered.contains(central) {
                clearHandshake(central, keepSealed: true)
            }
            return att(outcome)
        }
        guard let reveal = try? PairingProof.decodeReveal(data) else {
            _ = pairing.noteReveal(
                central: central,
                publicKey: Data(),
                nonce: Data(),
                sas: ShortAuthString(digits: "000000")!,
                now: now
            )
            return PairingWriteATTResult(code: .unlikelyError, sas: nil)
        }
        guard pairing.commitments[central] != nil else {
            return att(
                pairing.noteReveal(
                    central: central,
                    publicKey: reveal.publicKey,
                    nonce: reveal.nonce,
                    sas: ShortAuthString(digits: "000000")!,
                    now: now
                )
            )
        }
        guard pairing.offered.contains(central) else {
            return PairingWriteATTResult(code: .unlikelyError, sas: nil)
        }
        guard var session = centrals[central],
              let handshakeRaw = session.handshakePrivateRaw,
              let macNonce = session.pairingNonce,
              let privateKey = try? PairingHandshake.privateKey(raw: handshakeRaw)
        else {
            return PairingWriteATTResult(code: .unlikelyError, sas: nil)
        }
        let macPublic = PairingHandshake.publicKey(privateKey)
        let sas = ShortAuthString.make(
            macID: macID,
            macPublic: macPublic,
            phonePublic: reveal.publicKey,
            macNonce: macNonce,
            phoneNonce: reveal.nonce
        )
        let outcome = pairing.noteReveal(
            central: central,
            publicKey: reveal.publicKey,
            nonce: reveal.nonce,
            sas: sas,
            now: now
        )
        if case .awaitingApproval = outcome {
            session.phonePublic = reveal.publicKey
            session.phoneNonce = reveal.nonce
            session.pairingDenied = false
            session.sealedSecret = nil
            centrals[central] = session
            return PairingWriteATTResult(code: .success, sas: sas)
        }
        if outcome == .lockedOut {
            clearHandshake(central, keepSealed: false)
        }
        return att(outcome)
    }

    mutating func allowPairing(central: UUID, now: Date) {
        expirePairingIfNeeded(now: now)
        switch pairing.allow(central: central, now: now) {
        case .sealedAllowed:
            sealApproved(central)
        default:
            markDenied(central)
        }
    }

    mutating func denyPairing(central: UUID, now: Date) {
        expirePairingIfNeeded(now: now)
        _ = pairing.deny(central: central, now: now)
        markDenied(central)
    }

    mutating func openCommand(_ data: Data, central: UUID) -> Data? {
        guard let session = centrals[central] else { return nil }
        var replay = session.replay
        do {
            let payload = try AuthenticatedWrite.open(
                data: data,
                nonce: session.nonce,
                authenticator: MessageAuthenticator(secret: secret),
                replay: &replay
            )
            centrals[central]?.replay = replay
            return payload
        } catch {
            return nil
        }
    }

    mutating func pairingRead(for central: UUID, now: Date, maxLength: Int) -> Data {
        expirePairingIfNeeded(now: now)
        if let session = centrals[central], let sealed = session.sealedSecret {
            let encoded = PairingProof.encodeSealed(sealed)
            if encoded.count <= maxLength {
                var next = session
                next.sealedSecret = nil
                next.handshakePrivateRaw = nil
                next.pairingNonce = nil
                next.phonePublic = nil
                next.phoneNonce = nil
                centrals[central] = next
            }
            return encoded
        }
        if let session = centrals[central], session.pairingDenied {
            var next = session
            next.pairingDenied = false
            centrals[central] = next
            return PairingProof.encodeDenied()
        }
        if let pending = pairing.pendingApproval {
            if pending.central == central {
                return PairingProof.encodePending()
            }
            return PairingProof.encodeFailure()
        }
        guard pairing.isListening else {
            return PairingProof.encodeFailure()
        }
        guard pairing.commitments[central] != nil else {
            return PairingProof.encodeFailure()
        }
        guard pairing.noteMacOffered(central: central, now: now) else {
            return PairingProof.encodeFailure()
        }
        var session = centrals[central] ?? CentralAuthSession(
            nonce: SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) },
            replay: ReplayGuard()
        )
        if session.handshakePrivateRaw == nil || session.pairingNonce == nil {
            session.handshakePrivateRaw = PairingHandshake.makePrivateKey().rawRepresentation
            session.pairingNonce = PairingHandshake.makeNonce()
        }
        centrals[central] = session
        guard let privateKey = try? PairingHandshake.privateKey(raw: session.handshakePrivateRaw ?? Data()),
              let macNonce = session.pairingNonce
        else {
            return PairingProof.encodeFailure()
        }
        return PairingProof.encodeOffer(publicKey: PairingHandshake.publicKey(privateKey), nonce: macNonce)
    }

    private mutating func sealApproved(_ central: UUID) {
        guard pairing.takeApproval(central) else { return }
        guard var session = centrals[central],
              let handshakeRaw = session.handshakePrivateRaw,
              let macNonce = session.pairingNonce,
              let phonePublic = session.phonePublic,
              let phoneNonce = session.phoneNonce,
              let privateKey = try? PairingHandshake.privateKey(raw: handshakeRaw),
              let sealed = try? PairingHandshake.sealSecret(
                secret,
                privateKey: privateKey,
                peerPublic: phonePublic,
                macID: macID,
                macNonce: macNonce,
                phoneNonce: phoneNonce
              )
        else {
            markDenied(central)
            return
        }
        session.sealedSecret = sealed
        session.pairingDenied = false
        session.handshakePrivateRaw = nil
        session.pairingNonce = nil
        session.phonePublic = nil
        session.phoneNonce = nil
        centrals[central] = session
    }

    private func att(_ outcome: PairingSession.Outcome) -> PairingWriteATTResult {
        switch outcome {
        case .committed, .sealedAllowed, .awaitingApproval:
            return PairingWriteATTResult(code: .success, sas: nil)
        case .busy:
            return PairingWriteATTResult(code: .insufficientAuthorization, sas: nil)
        case .rejected, .denied:
            return PairingWriteATTResult(code: .insufficientAuthentication, sas: nil)
        case .expired, .lockedOut, .idle:
            return PairingWriteATTResult(code: .insufficientAuthorization, sas: nil)
        }
    }
}
