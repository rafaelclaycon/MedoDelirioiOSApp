//
//  LongUpdateBanner.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 10/12/23.
//

import SwiftUI

/// Progress for an update big enough to be worth showing: a first install's downloads, or the
/// backlog of someone who hasn't opened the app in a while. Styled like the transcript banner,
/// so both downloads read as the same kind of thing. Once everything is in, it fades to a done
/// state for a moment before going away.
struct LongUpdateBanner: View {

    let completedNumber: Int
    let totalUpdateCount: Int
    let estimatedSecondsRemaining: TimeInterval?
    var isFinished: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    private var foreground: Color {
        colorScheme == .dark ? .primary : .darkestGreen
    }

    private var completed: Int {
        min(max(completedNumber, 0), totalUpdateCount)
    }

    /// Only worth saying when the wait is long enough to plan around. Early estimates swing a
    /// lot, so this also waits for a tenth of the work to be done.
    static func timeRemainingText(
        secondsRemaining: TimeInterval?,
        completed: Int,
        total: Int
    ) -> String? {
        guard
            let remaining = secondsRemaining,
            remaining > 60,
            total > 0,
            completed * 10 >= total
        else { return nil }

        let minutes = Int(ceil(remaining / 60))
        return "Cerca de \(minutes) minutos restantes"
    }

    // MARK: - View Body

    var body: some View {
        // Both stay in the layout and only fade, so the banner keeps its height and nothing
        // around it moves while it changes.
        ZStack(alignment: .leading) {
            downloadingContent
                .opacity(isFinished ? 0 : 1)
                .accessibilityHidden(isFinished)

            FinishedRow(isFinished: isFinished)
                .opacity(isFinished ? 1 : 0)
                .accessibilityHidden(!isFinished)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, .spacing(.medium))
        .padding(.vertical, .spacing(.small))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .foregroundColor(.green)
                .opacity(colorScheme == .dark ? 0.2 : 0.1)
        }
        .animation(.easeInOut(duration: 0.4), value: isFinished)
        .accessibilityElement(children: .combine)
    }

    private var downloadingContent: some View {
        VStack(spacing: .spacing(.small)) {
            HStack(spacing: .spacing(.small)) {
                ProgressView()
                    .controlSize(.small)

                Text("Baixando novidades")
                    .font(.subheadline)

                Spacer()

                Text("\(completed) de \(totalUpdateCount)")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .monospacedDigit()
            }

            ProgressView(value: Double(completed), total: Double(max(totalUpdateCount, 1)))
                .tint(colorScheme == .dark ? .green : .darkestGreen)

            if let timeText = Self.timeRemainingText(
                secondsRemaining: estimatedSecondsRemaining,
                completed: completed,
                total: totalUpdateCount
            ) {
                Text(timeText)
                    .font(.caption)
                    .opacity(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: - Finished Row

extension LongUpdateBanner {

    /// Always in the layout, hidden until the banner finishes. The check draws itself in once
    /// the row is most of the way faded in, with the same success haptic as the toast.
    private struct FinishedRow: View {

        let isFinished: Bool

        @State private var isCheckDrawn = false

        var body: some View {
            HStack(spacing: .spacing(.small)) {
                Image(systemName: "checkmark.circle")
                    .font(.title2.weight(.semibold))
                    .symbolEffect(.drawOff, isActive: !isCheckDrawn)

                Text("Pronto! Aproveite as suas vírgulas :)")
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            .task(id: isFinished) {
                guard isFinished else {
                    isCheckDrawn = false
                    return
                }
                // Gone before the check got its turn: no buzz for a banner nobody sees.
                guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
                isCheckDrawn = true
                HapticFeedback.success()
            }
        }
    }
}

// MARK: - Preview

#Preview("First Install") {
    LongUpdateBanner(
        completedNumber: 212,
        totalUpdateCount: 359,
        estimatedSecondsRemaining: 20
    )
    .padding()
}

#Preview("Slow Phone") {
    LongUpdateBanner(
        completedNumber: 80,
        totalUpdateCount: 359,
        estimatedSecondsRemaining: 95
    )
    .padding()
}

#Preview("Just Started") {
    LongUpdateBanner(
        completedNumber: 0,
        totalUpdateCount: 12,
        estimatedSecondsRemaining: nil
    )
    .padding()
}

#Preview("Finished") {
    LongUpdateBanner(
        completedNumber: 359,
        totalUpdateCount: 359,
        estimatedSecondsRemaining: nil,
        isFinished: true
    )
    .padding()
}

/// Tap to replay the fade and the check.
#Preview("Finishing") {
    @Previewable @State var isFinished = false

    LongUpdateBanner(
        completedNumber: 359,
        totalUpdateCount: 359,
        estimatedSecondsRemaining: nil,
        isFinished: isFinished
    )
    .padding()
    .onTapGesture { isFinished.toggle() }
}
