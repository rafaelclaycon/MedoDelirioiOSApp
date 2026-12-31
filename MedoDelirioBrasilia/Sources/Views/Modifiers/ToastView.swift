//
//  ToastView.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 24/11/24.
//

import SwiftUI

// MARK: - Models

public enum ToastType {
    
    case success, warning, wait, thankYou
    /// The silent switch is keeping a sound from playing.
    case silenced
}

public struct Toast: Identifiable {

    /// Tells one toast from the next, even when they say the same thing.
    public let id = UUID()
    public let message: String
    public let type: ToastType

    public init(
        message: String,
        type: ToastType
    ) {
        self.message = message
        self.type = type
    }
}

// MARK: - Reusable Views

struct ToastView {

    private struct MainLabel: View {

        let toast: Toast

        @Environment(\.colorScheme) private var colorScheme

        private var icon: String {
            switch toast.type {
            case .success:
                "checkmark"
            case .warning:
                "exclamationmark.triangle.fill"
            case .wait:
                "clock.fill"
            case .thankYou:
                "heart"
            case .silenced:
                "bell.slash.fill"
            }
        }

        private var iconColor: Color {
            switch toast.type {
            case .success:
                .green
            case .warning:
                .orange
            case .wait:
                .orange
            case .thankYou:
                .pink
            case .silenced:
                .orange
            }
        }

        var body: some View {
            Label {
                Text(toast.message)
                    .foregroundColor(colorScheme == .dark ? .white : .black)
                    .font(.callout)
                    .bold()
            } icon: {
                Image(systemName: icon)
                    .font(Font.system(size: 20, weight: .bold))
                    .foregroundColor(iconColor)
            }
            .labelStyle(.centerAligned)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: .spacing(.huge), style: .continuous)
                    .fill(colorScheme == .dark ? Color(.secondarySystemBackground) : .white)
                    .shadow(
                        color: colorScheme == .dark ? .white.opacity(0.5) : .black.opacity(0.3),
                        radius: colorScheme == .dark ? 4 : 2,
                        y: colorScheme == .dark ? 0 : 2
                    )
            }
            .padding([.horizontal,.vertical], .spacing(.medium))
        }
    }
}

// MARK: - Specific Views

extension ToastView {

    struct Scaffolding: ViewModifier {

        @Binding private var toast: Toast?
        let isTop: Bool

        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        private var edge: Edge { isTop ? .top : .bottom }

        private var transition: AnyTransition {
            reduceMotion ? .opacity : .move(edge: edge).combined(with: .opacity)
        }

        public init(
            _ toast: Binding<Toast?>,
            isTop: Bool = false
        ) {
            self._toast = toast
            self.isTop = isTop
        }

        public func body(content: Content) -> some View {
            content
                .overlay(alignment: isTop ? .top : .bottom) {
                    // The animation sits outside the `if`, or the toast would come and go without it.
                    ZStack {
                        if let toast {
                            MainLabel(toast: toast)
                                .onAppear {
                                    playHaptic(for: toast.type)
                                    dismissLater(toast)
                                }
                                .gesture(
                                    DragGesture(minimumDistance: 30)
                                        .onEnded { value in
                                            if isTowardEdge(value.translation.height) {
                                                self.toast = nil
                                            }
                                        }
                                )
                                .dynamicTypeSize(.xSmall ... .accessibility1)
                                // A toast that replaces another gets its own haptic and its full time.
                                .id(toast.id)
                                .transition(transition)
                        }
                    }
                    .animation(.snappy(duration: 0.35), value: toast?.id)
                }
        }

        private func playHaptic(for type: ToastType) {
            switch type {
            case .success, .thankYou:
                HapticFeedback.success()
            case .warning, .wait, .silenced:
                HapticFeedback.warning()
            }
        }

        private func dismissLater(_ shownToast: Toast) {
            Task {
                try? await Task.sleep(for: .seconds(4))
                // By now another toast may have taken its place, with its own time to run.
                guard toast?.id == shownToast.id else { return }
                toast = nil
            }
        }

        /// Swiping a toast away means sending it back where it came from.
        private func isTowardEdge(_ verticalTranslation: CGFloat) -> Bool {
            isTop ? verticalTranslation < 0 : verticalTranslation > 0
        }
    }
}

// MARK: - Modifiers

public extension View {

    /// Adds a bottom-aligned, dark-mode-aware toast overlay.
    ///
    /// Renders as an overlay rather than a safe-area inset so it doesn't
    /// reflow surrounding layout when it appears. Attach it to content that
    /// already sits above any bottom-bar toolbar (e.g. before `.toolbar` in
    /// the modifier chain) so the overlay's bottom edge lands above the bar
    /// instead of underneath it.
    /// - Parameters:
    ///   - toast: Binding to a toast to display. When nil, toast is not presented.
    func toast(_ toast: Binding<Toast?>) -> some View {
        modifier(ToastView.Scaffolding(toast))
    }

    /// Adds a top-aligned, dark-mode-aware toast overlay.
    func topToast(_ toast: Binding<Toast?>) -> some View {
        modifier(ToastView.Scaffolding(toast, isTop: true))
    }
}

// MARK: - Previews

#Preview {
    VStack(spacing: .spacing(.xLarge)) {
        VStack {
            Text("Success Toast")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .border(.pink)
        .toast(
            .constant(
                Toast(message: Shared.soundSharedSuccessfullyMessage, type: .success)
            )
        )

        VStack {
            Text("Success Top Toast")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .border(.pink)
        .topToast(
            .constant(
                Toast(message: Shared.soundSharedSuccessfullyMessage, type: .success)
            )
        )

        VStack {
            Text("Warning Toast")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .border(.pink)
        .toast(
            .constant(
                Toast(message: "Não foi possível ativar as notificações de episódios. Tente novamente.", type: .warning)
            )
        )

        VStack {
            Text("Wait Toast")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .border(.pink)
        .toast(
            .constant(
                Toast(message: String(format: Shared.Sync.waitMessage, "58 segundos"), type: .wait)
            )
        )

        VStack {
            Text("Thank You Toast")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .border(.pink)
        .toast(
            .constant(
                Toast(message: "Obrigado!", type: .thankYou)
            )
        )
    }
}
