//
//  MoonView.swift
//  Calendario
//
//  Created by Yaroslav on 8/11/25.
//

import SwiftUI

import SwiftUI

struct MoonView: View {
    var body: some View {
        Circle()
            .fill(
                RadialGradient(
                    gradient: Gradient(colors: [
                        Color.white.opacity(0.95),
                        Color.gray.opacity(0.6),
                        Color.clear
                    ]),
                    center: .center,
                    startRadius: 0,
                    endRadius: 150
                )
            )
            .frame(width: 250, height: 250)
            .overlay(
                Circle()
                    .stroke(Color.white.opacity(0.3), lineWidth: 2)
            )
            .blur(radius: 1)
            .offset(y: -50)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        MoonView()
    }
}
