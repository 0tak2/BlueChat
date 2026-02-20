//
//  PeripheralViewModel.swift
//  BlueChat
//
//  Created by 임영택 on 2/20/26.
//

import Foundation
import Dependencies
import CoreBluetooth

@Observable
final class PeripheralViewModel {
  @ObservationIgnored
  @Dependency(\.bluetoothPeripheralService)
  private var peripheralService: BluetoothPeripheralService
  
  var centralId: UUID? {
    peripheralService.connectedCentral?.identifier
  }
  
  var stateTitle: String {
    if peripheralService.peripheralState == .poweredOn {
      if peripheralService.transferCharacteristic == nil {
        return "탐색 중"
      } else {
        return "연결됨 (ID: \(centralId?.uuidString ?? "Unknown"))"
      }
    } else {
      return "Bluetooth를 사용할 수 없음"
    }
  }
  
  var errorTitle: String?
  
  var messages: [Message] = []
  
  var userInput: String = ""
}

extension PeripheralViewModel {
  private func startService() {
    peripheralService.startAdvertising()
  }
  
  private func stopService() {
    peripheralService.stopAdvertising()
  }
  
  private func iterateStream() async {
    for await messageString in peripheralService.receivedMessageStream {
      print("pe")
      messages.append(Message(content: messageString, createdAt: Date()))
    }
  }
  
  private func sendMessage(_ message: String) {
    guard centralId != nil else { return }
    messages.append(Message(content: message, createdAt: Date()))
    peripheralService.sendMessage(message: message)
  }
}

extension PeripheralViewModel {
  func sendButtonTapped() {
    sendMessage(userInput)
    userInput = ""
  }
  
  func viewDidAppearTask() async {
    startService()
    await iterateStream()
  }
  
  func viewDidDisappear() {
    stopService()
  }
}
