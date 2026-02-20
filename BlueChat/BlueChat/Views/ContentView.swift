//
//  ContentView.swift
//  BlueChat
//
//  Created by 임영택 on 2/20/26.
//

import SwiftUI

struct ContentView: View {
  @State private var navigationRouter = NavigationRouter()
  
  var body: some View {
    NavigationStack(path: $navigationRouter.path) {
      VStack {
        Button {
          navigationRouter.push(.central)
        } label: {
          Rectangle()
            .foregroundColor(.blue)
            .overlay {
              Text("Central")
                .foregroundStyle(.white)
            }
        }

        Button {
          navigationRouter.push(.peripheral)
        } label: {
          Rectangle()
            .foregroundColor(.green)
            .overlay {
              Text("Peripheral")
                .foregroundStyle(.white)
            }
        }
      }
      .navigationDestination(for: Route.self) { route in
        RouteView(currentRoute: route, navigationRouter: navigationRouter)
      }
    }
  }
}

#Preview {
  ContentView()
}
