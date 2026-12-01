//
//  DuneView.swift
//  Calendario
//
//  Created by Yaroslav on 8/11/25.
//
import SwiftUI

struct DunesView: View {
    var body: some View {
        GeometryReader { geometry in
            VStack {
                Spacer()

                ZStack {
                    // Back dune (lighter, bigger)
                    DuneShape()
                        .fill(Color(red: 0.40, green: 0.30, blue: 0.55))
                        .frame(width: geometry.size.width, height: 450)
                        .offset(y: 0)

                    // Front dune (darker, smaller, mirrored)
                    MirroredDuneShape()
                        .fill(Color(red: 0.30, green: 0.20, blue: 0.45))
                        .frame(width: geometry.size.width, height: 300)
                        .offset(y: 80)
                }
            }
            .ignoresSafeArea()
        }
    }
}

struct DuneShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let height = rect.height
        let width = rect.width

        path.move(to: CGPoint(x: 0, y: height * 0.63))
        path.addCurve(
            to: CGPoint(x: width, y: height * 0.58),
            control1: CGPoint(x: width * 0.45, y: height * 0.4),
            control2: CGPoint(x: width * 0.75, y: height * 0.6)
        )

        path.addLine(to: CGPoint(x: width, y: height))
        path.addLine(to: CGPoint(x: 0, y: height))
        path.closeSubpath()

        return path
    }
}

struct MirroredDuneShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let height = rect.height
        let width = rect.width

        path.move(to: CGPoint(x: width, y: height * 0.63))
        path.addCurve(
            to: CGPoint(x: 0, y: height * 0.58),
            control1: CGPoint(x: width * 0.45, y: height * 0.4),
            control2: CGPoint(x: width * 0.25, y: height * 0.8)
        )

        path.addLine(to: CGPoint(x: 0, y: height))
        path.addLine(to: CGPoint(x: width, y: height))
        path.closeSubpath()
        

        return path
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        DunesView()
        
    }
}
