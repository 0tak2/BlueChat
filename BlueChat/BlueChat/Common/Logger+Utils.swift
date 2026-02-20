//
//  Logger+Utils.swift
//  BlueChat
//
//  Created by 임영택 on 2/20/26.
//

import OSLog

extension Logger {
  private static var subsystem: String {
    Bundle.main.bundleIdentifier ?? "com.youngtaek.BlueChat"
  }
  
  static func category(_ name: String) -> Self {
    Logger(subsystem: subsystem, category: name)
  }
}
