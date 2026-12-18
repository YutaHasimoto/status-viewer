import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Bindable var settings: SettingsStore
    let onSettingsChanged: () -> Void
    @State private var draggingModule: MetricModule?

    private let intervals: [Double] = [1.0, 2.0, 3.0, 5.0]
    private var l10n: L10n { settings.l10n }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Security / Privilege reassurance badge
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(.green)
                        .font(.system(size: 14))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(l10n.noAdminTitle)
                            .font(.system(size: 11.5, weight: .semibold))
                        Text(l10n.noAdminSubtitle)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.green.opacity(0.10))
                )

                // Module visibility matrix
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(l10n.displayOrderHeading)
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text(l10n.dragToReorderHint)
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }

                    VStack(spacing: 0) {
                        // Table header
                        HStack {
                            Text(l10n.colItem)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(l10n.colMenuBar)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 72, alignment: .center)
                            Text(l10n.colPopover)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 66, alignment: .center)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)

                        Divider()

                        ForEach(Array(settings.moduleOrder.enumerated()), id: \.element.id) { index, module in
                            HStack(spacing: 8) {
                                Image(systemName: "line.3.horizontal")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.tertiary)
                                    .frame(width: 14)

                                Image(systemName: module.symbolName)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 15)
                                Text(l10n.moduleName(module))
                                    .font(.system(size: 11.5))
                                    .lineLimit(1)
                                Spacer()

                                if module.supportsMenuBar {
                                    Toggle("", isOn: Binding(
                                        get: { settings.isShownInMenuBar(module) },
                                        set: { newValue in
                                            settings.setMenuBar(module, enabled: newValue)
                                            onSettingsChanged()
                                        }
                                    ))
                                    .toggleStyle(.switch)
                                    .controlSize(.mini)
                                    .labelsHidden()
                                    .frame(width: 72, alignment: .center)
                                } else {
                                    Text("—")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.tertiary)
                                        .frame(width: 72, alignment: .center)
                                }

                                Toggle("", isOn: Binding(
                                    get: { settings.isShownInPopover(module) },
                                    set: { newValue in
                                        settings.setPopover(module, enabled: newValue)
                                        onSettingsChanged()
                                    }
                                ))
                                .toggleStyle(.switch)
                                .controlSize(.mini)
                                .labelsHidden()
                                .frame(width: 66, alignment: .center)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.primary.opacity(draggingModule == module ? 0.06 : 0.001))
                            .opacity(draggingModule == module ? 0.5 : 1.0)
                            .contentShape(Rectangle())
                            .onDrag {
                                draggingModule = module
                                return NSItemProvider(object: module.rawValue as NSString)
                            }
                            .onDrop(
                                of: [.text],
                                delegate: ModuleDropDelegate(
                                    targetModule: module,
                                    settings: settings,
                                    draggingModule: $draggingModule,
                                    onSettingsChanged: onSettingsChanged
                                )
                            )

                            if index < settings.moduleOrder.count - 1 {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                }

                // Menu bar display style (visual pictograms)
                VStack(alignment: .leading, spacing: 6) {
                    Text(l10n.menuBarStyleHeading)
                        .font(.system(size: 12, weight: .semibold))
                    HStack(spacing: 8) {
                        ForEach(MenuBarStyle.allCases) { style in
                            let isSelected = settings.menuBarStyle == style
                            Button {
                                settings.menuBarStyle = style
                                onSettingsChanged()
                            } label: {
                                stylePictogram(for: style)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 36)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(
                                                isSelected
                                                    ? Color.accentColor.opacity(0.18)
                                                    : Color(nsColor: .controlBackgroundColor).opacity(0.65)
                                            )
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(
                                                isSelected ? Color.accentColor : Color.primary.opacity(0.10),
                                                lineWidth: isSelected ? 1.5 : 1
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                            .help(l10n.styleName(style))
                        }
                    }
                }

                // Refresh interval
                VStack(alignment: .leading, spacing: 6) {
                    Text(l10n.refreshIntervalHeading)
                        .font(.system(size: 12, weight: .semibold))
                    Picker("", selection: Binding(
                        get: { settings.refreshInterval },
                        set: { newInterval in
                            settings.refreshInterval = newInterval
                            onSettingsChanged()
                        }
                    )) {
                        ForEach(intervals, id: \.self) { sec in
                            Text(l10n.intervalLabel(sec)).tag(sec)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.small)
                }

                // Language
                HStack {
                    Text(l10n.languageHeading)
                        .font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Picker("", selection: Binding(
                        get: { settings.language },
                        set: { newLang in
                            settings.language = newLang
                            onSettingsChanged()
                        }
                    )) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.displayName(in: l10n.lang)).tag(lang)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(maxWidth: 160)
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

                // Launch at login
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(l10n.launchAtLoginTitle)
                            .font(.system(size: 12, weight: .semibold))
                        Text(l10n.launchAtLoginSubtitle)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.launchAtLogin)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .labelsHidden()
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

                // Reset
                HStack {
                    Spacer()
                    Button(l10n.resetDefaultsButton) {
                        settings.resetDefaults()
                        onSettingsChanged()
                    }
                    .buttonStyle(.link)
                    .font(.system(size: 11))
                }
            }
            .padding(12)
        }
    }

    @ViewBuilder
    private func stylePictogram(for style: MenuBarStyle) -> some View {
        switch style {
        case .stacked:
            VStack(alignment: .leading, spacing: -3) {
                Text("CPU")
                    .font(.system(size: 7.5, weight: .regular))
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 0.5) {
                    Text("24")
                        .font(.system(size: 12.5, weight: .semibold))
                        .monospacedDigit()
                    Text("%")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

        case .compactText:
            HStack(spacing: 2.5) {
                Text("CPU")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
                Text("24%")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
            }

        case .iconAndText:
            HStack(spacing: 3) {
                Image(systemName: "cpu")
                    .font(.system(size: 11, weight: .medium))
                Text("24%")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
            }

        case .miniBars:
            HStack(spacing: 3.5) {
                MiniVerticalBar(fraction: 0.65, color: .primary)
                Text("24%")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
            }
        }
    }
}

private struct ModuleDropDelegate: DropDelegate {
    let targetModule: MetricModule
    let settings: SettingsStore
    @Binding var draggingModule: MetricModule?
    let onSettingsChanged: () -> Void

    func dropEntered(info: DropInfo) {
        guard let source = draggingModule, source != targetModule else { return }
        withAnimation(.easeInOut(duration: 0.15)) {
            settings.moveModule(from: source, to: targetModule)
        }
        onSettingsChanged()
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingModule = nil
        return true
    }
}
