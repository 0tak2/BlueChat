//
//  RouteView.swift
//  BlueChat
//
//  Created by 임영택 on 2/20/26.
//

import SwiftUI

struct RouteView: View {
  let currentRoute: Route
  let navigationRouter: NavigationRouter

  var body: some View {
    switch currentRoute {
    case .central:
      CentralView()
    case .peripheral:
      PeripheralView()
    }
  }
}
