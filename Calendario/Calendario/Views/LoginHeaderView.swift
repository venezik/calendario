//
//  LoginHeaderView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

struct LoginHeaderView: View {
    var subtitle = "Plan together, under one sky."

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Theme.moon, Theme.moon.opacity(0.35), .clear],
                                         center: .center, startRadius: 2, endRadius: 46))
                    .frame(width: 92, height: 92)
                    .blur(radius: 0.5)
                Image(systemName: "calendar")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Theme.skyTop)
            }
            .accessibilityHidden(true)

            Text("Calendario")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: Theme.accentDeep.opacity(0.6), radius: 12)

            Text(subtitle)
                .font(.callout)
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    ZStack {
        Theme.sky.ignoresSafeArea()
        LoginHeaderView()
    }
}
