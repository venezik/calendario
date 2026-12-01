//
//  StarFieldView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

struct StarField: View {
    let starCount = 100
    
    var body: some View {
        GeometryReader { geo in
            ForEach(0..<starCount, id: \.self) { _ in
                Circle()
                    .fill(Color.white)
                    .frame(width: CGFloat.random(in: 1...2), height: CGFloat.random(in: 1...2))
                    .position(
                        x: CGFloat.random(in: 0...geo.size.width),
                        y: CGFloat.random(in: 0...(geo.size.height)) // only top half
                    )
            }
        }
    }
}
