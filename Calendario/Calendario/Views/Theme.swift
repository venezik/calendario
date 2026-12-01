//
//  Theme.swift
//  Calendario
//
//  The "desert night" look from the login screen, applied app-wide:
//  a navy-to-plum sky, dune purples, and a lavender accent.
//

import SwiftUI

enum Theme {
    static let skyTop = Color(red: 15/255, green: 20/255, blue: 35/255)
    static let skyBottom = Color(red: 45/255, green: 0/255, blue: 80/255)
    static let duneLight = Color(red: 0.40, green: 0.30, blue: 0.55)
    static let duneDark = Color(red: 0.30, green: 0.20, blue: 0.45)
    static let accent = Color(red: 0.69, green: 0.58, blue: 1.00)
    static let accentDeep = Color(red: 0.49, green: 0.36, blue: 0.96)
    static let moon = Color(red: 1.00, green: 0.93, blue: 0.78)

    static let card = Color.white.opacity(0.07)
    static let cardStroke = Color.white.opacity(0.10)
    static let secondaryText = Color.white.opacity(0.62)

    static let sky = LinearGradient(colors: [skyTop, skyBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let accentGradient = LinearGradient(colors: [accent, accentDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// Full-screen app background: gradient sky with calm, slowly glowing stars
/// and the occasional shooting star.
struct NightBackground: View {
    var stars = true

    var body: some View {
        ZStack {
            Theme.sky
            if stars {
                StarField(style: .ambient).opacity(0.65)
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Modifiers

struct GlassCard: ViewModifier {
    var cornerRadius: CGFloat = 20
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(Theme.cardStroke))
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 20, padding: CGFloat = 16) -> some View {
        modifier(GlassCard(cornerRadius: cornerRadius, padding: padding))
    }

    /// Lets the night sky show through List/Form backgrounds.
    func nightListBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(NightBackground(stars: false))
    }

    /// Frosted row background for List/Form sections, matching `glassCard`.
    func nightRow() -> some View {
        listRowBackground(Theme.card)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.skyTop)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.accentGradient, in: Capsule())
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

/// Frosted text field used on the sign-in screens.
struct NightFieldStyle: ViewModifier {
    var systemImage: String

    func body(content: Content) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .foregroundStyle(Theme.accent)
                .frame(width: 20)
            content
                .foregroundStyle(.white)
                .tint(Theme.accent)
        }
        .padding(.horizontal, 16)
        .frame(height: 54)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.15)))
    }
}

extension View {
    func nightField(_ systemImage: String) -> some View {
        modifier(NightFieldStyle(systemImage: systemImage))
    }
}
