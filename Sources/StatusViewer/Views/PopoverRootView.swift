import AppKit
import SwiftUI

struct PopoverRootView: View {
    let engine: MetricsEngine
    let settings: SettingsStore
    let onSettingsChanged: () -> Void
    @State private var showingSettings = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 8) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text("StatusViewer")
                    .font(.system(size: 13, weight: .bold))

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        showingSettings.toggle()
                    }
                } label: {
                    if showingSettings {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .medium))
                            Text(settings.l10n.backButton)
                                .font(.system(size: 11, weight: .medium))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.primary.opacity(0.08))
                        )
                    } else {
                        Image(systemName: "gearshape")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(5)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Color.primary.opacity(0.06))
                            )
                    }
                }
                .buttonStyle(.plain)
                .help(showingSettings ? settings.l10n.backButton : settings.l10n.settingsButton)

                Button {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Image(systemName: "power")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.primary.opacity(0.06))
                        )
                }
                .buttonStyle(.plain)
                .help(settings.l10n.quitTooltip)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            Divider()

            // Content
            if showingSettings {
                SettingsView(settings: settings, onSettingsChanged: onSettingsChanged)
            } else {
                DashboardView(engine: engine, settings: settings)
            }
        }
        .frame(width: 380, height: 520)
    }
}
