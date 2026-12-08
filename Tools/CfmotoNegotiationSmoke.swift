import Foundation

func cfmotoNegotiationSmoke() throws {
    func body(_ width: UInt16, _ height: UInt16, _ fps: UInt32 = 30, _ codec: UInt32 = 2) -> Data {
        var data = Data(); data.appendLE(width); data.appendLE(height); data.appendLE(fps); data.appendLE(codec); return data
    }
    let yilian = try PxcConnection.captureConfiguration(body(450, 834), variant: .yilianTravel)
    precondition(yilian.size == .init(width: 448, height: 832, fps: 30))
    precondition(yilian.replyPayload == Data([0, 0, 0, 0, 0xc0, 1, 0x40, 3]))
    let qj = try PxcConnection.captureConfiguration(body(800, 386), variant: .qj600RS)
    precondition(qj.size.height == 386 && qj.replyPayload.count == 9 && qj.encoder == 2)
    let voge = try PxcConnection.captureConfiguration(body(800, 480) + Data(repeating: 0, count: 364), variant: .voge250RR)
    precondition(voge.size == .init(width: 800, height: 480, fps: 30))
    precondition(voge.replyPayload == Data([2, 0, 0, 0, 0x20, 3, 0xe0, 1, 0]))
    let oddVoge = try PxcConnection.captureConfiguration(body(801, 481, 25), variant: .voge250RR)
    precondition(oddVoge.size == .init(width: 800, height: 480, fps: 25))
    let five = try PxcConnection.validatedMediaSize(body(800, 386))
    precondition(five.width == 800 && five.height == 386 && five.fps == 30)
    let zeroFive = try PxcConnection.captureConfiguration(body(800, 386, 0))
    precondition(zeroFive.size.fps == 25 && zeroFive.size.height == 386)
    let six = try PxcConnection.validatedMediaSize(body(1024, 515))
    precondition(six.width == 1024 && six.height == 516)
    let zero = try PxcConnection.captureConfiguration(body(1024, 515, 0))
    precondition(zero.size.fps == 30 && zero.size.height == 516)
    let otherEncoder = try PxcConnection.captureConfiguration(body(1024, 515, 30, 1))
    precondition(otherEncoder.encoder == 1)
    let defaultEncoder = try PxcConnection.captureConfiguration(body(800, 386, 30, 0))
    precondition(defaultEncoder.encoder == 2)
    let short = try PxcConnection.captureConfiguration(Data(body(800, 386).prefix(4)))
    precondition(short.size.width == 800 && short.size.height == 386 && short.size.fps == 25 && short.encoder == 2)
    let unusualFPS = try PxcConnection.captureConfiguration(body(800, 386, UInt32.max))
    precondition(unusualFPS.size.fps == 25)
    // CONFIG_CAPTURE request and successful reply from the NS150LA instrument.
    let hondaBody = Data([0xc0, 0x01, 0x80, 0x01, 0, 0, 0, 0, 2, 0, 0, 0]
        + Array(repeating: 0, count: 17) + [1])
    let honda = try PxcConnection.captureConfiguration(hondaBody, variant: .ns150la)
    precondition(honda.size == .init(width: 448, height: 384, fps: 30))
    precondition(honda.replyPayload == Data([3, 0, 0, 0, 0xc0, 1, 0x80, 1]))
    let standard = try PxcConnection.captureConfiguration(hondaBody)
    precondition(standard.replyPayload == Data([2, 0, 0, 0, 0xc0, 1, 0x80, 1, 1]))
    let ns125Body = body(800, 480, 0)
    let ns125 = try PxcConnection.captureConfiguration(ns125Body, variant: .ns125la)
    precondition(ns125.size == .init(width: 800, height: 480, fps: 24))
    precondition(ns125.replyPayload == Data([3, 0, 0, 0, 0x20, 3, 0xe0, 1]))
    let ns125Extended = try PxcConnection.captureConfiguration(ns125Body + Data(repeating: 0, count: 17) + Data([1]), variant: .ns125la)
    precondition(ns125Extended.replyPayload == ns125.replyPayload + Data([1]))
    let unchanged = try PxcConnection.captureConfiguration(ns125Body)
    precondition(unchanged.size.fps == 30 && unchanged.replyPayload.count == 9)
    // Anonymized 376-byte CONFIG_CAPTURE prefix for Sundiro Honda NS150GX (2025): 800x350, fps=0, encoder=2, ext=0.
    let ns150gxBody = Data([0x20, 0x03, 0x5e, 0x01, 0, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0]
        + Array(repeating: 0, count: 16) + Array(repeating: 0x41, count: 344))
    let ns150gx = try PxcConnection.captureConfiguration(ns150gxBody, variant: .ns150gx25)
    precondition(ns150gx.size == .init(width: 800, height: 350, fps: 30) && ns150gx.encoder == 2 && ns150gx.extensionFlag == 0)
    precondition(ns150gx.replyPayload == Data([2, 0, 0, 0, 0x20, 3, 0x5e, 1, 0]))
    precondition(PxcConnection.Variant.ns150gx25.skipsEasyConnDiscovery && PxcConnection.Variant.ns150gx25.usesWakeProbe && PxcConnection.Variant.ns150gx25.respondsToEveryPull)
    let ns150gxTime = try TailingProtocol.object(try PxcConnection.timePayload(now: Date(timeIntervalSince1970: 1_700_000_000), timeZone: TimeZone(secondsFromGMT: 28_800)!))
    precondition((ns150gxTime["time"] as? Int64) == 1_700_000_000_000 || (ns150gxTime["time"] as? Int) == 1_700_000_000_000)
    precondition((ns150gxTime["dateTime"] as? String)?.isEmpty == false)
    let hondaIdentity = try NS150LAIdentity.generate()
    let hondaProof = try hondaIdentity.sign("ns150la-fixture")
    precondition(hondaProof.count == 128)
    try hondaIdentity.verify(hondaProof, huid: "ns150la-fixture")
    try ns150laIdentityPersistenceSmoke()
    let initial = "192.0.2.2"
    precondition(PxcConnection.ns150laRetryAddress(initial: initial, current: "192.0.2.3") == "192.0.2.3")
    precondition(PxcConnection.ns150laRetryAddress(initial: initial, current: nil) == nil)
    precondition(PxcConnection.ns150laRetryAddress(initial: initial, current: "198.51.100.2") == nil)
    precondition(PxcConnection.ns150laRetryAddress(initial: initial, current: "192.0.2.1") == nil)
    let mtxBody = body(800, 951, 0, 2) + Data(repeating: 0, count: 17) + Data([1])
    let mtx = try PxcConnection.captureConfiguration(mtxBody, variant: .cfmoto800MTX)
    precondition(mtx.size == .init(width: 800, height: 944, fps: 30) && mtx.encoder == 2 && mtx.extensionFlag == 1)
    precondition(mtx.replyPayload == Data([2, 0, 0, 0, 0x20, 0x03, 0xb0, 0x03, 1]))
    // Anonymized 376-byte CONFIG_CAPTURE prefix for CRCP portrait 800MT-X: 460x750, fps=0, encoder=2, ext=0.
    let mtxPortraitBody = Data([0xcc, 0x01, 0xee, 0x02, 0, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0,
                                0, 0, 0, 0, 0, 0, 0x40, 0, 0, 0, 0x02, 0, 0, 0, 0, 0]
        + Array(repeating: 0x41, count: 344))
    let mtxPortrait = try PxcConnection.captureConfiguration(mtxPortraitBody, variant: .cfmoto800MTX)
    precondition(mtxPortrait.size == .init(width: 448, height: 736, fps: 30) && mtxPortrait.encoder == 2 && mtxPortrait.extensionFlag == 0)
    precondition(mtxPortrait.replyPayload == Data([2, 0, 0, 0, 0xc0, 0x01, 0xe0, 0x02, 0]))
    precondition(PxcConnection.Variant.cfmoto800MTX.skipsEasyConnDiscovery && PxcConnection.Variant.cfmoto800MTX.sendsControlHeartbeat)
    precondition(!PxcConnection.Variant.standard.sendsControlHeartbeat && !PxcConnection.Variant.ns150la.sendsControlHeartbeat && !PxcConnection.Variant.ns150gx25.sendsControlHeartbeat)
    let mtxHD = try PxcConnection.captureConfiguration(body(720, 1280), variant: .cfmoto800MTX)
    precondition(mtxHD.size == .init(width: 720, height: 1280, fps: 30))
    let clcSquare = try PxcConnection.captureConfiguration(body(480, 480, 0, 2) + Data(repeating: 0, count: 17) + Data([1]), variant: .cfmoto450CLC)
    precondition(clcSquare.size == .init(width: 480, height: 480, fps: 30) && clcSquare.encoder == 2 && clcSquare.extensionFlag == 1)
    let clcOddCap = try PxcConnection.captureConfiguration(body(1918, 1081, 30, 0), variant: .cfmoto450CLC)
    precondition(clcOddCap.size == .init(width: 1918, height: 1080, fps: 30) && clcOddCap.encoder == 2)
    precondition(!PxcConnection.Variant.cfmoto450CLC.skipsEasyConnDiscovery && !PxcConnection.Variant.cfmoto450CLC.sendsControlHeartbeat)
    for (rejectedBody, variant) in [(body(720, 1280), PxcConnection.Variant.standard),
                                    (body(1200, 1920), PxcConnection.Variant.cfmoto800MTX),
                                    (body(1920, 1082), PxcConnection.Variant.cfmoto450CLC),
                                    (body(238, 480), PxcConnection.Variant.cfmoto450CLC)] {
        do { _ = try PxcConnection.captureConfiguration(rejectedBody, variant: variant); fatalError("Accepted out-of-bounds PXC media size") }
        catch TailingError.protocolFailure { }
    }
    for invalid in [Data(), Data([0, 4, 0]), body(0, 480), body(65535, 480), body(800, 0)] {
        do { _ = try PxcConnection.validatedMediaSize(invalid); fatalError("Accepted invalid PXC media configuration") }
        catch TailingError.protocolFailure { }
    }
    print("PASS: 春风媒体配置长度、尺寸、默认帧率、短配置、编码字段兼容与尺寸安全边界")
}

private func ns150laIdentityPersistenceSmoke() throws {
    var keychain: Data?
    var backup: Data?
    func load() throws -> TailingIdentity {
        try NS150LAIdentity.resolve(readKeychain: { keychain }, saveKeychain: { keychain = $0; return true },
                                    readBackup: { backup }, saveBackup: { backup = $0 })
    }
    let first = try load()
    let publicKey = try first.publicKey()
    precondition(keychain != nil && keychain == backup)
    backup = nil // Upgrade from the previous version, which only wrote Keychain.
    let upgrade = try load()
    let upgradePublicKey = try upgrade.publicKey()
    precondition(upgrade.phoneID == first.phoneID && upgradePublicKey == publicKey && keychain == backup)
    keychain = nil // Same app container, a different signing access group.
    let recovered = try load()
    let recoveredPublicKey = try recovered.publicKey()
    precondition(recovered.phoneID == first.phoneID && recoveredPublicKey == publicKey && keychain == backup)
    let firstBackup = backup
    keychain = nil
    let concurrent = try NS150LAIdentity.resolve(readKeychain: { keychain }, saveKeychain: { _ in
        keychain = firstBackup
        return false
    }, readBackup: { backup }, saveBackup: { _ in fatalError("Existing recovery copy must not be overwritten") })
    precondition(concurrent.phoneID == first.phoneID)
    keychain = nil
    backup = nil
    let second = try load()
    precondition(second.phoneID != first.phoneID)
    backup = firstBackup
    do {
        _ = try load()
        fatalError("Conflicting identities must not silently replace a paired identity")
    } catch TailingError.protocolFailure { }
    keychain = nil
    backup = Data([0xff])
    do {
        _ = try load()
        fatalError("A corrupt recovery record must not be overwritten with a fresh identity")
    } catch TailingError.protocolFailure { }
    precondition(keychain == nil && backup == Data([0xff]))
    print("PASS: NS150LA first install, Keychain-only upgrade, container recovery and identity conflict protection")
}

func zeehoAE6SizeSmoke() throws {
    for height in [480, 488] {
        let size = try Zeeho62MediaSize.negotiate(width: 1024, height: height)
        precondition(size == .standard)
    }
    let ae6 = try Zeeho62MediaSize.negotiate(width: 1024, height: 484)
    precondition(ae6.width == 1024 && ae6.height == 484)
    for (width, height) in [(1024, 515), (1024, 483), (800, 484), (0, 484)] {
        do { _ = try Zeeho62MediaSize.negotiate(width: width, height: height); fatalError("Unsupported legacy size accepted") }
        catch TailingError.protocolFailure { }
    }
    print("PASS: AE6 native 1024×484; old 480/488 mapping; spring/odd sizes isolated")
}

private enum NS150GXTestError: Error { case failed(String) }

private final class NS150GXBox<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value
    init(_ value: Value) { self.value = value }
    func set(_ value: Value) { lock.lock(); self.value = value; lock.unlock() }
    func get() -> Value { lock.lock(); defer { lock.unlock() }; return value }
    func update(_ body: (inout Value) -> Void) { lock.lock(); body(&value); lock.unlock() }
}

private func ns150gxExpect(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
    if try !condition() { throw NS150GXTestError.failed(message) }
}

private func acceptNS150GXProbe(_ listener: TailingSocket, address: String) throws -> TailingSocket {
    let accepted = DispatchSemaphore(value: 0)
    let result = NS150GXBox<Result<TailingSocket, Error>?>(nil)
    DispatchQueue.global().async {
        result.set(Result { try listener.accept(remoteIP: address) })
        accepted.signal()
    }
    guard accepted.wait(timeout: .now() + 5) == .success, let outcome = result.get() else {
        listener.close()
        throw NS150GXTestError.failed("NS150GX did not connect to mock wake listener")
    }
    return try outcome.get()
}

func ns150gx25Session(identity: TailingIdentity) throws {
    let address = "127.0.0.1"
    let probe = try TailingSocket.listening(localIP: address, port: 10930)
    defer { probe.close() }
    let phone = TailingPhoneInfo(package: "test", versionCode: 18, model: "iPhone", systemVersion: "18.0",
                                 width: 1600, height: 700, rotation: 1)
    let capturedLogs = NS150GXBox<[String]>([])
    let connection = PxcConnection(localIP: address, targetIP: address, phone: phone, dashboard: "NS150GX（25 款）",
                                   identityProvider: { identity }, discoversEasyConn: false, variant: .ns150gx25,
                                   log: { line in capturedLogs.set(capturedLogs.get() + [line]) })
    defer { connection.close() }
    let started = DispatchSemaphore(value: 0)
    let startError = NS150GXBox<Error?>(nil)
    DispatchQueue.global().async {
        defer { started.signal() }
        do { try connection.start() }
        catch { startError.set(error) }
    }
    func connect(_ port: UInt16) throws -> TailingSocket {
        let socket = try TailingSocket.create()
        try socket.connect(localIP: address, remoteIP: address, port: port)
        return socket
    }
    func control(_ socket: TailingSocket, _ command: UInt32, identifier: UInt32 = 0, _ payload: Data = Data()) throws -> TailingProtocol.Control {
        try socket.write(TailingProtocol.control(command, identifier: identifier, payload: payload))
        return try TailingProtocol.readControl { try socket.readExactly($0, timeout: 2) }
    }
    func media(_ socket: TailingSocket, _ command: UInt16, token: UInt32 = 1, _ payload: Data = Data()) throws -> TailingProtocol.Auxiliary {
        try socket.write(TailingProtocol.auxiliary(command, token: token, payload: payload))
        return try TailingProtocol.readAuxiliary { try socket.readExactly($0, timeout: 2) }
    }

    let probeSocket = try acceptNS150GXProbe(probe, address: address)
    defer { probeSocket.close() }
    let probeReq = try TailingProtocol.readControl { try probeSocket.readExactly($0, timeout: 2) }
    try ns150gxExpect(probeReq.command == 0x70000010, "NS150GX 10930 probe command")
    let probeJSON = try TailingProtocol.object(probeReq.payload)
    try ns150gxExpect((probeJSON["packageName"] as? String) == "com.sundirohonda.app", "NS150GX probe packageName")
    try probeSocket.write(TailingProtocol.control(0x70000011, payload: TailingProtocol.json(["status": true])))

    let main = try connect(10922)
    defer { main.close() }
    let primaryAck = try control(main, 0x10000, identifier: 7)
    try ns150gxExpect(primaryAck.command == 0x10001 && primaryAck.identifier == 7, "NS150GX primary channel identifier echo")
    let infoAck = try control(main, 0x10010, identifier: 8, try TailingProtocol.json([
        "HUName": "SDH-000000", "HUID": "SDH-SIMULATED-HUID", "channel": "66660748", "flavor": 65584
    ]))
    try ns150gxExpect(infoAck.command == 0x10011 && infoAck.identifier == 8, "NS150GX clientInfo reply")
    let infoJSON = try TailingProtocol.object(infoAck.payload)
    try ns150gxExpect((infoJSON["package"] as? String) == "com.sundirohonda.app", "NS150GX clientInfo package")
    try ns150gxExpect((infoJSON["phoneOs"] as? String) == "Android", "NS150GX clientInfo phoneOs")
    try ns150gxExpect((infoJSON["supportFunctionEx"] as? Int) == 0, "NS150GX supportFunctionEx")

    let speedAck = try control(main, 0x10690, identifier: 9, try TailingProtocol.json(["usbSpeed": 0, "wifiSpeed": 0]))
    try ns150gxExpect(speedAck.command == 0x10691 && speedAck.identifier == 9, "NS150GX querySpeed ack")

    let secondary = try connect(10922)
    defer { secondary.close() }
    try ns150gxExpect(try control(secondary, 0x20000, identifier: 10).command == 0x20001, "NS150GX secondary channel")
    let authAck = try control(secondary, 0x103b0, identifier: 11, try TailingProtocol.json(["ssid": "DIRECT-go-SDH-TEST", "password": "SECRET-PASSWORD-123"]))
    try ns150gxExpect(authAck.command == 0x103b1 && authAck.identifier == 11 && authAck.payload.isEmpty, "NS150GX 0x103b0 ack")
    try ns150gxExpect(!capturedLogs.get().contains { $0.contains("SECRET-PASSWORD-123") }, "NS150GX 0x103b0 must redact password in logs")
    let capAck = try control(secondary, 0x10040, identifier: 12, try TailingProtocol.json(["maxNaviIcon": 80, "supportFunction": 0]))
    try ns150gxExpect(capAck.command == 0x10041 && capAck.identifier == 12, "NS150GX 0x10040 ack")
    let timeAck = try control(secondary, 0x10450, identifier: 13)
    try ns150gxExpect(timeAck.command == 0x10451 && timeAck.identifier == 13, "NS150GX 0x10450 time reply")
    let timeJSON = try TailingProtocol.object(timeAck.payload)
    try ns150gxExpect((timeJSON["dateTime"] as? String)?.isEmpty == false, "NS150GX time JSON dateTime")
    let unknownEvenAck = try control(secondary, 0x10490, identifier: 14)
    try ns150gxExpect(unknownEvenAck.command == 0x10491 && unknownEvenAck.identifier == 14, "NS150GX unknown even command auto-ack")
    try secondary.write(TailingProtocol.control(0x00030040, payload: Data()))
    let hbAck = try control(secondary, 0x70000000, identifier: 15)
    try ns150gxExpect(hbAck.command == 0x70000001 && hbAck.identifier == 15, "NS150GX one-way skipped & heartbeat acked")

    let aux = try connect(10921)
    defer { aux.close() }
    let configBody = Data([0x20, 0x03, 0x5e, 0x01, 0, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0]
        + Array(repeating: 0, count: 16) + Array(repeating: 0x41, count: 344))
    let configAck = try media(aux, 16, token: 42, configBody)
    try ns150gxExpect(configAck.command == 17 && configAck.token == 42 && configAck.payload == Data([2, 0, 0, 0, 0x20, 0x03, 0x5e, 0x01, 0]), "NS150GX 800x350 9-byte media config reply")
    let startAck = try media(aux, 112, token: 43)
    try ns150gxExpect(startAck.command == 113 && startAck.token == 43, "NS150GX media dataStart reply")

    let video = try connect(10920)
    defer { video.close() }
    try ns150gxExpect(started.wait(timeout: .now() + 4) == .success, "NS150GX handshake completed")
    if let error = startError.get() { throw error }
    try ns150gxExpect(connection.mediaSize == .init(width: 800, height: 350, fps: 30), "NS150GX negotiated 800x350@30")

    // Pull 1: empty frame response (4 zero bytes)
    try video.write(TailingProtocol.auxiliary(114, token: 100))
    try connection.waitForH264Request()
    try connection.sendEmptyFrame()
    try ns150gxExpect(try video.readExactly(4, timeout: 2) == Data([0, 0, 0, 0]), "NS150GX empty frame reply")

    // Pull 2: real H.264 Annex-B frame without timestamp trailer
    let sample = Data([0, 0, 0, 1, 0x67, 0x42, 0x00, 0x1e, 0, 0, 0, 1, 0x65, 0x88])
    try video.write(TailingProtocol.auxiliary(114, token: 101))
    try connection.waitForH264Request()
    try connection.sendH264(sample, keyframe: true)
    let header = try video.readExactly(4, timeout: 2)
    try ns150gxExpect(Int(header.uint32LE(0)) == sample.count, "NS150GX H.264 frame length")
    try ns150gxExpect(try video.readExactly(sample.count, timeout: 2) == sample, "NS150GX H.264 frame bytes")
    print("PASS: NS150GX (2025) PXC handshake, 0x103b0 redaction, 9B 800x350 reply and pull-paced H.264")
}

func cfmoto800MTXSession(identity: TailingIdentity) throws {
    let address = "127.0.0.1"
    let probe = try TailingSocket.listening(localIP: address, port: 10930)
    defer { probe.close() }
    let logs = NS150GXBox<[String]>([])
    let phone = TailingPhoneInfo(package: "com.cfmoto.cfmotointernational", versionCode: 18, model: "iPhone",
                                 systemVersion: "18.0", width: 448, height: 736, rotation: 0)
    let connection = PxcConnection(localIP: address, targetIP: address, phone: phone, dashboard: "春风 800MT-X",
                                   identityProvider: { identity }, discoversEasyConn: false, variant: .cfmoto800MTX,
                                   heartbeatInterval: 0.25, log: { message in
                                       var current = logs.get()
                                       current.append(message)
                                       logs.set(current)
                                   })
    defer { connection.close() }
    let started = DispatchSemaphore(value: 0)
    let startError = NS150GXBox<Error?>(nil)
    DispatchQueue.global().async {
        defer { started.signal() }
        do { try connection.start() }
        catch { startError.set(error) }
    }
    func connect(_ port: UInt16) throws -> TailingSocket {
        let socket = try TailingSocket.create()
        try socket.connect(localIP: address, remoteIP: address, port: port)
        return socket
    }
    var sawMainHeartbeat = false
    var sawSecondaryHeartbeat = false
    func readNonHeartbeat(_ socket: TailingSocket, isMain: Bool) throws -> TailingProtocol.Control {
        while true {
            let frame = try TailingProtocol.readControl { try socket.readExactly($0, timeout: 2) }
            if frame.command == 0x70000000 {
                try ns150gxExpect(frame.payload.isEmpty, "800MT-X proactive heartbeat payload empty")
                if isMain { sawMainHeartbeat = true } else { sawSecondaryHeartbeat = true }
                continue
            }
            return frame
        }
    }
    func control(_ socket: TailingSocket, isMain: Bool, _ command: UInt32, _ payload: Data = Data()) throws -> TailingProtocol.Control {
        try socket.write(TailingProtocol.control(command, payload: payload))
        return try readNonHeartbeat(socket, isMain: isMain)
    }
    func media(_ socket: TailingSocket, _ command: UInt16, token: UInt32 = 1, _ payload: Data = Data()) throws -> TailingProtocol.Auxiliary {
        try socket.write(TailingProtocol.auxiliary(command, token: token, payload: payload))
        return try TailingProtocol.readAuxiliary { try socket.readExactly($0, timeout: 2) }
    }

    let probeSocket = try acceptNS150GXProbe(probe, address: address)
    defer { probeSocket.close() }
    let probeReq = try TailingProtocol.readControl { try probeSocket.readExactly($0, timeout: 2) }
    try ns150gxExpect(probeReq.command == 0x70000010, "800MT-X 10930 probe command")
    try probeSocket.write(TailingProtocol.control(0x70000011, payload: TailingProtocol.json(["status": true])))

    let main = try connect(10922)
    defer { main.close() }
    try ns150gxExpect(try control(main, isMain: true, 0x10000).command == 0x10001, "800MT-X primary channel")
    let infoAck = try control(main, isMain: true, 0x10010, try TailingProtocol.json([
        "HUName": "CFMOTO-800MTX", "HUID": "CRCP-SIMULATED-HUID", "channel": "66660732",
        "flavor": 65536, "supportFunction": 128
    ]))
    try ns150gxExpect(infoAck.command == 0x10011, "800MT-X clientInfo reply")
    let infoJSON = try TailingProtocol.object(infoAck.payload)
    try ns150gxExpect((infoJSON["supportFunction"] as? Int) == 128, "800MT-X supportFunction 128")
    try ns150gxExpect((infoJSON["supportSyncCorrectTime"] as? Bool) == false, "800MT-X supportSyncCorrectTime false")
    try ns150gxExpect((infoJSON["phoneOs"] as? String) == "iOS", "800MT-X phoneOs iOS")
    try ns150gxExpect(infoJSON["supportScreenTouch"] == nil, "800MT-X does not advertise touch")

    let secondary = try connect(10922)
    defer { secondary.close() }
    try ns150gxExpect(try control(secondary, isMain: false, 0x20000).command == 0x20001, "800MT-X secondary channel")

    let snAck = try control(secondary, isMain: false, 0x103e0, try TailingProtocol.json(["sn": "TEST800MTX"]))
    try ns150gxExpect(snAck.command == 0x103e1, "800MT-X CHECK_SN ack")
    let snResult = try readNonHeartbeat(secondary, isMain: false)
    try ns150gxExpect(snResult.command == 0x201c0, "800MT-X CHECK_SN_RESULT")
    let snJSON = try TailingProtocol.object(snResult.payload)
    try ns150gxExpect((snJSON["isOk"] as? Bool) == true && (snJSON["client_set"] as? String) == "easy_conn", "800MT-X SN result")
    try secondary.write(TailingProtocol.control(0x201c1))

    for (cmd, body) in [(UInt32(0x10780), Data("{\"log\":\"ok\"}".utf8)),
                        (UInt32(0x103a0), Data("{\"port\":21}".utf8)),
                        (UInt32(0x10020), Data("{\"music\":1}".utf8)),
                        (UInt32(0x104a0), Data("{}".utf8))] {
        let ack = try control(secondary, isMain: false, cmd, body)
        try ns150gxExpect(ack.command == cmd &+ 1 && ack.payload.isEmpty, "800MT-X notify ack for 0x\(String(cmd, radix: 16))")
    }

    var validTime = Data(repeating: 0, count: 16)
    validTime[0] = 0xfe; validTime[1] = 0xff; validTime[8] = 1
    validTime.append(contentsOf: "2026-12-06 11:30:00.123000000".utf8)
    let timeSyncEcho = try control(secondary, isMain: false, 0x10600, validTime)
    try ns150gxExpect(timeSyncEcho.command == 0x10601 && timeSyncEcho.payload == validTime, "800MT-X HU_TIME_SYNC echoes valid bike stamp")

    var epochTime = Data(repeating: 0, count: 16)
    epochTime.append(contentsOf: "1970-01-01 00:00:05.000000000".utf8)
    let timeSyncPhone = try control(secondary, isMain: false, 0x10600, epochTime)
    try ns150gxExpect(timeSyncPhone.command == 0x10601 && timeSyncPhone.payload.count == 45, "800MT-X HU_TIME_SYNC 1970 fallback length")
    let fallbackStamp = String(decoding: timeSyncPhone.payload[16..<45], as: UTF8.self)
    try ns150gxExpect(!fallbackStamp.hasPrefix("1970") && fallbackStamp.contains(":"), "800MT-X HU_TIME_SYNC 1970 replaced by phone time")

    let queryTime = try control(secondary, isMain: false, 0x10450)
    try ns150gxExpect(queryTime.command == 0x10451, "800MT-X HU_QUERY_TIME reply")
    let queryTimeJSON = try TailingProtocol.object(queryTime.payload)
    try ns150gxExpect((queryTimeJSON["dateTime"] as? String)?.isEmpty == false, "800MT-X HU_QUERY_TIME JSON dateTime")

    let aux = try connect(10921)
    defer { aux.close() }
    var configBody = Data()
    configBody.appendLE(UInt16(460)); configBody.appendLE(UInt16(750))
    configBody.appendLE(UInt32(0)); configBody.appendLE(UInt32(2))
    configBody.append(Data(repeating: 0, count: 17) + Data([0]))
    let configAck = try media(aux, 16, token: 42, configBody)
    try ns150gxExpect(configAck.command == 17 && configAck.token == 42 && configAck.payload == Data([2, 0, 0, 0, 0xc0, 0x01, 0xe0, 0x02, 0]),
                      "800MT-X 460x750->448x736 9B capture reply")
    let startAck = try media(aux, 112, token: 43)
    try ns150gxExpect(startAck.command == 113 && startAck.token == 43, "800MT-X media dataStart reply")

    let video = try connect(10920)
    defer { video.close() }
    try ns150gxExpect(started.wait(timeout: .now() + 4) == .success, "800MT-X handshake completed")
    if let error = startError.get() { throw error }
    try ns150gxExpect(connection.mediaSize == .init(width: 448, height: 736, fps: 30), "800MT-X negotiated 448x736@30")

    let sample = Data([0, 0, 0, 1, 0x67, 0x42, 0x00, 0x1e, 0, 0, 0, 1, 0x65, 0x88])
    try video.write(TailingProtocol.auxiliary(114, token: 101))
    try connection.waitForH264Request()
    try connection.sendH264(sample, keyframe: true)
    let header = try video.readExactly(4, timeout: 2)
    try ns150gxExpect(Int(header.uint32LE(0)) == sample.count, "800MT-X H.264 frame length")
    try ns150gxExpect(try video.readExactly(sample.count, timeout: 2) == sample, "800MT-X H.264 frame bytes")

    if !sawMainHeartbeat {
        let hb = try TailingProtocol.readControl { try main.readExactly($0, timeout: 2) }
        try ns150gxExpect(hb.command == 0x70000000 && hb.payload.isEmpty, "800MT-X proactive CAR_CTRL heartbeat")
        sawMainHeartbeat = true
    }
    if !sawSecondaryHeartbeat {
        let hb = try TailingProtocol.readControl { try secondary.readExactly($0, timeout: 2) }
        try ns150gxExpect(hb.command == 0x70000000 && hb.payload.isEmpty, "800MT-X proactive CAR_DATA heartbeat")
        sawSecondaryHeartbeat = true
    }
    try ns150gxExpect(sawMainHeartbeat && sawSecondaryHeartbeat, "800MT-X dual-channel heartbeats active")
    try main.write(TailingProtocol.control(0x70000001))
    try secondary.write(TailingProtocol.control(0x70000001))
    Thread.sleep(forTimeInterval: 0.05)
    let capturedLogs = logs.get()
    for ignored in ["未命名命令 0x000104a0", "未命名命令 0x000201c1", "未命名命令 0x70000001"] {
        try ns150gxExpect(!capturedLogs.contains(where: { $0.contains(ignored) }), "unexpected unnamed log: \(ignored)")
    }

    video.close()
    var detectedClose = false
    for _ in 0..<20 {
        do { try connection.checkHealth() }
        catch { detectedClose = true; break }
        Thread.sleep(forTimeInterval: 0.05)
    }
    try ns150gxExpect(detectedClose, "800MT-X clean FIN on active video triggers disconnect")
    print("PASS: 春风 800MT-X 握手、双通道主动心跳、0x104a0/ACK 静默处理、460×750→448×736 协商、H.264 拉帧与断连感知")
}

func cfmoto450CLCSession(identity: TailingIdentity) throws {
    let address = "127.0.0.1"
    func connect(_ port: UInt16) throws -> TailingSocket {
        let socket = try TailingSocket.create()
        try socket.connect(localIP: address, remoteIP: address, port: port)
        return socket
    }
    func media(_ socket: TailingSocket, _ command: UInt16, token: UInt32 = 1, _ payload: Data = Data()) throws -> TailingProtocol.Auxiliary {
        try socket.write(TailingProtocol.auxiliary(command, token: token, payload: payload))
        return try TailingProtocol.readAuxiliary { try socket.readExactly($0, timeout: 2) }
    }
    func captureBody(_ width: UInt16, _ height: UInt16, _ fps: UInt32, _ encoder: UInt32 = 2) -> Data {
        var data = Data()
        data.appendLE(width); data.appendLE(height); data.appendLE(fps); data.appendLE(encoder)
        data.append(Data(repeating: 0, count: 17) + Data([0]))
        return data
    }

    // Part 1: Standard (non-CRCP) observe-only session:
    // - No proactive heartbeats, no 0x10351 ACK on observe-only 0x10350, no speculative ACK on unknown even command.
    // - Active 10921 media FIN triggers disconnect.
    do {
        let probe = try TailingSocket.listening(localIP: address, port: 10930)
        defer { probe.close() }
        let logs = NS150GXBox<[String]>([])
        let buttons = NS150GXBox<[(Int, Int)]>([])
        let phone = TailingPhoneInfo(package: "com.cfmoto.cfmotointernational", versionCode: 18, model: "iPhone",
                                     systemVersion: "18.0", width: 480, height: 480, rotation: 0)
        let connection = PxcConnection(localIP: address, targetIP: address, phone: phone, dashboard: "春风 450CL-C",
                                       identityProvider: { identity }, discoversEasyConn: false, variant: .cfmoto450CLC,
                                       acknowledgesButtonEvents: false, heartbeatInterval: 0.2,
                                       onInput: { event in
                                           if case let .button(code, type) = event { buttons.update { $0.append((code, type)) } }
                                       },
                                       log: { msg in logs.update { $0.append(msg) } })
        defer { connection.close() }
        let started = DispatchSemaphore(value: 0)
        let startError = NS150GXBox<Error?>(nil)
        DispatchQueue.global().async {
            defer { started.signal() }
            do { try connection.start() } catch { startError.set(error) }
        }
        let probeSocket = try acceptNS150GXProbe(probe, address: address)
        defer { probeSocket.close() }
        let probeReq = try TailingProtocol.readControl { try probeSocket.readExactly($0, timeout: 2) }
        try ns150gxExpect(probeReq.command == 0x70000010, "450CL-C std 10930 probe")
        try probeSocket.write(TailingProtocol.control(0x70000011, payload: TailingProtocol.json(["status": true])))

        let main = try connect(10922)
        defer { main.close() }
        try main.write(TailingProtocol.control(0x10000))
        try ns150gxExpect(try TailingProtocol.readControl { try main.readExactly($0, timeout: 2) }.command == 0x10001, "std CAR_CTRL ack")
        try main.write(TailingProtocol.control(0x10010, payload: TailingProtocol.json([
            "HUName": "CFMOTO-450CLC", "HUID": "CF450CLC-STANDARD-001"
        ])))
        let infoAck = try TailingProtocol.readControl { try main.readExactly($0, timeout: 2) }
        let infoJSON = try TailingProtocol.object(infoAck.payload)
        try ns150gxExpect(infoAck.command == 0x10011 && infoJSON["supportSyncCorrectTime"] == nil, "non-CRCP omits CRCP-only flag")

        // Observe-only 0x10350 and unknown even 0x10990 must NOT produce replies; next heartbeat reply must come directly.
        try main.write(TailingProtocol.control(0x10350, identifier: 55, payload: Data("{\"code\":4357,\"type\":2}".utf8)))
        try main.write(TailingProtocol.control(0x10990, payload: Data([1, 2, 3])))
        try main.write(TailingProtocol.control(0x70000000))
        let hbAck = try TailingProtocol.readControl { try main.readExactly($0, timeout: 2) }
        try ns150gxExpect(hbAck.command == 0x70000001, "observe-only 0x10350 and unknown 0x10990 send no unsolicited ACK")

        let aux = try connect(10921)
        defer { aux.close() }
        try aux.write(TailingProtocol.auxiliary(32, token: 9, payload: Data([1, 0, 100, 0, 100, 0, 0, 0])))
        try ns150gxExpect(try media(aux, 16, token: 11, captureBody(480, 480, 0)).command == 17, "std 480x480 ack")
        try ns150gxExpect(try media(aux, 112, token: 12).command == 113, "std dataStart ack")
        let video = try connect(10920)
        defer { video.close() }
        try ns150gxExpect(started.wait(timeout: .now() + 4) == .success, "std handshake completed")
        if let err = startError.get() { throw err }

        // Confirm non-CRCP sends NO proactive heartbeat over 0.45s (> 2x heartbeatInterval).
        var sawUnexpectedHeartbeat = false
        do {
            _ = try TailingProtocol.readControl { try main.readExactly($0, timeout: 0.45) }
            sawUnexpectedHeartbeat = true
        } catch TailingError.timeout { }
        try ns150gxExpect(!sawUnexpectedHeartbeat, "non-CRCP 450CL-C must not send proactive heartbeats")
        try ns150gxExpect(buttons.get().isEmpty, "observe-only 450CL-C must not dispatch onInput")
        let stdLogs = logs.get()
        try ns150gxExpect(!stdLogs.contains(where: { $0.contains("CF450CLC-STANDARD-001") }), "450CL-C redacts full HUID in logs")

        // Active 10921 media FIN must trigger disconnect.
        aux.close()
        var detectedMediaClose = false
        for _ in 0..<20 {
            do { try connection.checkHealth() } catch { detectedMediaClose = true; break }
            Thread.sleep(forTimeInterval: 0.05)
        }
        try ns150gxExpect(detectedMediaClose, "450CL-C active 10921 media FIN triggers disconnect")
    }

    // Part 2: CRCP + enabled whitelisted buttons + role replacement + FPS-only update + size-change controlled reconnect.
    do {
        let probe = try TailingSocket.listening(localIP: address, port: 10930)
        defer { probe.close() }
        let negotiatedEvents = NS150GXBox<[(PxcConnection.MediaSize, Int)]>([])
        let buttonEvents = NS150GXBox<[(Int, Int)]>([])
        let phone = TailingPhoneInfo(package: "com.cfmoto.cfmotointernational", versionCode: 18, model: "iPhone",
                                     systemVersion: "18.0", width: 480, height: 480, rotation: 0)
        let connection = PxcConnection(localIP: address, targetIP: address, phone: phone, dashboard: "春风 450CL-C",
                                       identityProvider: { identity }, discoversEasyConn: false, variant: .cfmoto450CLC,
                                       acknowledgesButtonEvents: true, heartbeatInterval: 0.2,
                                       onNegotiatedSize: { size, generation in
                                           negotiatedEvents.update { $0.append((size, generation)) }
                                       },
                                       onInput: { event in
                                           if case let .button(code, type) = event {
                                               buttonEvents.update { $0.append((code, type)) }
                                           }
                                       },
                                       log: { _ in })
        defer { connection.close() }
        let started = DispatchSemaphore(value: 0)
        let startError = NS150GXBox<Error?>(nil)
        DispatchQueue.global().async {
            defer { started.signal() }
            do { try connection.start() } catch { startError.set(error) }
        }
        var sawMainHeartbeat = false
        var sawSecondaryHeartbeat = false
        func readNonHeartbeat(_ socket: TailingSocket, isMain: Bool) throws -> TailingProtocol.Control {
            while true {
                let frame = try TailingProtocol.readControl { try socket.readExactly($0, timeout: 2) }
                if frame.command == 0x70000000 {
                    if isMain { sawMainHeartbeat = true } else { sawSecondaryHeartbeat = true }
                    continue
                }
                return frame
            }
        }
        func control(_ socket: TailingSocket, isMain: Bool, _ command: UInt32, identifier: UInt32 = 0, _ payload: Data = Data()) throws -> TailingProtocol.Control {
            try socket.write(TailingProtocol.control(command, identifier: identifier, payload: payload))
            return try readNonHeartbeat(socket, isMain: isMain)
        }

        let probeSocket = try acceptNS150GXProbe(probe, address: address)
        defer { probeSocket.close() }
        _ = try TailingProtocol.readControl { try probeSocket.readExactly($0, timeout: 2) }
        try probeSocket.write(TailingProtocol.control(0x70000011, payload: TailingProtocol.json(["status": true])))

        let oldMain = try connect(10922)
        defer { oldMain.close() }
        try ns150gxExpect(try control(oldMain, isMain: true, 0x10000).command == 0x10001, "CRCP old CAR_CTRL")
        let main = try connect(10922)
        defer { main.close() }
        try ns150gxExpect(try control(main, isMain: true, 0x10000).command == 0x10001, "CRCP replacement CAR_CTRL")
        // Closing superseded CAR_CTRL socket must NOT tear down the session.
        oldMain.close()
        Thread.sleep(forTimeInterval: 0.05)
        try connection.checkHealth()

        let infoAck = try control(main, isMain: true, 0x10010, try TailingProtocol.json([
            "HUName": "CFMOTO-450CLC", "HUID": "CRCP-450CLC-SIM", "channel": "66660732", "flavor": 65536
        ]))
        let infoJSON = try TailingProtocol.object(infoAck.payload)
        try ns150gxExpect(infoAck.command == 0x10011 && (infoJSON["supportSyncCorrectTime"] as? Bool) == false, "CRCP clientInfo")

        let secondary = try connect(10922)
        defer { secondary.close() }
        try ns150gxExpect(try control(secondary, isMain: false, 0x20000).command == 0x20001, "CRCP CAR_DATA")
        _ = try control(secondary, isMain: false, 0x103e0, try TailingProtocol.json(["sn": "TEST450CLC"]))
        try ns150gxExpect(try readNonHeartbeat(secondary, isMain: false).command == 0x201c0, "CRCP SN result")
        try secondary.write(TailingProtocol.control(0x201c1))

        // Factory BACK (0x2012) must receive NO 0x10351 ACK and NO onInput even when acknowledgesButtonEvents == true.
        try main.write(TailingProtocol.control(0x10350, identifier: 76, payload: Data("{\"code\":8210,\"type\":2}".utf8)))
        // Whitelisted dpadUp (0x1105) receives 0x10351 echoing identifier 77.
        let btnAck = try control(main, isMain: true, 0x10350, identifier: 77, Data("{\"code\":4357,\"type\":2}".utf8))
        try ns150gxExpect(btnAck.command == 0x10351 && btnAck.identifier == 77, "whitelisted 0x10350 echoes id=77; 0x2012 gets no ACK")

        let aux = try connect(10921)
        defer { aux.close() }
        try ns150gxExpect(try media(aux, 16, token: 11, captureBody(480, 480, 0)).command == 17, "CRCP initial 480x480")
        try ns150gxExpect(try media(aux, 112, token: 12).command == 113, "CRCP dataStart")
        let video = try connect(10920)
        defer { video.close() }
        try ns150gxExpect(started.wait(timeout: .now() + 4) == .success, "CRCP handshake completed")
        if let err = startError.get() { throw err }

        // FPS-only update (480x480@30 -> 480x480@25) keeps session alive and preserves pending pull.
        let sample = Data([0, 0, 0, 1, 0x67, 0x42, 0x00, 0x1e, 0, 0, 0, 1, 0x65, 0x88])
        try video.write(TailingProtocol.auxiliary(114, token: 201))
        let fpsAck = try media(aux, 16, token: 13, captureBody(480, 480, 25))
        try ns150gxExpect(fpsAck.command == 17 && connection.mediaSize == .init(width: 480, height: 480, fps: 25) && connection.currentMediaGeneration == 1,
                          "450CL-C FPS-only mid-session update")
        let grant = try connection.waitForH264Grant()
        try ns150gxExpect(grant == .init(size: .init(width: 480, height: 480, fps: 25), generation: 1), "FPS-only preserves pending 114 pull")
        try connection.sendH264(sample, keyframe: true)
        let hdr = try video.readExactly(4, timeout: 2)
        try ns150gxExpect(Int(hdr.uint32LE(0)) == sample.count && (try video.readExactly(sample.count, timeout: 2)) == sample, "post-FPS frame sent")

        if !sawMainHeartbeat {
            let hb = try TailingProtocol.readControl { try main.readExactly($0, timeout: 2) }
            try ns150gxExpect(hb.command == 0x70000000, "CRCP CAR_CTRL heartbeat")
            sawMainHeartbeat = true
        }
        if !sawSecondaryHeartbeat {
            let hb = try TailingProtocol.readControl { try secondary.readExactly($0, timeout: 2) }
            try ns150gxExpect(hb.command == 0x70000000, "CRCP CAR_DATA heartbeat")
            sawSecondaryHeartbeat = true
        }
        try ns150gxExpect(sawMainHeartbeat && sawSecondaryHeartbeat, "CRCP dual-channel heartbeats active")

        // Mid-session dimension change (480x480 -> 640x480) reports new size then fails for controlled reconnect.
        try aux.write(TailingProtocol.auxiliary(16, token: 14, payload: captureBody(640, 480, 30)))
        var reconnected = false
        for _ in 0..<20 {
            do { try connection.checkHealth() } catch { reconnected = true; break }
            Thread.sleep(forTimeInterval: 0.05)
        }
        try ns150gxExpect(reconnected, "450CL-C mid-session dimension change triggers controlled reconnect")
        Thread.sleep(forTimeInterval: 0.05)
        let events = negotiatedEvents.get()
        try ns150gxExpect(events.contains(where: { $0.0 == .init(width: 480, height: 480, fps: 30) })
                          && events.contains(where: { $0.0 == .init(width: 480, height: 480, fps: 25) })
                          && events.contains(where: { $0.0 == .init(width: 640, height: 480, fps: 30) }),
                          "450CL-C negotiatedEvents recorded initial, FPS-only, and resize sizes")
        let recordedButtons = buttonEvents.get()
        try ns150gxExpect(recordedButtons.count == 1 && recordedButtons[0] == (0x1105, 2), "only whitelisted 0x1105 dispatched, 0x2012 rejected")
    }
    print("PASS: 春风 450CL-C 非 CRCP 静默只观测、媒体 FIN 感知、CRCP 双通道心跳与角色替换、白名单 0x10350/保护 0x2012、FPS 更新与尺寸变更受控重连")
}
