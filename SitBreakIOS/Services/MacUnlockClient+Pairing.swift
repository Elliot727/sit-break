import CoreBluetooth
import CryptoKit
import Foundation
import SitBreakCore

enum PairingWriteStage: Sendable {
    case commit
    case reveal
}

extension MacUnlockClient {
    var wantsMacLink: Bool {
        credential != nil || wantsPairing
    }

    func applyPairedCredential(_ credential: PairedMacCredential?) {
        self.credential = credential
        pendingUnlocks.adopt(for: credential)
        persistQueuedUnlock()
        applyQueuedUnlockToWrites()
        if credential == nil {
            wantsPairing = false
            resetLinkSecrets()
            if state != .poweredOff, state != .unauthorized, state != .versionMismatch {
                state = .unpaired
            }
            return
        }
        wantsPairing = false
        skippedPeripheralIDs.removeAll()
        if shouldRetryMacLink {
            startCentralAndScan(timeout: 30)
        }
    }

    func beginAutoPairing() {
        guard credential == nil else { return }
        wantsPairing = true
        protectedReadAttempts = 0
        clearHandshake()
        skippedPeripheralIDs.removeAll()
        peekOnly = false
        keepAliveEnabled = true
        startCentralAndScan(timeout: 20)
    }

    func cancelPairing() {
        wantsPairing = false
        clearHandshake()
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
            pairingInProgress: wantsPairing
        ) {
        case .versionMismatch:
            state = .versionMismatch
            rejectCurrentPeripheral(keepSkipping: true)
        case .wrongMac:
            rejectCurrentPeripheral(keepSkipping: true)
        case .notPairing:
            scheduleIdentityReread()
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
        if wantsPairing {
            if pairingStage == nil, let pairingCharacteristic {
                peripheral?.readValue(for: pairingCharacteristic)
            } else if pairingStage == nil {
                submitPairingCommit()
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
        if wantsPairing, pairingStage == nil {
            submitPairingCommit()
            return
        }
        if PairingProof.isDenied(data) {
            pairingPollTask?.cancel()
            pairingPollTask = nil
            onPairingFailed?(CompanionPairingCopy.denied)
            rejectCurrentPeripheral(keepSkipping: false)
            return
        }
        if PairingProof.isPending(data) {
            return
        }
        if let offer = try? PairingProof.decodeOffer(data) {
            submitPairingReveal(macPublic: offer.publicKey, macNonce: offer.nonce)
            return
        }
        guard wantsPairing,
              let identity = scannedIdentity,
              let privateRaw = pairingPrivateKeyRaw,
              let peerPublic = pairingPeerPublic,
              let macNonce = pairingMacNonce,
              let phoneNonce = pairingPhoneNonce,
              let privateKey = try? PairingHandshake.privateKey(raw: privateRaw)
        else {
            onPairingFailed?(CompanionPairingCopy.failed)
            return
        }
        guard let sealed = try? PairingProof.decodeSealed(data),
              let secret = try? PairingHandshake.openSecret(
                sealed,
                privateKey: privateKey,
                peerPublic: peerPublic,
                macID: identity.macID,
                macNonce: macNonce,
                phoneNonce: phoneNonce
              ),
              secret.count == PairedMacCredential.secretLength
        else {
            if pairingStage == .commit {
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(400))
                    guard self.wantsPairing, self.credential == nil else { return }
                    if let pairingCharacteristic {
                        self.peripheral?.readValue(for: pairingCharacteristic)
                    }
                }
                return
            }
            if pairingStage == .reveal {
                return
            }
            onPairingFailed?(CompanionPairingCopy.failed)
            rejectCurrentPeripheral(keepSkipping: false)
            return
        }
        pairingPollTask?.cancel()
        pairingPollTask = nil
        let credential = PairedMacCredential(macID: identity.macID, secret: secret, secretEpoch: identity.secretEpoch)
        self.credential = credential
        wantsPairing = false
        protectedReadAttempts = 0
        clearHandshake()
        onPaired?(credential)
        state = .connected
        flushPendingWrites()
    }

    func handleProtectedReadFailed(_ uuid: String, error: Error) {
        let protected = uuid == SitBreakBLEProtocol.pairingCharacteristicUUIDString
        guard wantsPairing, credential == nil, protected else { return }
        let nsError = error as NSError
        let bonding = nsError.domain == CBATTErrorDomain
            && (nsError.code == CBATTError.insufficientAuthentication.rawValue
                || nsError.code == CBATTError.insufficientEncryption.rawValue)
        protectedReadAttempts += 1
        guard bonding, protectedReadAttempts <= 8 else {
            onPairingFailed?(CompanionPairingCopy.failed)
            rejectCurrentPeripheral(keepSkipping: false)
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard self.wantsPairing, self.credential == nil else { return }
            if self.pairingStage == nil {
                self.submitPairingCommit()
            } else if let pairingCharacteristic {
                self.peripheral?.readValue(for: pairingCharacteristic)
            }
        }
    }

    func submitPairingCommit() {
        guard wantsPairing, let pairingCharacteristic, let peripheral else { return }
        let phoneKey: Curve25519.KeyAgreement.PrivateKey
        let phoneNonce: Data
        if let raw = pairingPrivateKeyRaw,
           let nonce = pairingPhoneNonce,
           let existing = try? PairingHandshake.privateKey(raw: raw) {
            phoneKey = existing
            phoneNonce = nonce
        } else {
            phoneKey = PairingHandshake.makePrivateKey()
            phoneNonce = PairingHandshake.makeNonce()
            pairingPrivateKeyRaw = phoneKey.rawRepresentation
            pairingPhoneNonce = phoneNonce
            pairingPeerPublic = nil
            pairingMacNonce = nil
        }
        pairingStage = .commit
        writePairing(
            PairingProof.encodeCommit(
                PairingCommitment.make(publicKey: PairingHandshake.publicKey(phoneKey), nonce: phoneNonce)
            )
        )
    }

    func submitPairingReveal(macPublic: Data, macNonce: Data) {
        guard wantsPairing,
              let privateRaw = pairingPrivateKeyRaw,
              let phoneNonce = pairingPhoneNonce,
              let identity = scannedIdentity,
              let privateKey = try? PairingHandshake.privateKey(raw: privateRaw)
        else {
            onPairingFailed?(CompanionPairingCopy.failed)
            return
        }
        pairingPeerPublic = macPublic
        pairingMacNonce = macNonce
        pairingStage = .reveal
        let sas = ShortAuthString.make(
            macID: identity.macID,
            macPublic: macPublic,
            phonePublic: PairingHandshake.publicKey(privateKey),
            macNonce: macNonce,
            phoneNonce: phoneNonce
        )
        onPairingCheck?(CompanionPairingCopy.checkNumber(sas))
        writePairing(PairingProof.encodeReveal(publicKey: PairingHandshake.publicKey(privateKey), nonce: phoneNonce))
    }

    func finishPairingWrite(failed: Bool) {
        if failed {
            protectedReadAttempts += 1
            guard protectedReadAttempts <= 8 else {
                onPairingFailed?(CompanionPairingCopy.failed)
                rejectCurrentPeripheral(keepSkipping: false)
                return
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                guard self.wantsPairing, self.credential == nil else { return }
                switch self.pairingStage {
                case .commit:
                    self.submitPairingCommit()
                case .reveal:
                    if let macPublic = self.pairingPeerPublic, let macNonce = self.pairingMacNonce {
                        self.submitPairingReveal(macPublic: macPublic, macNonce: macNonce)
                    }
                case nil:
                    self.submitPairingCommit()
                }
            }
            return
        }
        if pairingStage == .reveal {
            startPairingPoll()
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
        clearHandshake()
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

    private func writePairing(_ data: Data) {
        guard let peripheral, let pairingCharacteristic else { return }
        let limit = peripheral.maximumWriteValueLength(for: .withResponse)
        if data.count > limit {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(400))
                guard self.wantsPairing, let peripheral = self.peripheral, let pairingCharacteristic = self.pairingCharacteristic else {
                    return
                }
                let retry = peripheral.maximumWriteValueLength(for: .withResponse)
                guard data.count <= retry else {
                    self.onPairingFailed?(CompanionPairingCopy.failed)
                    return
                }
                peripheral.writeValue(data, for: pairingCharacteristic, type: .withResponse)
            }
            return
        }
        peripheral.writeValue(data, for: pairingCharacteristic, type: .withResponse)
    }

    private func startPairingPoll() {
        pairingPollTask?.cancel()
        pairingPollTask = Task { @MainActor in
            for _ in 0..<300 {
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled, self.wantsPairing, self.credential == nil else { return }
                if let pairingCharacteristic {
                    self.peripheral?.readValue(for: pairingCharacteristic)
                }
            }
            guard self.wantsPairing, self.credential == nil else { return }
            self.onPairingFailed?(CompanionPairingCopy.expired)
        }
    }

    func scheduleIdentityReread() {
        identityRereadTask?.cancel()
        identityRereadTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, self.wantsPairing, self.credential == nil, self.pairingStage == nil else { return }
            guard let peripheral = self.peripheral, peripheral.state == .connected, let identityCharacteristic else {
                if self.wantsMacLink {
                    self.startCentralAndScan(timeout: 10)
                }
                return
            }
            peripheral.readValue(for: identityCharacteristic)
        }
    }

    private func clearHandshake() {
        identityRereadTask?.cancel()
        identityRereadTask = nil
        pairingPollTask?.cancel()
        pairingPollTask = nil
        pairingPrivateKeyRaw = nil
        pairingPeerPublic = nil
        pairingPhoneNonce = nil
        pairingMacNonce = nil
        pairingStage = nil
    }
}
