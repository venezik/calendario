//
//  LoginHeaderView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI
struct LoginHeaderView: View {
    var body: some View {
        ZStack {
            // Title text floating above everything
            VStack {
                Text("Calendario")
                
                    .font(.largeTitle.bold())
                    .foregroundColor(.white)
                    .shadow(radius: 5)

                Spacer()
            }
            .frame(height: 400)
        }
        .frame(maxWidth: .infinity, maxHeight: 250)
    }
}

#Preview {
    ZStack {
        LinearGradient(
            gradient: Gradient(colors: [
                Color(red: 15/255, green: 20/255, blue: 35/255),
                Color(red: 45/255, green: 0/255, blue: 80/255)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()

        LoginHeaderView()
    }
}
