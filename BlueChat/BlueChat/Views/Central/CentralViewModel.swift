//
//  CentralViewModel.swift
//  BlueChat
//
//  Created by 임영택 on 2/20/26.
//

import CoreBluetooth
import Dependencies
import Foundation

@Observable
final class CentralViewModel {
  @ObservationIgnored
  @Dependency(\.bluetoothCentralService)
  private var centralService: BluetoothCentralService

  var peripheralID: UUID? {
    centralService.peripherals.first?.key
  }

  var stateTitle: String?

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
    await withTaskGroup(of: Void.self) { group in
      group.addTask { @MainActor [weak self] in
        guard let self else { return }
        for await error in self.centralService.errorStream {
          self.errorTitle = error.localizedDescription
        }
      }
      group.addTask { @MainActor [weak self] in
        guard let self else { return }
        for await messageString in self.centralService.receivedMessageStream {
          self.messages.append(
            Message(content: messageString, createdAt: Date())
          )
        }
      }
      group.addTask { @MainActor [weak self] in
        guard let self else { return }
        for await bluetoothState in self.centralService.stateStream {
          self.stateTitle = bluetoothState.displayName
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
