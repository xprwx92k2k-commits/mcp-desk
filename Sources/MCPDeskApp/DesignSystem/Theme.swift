import SwiftUI

/// Global visual language. Every color, font and spacing value comes from here; views must never hard-code one.
public enum Theme {

    // MARK: - Colors (system semantic colors only, so dark mode follows for free)

    public enum ColorToken {
        /// The single accent color
        public static let accent = Color(red: 0.039, green: 0.518, blue: 1.0) // #0A84FF
        public static let textPrimary = Color(nsColor: .labelColor)
        public static let textSecondary = Color(nsColor: .secondaryLabelColor)
        public static let textTertiary = Color(nsColor: .tertiaryLabelColor)
        public static let background = Color(nsColor: .windowBackgroundColor)
        public static let surface = Color(nsColor: .controlBackgroundColor)
        public static let separator = Color(nsColor: .separatorColor)
        public static let danger = Color(nsColor: .systemRed)
        public static let warning = Color(nsColor: .systemOrange)
        public static let success = Color(nsColor: .systemGreen)
    }

    // MARK: - Typography

    public enum Typography {
        public static let title = Font.system(size: 17, weight: .semibold, design: .default)
        public static let section = Font.system(size: 15, weight: .semibold)
        public static let body = Font.system(size: 13, weight: .regular)
        public static let secondary = Font.system(size: 12, weight: .regular)
        public static let caption = Font.system(size: 11, weight: .regular)
        public static let mono = Font.system(size: 12, weight: .regular, design: .monospaced)
    }

    // MARK: - Sizing

    public enum Metrics {
        public static let cornerRadius: CGFloat = 10
        public static let spacingTight: CGFloat = 6
        public static let spacing: CGFloat = 12
        public static let spacingLoose: CGFloat = 20
        public static let sidebarWidth: CGFloat = 200
        public static let windowWidth: CGFloat = 1040
        public static let windowHeight: CGFloat = 700
        public static let contentPadding: CGFloat = 20
    }
}

// MARK: - Shared components

/// Connection status dot. No large color fills.
public struct StatusDot: View {
    public enum State {
        case connected, pending, idle, error

        var color: Color {
            switch self {
            case .connected: return Theme.ColorToken.success
            case .pending: return Theme.ColorToken.warning
            case .idle: return Theme.ColorToken.textTertiary
            case .error: return Theme.ColorToken.danger
            }
        }
    }

    let state: State

    public init(state: State) {
        self.state = state
    }

    public var body: some View {
        Circle()
            .fill(state.color)
            .frame(width: 7, height: 7)
    }
}

/// Shared empty state: one sentence plus a primary button, never a blank page.
public struct EmptyStateView: View {
    let title: String
    let message: String
    let actionTitle: String?
    let action: (() -> Void)?

    public init(title: String, message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            Text(title)
                .font(Theme.Typography.section)
                .foregroundStyle(Theme.ColorToken.textPrimary)
            Text(message)
                .font(Theme.Typography.secondary)
                .foregroundStyle(Theme.ColorToken.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.ColorToken.accent)
                    .controlSize(.regular)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.Metrics.spacingLoose)
    }
}