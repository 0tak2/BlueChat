//
//  PeripheralEntitiy.swift
//  BlueChat
//
//  Created by 임영택 on 2/20/26.
//

import CoreBluetooth
import OSLog

final class PeripheralEntitiy: NSObject {
  /// 상대 기기를 표현하는 객체
  let peripheral: CBPeripheral
  /// 대상 characteristic
  private(set) var transferCharacteristic: CBCharacteristic?
  /// 보내고 있는 데이터
  private(set) var transferingData: Data?
  /// 받고 있는 데이터
  private(set) var receivingData: Data
  /// 현재 전송 완료한 청크 인덱스
  private var sendIndex: Int = 0
  /// 중단시켜야 하는 경우 핸들러
  let stopHandler: (_ peripheralID: UUID, _ error: Error?) -> Void
  /// 데이터를 받은 경우 핸들러
  let receiveMessageHandler: (_ peripheralID: UUID, _ message: String) -> Void

  private let logger: Logger

  init(
    peripheral: CBPeripheral,
    transferCharacteristic: CBCharacteristic? = nil,
    transferingData: Data? = nil,
    sendIndex: Int = 0,
    stopHandler: @escaping (_ peripheralID: UUID, _ error: Error?) -> Void,
    receiveMessageHandler:
      @escaping (_ peripheralID: UUID, _ message: String) -> Void
  ) {
    self.peripheral = peripheral
    self.transferCharacteristic = transferCharacteristic
    self.transferingData = transferingData
    self.sendIndex = sendIndex
    self.stopHandler = stopHandler
    self.receiveMessageHandler = receiveMessageHandler

    self.receivingData = Data()
    self.logger = Logger.category("PeripheralEntitiy-ID=\(peripheral.identifier)")
    
    super.init()
    
    self.peripheral.delegate = self
  }

  func sendMessage(message: String) {
    // 메시지 변환
    guard let messageData = message.data(using: .utf8) else { return }

    // 전송할 데이터 설정 및 인덱스 초기화
    transferingData = messageData
    sendIndex = 0

    // 전송 시작
    writeData()
  }

  private func writeData() {
    guard let transferCharacteristic = transferCharacteristic,
      let dataToSend = transferingData
    else { return }

    while peripheral.canSendWriteWithoutResponse
      && sendIndex < dataToSend.count
    {
      // MTU(최대 전송 크기) 확인
      let mtu = peripheral.maximumWriteValueLength(
        for: .withoutResponse
      )

      // 남은 데이터 중 이번에 보낼 크기 계산
      let remainingLength = dataToSend.count - sendIndex
      let bytesToCopy = min(mtu, remainingLength)

      // 청크로 쪼개기
      let chunk = dataToSend.subdata(in: sendIndex..<(sendIndex + bytesToCopy))

      // 전송
      peripheral.writeValue(
        chunk,
        for: transferCharacteristic,
        type: .withoutResponse
      )

      // 청크 인덱스 업데이트
      sendIndex += bytesToCopy

      // 메시지를 다 보냈다면 EOM 전송
      if sendIndex >= dataToSend.count {
        sendEOM()
      }
    }
  }

  /**
   메시지의 끝을 알리는 EOM 전송
   */
  private func sendEOM() {
    guard let transferCharacteristic = transferCharacteristic else { return }

    let eomData = "EOM".data(using: .utf8)!
    peripheral.writeValue(
      eomData,
      for: transferCharacteristic,
      type: .withoutResponse
    )

    // 전송 완료 후 초기화
    transferingData = nil
    sendIndex = 0
    logger.info("Message and EOM sent")
  }
}

extension PeripheralEntitiy: CBPeripheralDelegate {
  func peripheral(
    _ peripheral: CBPeripheral,
    didModifyServices invalidatedServices: [CBService]
  ) {
    for service in invalidatedServices where service.uuid == BluetoothConstants.serviceUUID {
      logger.info("Transfer service is invalidated - rediscover services")
      peripheral.discoverServices([BluetoothConstants.serviceUUID])
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didDiscoverServices error: (any Error)?
  ) {
    logger.info("didDiscoverServices - services: \(String(describing: peripheral.services))")
    
    if let error = error {
      logger.error("Error discovering services: \(String(describing: error))")
      stopHandler(peripheral.identifier, error)
      return
    }

    // Discover the characteristic we want...

    // Loop through the newly filled peripheral.services array, just in case there's more than one.
    guard let peripheralServices = peripheral.services else { return }
    for service in peripheralServices {
      peripheral.discoverCharacteristics(
        [BluetoothConstants.characteristicUUID],
        for: service
      )
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didDiscoverCharacteristicsFor service: CBService,
    error: Error?
  ) {
    logger.info("didDiscoverCharacteristicsFor")
    
    // Deal with errors (if any).
    if let error = error {
      logger.error(
        "Error discovering characteristics: \(String(describing: error))"
      )
      stopHandler(peripheral.identifier, error)
      return
    }

    // Again, we loop through the array, just in case and check if it's the right one
    guard let serviceCharacteristics = service.characteristics else { return }
    for characteristic in serviceCharacteristics
    where characteristic.uuid == BluetoothConstants.characteristicUUID {
      // If it is, subscribe to it
      transferCharacteristic = characteristic
      peripheral.setNotifyValue(true, for: characteristic)
    }

    // Once this is complete, we just need to wait for the data to come in.
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didUpdateValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    // Deal with errors (if any)
    if let error = error {
      logger.error(
        "Error discovering characteristics: \(String(describing: error))"
      )
      stopHandler(peripheral.identifier, error)
      return
    }

    guard let characteristicData = characteristic.value,
      let stringFromData = String(data: characteristicData, encoding: .utf8)
    else { return }

    logger.info(
      "Received \(characteristicData.count) bytes: \(String(describing: stringFromData))"
    )

    // Have we received the end-of-message token?
    if stringFromData == "EOM" {
      // End-of-message case: show the data.
      logger.info("EOM. emit msg.")
      receiveMessageHandler(peripheral.identifier, String(data: receivingData, encoding: .utf8) ?? "")
      receivingData = Data()
    } else {
      // Otherwise, just append the data to what we have previously received.
      logger.info("append receivend msg.")
      receivingData.append(characteristicData)
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didUpdateNotificationStateFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    // Deal with errors (if any)
    if let error = error {
      logger.error(
        "Error changing notification state: \(error.localizedDescription)"
      )
      return
    }

    // Exit if it's not the transfer characteristic
    guard characteristic.uuid == BluetoothConstants.characteristicUUID else {
      return
    }

    if characteristic.isNotifying {
      // Notification has started
      logger.info("Notification began on \(characteristic)")
    } else {
      // Notification has stopped, so disconnect from the peripheral
      logger.info("Notification stopped on \(characteristic). Disconnecting")
      stopHandler(peripheral.identifier, nil)
    }
  }

  func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
    logger.info("Peripheral is ready, send data")
    writeData()
  }
}
