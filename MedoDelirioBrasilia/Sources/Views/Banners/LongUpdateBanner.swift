//
//  LongUpdateBanner.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 10/12/23.
//

import SwiftUI

/// Progress for an update big enough to be worth showing: a first install's downloads, or the
/// backlog of someone who hasn't opened the app in a while. Styled like the transcript banner,
/// so both downloads read as the same kind of thing.
struct LongUpdateBanner: View {

    let completedNumber: Int
    let totalUpdateCount: Int
    let estimatedSecondsRemaining: TimeInterval?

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
        .foregroundStyle(foreground)
        .padding(.horizontal, .spacing(.medium))
        .padding(.vertical, .spacing(.small))
        .background {
            RoundedRectangle(cornerRadius: 12)
                .foregroundColor(.green)
                .opacity(colorScheme == .dark ? 0.2 : 0.1)
        }
        .accessibilityElement(children: .combine)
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
