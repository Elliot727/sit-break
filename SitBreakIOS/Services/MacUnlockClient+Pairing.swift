import CoreBluetooth
import CryptoKit
import Foundation
import SitBreakCore

extension MacUnlockClient {
    var wantsMacLink: Bool {
        credential != nil || pairingCode != nil
    }

    func applyPairedCredential(_ credential: PairedMacCredential?) {
        self.credential = credential
        pendingUnlocks.adopt(for: credential)
        persistQueuedUnlock()
        applyQueuedUnlockToWrites()
        if credential == nil {
            pairingCode = nil
            resetLinkSecrets()
            if state != .poweredOff, state != .unauthorized, state != .versionMismatch {
                state = .unpaired
            }
            return
        }
        skippedPeripheralIDs.removeAll()
        if shouldRetryMacLink {
            startCentralAndScan(timeout: 30)
        }
    }

    func beginPairing(with code: PairingCode) {
        pairingCode = code
        pairingPrivateKeyRaw = nil
        pairingPeerPublic = nil
        skippedPeripheralIDs.removeAll()
        peekOnly = false
        keepAliveEnabled = true
        startCentralAndScan(timeout: 20)
    }

    func cancelPairing() {
        pairingCode = nil
        pairingPrivateKeyRaw = nil
        pairingPeerPublic = nil
        if credential == nil {
            state = .unpaired
            stopScan()
        }
    }

    func handleIdentityData(_ data: Data) {
        let identity = try? SitBreakIdentity.decode(data)
        scannedIdentity = identity
        switch MacDiscoveryPolicy.decide(
            credential: credential,
            identity: identity,
            pairingInProgress: pairingCode != nil
        ) {
        case .versionMismatch:
            state = .versionMismatch
            rejectCurrentPeripheral(keepSkipping: true)
        case .wrongMac:
            rejectCurrentPeripheral(keepSkipping: true)
        case .notPairing:
            rejectCurrentPeripheral(keepSkipping: false)
        case .unpaired:
            let hadCredential = credential != nil
            credential = nil
            resetLinkSecrets()
            state = .unpaired
            if hadCredential {
                onCredentialInvalidated?()
            }
            rejectCurrentPeripheral(keepSkipping: false)
        case .submitPairing:
            if let challengeCharacteristic {
                peripheral?.readValue(for: challengeCharacteristic)
            }
        case .adopt:
            if let identity, credential?.secretEpoch != identity.secretEpoch {
                credential = nil
                state = .unpaired
                onCredentialInvalidated?()
                rejectCurrentPeripheral(keepSkipping: false)
                return
            }
            if let challengeCharacteristic {
                peripheral?.readValue(for: challengeCharacteristic)
            }
        }
    }

    func handleChallengeData(_ data: Data) {
        guard data.count == SitBreakBLEProtocol.challengeLength else { return }
        challengeNonce = data
        writeCounter = 0
        if pairingCode != nil {
            if let pairingCharacteristic {
                peripheral?.readValue(for: pairingCharacteristic)
            }
            return
        }
        if unlockCharacteristic != nil || statusCharacteristic != nil {
            state = .connected
            if let statusCharacteristic, statusCharacteristic.properties.contains(.read) {
                peripheral?.readValue(for: statusCharacteristic)
            }
            flushPendingWrites()
        }
    }

    func handlePairingResult(_ data: Data) {
        if let macPublic = try? PairingProof.decodeOffer(data) {
            submitPairingHandshake(macPublic: macPublic)
            return
        }
        guard let pairingCode,
              let challengeNonce,
              let identity = scannedIdentity,
              let privateRaw = pairingPrivateKeyRaw,
              let peerPublic = pairingPeerPublic,
              let privateKey = try? PairingHandshake.privateKey(raw: privateRaw)
        else {
            onPairingFailed?(CompanionPairingCopy.wrongCode)
            return
        }
        guard let sealed = try? PairingProof.decodeSealed(data),
              let secret = try? PairingHandshake.openSecret(
                sealed,
                privateKey: privateKey,
                peerPublic: peerPublic,
                macID: identity.macID,
                nonce: challengeNonce
              ),
              secret.count == PairedMacCredential.secretLength
        else {
            onPairingFailed?(CompanionPairingCopy.wrongCode)
            rejectCurrentPeripheral(keepSkipping: true)
            return
        }
        let credential = PairedMacCredential(macID: identity.macID, secret: secret, secretEpoch: identity.secretEpoch)
        self.credential = credential
        self.pairingCode = nil
        pairingPrivateKeyRaw = nil
        pairingPeerPublic = nil
        onPaired?(credential)
        state = .connected
        flushPendingWrites()
    }

    func submitPairingHandshake(macPublic: Data) {
        guard let pairingCode, let pairingCharacteristic, let peripheral else { return }
        guard let nonce = challengeNonce else {
            if let challengeCharacteristic {
                peripheral.readValue(for: challengeCharacteristic)
            }
            return
        }
        guard let identity = scannedIdentity else {
            if let identityCharacteristic {
                peripheral.readValue(for: identityCharacteristic)
            }
            return
        }
        let phoneKey = PairingHandshake.makePrivateKey()
        guard let confirm = try? PairingHandshake.confirmTag(
            privateKey: phoneKey,
            peerPublic: macPublic,
            code: pairingCode,
            macID: identity.macID,
            nonce: nonce
        ) else {
            onPairingFailed?(CompanionPairingCopy.wrongCode)
            return
        }
        pairingPrivateKeyRaw = phoneKey.rawRepresentation
        pairingPeerPublic = macPublic
        peripheral.writeValue(
            PairingProof.encodeWrite(phonePublicKey: PairingHandshake.publicKey(phoneKey), confirm: confirm),
            for: pairingCharacteristic,
            type: .withResponse
        )
    }

    func finishPairingWrite(failed: Bool) {
        if failed {
            onPairingFailed?(CompanionPairingCopy.wrongCode)
            rejectCurrentPeripheral(keepSkipping: true)
            return
        }
        if let pairingCharacteristic {
            peripheral?.readValue(for: pairingCharacteristic)
        }
    }

    func sealedCommand(_ payload: Data) -> Data? {
        guard let credential, let challengeNonce else { return nil }
        writeCounter += 1
        return AuthenticatedWrite.seal(
            payload: payload,
            nonce: challengeNonce,
            counter: writeCounter,
            authenticator: MessageAuthenticator(secret: credential.secret)
        )
    }

    func resetLinkSecrets() {
        challengeNonce = nil
        scannedIdentity = nil
        writeCounter = 0
        pairingPrivateKeyRaw = nil
        pairingPeerPublic = nil
    }

    func rejectCurrentPeripheral(keepSkipping: Bool) {
        if keepSkipping, let id = peripheral?.identifier {
            skippedPeripheralIDs.insert(id)
        }
        resetLinkSecrets()
        identityCharacteristic = nil
        challengeCharacteristic = nil
        pairingCharacteristic = nil
        unlockCharacteristic = nil
        statusCharacteristic = nil
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
        self.peripheral = nil
        if wantsMacLink {
            startCentralAndScan(timeout: 10)
        }
    }
}
