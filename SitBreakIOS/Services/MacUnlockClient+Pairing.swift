import CoreBluetooth
import Foundation
import SitBreakCore

extension MacUnlockClient {
    var wantsMacLink: Bool {
        credential != nil || pairingCode != nil
    }

    func applyPairedCredential(_ credential: PairedMacCredential?) {
        self.credential = credential
        if credential == nil {
            pairingCode = nil
            challengeNonce = nil
            writeCounter = 0
            if state != .poweredOff, state != .unauthorized, state != .versionMismatch {
                state = .unpaired
            }
            return
        }
        skippedPeripheralIDs.removeAll()
        if keepAliveEnabled || writes.hasPending {
            startCentralAndScan(timeout: 30)
        }
    }

    func beginPairing(with code: PairingCode) {
        pairingCode = code
        skippedPeripheralIDs.removeAll()
        peekOnly = false
        keepAliveEnabled = true
        startCentralAndScan(timeout: 20)
    }

    func cancelPairing() {
        pairingCode = nil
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
            credential = nil
            challengeNonce = nil
            state = .unpaired
            rejectCurrentPeripheral(keepSkipping: false)
        case .submitPairing:
            if let challengeCharacteristic {
                peripheral?.readValue(for: challengeCharacteristic)
            }
        case .adopt:
            if let identity, credential?.secretEpoch != identity.secretEpoch {
                credential = nil
                state = .unpaired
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
            submitPairingProof()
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
        guard let pairingCode, let challengeNonce, let identity = scannedIdentity else {
            onPairingFailed?(CompanionPairingCopy.wrongCode)
            return
        }
        guard let wrapped = try? PairingProof.decodeResult(data) else {
            onPairingFailed?(CompanionPairingCopy.wrongCode)
            rejectCurrentPeripheral(keepSkipping: true)
            return
        }
        let secret = PairingProof.unwrapSecret(wrapped, code: pairingCode, macID: identity.macID, nonce: challengeNonce)
        let credential = PairedMacCredential(macID: identity.macID, secret: secret, secretEpoch: identity.secretEpoch)
        self.credential = credential
        self.pairingCode = nil
        onPaired?(credential)
        state = .connected
        flushPendingWrites()
    }

    func submitPairingProof() {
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
        let proof = PairingProof.make(code: pairingCode, macID: identity.macID, nonce: nonce)
        peripheral.writeValue(PairingProof.encodeWrite(proof: proof), for: pairingCharacteristic, type: .withResponse)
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

    func rejectCurrentPeripheral(keepSkipping: Bool) {
        if keepSkipping, let id = peripheral?.identifier {
            skippedPeripheralIDs.insert(id)
        }
        challengeNonce = nil
        scannedIdentity = nil
        writeCounter = 0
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
