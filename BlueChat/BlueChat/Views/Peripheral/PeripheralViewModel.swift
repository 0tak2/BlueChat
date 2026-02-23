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
  
  var stateTitle: String?
  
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

    await withTaskGroup(of: Void.self) { group in
      group.addTask { @MainActor [weak self] in
        guard let self else { return }
        for await messageString in self.peripheralService.receivedMessageStream {
          self.messages.append(Message(content: messageString, createdAt: Date()))
        }
      }
      group.addTask { @MainActor [weak self] in
        guard let self else { return }
        for await bluetoothState in self.peripheralService.stateStream {
          self.stateTitle = bluetoothState.displayName
        }
      }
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
