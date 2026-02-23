//
//  CentralView.swift
//  BlueChat
//
//  Created by 임영택 on 2/20/26.
//

import SwiftUI

struct CentralView: View {
  @State var viewModel = CentralViewModel()
  
  var body: some View {
    VStack {
      Text(viewModel.stateTitle ?? "")
      
      ScrollView {
        ForEach (viewModel.messages, id: \.self) { message in
          HStack {
            Text(message.content)
            Text(message.createdAt.ISO8601Format())
          }
        }
      }
      
      Rectangle()
        .frame(height: 1)
      
      TextField("보낼 메시지", text: $viewModel.userInput)
        .onSubmit {
          viewModel.sendButtonTapped()
        }
        .frame(height: 48)
    }
    .task {
      print(".task triggered")
      await viewModel.viewDidAppearTask()
    }
    .onDisappear {
      viewModel.viewDidDisappear()
    }
  }
}

#Preview {
  CentralView()
}
