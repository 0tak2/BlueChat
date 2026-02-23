//
//  BluetoothCentralService.swift
//  BlueChat
//
//  Created by 임영택 on 2/20/26.
//

import CoreBluetooth
import OSLog

final class BluetoothCentralService: NSObject {
  private let centralManager: CBCentralManager
  private let logger = Logger.category("BluetoothCentralService")
  private(set) var peripherals: [UUID: PeripheralEntitiy] = [:]

  let receivedMessageStream: AsyncStream<String>
  private let receviedMessageContinuation: AsyncStream<String>.Continuation
  
  let stateStream: AsyncStream<BluetoothState>
  private let stateContinuation: AsyncStream<BluetoothState>.Continuation

  let errorStream: AsyncStream<Error>
  private let errorContinuation: AsyncStream<Error>.Continuation

  init(
    centralManager: CBCentralManager = CBCentralManager(
      delegate: nil,
      queue: nil,
      options: [CBCentralManagerOptionShowPowerAlertKey: true]
    )
  ) {
    self.centralManager = centralManager

    let (receivedMessageStream, receviedMessageContinuation) =
      AsyncStream.makeStream(of: String.self)
    self.receivedMessageStream = receivedMessageStream
    self.receviedMessageContinuation = receviedMessageContinuation

    let (errorStream, errorContinuation) = AsyncStream.makeStream(
      of: Error.self
    )
    self.errorStream = errorStream
    self.errorContinuation = errorContinuation
    
    let (stateStream, stateContinuation) =
      AsyncStream.makeStream(of: BluetoothState.self)
    self.stateStream = stateStream
    self.stateContinuation = stateContinuation

    super.init()

    centralManager.delegate = self
  }

  deinit {
    centralManager.stopScan()
  }
}

extension BluetoothCentralService {
  // MARK: - 외부 노출 인터페이스

  /**
   메시지를 전송하기 위한 시작 함수
   */
  func sendMessage(for peripheralID: UUID, message: String) {
    peripherals[peripheralID]?.sendMessage(message: message)
  }

  /**
   Advertising 패킷 스캔 시작
   */
  func startScan() {
    centralManager.scanForPeripherals(
      withServices: [BluetoothConstants.serviceUUID],
      options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
    )
  }

  /**
   스캔 중단
   */
  func stopScan() {
    centralManager.stopScan()
  }
}

extension BluetoothCentralService {
  // MARK: - 내부 로직

  /**
   이미 연결되어 있는 상대가 있는지 조회한다
   */
  private func retrievePeripheral() {
    let connectedPeripherals: [CBPeripheral] =
      (centralManager.retrieveConnectedPeripherals(withServices: [
        BluetoothConstants.serviceUUID
      ]))

    logger.info(
      "Found connected Peripherals with transfer service: \(connectedPeripherals)",
    )

    connectedPeripherals.forEach { peripheral in
      let id = peripheral.identifier
      peripherals[id] = createPeripheralEntity(peripheral: peripheral)
    }

    if !connectedPeripherals.isEmpty {
      connectedPeripherals.forEach { peripheral in
        centralManager.connect(peripheral)
      }
    } else {
      startScan()
    }
  }

  private func createPeripheralEntity(peripheral: CBPeripheral)
    -> PeripheralEntitiy
  {
    PeripheralEntitiy(
      peripheral: peripheral,
      stopHandler: { [weak self] peripheralID, error in
        if let error {
          self?.errorContinuation.yield(error)
        }

        self?.cleanup(for: peripheralID)
      },
      receiveMessageHandler: { [weak self] peripheralID, message in
        print("yield 호출, self is nil: \(self == nil)")
        print("yield 호출 시점: \(Date())")
        self?.receviedMessageContinuation.yield(message)
      }
    )
  }

  /**
   연결 중인 자원을 정리한다
   */
  private func cleanup(for peripheralID: UUID) {
    guard let peripheralEntity = peripherals[peripheralID] else { return }

    let peripheral = peripheralEntity.peripheral
    guard case .connected = peripheralEntity.peripheral.state else { return }

    for service in (peripheral.services ?? [] as [CBService]) {
      for characteristic
        in (service.characteristics ?? [] as [CBCharacteristic])
      {
        if characteristic.uuid == BluetoothConstants.characteristicUUID
          && characteristic.isNotifying
        {
          // It is notifying, so unsubscribe
          peripheral.setNotifyValue(false, for: characteristic)
        }
      }
    }

    // If we've gotten this far, we're connected, but we're not subscribed, so we just disconnect
    centralManager.cancelPeripheralConnection(peripheral)

    peripherals.removeValue(forKey: peripheral.identifier)
  }
}

extension BluetoothCentralService: CBCentralManagerDelegate {
  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    switch central.state {
    case .poweredOn:
      // ... so start working with the peripheral
      logger.info("CBManager is powered on")
      stateContinuation.yield(.initialized)
      retrievePeripheral()
    case .poweredOff:
      logger.info("CBManager is not powered on")
      stateContinuation.yield(.disconnected)
      return
    case .resetting:
      logger.info("CBManager is resetting")
      stateContinuation.yield(.initialized)
      return
    case .unauthorized:
      stateContinuation.yield(.unauthorized)
      switch CBCentralManager.authorization {
      case .denied:
        logger.info("Not authorized to use Bluetooth")
      case .restricted:
        logger.info("Bluetooth is restricted")
      default:
        logger.info("Unexpected authorization")
      }
      return
    case .unknown:
      logger.info("CBManager state is unknown")
      stateContinuation.yield(.unauthorized)
      return
    case .unsupported:
      logger.info("Bluetooth is not supported on this device")
      stateContinuation.yield(.unauthorized)
      return
    @unknown default:
      logger.info("A previously unknown central manager state occurred")
      stateContinuation.yield(.unauthorized)
      return
    }
  }

  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    // Reject if the signal strength is too low to attempt data transfer.
    // Change the minimum RSSI value depending on your app’s use case.
    guard RSSI.intValue >= -50
    else {
      logger.warning(
        "Discovered perhiperal not in expected range, at \(RSSI.intValue)"
      )
      return
    }

    logger.info(
      "Discovered \(String(describing: peripheral.name)) at \(RSSI.intValue)"
    )

    // Device is in range - have we already seen it?
    if peripherals[peripheral.identifier] == nil {

      // Save a local copy of the peripheral, so CoreBluetooth doesn't get rid of it.
      peripherals[peripheral.identifier] = createPeripheralEntity(
        peripheral: peripheral
      )

      // And finally, connect to the peripheral.
      logger.info("Connecting to perhiperal \(peripheral)")
      stateContinuation.yield(.conecting(counterpart: peripheral.identifier))
      centralManager.connect(peripheral, options: nil)
    }
  }

  func centralManager(
    _ central: CBCentralManager,
    didFailToConnect peripheral: CBPeripheral,
    error: (any Error)?
  ) {
    logger.error(
      "Failed to connect to \(peripheral). \(String(describing: error))"
    )
    stateContinuation.yield(.disconnected)
    cleanup(for: peripheral.identifier)
  }

  func centralManager(
    _ central: CBCentralManager,
    didConnect peripheral: CBPeripheral
  ) {
    logger.info("Peripheral Connected")

    centralManager.stopScan()

    let id = peripheral.identifier
    if let entity = peripherals[id] {
      peripheral.delegate = entity
      peripheral.discoverServices([BluetoothConstants.serviceUUID])
    }
    stateContinuation.yield(.connected(counterpart: peripheral.identifier))
  }

  func centralManager(
    _ central: CBCentralManager,
    didDisconnectPeripheral peripheral: CBPeripheral,
    error: Error?
  ) {
    logger.info("Perhiperal Disconnected")
    peripherals.removeValue(forKey: peripheral.identifier)
    stateContinuation.yield(.disconnected)
  }
}
