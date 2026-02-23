//
//  BluetoothPeripheralService.swift
//  BlueChat
//
//  Created by 임영택 on 2/20/26.
//

import CoreBluetooth
import OSLog

final class BluetoothPeripheralService: NSObject {
  private let peripheralManager: CBPeripheralManager
  private let logger = Logger.category("BluetoothCentralService")

  private(set) var transferCharacteristic: CBMutableCharacteristic?
  private(set) var connectedCentral: CBCentral?
  private var dataToSend = Data()
  private var sendDataIndex: Int = 0
  private var sendingEOM = false

  private(set) var receivingData = Data()

  let receivedMessageStream: AsyncStream<String>
  private let receviedMessageContinuation: AsyncStream<String>.Continuation
  
  let stateStream: AsyncStream<BluetoothState>
  private let stateContinuation: AsyncStream<BluetoothState>.Continuation

  init(
    peripheralManager: CBPeripheralManager = CBPeripheralManager(
      delegate: nil,
      queue: nil,
      options: [CBPeripheralManagerOptionShowPowerAlertKey: true]
    )
  ) {
    self.peripheralManager = peripheralManager

    let (receivedMessageStream, receviedMessageContinuation) =
      AsyncStream.makeStream(of: String.self)
    self.receivedMessageStream = receivedMessageStream
    self.receviedMessageContinuation = receviedMessageContinuation
    
    let (stateStream, stateContinuation) =
      AsyncStream.makeStream(of: BluetoothState.self)
    self.stateStream = stateStream
    self.stateContinuation = stateContinuation
    
    super.init()
    
    peripheralManager.delegate = self
  }

  deinit {
    peripheralManager.stopAdvertising()
  }
}

extension BluetoothPeripheralService {
  // MARK: - 외부 노출 인터페이스
  /**
   Advertising 시작
   */
  func startAdvertising() {
    peripheralManager.startAdvertising([
      CBAdvertisementDataServiceUUIDsKey: [BluetoothConstants.serviceUUID]
    ])
  }

  /**
   Advertising 중단
   */
  func stopAdvertising() {
    peripheralManager.stopAdvertising()
  }
  
  /**
   메시지를 전송하기 위한 시작 함수
   */
  func sendMessage(message: String) {
    guard let convertedMessage = message.data(using: .utf8) else { return }
    dataToSend = convertedMessage
    sendDataIndex = 0
    sendingEOM = false
    sendData()
  }
}

extension BluetoothPeripheralService {
  // MARK: - 내부 로직

  private func setupPeripheral() {

    // Build our service.

    // Start with the CBMutableCharacteristic.
    let transferCharacteristic = CBMutableCharacteristic(
      type: BluetoothConstants.characteristicUUID,
      properties: [.notify, .writeWithoutResponse],
      value: nil,
      permissions: [.readable, .writeable]
    )

    // Create a service from the characteristic.
    let transferService = CBMutableService(
      type: BluetoothConstants.serviceUUID,
      primary: true
    )

    // Add the characteristic to the service.
    transferService.characteristics = [transferCharacteristic]

    // And add it to the peripheral manager.
    peripheralManager.add(transferService)

    // Save the characteristic for later.
    self.transferCharacteristic = transferCharacteristic

    startAdvertising()
  }

  private func sendData() {
    guard let transferCharacteristic = transferCharacteristic else {
      return
    }

    // First up, check if we're meant to be sending an EOM
    if sendingEOM {
      // send it
      let didSend = peripheralManager.updateValue(
        "EOM".data(using: .utf8)!,
        for: transferCharacteristic,
        onSubscribedCentrals: nil
      )
      // Did it send?
      if didSend {
        // It did, so mark it as sent
        sendingEOM = false
        logger.info("Sent: EOM")
      }
      // It didn't send, so we'll exit and wait for peripheralManagerIsReadyToUpdateSubscribers to call sendData again
      return
    }

    // We're not sending an EOM, so we're sending data
    // Is there any left to send?
    if sendDataIndex >= dataToSend.count {
      // No data left.  Do nothing
      return
    }

    // There's data left, so send until the callback fails, or we're done.
    var didSend = true
    while didSend {

      // Work out how big it should be
      var amountToSend = dataToSend.count - sendDataIndex
      if let mtu = connectedCentral?.maximumUpdateValueLength {
        amountToSend = min(amountToSend, mtu)
      }

      // Copy out the data we want
      let chunk = dataToSend.subdata(
        in: sendDataIndex..<(sendDataIndex + amountToSend)
      )

      // Send it
      didSend = peripheralManager.updateValue(
        chunk,
        for: transferCharacteristic,
        onSubscribedCentrals: nil
      )

      // If it didn't work, drop out and wait for the callback
      if !didSend {
        return
      }

      let stringFromData = String(data: chunk, encoding: .utf8)
      logger.info(
        "Sent \(chunk.count) bytes: \(String(describing: stringFromData))"
      )

      // It did send, so update our index
      sendDataIndex += amountToSend
      // Was it the last one?
      if sendDataIndex >= dataToSend.count {
        // It was - send an EOM

        // Set this so if the send fails, we'll send it next time
        sendingEOM = true

        //Send it
        let eomSent = peripheralManager.updateValue(
          "EOM".data(using: .utf8)!,
          for: transferCharacteristic,
          onSubscribedCentrals: nil
        )

        if eomSent {
          // It sent; we're all done
          sendingEOM = false
          logger.info("Sent: EOM")
        }
        return
      }
    }
  }
}

extension BluetoothPeripheralService: CBPeripheralManagerDelegate {
  func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
    switch peripheral.state {
    case .poweredOn:
      // ... so start working with the peripheral
      logger.info("CBManager is powered on")
      stateContinuation.yield(.initialized)
      setupPeripheral()
    case .poweredOff:
      logger.info("CBManager is not powered on")
      stateContinuation.yield(.disconnected)
      return
    case .resetting:
      logger.info("CBManager is resetting")
      stateContinuation.yield(.initialized)
      return
    case .unauthorized:
      switch CBPeripheralManager.authorization {
      case .denied:
        logger.info("You are not authorized to use Bluetooth")
      case .restricted:
        logger.info("Bluetooth is restricted")
      default:
        logger.info("Unexpected authorization")
      }
      stateContinuation.yield(.unauthorized)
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
      logger.info("A previously unknown peripheral manager state occurred")
      stateContinuation.yield(.unauthorized)
      return
    }
  }

  func peripheralManager(
    _ peripheral: CBPeripheralManager,
    central: CBCentral,
    didSubscribeTo characteristic: CBCharacteristic
  ) {
    logger.info("Central subscribed to characteristic")
    stateContinuation.yield(.connected(counterpart: central.identifier))

    // Get the data
    dataToSend = "[연결되었습니다]".data(using: .utf8) ?? Data()

    // Reset the index
    sendDataIndex = 0

    // save central
    connectedCentral = central

    // Start sending
    sendData()
  }

  func peripheralManager(
    _ peripheral: CBPeripheralManager,
    central: CBCentral,
    didUnsubscribeFrom characteristic: CBCharacteristic
  ) {
    logger.info("Central unsubscribed from characteristic")
    connectedCentral = nil
    stateContinuation.yield(.disconnected)
  }

  func peripheralManagerIsReady(
    toUpdateSubscribers peripheral: CBPeripheralManager
  ) {
    // Start sending again
    sendData()
  }

  func peripheralManager(
    _ peripheral: CBPeripheralManager,
    didReceiveWrite requests: [CBATTRequest]
  ) {
    for aRequest in requests {
      guard let requestValue = aRequest.value,
        let stringFromData = String(data: requestValue, encoding: .utf8)
      else {
        continue
      }

      logger.info(
        "Received write request of \(requestValue.count) bytes: \(String(describing: stringFromData))"
      )

      // Have we received the end-of-message token?
      if stringFromData == "EOM" {
        // End-of-message case: show the data.
        receviedMessageContinuation.yield(String(data: receivingData, encoding: .utf8) ?? "")
        receivingData = Data()
      } else {
        // Otherwise, just append the data to what we have previously received.
        receivingData.append(requestValue)
      }
    }
  }
}
