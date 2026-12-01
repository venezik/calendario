//
//  LoginView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

struct LoginView: View {
    @State var email = ""
    @State var password = ""
    @State var register = ""
    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                gradient: Gradient(colors: [
                    Color(red: 15/255, green: 20/255, blue: 35/255),
                    Color(red: 45/255, green: 0/255, blue: 80/255)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Stars
            StarField()
                .blendMode(.screen)
                .opacity(0.98)
                .ignoresSafeArea()

            // Moon
            

            // Content
            VStack {
                LoginHeaderView()
                    .padding(.top, 5)
                   
                VStack(spacing:20) {
                    //Form
                    TextField("Login", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .foregroundColor(.white)
                        .padding()
                        .background(Color.white.opacity(0.7)
                            .blur(radius: 10)
                            .background(.ultraThinMaterial))
                        .cornerRadius(10)
                        .frame(maxWidth: 350)
                    SecureField("Password", text: $password)
                        .textInputAutocapitalization(.never)
                        .foregroundColor(.white)
                        .padding()
                        .background(Color.white.opacity(0.7)
                            .blur(radius: 10)
                            .background(.ultraThinMaterial))
                        .cornerRadius(10)
                        .frame(maxWidth: 350)
                    Label("Don't have an account?", systemImage: "person.add")
                        .foregroundColor(.white)
                        
                }
               

                

                Spacer()

            }
            .padding(.top, 150)

            // Dunes at bottom
            DunesView()
        }
    }
}

#Preview {
    LoginView()
}
