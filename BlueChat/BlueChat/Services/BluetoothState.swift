//
//  BluetoothState.swift
//  BlueChat
//
//  Created by 임영택 on 2/23/26.
//

import Foundation

enum BluetoothState {
  case initialized
  case conecting(counterpart: UUID)
  case connected(counterpart: UUID)
  case disconnected
  case unauthorized
  
  var displayName: String {
    switch self {
    case .initialized:
      return "준비"
    case let .conecting(counterpart):
      return "연결 중 (\(counterpart)"
    case let .connected(counterpart):
      return "연결됨 (\(counterpart)"
    case .disconnected:
      return "연결 해제"
    case .unauthorized:
      return "권한 없음"
    }
  }
}
