//
//  CentralViewModel.swift
//  BlueChat
//
//  Created by 임영택 on 2/20/26.
//

import Foundation
import Dependencies
import CoreBluetooth

@Observable
final class CentralViewModel {
  @ObservationIgnored
  @Dependency(\.bluetoothCentralService)
  private var centralService: BluetoothCentralService
  
  var peripheralID: UUID? {
    centralService.peripherals.first?.key
  }
  
  var stateTitle: String {
    if centralService.centralState == .poweredOn {
      if centralService.peripherals.first?.value.transferCharacteristic == nil {
        return "탐색 중"
      } else {
        return "연결됨 (ID: \(peripheralID?.uuidString ?? "Unknown"))"
      }
    } else {
      return "Bluetooth를 사용할 수 없음"
    }
  }
  
  var errorTitle: String?
  
  var messages: [Message] = []
  
  var userInput: String = ""
}

extension CentralViewModel {
  private func startService() {
    centralService.startScan()
  }
  
  private func stopService() {
    centralService.stopScan()
  }
  
  private func iterateStream() async {
    print("iterateStream 시작")
    await withTaskGroup(of: Void.self) { group in
        group.addTask {
          print("stream iterate 시작")
            for await error in self.centralService.errorStream {
                self.errorTitle = error.localizedDescription
            }
        }
        group.addTask {
            for await messageString in self.centralService.receivedMessageStream {
                self.messages.append(Message(content: messageString, createdAt: Date()))
              print(self.messages)
            }
        }
    }
  }
  
  private func sendMessage(_ message: String) {
    guard let peripheralID else { return }
    messages.append(Message(content: message, createdAt: Date()))
    centralService.sendMessage(for: peripheralID, message: message)
  }
}

extension CentralViewModel {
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
