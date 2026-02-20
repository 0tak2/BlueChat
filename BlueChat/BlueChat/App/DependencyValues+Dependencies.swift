//
//  DependencyValues+Dependencies.swift
//  BlueChat
//
//  Created by 임영택 on 2/20/26.
//

import Dependencies

extension BluetoothCentralService: DependencyKey {
  static let liveValue = BluetoothCentralService()
}

extension BluetoothPeripheralService: DependencyKey {
  static let liveValue = BluetoothPeripheralService()
}

extension DependencyValues {
  var bluetoothCentralService: BluetoothCentralService {
    get { self[BluetoothCentralService.self] }
    set { self[BluetoothCentralService.self] = newValue }
  }
  
  var bluetoothPeripheralService: BluetoothPeripheralService {
    get { self[BluetoothPeripheralService.self] }
    set { self[BluetoothPeripheralService.self] = newValue }
  }
}
