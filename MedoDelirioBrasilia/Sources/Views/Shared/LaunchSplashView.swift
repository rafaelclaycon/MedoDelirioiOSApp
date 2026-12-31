//
//  LaunchSplashView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Claycon Schmitt on 31/12/26.
//

import SwiftUI

/// Whether the animated splash is still up. Shared by the whole process, so it plays once per
/// cold launch: never when coming back from the background, nor in a second iPad window.
@MainActor
@Observable
final class LaunchSplash {

    static let shared = LaunchSplash()

    private(set) var isShowing = true

    /// Also called when a link, widget or push opens the app, to go straight to the content.
    func finish() {
        guard isShowing else { return }
        isShowing = false
    }
}

/// Picks up where the system's static launch screen ends: starts out identical to it,
/// then the logo dips back with a tilt and flies past the viewer, revealing the app, which is already
/// loading underneath.
///
/// Its look must match `UILaunchScreen` in Info.plist (same image, same color, logo
/// centered in the safe area), or the logo jumps when the system hands over.
struct LaunchSplashView: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var logoScale: CGFloat = 1
    @State private var logoTilt: Angle = .zero
    @State private var logoOpacity: Double = 1
    @State private var backgroundOpacity: Double = 1

    let splash: LaunchSplash

    private var isInForeground: Bool {
        scenePhase != .background
    }

    var body: some View {
        if splash.isShowing {
            ZStack {
                Color(.launchScreenBackground)
                    .ignoresSafeArea()
                    .opacity(backgroundOpacity)

                Image(.launchLogo)
                    .scaleEffect(logoScale)
                    .rotationEffect(logoTilt)
                    .opacity(logoOpacity)
            }
            // Never in the way: taps reach the app from the very first frame.
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            // iOS can connect the window in the background, so wait until someone can see it.
            .task(id: isInForeground) {
                guard isInForeground else { return }
                await exit()
            }
        }
    }

    private func exit() async {
        // A beat for the system's own opening animation to settle.
        do {
            try await Task.sleep(for: .milliseconds(reduceMotion ? 100 : 50))
        } catch {
            return
        }
        if reduceMotion {
            fadeOut()
        } else {
            windUp()
        }
    }

    private func fadeOut() {
        withAnimation(.easeIn(duration: 0.22)) {
            logoOpacity = 0
            backgroundOpacity = 0
        } completion: {
            splash.finish()
        }
    }

    private func windUp() {
        withAnimation(.easeOut(duration: 0.12)) {
            logoScale = 0.86
            logoTilt = .degrees(-7)
        } completion: {
            flyPast()
        }
    }

    private func flyPast() {
        // The background clears first, so the logo is seen crossing over the app itself.
        withAnimation(.easeOut(duration: 0.18)) {
            backgroundOpacity = 0
        }
        withAnimation(.easeIn(duration: 0.25)) {
            logoScale = 5
            // Swings through to the other side, which is what makes it a wobble.
            logoTilt = .degrees(5)
            logoOpacity = 0
        } completion: {
            splash.finish()
        }
    }
}

#Preview {
    Text("App")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            LaunchSplashView(splash: LaunchSplash())
        }
}
