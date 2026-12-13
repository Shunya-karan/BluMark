import Flutter
import UIKit
import CoreBluetooth
import Security
import CryptoKit
import UniformTypeIdentifiers

private final class BleStreamHandler: NSObject, FlutterStreamHandler {
  let onListenHandler: (FlutterEventSink?) -> FlutterError?
  let onCancelHandler: (Any?) -> FlutterError?

  init(onListen: @escaping (FlutterEventSink?) -> FlutterError?,
       onCancel: @escaping (Any?) -> FlutterError?) {
    onListenHandler = onListen
    onCancelHandler = onCancel
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    onListenHandler(events)
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    onCancelHandler(arguments)
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate,
  CBCentralManagerDelegate, CBPeripheralManagerDelegate, CBPeripheralDelegate,
  UIDocumentPickerDelegate, UIDocumentInteractionControllerDelegate {
  private let serviceUUID = CBUUID(string: "6F7A9E40-6B6A-4F7C-8B1E-1D7B6A4D0C20")
  private let writeUUID = CBUUID(string: "6F7A9E41-6B6A-4F7C-8B1E-1D7B6A4D0C20")

  private var central: CBCentralManager?
  private var peripheral: CBPeripheralManager?
  private var eventSink: FlutterEventSink?
  private var discovered = [UUID: CBPeripheral]()
  private var submitPeripheral: CBPeripheral?
  private var submitCharacteristic: CBCharacteristic?
  private var submitResult: FlutterResult?
  private var filePickerResult: FlutterResult?
  private var documentInteractionController: UIDocumentInteractionController?
  private var activeSessionCode: String?
  private var submitSessionCode: String?
  private var submitCharacteristicDeviceId: String?
  private var scanTimer: Timer?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    configureChannels(messenger)
  }

  private func configureChannels(_ messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(
      name: "blumark/app/info",
      binaryMessenger: messenger
    ).setMethodCallHandler { [weak self] call, result in
      guard call.method == "getAppInfo" else { result(FlutterMethodNotImplemented); return }
      let bundle = Bundle.main
      result([
        "versionName": bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0",
        "buildNumber": bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1",
        "packageName": bundle.bundleIdentifier ?? "com.blumark.blumark",
      ])
    }

    FlutterMethodChannel(
      name: "blumark/attendance_device_key",
      binaryMessenger: messenger
    ).setMethodCallHandler { [weak self] call, result in
      guard call.method == "registerKey" else { result(FlutterMethodNotImplemented); return }
      let identifier = (call.arguments as? [String: Any])?["deviceIdentifier"] as? String ?? ""
      do {
        let credentials = try self?.deviceCredentials(identifier: identifier)
        result(credentials)
      } catch {
        result(FlutterError(code: "DEVICE_KEY_UNAVAILABLE",
                            message: "Could not prepare the attendance device key",
                            details: nil))
      }
    }

    FlutterMethodChannel(
      name: "blumark/files",
      binaryMessenger: messenger
    ).setMethodCallHandler { [weak self] call, result in
      guard call.method == "pickStudyMaterial" else { result(FlutterMethodNotImplemented); return }
      self?.pickStudyMaterial(result: result)
    }

    FlutterMethodChannel(
      name: "blumark/attendance_reports",
      binaryMessenger: messenger
    ).setMethodCallHandler { [weak self] call, result in
      guard let args = call.arguments as? [String: Any] else {
        result(FlutterError(code: "INVALID_ARGUMENTS", message: "Invalid arguments", details: nil))
        return
      }
      if call.method == "save" {
        self?.saveFile(args: args, result: result)
      } else if ["open", "share"].contains(call.method) {
        self?.fileAction(call.method, args: args, result: result)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }

    FlutterEventChannel(
      name: "blumark/ble/events",
      binaryMessenger: messenger
    ).setStreamHandler(BleStreamHandler(onListen: { [weak self] sink in
      self?.eventSink = sink
      return nil
    }, onCancel: { [weak self] _ in
      self?.eventSink = nil
      return nil
    }))

    FlutterMethodChannel(
      name: "blumark/ble/methods",
      binaryMessenger: messenger
    ).setMethodCallHandler { [weak self] call, result in
      self?.handleBle(call: call, result: result)
    }
  }

  private func handleBle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "requestPermissions":
      if central == nil { central = CBCentralManager(delegate: self, queue: .main) }
      if peripheral == nil { peripheral = CBPeripheralManager(delegate: self, queue: .main) }
      result(central?.authorization == .allowedAlways || central?.authorization == .allowedAlways)
    case "getDeviceStatus":
      let centralState = central?.state ?? .unknown
      result([
        "bluetoothOn": centralState == .poweredOn,
        "bluetoothPermissionGranted": central?.authorization == .allowedAlways,
        "locationRequired": false,
        "locationOn": true,
      ])
    case "openBluetoothSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(true)
    case "openLocationSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(true)
    case "startStudentScan":
      startStudentScan(result: result)
    case "stopStudentScan":
      stopStudentScan(result: result)
    case "startTeacherSession":
      let code = (call.arguments as? [String: Any])?["sessionCode"] as? String
      startTeacherSession(code: code, result: result)
    case "stopTeacherSession":
      stopTeacherSession(result: result)
    case "submitStudentAttendance":
      let args = call.arguments as? [String: Any]
      submitStudentAttendance(
        address: args?["deviceAddress"] as? String,
        sessionCode: args?["sessionCode"] as? String,
        deviceId: args?["registeredDeviceId"] as? String,
        result: result
      )
    case "prepareVerifiedTeacherKey", "startVerifiedTeacherSession",
         "confirmVerifiedAttendance", "submitVerifiedStudentAttendance":
      result(FlutterError(code: "VERIFIED_BLE_UNAVAILABLE",
                          message: "Verified BLE is not configured for iOS yet.",
                          details: nil))
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func startStudentScan(result: @escaping FlutterResult) {
    if central == nil { central = CBCentralManager(delegate: self, queue: .main) }
    guard central?.state == .poweredOn else {
      result(FlutterError(code: "BLUETOOTH_OFF", message: "Bluetooth is turned off", details: nil))
      return
    }
    discovered.removeAll()
    central?.scanForPeripherals(withServices: [serviceUUID], options: [
      CBCentralManagerScanOptionAllowDuplicatesKey: true
    ])
    emit(["type": "status", "state": "scanning"])
    scanTimer?.invalidate()
    scanTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: false) { [weak self] _ in
      self?.stopStudentScan(result: nil)
      self?.emit(["type": "status", "state": "scanComplete"])
    }
    result(true)
  }

  private func stopStudentScan(result: FlutterResult?) {
    scanTimer?.invalidate()
    scanTimer = nil
    central?.stopScan()
    emit(["type": "status", "state": "stopped"])
    result?(true)
  }

  private func startTeacherSession(code: String?, result: @escaping FlutterResult) {
    guard let code = code, !code.isEmpty else {
      result(FlutterError(code: "BLE_ERROR", message: "Session code is required", details: nil))
      return
    }
    activeSessionCode = code
    if peripheral == nil { peripheral = CBPeripheralManager(delegate: self, queue: .main) }
    guard peripheral?.state == .poweredOn else {
      result(FlutterError(code: "BLUETOOTH_OFF", message: "Bluetooth is turned off", details: nil))
      return
    }
    configurePeripheral(code: code)
    result(true)
  }

  private func configurePeripheral(code: String) {
    peripheral?.removeAllServices()
    let service = CBMutableService(type: serviceUUID, primary: true)
    let characteristic = CBMutableCharacteristic(
      type: writeUUID,
      properties: [.write],
      value: nil,
      permissions: [.writeable]
    )
    service.characteristics = [characteristic]
    peripheral?.add(service)
  }

  private func stopTeacherSession(result: @escaping FlutterResult) {
    peripheral?.stopAdvertising()
    peripheral?.removeAllServices()
    activeSessionCode = nil
    result(true)
  }

  private func submitStudentAttendance(address: String?, sessionCode: String?, deviceId: String?, result: @escaping FlutterResult) {
    guard let address, let sessionCode, let deviceId,
          let uuid = UUID(uuidString: address),
          let peripheral = discovered[uuid] else {
      result(FlutterError(code: "BLE_SUBMIT_FAILED", message: "Teacher device not found", details: nil))
      return
    }
    submitPeripheral = peripheral
    submitSessionCode = sessionCode
    submitCharacteristicDeviceId = deviceId
    submitResult = result
    central?.connect(peripheral, options: nil)
  }

  private func emit(_ event: [String: Any]) {
    eventSink?(event)
  }

  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    emit([
      "type": "status",
      "state": central.state == .poweredOn ? "bluetoothOn" : "bluetoothOff",
      "bluetoothOn": central.state == .poweredOn,
      "bluetoothPermissionGranted": central.authorization == .allowedAlways,
    ])
  }

  func centralManager(_ central: CBCentralManager,
                      didDiscover peripheral: CBPeripheral,
                      advertisementData: [String: Any],
                      rssi RSSI: NSNumber) {
    discovered[peripheral.identifier] = peripheral
    var sessionCode: String?
    if let serviceData = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data],
       let data = serviceData[serviceUUID] {
      sessionCode = decodeSessionCode(primary: data,
                                      extensionData: (advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data])?[CBUUID(string: "6F7A9E43-6B6A-4F7C-8B1E-1D7B6A4D0C20")])
    }
    if sessionCode == nil,
       let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String,
       name.hasPrefix("BluMark Attendance|") {
      sessionCode = String(name.dropFirst("BluMark Attendance|".count))
    }
    guard let sessionCode else { return }
    let rssi = RSSI.intValue
    emit([
      "type": "teacherFound",
      "deviceAddress": peripheral.identifier.uuidString,
      "deviceName": advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? "BluMark Attendance",
      "sessionCode": sessionCode,
      "rssi": rssi,
      "lowSignal": rssi < -80,
      "rssiAvailable": true,
    ])
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    peripheral.delegate = self
    peripheral.discoverServices([serviceUUID])
  }

  func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
    submitResult?(FlutterError(code: "BLE_SUBMIT_FAILED", message: "Connection failed", details: nil))
    submitResult = nil
  }

  func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
    submitPeripheral = nil
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard let service = peripheral.services?.first(where: { $0.uuid == serviceUUID }) else {
      submitResult?(FlutterError(code: "BLE_SUBMIT_FAILED", message: "Attendance service unavailable", details: nil))
      submitResult = nil
      return
    }
    peripheral.discoverCharacteristics([writeUUID], for: service)
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
    guard let characteristic = service.characteristics?.first(where: { $0.uuid == writeUUID }),
          let sessionCode = submitSessionCode,
          let deviceId = submitCharacteristicDeviceId else { return }
    submitCharacteristic = characteristic
    let packet = attendancePacket(sessionCode: sessionCode, deviceId: deviceId)
    guard let packet else {
      submitResult?(FlutterError(code: "BLE_SUBMIT_FAILED", message: "Invalid device or session", details: nil))
      submitResult = nil
      return
    }
    peripheral.writeValue(packet, for: characteristic, type: .withResponse)
  }

  func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
    if let error {
      submitResult?(FlutterError(code: "BLE_SUBMIT_FAILED", message: error.localizedDescription, details: nil))
    } else {
      submitResult?(true)
    }
    submitResult = nil
    central?.cancelPeripheralConnection(peripheral)
  }

  func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
    if peripheral.state == .poweredOn, let code = activeSessionCode {
      configurePeripheral(code: code)
    }
  }

  func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
    guard activeSessionCode != nil else { return }
    if let error {
      emit(["type": "status", "state": "error", "errorCode": error.localizedDescription])
      return
    }
    peripheral.startAdvertising([
      CBAdvertisementDataServiceUUIDsKey: [serviceUUID],
      CBAdvertisementDataLocalNameKey: "BluMark Attendance|\(activeSessionCode!)",
    ])
  }

  func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
    if let error {
      emit(["type": "status", "state": "error", "errorCode": error.localizedDescription])
    } else {
      emit(["type": "status", "state": "advertising"])
    }
  }

  func peripheralManager(_ peripheral: CBPeripheralManager,
                         didReceiveWrite requests: [CBATTRequest]) {
    for request in requests {
      guard let code = activeSessionCode,
            let packet = decodeAttendancePacket(request.value, expectedCode: code) else {
        peripheral.respond(to: request, withResult: .invalidHandle)
        continue
      }
      emit([
        "type": "attendanceAttempt",
        "sessionCode": packet.sessionCode,
        "deviceId": packet.deviceId,
        "rssiAvailable": false,
      ])
      peripheral.respond(to: request, withResult: .success)
    }
  }

  private func deviceCredentials(identifier: String) throws -> [String: String] {
    guard identifier.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil else {
      throw NSError(domain: "BluMark", code: 1)
    }

    let tag = "com.blumark.attendance.p256.v1".data(using: .utf8)!
    let privateKey: SecKey
    let query: [String: Any] = [
      kSecClass as String: kSecClassKey,
      kSecAttrApplicationTag as String: tag,
      kSecAttrKeyType as String: kSecAttrKeyTypeEC,
      kSecReturnRef as String: true,
    ]
    var item: CFTypeRef?
    if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
       let key = item as? SecKey {
      privateKey = key
    } else {
      let attributes: [String: Any] = [
        kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
        kSecAttrKeySizeInBits as String: 256,
        kSecAttrIsPermanent as String: true,
        kSecAttrApplicationTag as String: tag,
      ]
      var error: Unmanaged<CFError>?
      guard let key = SecKeyCreateRandomKey(attributes as CFDictionary, &error) else {
        throw error?.takeRetainedValue() ?? NSError(domain: "BluMark", code: 2)
      }
      privateKey = key
    }
    guard let publicKey = SecKeyCopyPublicKey(privateKey) else {
      throw NSError(domain: "BluMark", code: 3)
    }
    var publicError: Unmanaged<CFError>?
    guard let external = SecKeyCopyExternalRepresentation(publicKey, &publicError) else {
      throw publicError?.takeRetainedValue() ?? NSError(domain: "BluMark", code: 3)
    }
    var publicData = external as Data
    if publicData.count == 65 {
      let prefix = Data([
        0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86,
        0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a,
        0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03,
        0x42, 0x00,
      ])
      publicData = prefix + publicData
    }
    let publicKeyBase64 = publicData.base64EncodedString()
    let statement = "BluMark/device-registration/v1\n\(identifier)\n\(publicKeyBase64)"
    guard let statementData = statement.data(using: .utf8) else {
      throw NSError(domain: "BluMark", code: 4)
    }
    var signError: Unmanaged<CFError>?
    guard let signatureRef = SecKeyCreateSignature(
      privateKey,
      .ecdsaSignatureMessageX962SHA256,
      statementData as CFData,
      &signError
    ) else {
      throw signError?.takeRetainedValue() ?? NSError(domain: "BluMark", code: 4)
    }
    let signature = signatureRef as Data
    return [
      "publicKey": publicKeyBase64,
      "keyProof": signature.base64EncodedString(),
    ]
  }

  private func pickStudyMaterial(result: @escaping FlutterResult) {
    filePickerResult = result
    let picker = UIDocumentPickerViewController(documentTypes: ["public.item"], in: .import)
    picker.allowsMultipleSelection = false
    picker.delegate = self
    picker.modalPresentationStyle = .formSheet
    topViewController()?.present(picker, animated: true)
  }

  public func documentPicker(_ controller: UIDocumentPickerViewController,
                             didPickDocumentsAt urls: [URL]) {
    defer { filePickerResult = nil }
    guard let sourceURL = urls.first else {
      filePickerResult?(nil)
      return
    }
    let didAccess = sourceURL.startAccessingSecurityScopedResource()
    defer { if didAccess { sourceURL.stopAccessingSecurityScopedResource() } }
    do {
      let destination = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension(sourceURL.pathExtension)
      try FileManager.default.copyItem(at: sourceURL, to: destination)
      let attributes = try FileManager.default.attributesOfItem(atPath: destination.path)
      let size = (attributes[.size] as? NSNumber)?.intValue ?? 0
      let type = UTType(filenameExtension: destination.pathExtension)
      filePickerResult?([
        "path": destination.path,
        "name": sourceURL.lastPathComponent,
        "size": size,
        "mimeType": type?.preferredMIMEType ?? "application/octet-stream",
      ])
    } catch {
      filePickerResult?(FlutterError(code: "PICKER_FAILED",
                                     message: error.localizedDescription,
                                     details: nil))
    }
  }

  public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    filePickerResult?(nil)
    filePickerResult = nil
  }

  private func saveFile(args: [String: Any], result: @escaping FlutterResult) {
    guard let bytes = args["bytes"] as? FlutterStandardTypedData else {
      result(FlutterError(code: "INVALID_FILE", message: "No file bytes", details: nil))
      return
    }
    let format = (args["format"] as? String ?? "pdf").lowercased()
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("BluMarkReports", isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let name = "BluMark-\(Int(Date().timeIntervalSince1970)).\(format)"
      let url = directory.appendingPathComponent(name)
      try bytes.data.write(to: url)
      result(url.path)
    } catch {
      result(FlutterError(code: "SAVE_FAILED", message: error.localizedDescription, details: nil))
    }
  }

  private func fileAction(_ action: String, args: [String: Any], result: @escaping FlutterResult) {
    guard let id = args["id"] as? String else {
      result(FlutterError(code: "INVALID_FILE", message: "Missing file path", details: nil))
      return
    }
    let url = URL(fileURLWithPath: id)
    guard FileManager.default.fileExists(atPath: url.path) else {
      result(FlutterError(code: "FILE_NOT_FOUND", message: "File does not exist", details: nil))
      return
    }
    if action == "share" {
      let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
      topViewController()?.present(controller, animated: true)
    } else {
      documentInteractionController = UIDocumentInteractionController(url: url)
      documentInteractionController?.delegate = self
      if !(documentInteractionController?.presentPreview(animated: true) ?? false) {
        documentInteractionController?.presentOptionsMenu(
          from: topViewController()?.view.bounds ?? .zero,
          in: topViewController()?.view ?? UIView(),
          animated: true
        )
      }
    }
    result(nil)
  }

  public func documentInteractionControllerViewControllerForPreview(
    _ controller: UIDocumentInteractionController
  ) -> UIViewController? {
    topViewController()
  }

  private func topViewController() -> UIViewController? {
    UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first(where: { $0.isKeyWindow })?
      .rootViewController
  }

  private func decodeSessionCode(primary: Data, extensionData: Data?) -> String? {
    var bytes = [UInt8](primary)
    if bytes.count == 6, bytes.allSatisfy({ $0 >= 48 && $0 <= 57 }) {
      return String(bytes: bytes, encoding: .utf8)
    }
    guard bytes.count >= 5, bytes.count <= 10 else { return nil }
    let tag = bytes[0]
    let length = Int(tag & 0x0f)
    let total = 4 + length
    guard tag >> 4 == 8 || tag >> 4 == 9 else { return nil }
    var combined = bytes
    if let extensionData { combined += [UInt8](extensionData) }
    guard combined.count == total else { return nil }
    let suffix = ((Int(combined[1]) & 255) << 16 |
                  (Int(combined[2]) & 255) << 8 |
                  (Int(combined[3]) & 255))
    guard suffix >= 10000 && suffix <= 99999 else { return nil }
    let prefixData = Data(combined[4..<total])
    if tag >> 4 == 8 {
      guard let prefix = String(data: prefixData, encoding: .utf8),
            prefix.unicodeScalars.count >= 1,
            prefix.unicodeScalars.count <= 5 else { return nil }
      return prefix + String(suffix)
    }
    if length % 3 != 0 { return nil }
    var prefix = ""
    var i = 0
    while i + 2 < prefixData.count {
      let point = (Int(prefixData[i]) << 16) |
                  (Int(prefixData[i + 1]) << 8) |
                  Int(prefixData[i + 2])
      guard let scalar = UnicodeScalar(point) else { return nil }
      prefix.append(Character(scalar))
      i += 3
    }
    guard prefix.unicodeScalars.count >= 1 && prefix.unicodeScalars.count <= 5 else { return nil }
    return prefix + String(suffix)
  }

  private func attendancePacket(sessionCode: String, deviceId: String) -> Data? {
    var header: UInt32
    if sessionCode.count == 6,
       sessionCode.allSatisfy(\.isNumber),
       let code = UInt32(sessionCode) {
      header = UInt32(1 << 24) | code
    } else {
      let digest = SHA256.hash(data: Data(sessionCode.utf8))
      let bytes = Array(digest)
      let value = (UInt32(bytes[0]) << 16) |
                  (UInt32(bytes[1]) << 8) |
                  UInt32(bytes[2])
      header = UInt32(2 << 24) | value
    }
    guard let uuid = UUID(uuidString: deviceId) else { return nil }
    var packet = Data()
    packet.append(contentsOf: withUnsafeBytes(of: header.bigEndian) { Array($0) })
    let compact = uuid.uuidString.replacingOccurrences(of: "-", with: "")
    for i in stride(from: 0, to: compact.count, by: 2) {
      let start = compact.index(compact.startIndex, offsetBy: i)
      let end = compact.index(start, offsetBy: 2)
      if let byte = UInt8(compact[start..<end], radix: 16) {
        packet.append(byte)
      }
    }
    return packet.count == 20 ? packet : nil
  }

  private func decodeAttendancePacket(_ data: Data?, expectedCode: String) -> (sessionCode: String, deviceId: String)? {
    guard let data, data.count == 20 else { return nil }
    let bytes = [UInt8](data)
    let header = (UInt32(bytes[0]) << 24) |
                 (UInt32(bytes[1]) << 16) |
                 (UInt32(bytes[2]) << 8) |
                 UInt32(bytes[3])
    let version = header >> 24
    if version == 1 {
      let code = header & 0xffffff
      guard code <= 999999,
            String(format: "%06d", code) == expectedCode else { return nil }
    } else if version == 2 {
      let digest = SHA256.hash(data: Data(expectedCode.utf8))
      let digestBytes = Array(digest)
      let expectedHeader = UInt32(2 << 24) |
        (UInt32(digestBytes[0]) << 16) |
        (UInt32(digestBytes[1]) << 8) |
        UInt32(digestBytes[2])
      guard header == expectedHeader else { return nil }
    } else {
      return nil
    }
    let uuidHex = stride(from: 4, to: 20, by: 1)
      .map { String(format: "%02x", bytes[$0]) }
      .joined()
    guard let uuid = UUID(uuidString:
      "\(uuidHex.prefix(8))-\(uuidHex.dropFirst(8).prefix(4))-\(uuidHex.dropFirst(12).prefix(4))-\(uuidHex.dropFirst(16).prefix(4))-\(uuidHex.dropFirst(20))")
    else { return nil }
    return (expectedCode, uuid.uuidString.lowercased())
  }
}
