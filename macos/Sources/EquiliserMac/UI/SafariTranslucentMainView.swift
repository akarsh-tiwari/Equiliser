import AppKit
import SwiftUI

/// Native macOS Sonoma / Sequoia `NSVisualEffectView` Liquid-Glass Vibrancy Backdrop (Safari aesthetic).
public struct SafariVibrancyBackground: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode

    public init(
        material: NSVisualEffectView.Material = .underWindowBackground,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    ) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

private final class SafariMainUiState: ObservableObject {
    @Published var presetSearch: String = ""
    @Published var selectedCategory: String = "All"
    @Published var newPresetName: String = ""
    @Published var autoEqSearch: String = ""
    @Published var showSavePopover: Bool = false
}

public struct SafariTranslucentMainView: View {
    @ObservedObject public var store: EquiliserStore
    @StateObject private var uiState = SafariMainUiState()

    private let categories = [
        "All", "Apple Silicon", "Audiophile", "Signature", "Bass & Club", "Genre & Vocal", "Cinema & Spatial", "Voice & Calls", "Custom"
    ]

    public init(store: EquiliserStore) {
        self.store = store
    }

    private var filteredPresets: [EqPreset] {
        store.allPresets.filter { preset in
            let matchesCategory: Bool = {
                if uiState.selectedCategory == "All" { return true }
                if uiState.selectedCategory == "Custom" { return !preset.isBuiltIn }
                return preset.category == uiState.selectedCategory
            }()
            let matchesQuery = uiState.presetSearch.trimmingCharacters(in: .whitespaces).isEmpty ||
                preset.name.localizedCaseInsensitiveContains(uiState.presetSearch) ||
                preset.subtitle.localizedCaseInsensitiveContains(uiState.presetSearch)
            return matchesCategory && matchesQuery
        }
    }

    public var body: some View {
        let tokens = store.themeTokens
        ZStack {
            if tokens.isFrostedGlass {
                SafariVibrancyBackground(material: .underWindowBackground, blendingMode: .behindWindow)
                    .ignoresSafeArea()
            } else {
                LinearGradient(
                    colors: [tokens.bgTop, tokens.bgBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }

            NavigationSplitView {
                presetSidebar(tokens: tokens)
                    .navigationSplitViewColumnWidth(min: 245, ideal: 270, max: 320)
            } detail: {
                ScrollView {
                    VStack(spacing: 14) {
                        safariUnifiedHeaderBar(tokens: tokens)
                        if let banner = store.bannerMessage {
                            statusBanner(banner, tokens: tokens)
                        }
                        backgroundThemeSection(tokens: tokens)
                        MacFrequencyResponseGraphView(
                            bands: store.displayBands,
                            bassBoostPercent: store.config.bassBoostPercent,
                            autoEqProfileId: store.config.autoEqProfileId,
                            effectivePreampDb: store.effectivePreampDb,
                            netPeakDb: store.netPeakDb,
                            limiterEnabled: store.config.limiterEnabled,
                            dspEnabled: store.config.dspEnabled,
                            selectedBandIndex: store.selectedBandIndex,
                            tokens: tokens,
                            onSelectBand: { store.selectedBandIndex = $0 }
                        )
                        parametricChannelStripSection(tokens: tokens)
                        visualizerAndAuditionDeck(tokens: tokens)
                        dynamicsSpatialAndLifecycleGrid(tokens: tokens)
                        soundSourcePerAppAndAutoEqSection(tokens: tokens)
                    }
                    .padding(18)
                }
            }

            if store.config.edgeLightingEnabled {
                IsolatedEdgeGlowBorderView(
                    config: store.config,
                    visualizerModel: store.visualizerModel,
                    cornerRadius: 12
                )
                .ignoresSafeArea()
            }
        }
        .tint(tokens.accentPrimary)
        .preferredColorScheme(tokens.isLight ? .light : .dark)
        .sheet(isPresented: $store.showSetupGuideSheet) {
            MacSetupGuidelinesSheet(store: store, tokens: tokens)
        }
    }

    // MARK: - Left Safari Vibrancy Preset Sidebar

    private func presetSidebar(tokens: MacThemeTokens) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "cpu")
                    .foregroundStyle(tokens.accentPrimary)
                Text("M-Series Presets (\(store.allPresets.count))")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(tokens.textPrimary)
                Spacer()
                Button {
                    uiState.newPresetName = (store.activePreset?.name ?? "M4 Curve") + " Custom"
                    uiState.showSavePopover = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(tokens.accentSecondary)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $uiState.showSavePopover) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Save Custom Preset")
                            .font(.headline)
                        TextField("Preset Name", text: $uiState.newPresetName)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 220)
                        HStack {
                            Spacer()
                            Button("Cancel") { uiState.showSavePopover = false }
                            Button("Save") {
                                store.saveCustomPreset(name: uiState.newPresetName)
                                uiState.showSavePopover = false
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .padding(14)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)

            TextField("Search Harman, M4, 808, Vocals…", text: $uiState.presetSearch)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 12)

            Toggle(isOn: Binding(
                get: { store.config.autoGenrePresetMode },
                set: { store.setAutoGenrePresetMode($0) }
            )) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Smart Auto Preset")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(store.config.autoGenrePresetMode ? tokens.accentPrimary : tokens.textPrimary)
                    Text(store.config.autoGenrePresetMode ? store.adaptiveModeLabel : "Auto-switches preset to match live song")
                        .font(.system(size: 10))
                        .foregroundStyle(tokens.textSecondary)
                }
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .padding(.horizontal, 12)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(categories, id: \.self) { cat in
                        Button {
                            uiState.selectedCategory = cat
                        } label: {
                            Text(cat)
                                .font(.system(size: 11, weight: uiState.selectedCategory == cat ? .bold : .medium))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule().fill(uiState.selectedCategory == cat ? tokens.accentPrimary.opacity(0.24) : tokens.elevatedSurface)
                                )
                                .foregroundStyle(uiState.selectedCategory == cat ? tokens.accentPrimary : tokens.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
            }

            List(filteredPresets) { preset in
                let isSelected = preset.id == store.config.activePresetId
                Button {
                    store.selectPreset(preset.id)
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Circle()
                            .fill(isSelected ? tokens.accentSecondary : tokens.borderSubtle)
                            .frame(width: 7, height: 7)
                            .padding(.top, 5)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.name)
                                .font(.system(size: 12.5, weight: isSelected ? .bold : .medium))
                                .foregroundStyle(isSelected ? tokens.accentPrimary : tokens.textPrimary)
                            Text(preset.subtitle)
                                .font(.system(size: 10.5))
                                .foregroundStyle(tokens.textSecondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        if !preset.isBuiltIn {
                            Button {
                                store.deleteCustomPreset(preset.id)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 11))
                                    .foregroundStyle(tokens.textSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 3)
                }
                .buttonStyle(.plain)
            }
            .listStyle(.sidebar)

            Divider()

            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Button {
                        store.importAutoEqFilePanel()
                    } label: {
                        Label("Import AutoEQ", systemImage: "waveform.badge.plus")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)

                    Button {
                        store.exportCrossPlatformBackupPanel()
                    } label: {
                        Label("Export JSON", systemImage: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                }

                Button {
                    store.importCrossPlatformBackupPanel()
                } label: {
                    Label("Restore Android / Safari JSON Backup", systemImage: "arrow.triangle.2.circlepath")
                        .font(.system(size: 11))
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)
            }
            .padding(10)
        }
    }

    // MARK: - Top Safari Unified Capsule Toolbar

    private func safariUnifiedHeaderBar(tokens: MacThemeTokens) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("EQUILISER")
                        .font(.system(size: 19, weight: .heavy, design: .rounded))
                        .foregroundStyle(tokens.textPrimary)
                    Text(store.config.dspEnabled ? "M-SERIES vDSP ACTIVE" : "BYPASSED")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule().fill(store.config.dspEnabled ? tokens.accentSecondary.opacity(0.20) : tokens.elevatedSurface)
                        )
                        .foregroundStyle(store.config.dspEnabled ? tokens.accentSecondary : tokens.textSecondary)
                    Text(store.isAppNapActive ? "APP NAP 0.0% IDLE" : "LIVE STREAM")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule().fill(tokens.accentPrimary.opacity(0.16))
                        )
                        .foregroundStyle(tokens.accentPrimary)
                }

                HStack(spacing: 10) {
                    Label(
                        "\(store.connectedOutput.deviceName) • \(Int(store.connectedOutput.sampleRateHz / 1000)) kHz",
                        systemImage: outputIconName(store.connectedOutput.profile)
                    )
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(tokens.accentPrimary)

                    if store.config.autoGenrePresetMode {
                        Text("• \(store.adaptiveModeLabel)")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(tokens.accentSecondary)
                    } else if let preset = store.activePreset {
                        Text("• \(preset.name)\(store.config.isModifiedFromPreset ? " (Edited)" : "")")
                            .font(.system(size: 11.5))
                            .foregroundStyle(tokens.textSecondary)
                    }
                }
            }

            Spacer()

            Toggle(isOn: Binding(
                get: { store.config.autoDeviceSwitch },
                set: { store.setAutoDeviceSwitch($0) }
            )) {
                Text("Auto-Route")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(tokens.textPrimary)
            }
            .toggleStyle(.switch)
            .controlSize(.small)

            if #available(macOS 14.2, *) {
                Button {
                    store.toggleSystemLoopback()
                } label: {
                    Label(
                        store.isSystemLoopbackActive ? "System DSP ON" : "Start System DSP",
                        systemImage: store.isSystemLoopbackActive ? "waveform.circle.fill" : "waveform.path.ecg"
                    )
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(tokens.textPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(store.isSystemLoopbackActive ? tokens.accentSecondary.opacity(0.28) : tokens.accentPrimary.opacity(0.20))
                    )
                    .overlay(
                        Capsule().strokeBorder(
                            store.isSystemLoopbackActive ? tokens.accentSecondary : tokens.accentPrimary.opacity(0.6),
                            lineWidth: 1
                        )
                    )
                }
                .buttonStyle(.plain)
            }

            Button {
                store.openSetupGuide()
            } label: {
                Label("? Quick Guide", systemImage: "questionmark.circle")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(tokens.textSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(tokens.elevatedSurface))
            }
            .buttonStyle(.plain)

            Button {
                store.setDspEnabled(!store.config.dspEnabled)
            } label: {
                Label(store.config.dspEnabled ? "DSP ON" : "Bypassed", systemImage: "power")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(tokens.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(store.config.dspEnabled ? tokens.accentPrimary.opacity(0.25) : tokens.elevatedSurface)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(tokens.cardSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(tokens.borderSubtle, lineWidth: 1)
                )
        )
    }

    // MARK: - Background Themes Picker & Custom Solid/Gradient Switcher

    private func backgroundThemeSection(tokens: MacThemeTokens) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("BACKGROUND THEMES & ADAPTIVE ACCENTS", systemImage: "paintpalette.fill")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(tokens.textSecondary)
                Spacer()
                Text(store.config.backgroundTheme.title)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(tokens.accentPrimary)
            }

            HStack(spacing: 8) {
                ForEach(AppBackgroundTheme.allCases) { theme in
                    let isSel = theme == store.config.backgroundTheme
                    Button {
                        store.setBackgroundTheme(theme)
                    } label: {
                        HStack(spacing: 6) {
                            themePreviewDot(for: theme, customPrimary: store.config.customBackgroundPrimaryArgb, customAccent: store.config.customThemeAccentArgb)
                            Text(theme.shortLabel)
                                .font(.system(size: 11, weight: isSel ? .bold : .medium))
                                .foregroundStyle(isSel ? tokens.accentPrimary : tokens.textPrimary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSel ? tokens.accentPrimary.opacity(0.18) : tokens.elevatedSurface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(isSel ? tokens.accentPrimary : tokens.borderSubtle, lineWidth: isSel ? 1.5 : 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            if store.config.backgroundTheme == .CUSTOM_GRADIENT {
                HStack(spacing: 14) {
                    Toggle("Solid Mode", isOn: Binding(
                        get: { store.config.customBackgroundSolidOnly },
                        set: { store.setCustomBackgroundSolidOnly($0) }
                    ))
                    .font(.system(size: 11.5, weight: .medium))
                    .controlSize(.small)

                    ColorPicker("Top / Solid", selection: Binding(
                        get: { MacThemeTokens.argbToColor(store.config.customBackgroundPrimaryArgb) },
                        set: { store.setCustomBackgroundPrimary($0) }
                    ))
                    .font(.system(size: 11.5))

                    if !store.config.customBackgroundSolidOnly {
                        ColorPicker("Gradient Bottom", selection: Binding(
                            get: { MacThemeTokens.argbToColor(store.config.customBackgroundSecondaryArgb) },
                            set: { store.setCustomBackgroundSecondary($0) }
                        ))
                        .font(.system(size: 11.5))
                    }

                    ColorPicker("Accent Color", selection: Binding(
                        get: { MacThemeTokens.argbToColor(store.config.customThemeAccentArgb) },
                        set: { store.setCustomThemeAccent($0) }
                    ))
                    .font(.system(size: 11.5))

                    Spacer()
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(tokens.cardSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(tokens.borderSubtle, lineWidth: 1)
                )
        )
    }

    private func themePreviewDot(for theme: AppBackgroundTheme, customPrimary: Int64, customAccent: Int64) -> some View {
        let colors: (Color, Color) = {
            switch theme {
            case .AMOLED_PITCH_BLACK: return (.black, .cyan)
            case .FROSTED_TRANSLUCENT_GLASS: return (Color(red: 0.14, green: 0.25, blue: 0.38), .mint)
            case .MIDNIGHT_CYBERPUNK_NEON: return (Color(red: 0.14, green: 0.04, blue: 0.25), .pink)
            case .WARM_STUDIO_AMBER: return (Color(red: 0.15, green: 0.09, blue: 0.04), .orange)
            case .MINIMALIST_LIGHT_SILVER: return (.white, .blue)
            case .CUSTOM_GRADIENT: return (MacThemeTokens.argbToColor(customPrimary), MacThemeTokens.argbToColor(customAccent))
            }
        }()
        return ZStack {
            Circle().fill(colors.0).frame(width: 14, height: 14)
            Circle().strokeBorder(colors.1, lineWidth: 2).frame(width: 14, height: 14)
        }
    }

    private func statusBanner(_ message: String, tokens: MacThemeTokens) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .foregroundStyle(tokens.accentSecondary)
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tokens.textPrimary)
            Spacer()
            if store.setupGuideHighlightPermission || message.localizedCaseInsensitiveContains("Audio Recording") {
                Button {
                    store.openSystemAudioCapturePrivacySettings()
                } label: {
                    Label("Open Setting", systemImage: "arrow.up.forward.app")
                        .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(tokens.accentPrimary)
            }
            Button("Dismiss") {
                store.bannerMessage = nil
            }
            .buttonStyle(.plain)
            .font(.system(size: 11))
            .foregroundStyle(tokens.textSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(tokens.accentPrimary.opacity(0.16))
        )
    }

    // MARK: - 10-Band Parametric Channel Strip

    private func parametricChannelStripSection(tokens: MacThemeTokens) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("10-BAND PARAMETRIC EQUALIZER (31 Hz – 16 kHz)", systemImage: "slider.vertical.3")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(tokens.textSecondary)
                Spacer()
                if store.selectedBandIndex < store.config.bands.count {
                    let selBand = store.config.bands[store.selectedBandIndex]
                    HStack(spacing: 8) {
                        Text("\(DspConstants.isoFullLabels[selBand.index]) Q-Factor: \(String(format: "%.2f", selBand.qFactor))")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(tokens.accentSecondary)
                        Slider(
                            value: Binding(
                                get: { selBand.qFactor },
                                set: { store.updateBandQ(index: selBand.index, qFactor: $0) }
                            ),
                            in: DspConstants.minQFactor...DspConstants.maxQFactor
                        )
                        .frame(width: 120)
                    }
                }
                Button("Reset Flat") {
                    store.resetFlat()
                }
                .controlSize(.small)
            }

            HStack(spacing: 8) {
                ForEach(store.displayBands) { band in
                    let isSelected = band.index == store.selectedBandIndex
                    VStack(spacing: 6) {
                        Text(String(format: "%+.1f", band.gainDb))
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(isSelected ? tokens.accentPrimary : tokens.textSecondary)

                        GeometryReader { geo in
                            let h = geo.size.height
                            let norm = CGFloat((band.gainDb - DspConstants.minBandGainDb) / (DspConstants.maxBandGainDb - DspConstants.minBandGainDb))
                            let thumbY = (1.0 - norm) * (h - 16) + 8

                            ZStack {
                                Capsule()
                                    .fill(tokens.borderSubtle)
                                    .frame(width: 6)
                                Rectangle()
                                    .fill(tokens.textSecondary.opacity(0.35))
                                    .frame(width: 14, height: 1)
                                Circle()
                                    .fill(isSelected ? tokens.accentPrimary : tokens.accentSecondary)
                                    .frame(width: 15, height: 15)
                                    .shadow(color: tokens.accentPrimary.opacity(0.5), radius: isSelected ? 5 : 1)
                                    .position(x: geo.size.width * 0.5, y: thumbY)
                            }
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        let clampedY = min(max(value.location.y, 8), h - 8)
                                        let ratio = 1.0 - Double((clampedY - 8) / max(h - 16, 1))
                                        let db = DspConstants.minBandGainDb + ratio * (DspConstants.maxBandGainDb - DspConstants.minBandGainDb)
                                        store.updateBandGain(index: band.index, gainDb: db)
                                    }
                            )
                        }
                        .frame(height: 150)

                        Text(DspConstants.isoShortLabels[band.index])
                            .font(.system(size: 10.5, weight: isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected ? tokens.textPrimary : tokens.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(isSelected ? tokens.accentPrimary.opacity(0.14) : tokens.elevatedSurface.opacity(0.5))
                    )
                    .onTapGesture {
                        store.selectedBandIndex = band.index
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(tokens.cardSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(tokens.borderSubtle, lineWidth: 1)
                )
        )
    }

    // MARK: - 8-Mode ProMotion Visualizer + Hi-Res Audition & Loopback Deck

    private func visualizerAndAuditionDeck(tokens: MacThemeTokens) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("PROMOTION 8-MODE LIVE SPECTRUM & HI-RES ENGINE", systemImage: "waveform.circle.fill")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(tokens.textSecondary)
                Spacer()

                Picker("Mode", selection: Binding(
                    get: { store.config.visualizerStyle },
                    set: { store.setVisualizerStyle($0) }
                )) {
                    ForEach(VisualizerStyle.allCases) { mode in
                        Text(mode.shortLabel).tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 135)

                Picker("Palette", selection: Binding(
                    get: { store.config.visualizerPalette },
                    set: { store.setVisualizerPalette($0) }
                )) {
                    ForEach(VisualizerPalette.allCases) { pal in
                        Text(pal.title).tag(pal)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 175)
            }

            if store.config.visualizerEnabled {
                IsolatedLiveVisualizerView(
                    visualizerModel: store.visualizerModel,
                    style: store.config.visualizerStyle,
                    palette: store.config.visualizerPalette,
                    tokens: tokens
                )
            }

            HStack(spacing: 10) {
                Button {
                    store.openReferenceAudioFilePanel()
                } label: {
                    Label("Open FLAC / ALAC / MP3", systemImage: "music.note.list")
                }

                if store.loadedTrackTitle != nil {
                    Button {
                        store.toggleReferencePlayback()
                    } label: {
                        Label(
                            store.isPlayingReferenceFile ? "Pause (\(store.loadedTrackTitle ?? ""))" : "Play (\(store.loadedTrackTitle ?? ""))",
                            systemImage: store.isPlayingReferenceFile ? "pause.fill" : "play.fill"
                        )
                    }
                }

                if #available(macOS 14.2, *) {
                    Button {
                        store.toggleSystemLoopback()
                    } label: {
                        Label(
                            store.isSystemLoopbackActive ? "Stop System DSP" : "Start Driverless System DSP",
                            systemImage: "waveform.path.ecg"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(store.isSystemLoopbackActive ? tokens.accentSecondary : tokens.accentPrimary)
                } else {
                    Text("Requires macOS 14.2 Sonoma or newer for driverless audio processing")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.orange)
                }

                Spacer()

                Text("Safari Web Extension included in safari/extension")
                    .font(.system(size: 11))
                    .foregroundStyle(tokens.textSecondary)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(tokens.cardSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(tokens.borderSubtle, lineWidth: 1)
                )
        )
    }

    // MARK: - Dynamics, Spatial, Edge Glow & Stats Menu Bar Lifecycle Grid

    private func dynamicsSpatialAndLifecycleGrid(tokens: MacThemeTokens) -> some View {
        HStack(alignment: .top, spacing: 14) {
            // Left card: Preamp, MBC, Brickwall Limiter & Spatial
            VStack(alignment: .leading, spacing: 10) {
                Label("DYNAMICS, SUB-BASS SHELF & M/S SOUNDSTAGE", systemImage: "shield.lefthalf.filled")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(tokens.textSecondary)

                HStack {
                    Text("Manual Preamp")
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textPrimary)
                    Spacer()
                    Text(String(format: "%+.1f dB (Net %+.1f dB)", store.config.preampDb, store.effectivePreampDb))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(tokens.accentSecondary)
                }
                Slider(
                    value: Binding(get: { store.config.preampDb }, set: { store.setPreampDb($0) }),
                    in: DspConstants.minPreampDb...DspConstants.maxPreampDb
                )

                HStack {
                    Text("Sub-Bass Shelf (< 90 Hz)")
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textPrimary)
                    Spacer()
                    Text("\(Int(store.config.bassBoostPercent))%")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(tokens.accentPrimary)
                }
                Slider(
                    value: Binding(get: { store.config.bassBoostPercent }, set: { store.setBassBoost($0) }),
                    in: 0...100
                )

                HStack {
                    Text("Mid/Side Holographic Soundstage")
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textPrimary)
                    Spacer()
                    Text("\(Int(store.config.virtualizerPercent))%")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(tokens.accentSecondary)
                }
                Slider(
                    value: Binding(get: { store.config.virtualizerPercent }, set: { store.setVirtualizer($0) }),
                    in: 0...100
                )

                Toggle("8D / 3D Ear-to-Ear Orbit Audio", isOn: Binding(
                    get: { store.config.orbit3dEnabled },
                    set: { store.setOrbit3dEnabled($0) }
                ))
                .font(.system(size: 12, weight: .semibold))

                if store.config.orbit3dEnabled {
                    HStack {
                        Text("3D Orbit Speed")
                            .font(.system(size: 11.5))
                            .foregroundStyle(tokens.textSecondary)
                        Spacer()
                        Text(String(format: "%.2f Hz", store.config.orbit3dSpeedHz))
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(tokens.accentPrimary)
                    }
                    Slider(
                        value: Binding(get: { store.config.orbit3dSpeedHz }, set: { store.setOrbit3dSpeedHz($0) }),
                        in: 0.05...0.50
                    )

                    HStack {
                        Text("3D Orbit Depth / Sweep")
                            .font(.system(size: 11.5))
                            .foregroundStyle(tokens.textSecondary)
                        Spacer()
                        Text("\(Int(store.config.orbit3dDepthPercent))%")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(tokens.accentSecondary)
                    }
                    Slider(
                        value: Binding(get: { store.config.orbit3dDepthPercent }, set: { store.setOrbit3dDepthPercent($0) }),
                        in: 15...100
                    )
                }

                HStack {
                    Text("L / R Ear Balance")
                        .font(.system(size: 11.5))
                        .foregroundStyle(tokens.textSecondary)
                    Spacer()
                    Text(abs(store.config.stereoBalance) < 2 ? "Center" : (store.config.stereoBalance < 0 ? "L \(Int(-store.config.stereoBalance))%" : "R \(Int(store.config.stereoBalance))%"))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(tokens.textSecondary)
                }
                Slider(
                    value: Binding(get: { store.config.stereoBalance }, set: { store.setStereoBalance($0) }),
                    in: -100...100
                )

                Toggle("Auto-Preamp Anti-Clipping Headroom", isOn: Binding(
                    get: { store.config.autoPreamp },
                    set: { store.setAutoPreamp($0) }
                ))
                .font(.system(size: 12))

                Toggle("Soft-Knee Multi-Band Dynamic Glue", isOn: Binding(
                    get: { store.config.mbcEnabled },
                    set: { store.setMbcEnabled($0) }
                ))
                .font(.system(size: 12))

                Toggle("Brickwall Peak Limiter (-0.1 dBFS)", isOn: Binding(
                    get: { store.config.limiterEnabled },
                    set: { store.setLimiterEnabled($0) }
                ))
                .font(.system(size: 12))

                Divider()

                Label("SPATIAL & HARMONIC STUDIO ENGINE (64-BIT vDSP)", systemImage: "hifispeaker.2.fill")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(tokens.accentSecondary)

                Toggle("3D Binaural Virtual Surround (HRTF + Room)", isOn: Binding(
                    get: { store.config.binaural3dEnabled },
                    set: { store.setBinaural3dEnabled($0) }
                ))
                .font(.system(size: 12, weight: .medium))

                if store.config.binaural3dEnabled {
                    HStack {
                        Text("Surround Intensity")
                            .font(.system(size: 11))
                        Spacer()
                        Text("\(Int(store.config.binauralSurroundIntensityPercent))%")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(tokens.accentPrimary)
                    }
                    Slider(
                        value: Binding(get: { store.config.binauralSurroundIntensityPercent }, set: { store.setBinauralSurroundIntensity($0) }),
                        in: 0...100
                    )

                    HStack {
                        Text("Room Size")
                            .font(.system(size: 11))
                        Spacer()
                        Text("\(Int(store.config.binauralRoomSizePercent))%")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(tokens.accentPrimary)
                    }
                    Slider(
                        value: Binding(get: { store.config.binauralRoomSizePercent }, set: { store.setBinauralRoomSize($0) }),
                        in: 0...100
                    )
                }

                HStack {
                    Text("Psychoacoustic Sub-Bass Punch")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Text("\(Int(store.config.subBassPunchPercent))%")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(tokens.accentPrimary)
                }
                Slider(
                    value: Binding(get: { store.config.subBassPunchPercent }, set: { store.setSubBassPunch($0) }),
                    in: 0...100
                )

                HStack {
                    Text("Fidelity Exciter (>4 kHz Air)")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Text("\(Int(store.config.fidelityEnhancerPercent))%")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(tokens.accentSecondary)
                }
                Slider(
                    value: Binding(get: { store.config.fidelityEnhancerPercent }, set: { store.setFidelityEnhancer($0) }),
                    in: 0...100
                )

                Toggle("Night Mode (Smart Dialogue & Soft-Knee Compressor)", isOn: Binding(
                    get: { store.config.nightModeEnabled },
                    set: { store.setNightModeEnabled($0) }
                ))
                .font(.system(size: 12, weight: .medium))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tokens.cardSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(tokens.borderSubtle, lineWidth: 1)
                    )
            )

            VStack(alignment: .leading, spacing: 10) {
                Label("MENU BAR MODE, AUTO-LAUNCH & EDGE GLOW", systemImage: "menubar.rectangle")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(tokens.textSecondary)

                Toggle("Reactive 4-Sided Window Edge Glow", isOn: Binding(
                    get: { store.config.edgeLightingEnabled },
                    set: { store.setEdgeLightingEnabled($0) }
                ))
                .font(.system(size: 12, weight: .medium))

                Toggle("Full-Screen Notched Bezel Glow (Auto-Hides on Pause)", isOn: Binding(
                    get: { store.config.edgeOverlayOverOtherApps },
                    set: { store.setEdgeBezelOverlay($0) }
                ))
                .font(.system(size: 12))

                Picker("Trigger", selection: Binding(
                    get: { store.config.edgeTriggerMode },
                    set: { store.setEdgeTriggerMode($0) }
                )) {
                    ForEach(EdgeTriggerMode.allCases) { m in
                        Text(m.shortLabel).tag(m)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Edge Theme", selection: Binding(
                    get: { store.config.edgeColorTheme },
                    set: { store.setEdgeColorTheme($0) }
                )) {
                    ForEach(EdgeColorTheme.allCases) { t in
                        Text(t.title).tag(t)
                    }
                }

                if store.config.edgeColorTheme == .VOICE_FLOW_LINE {
                    Text("Voice Flow Runner: 4-sided neon light lines chase around the bezel and automatically shift color with voice, bass & highs.")
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.accentPrimary)
                }

                if store.config.edgeColorTheme == .CUSTOM {
                    VStack(alignment: .leading, spacing: 8) {
                        ColorPicker("Custom Edge Color", selection: Binding(
                            get: { MacThemeTokens.argbToColor(store.config.edgeCustomColorArgb) },
                            set: { store.setEdgeCustomColor($0) }
                        ))
                        .font(.system(size: 11.5, weight: .medium))

                        HStack(spacing: 8) {
                            Text("Quick Neon:")
                                .font(.system(size: 10.5))
                                .foregroundStyle(tokens.textSecondary)
                            ForEach([
                                Int64(0xFF00E5FF),
                                Int64(0xFFFF2E93),
                                Int64(0xFFA855F7),
                                Int64(0xFF00E676),
                                Int64(0xFFFFB300),
                                Int64(0xFFFF3D57)
                            ], id: \.self) { swatch in
                                Button {
                                    store.setEdgeCustomColorArgb(swatch)
                                } label: {
                                    Circle()
                                        .fill(MacThemeTokens.argbToColor(swatch))
                                        .frame(width: 16, height: 16)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(
                                                    store.config.edgeCustomColorArgb == swatch ? Color.white : Color.clear,
                                                    lineWidth: 2
                                                )
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                            Spacer()
                        }
                    }
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(tokens.elevatedSurface)
                    )
                }

                if store.config.edgeLightingEnabled {
                    HStack {
                        Text("Thickness")
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textSecondary)
                        Slider(
                            value: Binding(get: { store.config.edgeThicknessDp }, set: { store.setEdgeThickness($0) }),
                            in: 2.0...14.0
                        )
                        Text("\(Int(store.config.edgeThicknessDp))px")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(tokens.textSecondary)
                            .frame(width: 30, alignment: .trailing)
                    }

                    HStack {
                        Text("Brightness")
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textSecondary)
                        Slider(
                            value: Binding(get: { store.config.edgeOpacity }, set: { store.setEdgeOpacity($0) }),
                            in: 0.25...1.0
                        )
                        Text("\(Int(store.config.edgeOpacity * 100))%")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(tokens.textSecondary)
                            .frame(width: 34, alignment: .trailing)
                    }

                    HStack {
                        Text("Flow Speed")
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textSecondary)
                        Slider(
                            value: Binding(get: { store.config.edgeSpeed }, set: { store.setEdgeSpeed($0) }),
                            in: 0.30...2.50
                        )
                        Text(String(format: "%.1fx", store.config.edgeSpeed))
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(tokens.textSecondary)
                            .frame(width: 34, alignment: .trailing)
                    }
                }

                Divider()

                Toggle("Keep running in Menu Bar (Hide Dock Icon on Close)", isOn: Binding(
                    get: { store.config.permanentBackgroundMode },
                    set: { store.setKeepAliveInMenuBar($0) }
                ))
                .font(.system(size: 12, weight: .semibold))

                Toggle("Launch at Login (SMAppService.mainApp)", isOn: Binding(
                    get: { store.config.launchAtLogin },
                    set: { store.setLaunchAtLogin($0) }
                ))
                .font(.system(size: 12, weight: .semibold))

                Text(
                    store.config.permanentBackgroundMode
                        ? "Menu Bar mode ON: closing with Cmd+W hides the Dock icon and runs in the top Menu Bar with 0.0% idle CPU via App Nap."
                        : "Menu Bar background mode OFF: closing the window quits Equiliser completely."
                )
                .font(.system(size: 11))
                .foregroundStyle(tokens.textSecondary)

                Divider()

                Toggle("Global Hotkeys (Bypass • 3D • Night Mode • Presets)", isOn: Binding(
                    get: { store.config.globalHotkeys.enabled },
                    set: { store.setGlobalHotkeysEnabled($0) }
                ))
                .font(.system(size: 12, weight: .medium))

                if store.config.globalHotkeys.enabled {
                    Text("Bypass: \(store.config.globalHotkeys.toggleBypass)  •  3D: \(store.config.globalHotkeys.toggleSurround)  •  Night: \(store.config.globalHotkeys.toggleNightMode)  •  Preset: \(store.config.globalHotkeys.cyclePreset)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(tokens.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tokens.cardSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(tokens.borderSubtle, lineWidth: 1)
                    )
            )
        }
    }

    // MARK: - Per-App Volume/Routing/EQ & AutoEQ Headphone Calibration

    private func soundSourcePerAppAndAutoEqSection(tokens: MacThemeTokens) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("PER-APP MIXER, ROUTING & EQ OVERRIDE", systemImage: "slider.horizontal.below.square.filled.and.square")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(tokens.textSecondary)
                    Spacer()
                    Button {
                        store.refreshAudioProcesses()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.borderless)
                }

                if store.activeAudioProcesses.isEmpty {
                    Text("Play audio in Spotify, Safari, Chrome, or VLC to control per-app volume (0%–200%), output device routing, and EQ overrides.")
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textSecondary)
                } else {
                    ForEach(store.activeAudioProcesses.prefix(8)) { proc in
                        let rule = store.config.perAppRules[proc.bundleId] ?? PerAppAudioRule(key: proc.bundleId, displayName: proc.name)
                        HStack(spacing: 8) {
                            if let icon = NSRunningApplication(processIdentifier: proc.pid)?.icon {
                                Image(nsImage: icon)
                                    .resizable()
                                    .frame(width: 20, height: 20)
                                    .cornerRadius(4)
                            } else {
                                Image(systemName: "app.fill")
                                    .frame(width: 20, height: 20)
                            }

                            Text(proc.name)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                                .frame(width: 95, alignment: .leading)

                            Button {
                                store.updatePerAppRule(
                                    bundleId: proc.bundleId,
                                    displayName: proc.name,
                                    isMuted: !rule.isMuted
                                )
                            } label: {
                                Image(systemName: rule.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                    .foregroundStyle(rule.isMuted ? .red : tokens.accentPrimary)
                            }
                            .buttonStyle(.borderless)

                            Slider(
                                value: Binding(
                                    get: { rule.volumeMultiplier * 100.0 },
                                    set: { val in
                                        store.updatePerAppRule(
                                            bundleId: proc.bundleId,
                                            displayName: proc.name,
                                            volumeMultiplier: val / 100.0
                                        )
                                    }
                                ),
                                in: 0...200
                            )
                            Text("\(Int(rule.volumeMultiplier * 100))%")
                                .font(.system(size: 10, design: .monospaced))
                                .frame(width: 36, alignment: .trailing)

                            Picker("", selection: Binding(
                                get: { rule.outputDeviceUID ?? "__default__" },
                                set: { val in
                                    store.updatePerAppRule(
                                        bundleId: proc.bundleId,
                                        displayName: proc.name,
                                        outputDeviceUID: .some(val == "__default__" ? nil : val)
                                    )
                                }
                            )) {
                                Text("Default Out").tag("__default__")
                                ForEach(store.physicalOutputOptions, id: \.uid) { opt in
                                    Text(opt.name).tag(opt.uid)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 105)

                            Picker("", selection: Binding(
                                get: { rule.eqPresetId ?? "__global__" },
                                set: { val in
                                    store.updatePerAppRule(
                                        bundleId: proc.bundleId,
                                        displayName: proc.name,
                                        eqPresetId: .some(val == "__global__" ? nil : val)
                                    )
                                }
                            )) {
                                Text("Global EQ").tag("__global__")
                                ForEach(store.allPresets) { preset in
                                    Text(preset.name).tag(preset.id)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 110)

                            Toggle("Bypass EQ", isOn: Binding(
                                get: { rule.bypassEq },
                                set: { val in
                                    store.updatePerAppRule(
                                        bundleId: proc.bundleId,
                                        displayName: proc.name,
                                        bypassEq: val
                                    )
                                }
                            ))
                            .toggleStyle(.checkbox)
                            .font(.system(size: 10))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tokens.cardSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(tokens.borderSubtle, lineWidth: 1)
                    )
            )

            // Right: Built-in AutoEQ Headphone Calibration (Harman Target in series before creative EQ)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("AUTOEQ HEADPHONE CALIBRATION", systemImage: "headphones")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(tokens.textSecondary)
                    Spacer()
                    if store.config.autoEqProfileId != nil {
                        Button("Clear") {
                            store.selectAutoEqProfile(nil)
                        }
                        .font(.system(size: 11))
                        .buttonStyle(.borderless)
                    }
                }

                TextField("Search AirPods, Sony XM5, Sennheiser, boAt, IEMs...", text: $uiState.autoEqSearch)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11))

                let matches = AutoEqDatabase.search(uiState.autoEqSearch)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(matches.prefix(12)) { profile in
                            let selected = store.config.autoEqProfileId == profile.id
                            Button {
                                store.selectAutoEqProfile(selected ? nil : profile.id)
                            } label: {
                                HStack {
                                    Text(profile.displayName)
                                        .font(.system(size: 11, weight: selected ? .bold : .regular))
                                    Spacer()
                                    Text(profile.category)
                                        .font(.system(size: 10))
                                        .foregroundStyle(tokens.textSecondary)
                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(tokens.accentPrimary)
                                    }
                                }
                                .padding(.vertical, 3)
                                .padding(.horizontal, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(selected ? tokens.accentPrimary.opacity(0.15) : Color.clear)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(height: 120)

                Text("Applied in series before creative EQ with automatic headroom compensation. Device profiles are remembered per output device.")
                    .font(.system(size: 10))
                    .foregroundStyle(tokens.textSecondary)
            }
            .frame(width: 310, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tokens.cardSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(tokens.borderSubtle, lineWidth: 1)
                    )
            )
        }
    }

    private func outputIconName(_ profile: MacOutputProfile) -> String {
        switch profile {
        case .SPEAKER: return "laptopcomputer"
        case .WIRED_HEADPHONES: return "headphones"
        case .BLUETOOTH: return "airpodspro"
        case .USB_DAC: return "cable.connector"
        }
    }
}

private struct IsolatedLiveVisualizerView: View {
    @ObservedObject var visualizerModel: VisualizerModel
    let style: VisualizerStyle
    let palette: VisualizerPalette
    let tokens: MacThemeTokens

    var body: some View {
        MacLiveVisualizerView(
            frame: visualizerModel.frame,
            style: style,
            palette: palette,
            tokens: tokens
        )
    }
}

private struct IsolatedEdgeGlowBorderView: View {
    let config: PersistedDspConfig
    @ObservedObject var visualizerModel: VisualizerModel
    let cornerRadius: CGFloat

    var body: some View {
        MacEdgeGlowBorderView(
            config: config,
            frame: visualizerModel.frame,
            cornerRadius: cornerRadius
        )
    }
}

private final class GuideTabState: ObservableObject {
    @Published var selectedTab: Int = 0
}

private struct MacSetupGuidelinesSheet: View {
    @ObservedObject var store: EquiliserStore
    let tokens: MacThemeTokens
    @StateObject private var tabState = GuideTabState()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "waveform.badge.magnifyingglass")
                    .font(.system(size: 22))
                    .foregroundStyle(tokens.accentPrimary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Equiliser Pro Quick Guide & Privacy")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    Text("macOS 14.2+ Driverless CoreAudio Process Tap • Zero Virtual Drivers • 100% On-Device RAM")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.completeOnboarding()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            Picker("Quick Guide Tab", selection: $tabState.selectedTab) {
                Text("Start System DSP & Privacy").tag(0)
                Text("Interactive Feature Tour").tag(1)
            }
            .pickerStyle(.segmented)

            if store.setupGuideHighlightPermission {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("System Audio Recording Permission Needed")
                            .font(.system(size: 12.5, weight: .bold))
                        Text("If System Audio Recording Only is not allowed yet, enable it in Settings. If you JUST enabled it while Equiliser DSP was open, click Relaunch App so macOS applies the permission.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Button {
                                store.openSystemAudioCapturePrivacySettings()
                            } label: {
                                Label("Open System Audio Recording Setting", systemImage: "arrow.up.forward.app")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .tint(.orange)

                            Button {
                                store.relaunchAppToApplyPermissions()
                            } label: {
                                Label("Relaunch App", systemImage: "arrow.clockwise")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.14)))
            }

            if tabState.selectedTab == 0 {
                VStack(alignment: .leading, spacing: 10) {
                    guideStep(
                        num: "1",
                        title: "Click \"Start System DSP\" & Choose \"Allow\"",
                        detail: "When macOS asks \"Equiliser DSP would like access to record your system audio\", click Allow. If missed or previously denied, click below to jump straight to Privacy & Security > Screen & System Audio Recording > System Audio Recording Only and toggle Equiliser DSP ON (then click Relaunch App if it was already open)."
                    ) {
                        HStack(spacing: 8) {
                            Button {
                                store.openSystemAudioCapturePrivacySettings()
                            } label: {
                                Label("Open System Audio Recording Settings", systemImage: "lock.open.display")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                            Button {
                                store.relaunchAppToApplyPermissions()
                            } label: {
                                Label("Relaunch App", systemImage: "arrow.clockwise")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(.top, 3)
                    }
                    guideStep(
                        num: "2",
                        title: "Why It Is Needed (Zero Virtual Drivers)",
                        detail: "Apple's native CoreAudio Process Tap routes system playback directly through our 64-bit vDSP engine without forcing you to install third-party virtual audio drivers (no BlackHole needed)—giving instant plug-and-play audio, per-app volume/routing, and ultra-low-latency 3D surround."
                    )
                    guideStep(
                        num: "3",
                        title: "100% Privacy Guarantee",
                        detail: "Equiliser NEVER accesses your microphone, NEVER records or saves audio files to disk, and sends ZERO data to any server. 100% of audio processing happens locally in real-time RAM."
                    )
                    guideStep(
                        num: "4",
                        title: "Why the Status Bar Dot Appears",
                        detail: "The small indicator dot next to the macOS clock / Control Center is an automatic Apple system badge shown whenever Process Tap is actively enhancing audio—it is NOT microphone recording, and our 15-second Smart Auto-Idle Sleep automatically turns it off when audio stops."
                    )
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 9) {
                        guideStep(
                            num: "1",
                            title: "Smart Auto Preset Mode (8-Genre Live Matching)",
                            detail: "Analyzes real-time Pre-EQ audio (<105 Hz sub-bass LP + octave spectrum) and automatically picks the matching audiophile preset (Sub-Bass 808, EDM, Bollywood Vocals, Rock, Acoustic, Podcast, Lo-Fi, or Dolby Cinema)."
                        )
                        guideStep(
                            num: "2",
                            title: "3D Binaural Surround & 8D Orbit",
                            detail: "Expands stereo staging with HRTF crossfeed ITD, early room reflections, and optional smooth 8D ear-to-ear spatial panning."
                        )
                        guideStep(
                            num: "3",
                            title: "Sub-Bass Punch & Fidelity Exciter",
                            detail: "Psychoacoustic sub-bass harmonic generator (<65 Hz) adds deep chest impact without mud, while Fidelity Exciter (>4.2 kHz) restores crisp vocal & cymbal air."
                        )
                        guideStep(
                            num: "4",
                            title: "Night Mode & -0.1 dBFS Lookahead Limiter",
                            detail: "Soft-knee downward dialogue compressor + makeup gain keeps late-night movie whispers clear while clamping loud explosions safely at -0.1 dBFS."
                        )
                        guideStep(
                            num: "5",
                            title: "AutoEQ Headphone Calibration & Auto-Device Profiles",
                            detail: "Applies headphone target correction curves in series before your EQ, and remembers independent presets for Speakers, Bluetooth Earphones, and USB DACs."
                        )
                        guideStep(
                            num: "6",
                            title: "Per-App Volume/Routing & Reactive Edge Glow",
                            detail: "Boost apps up to 200%, mute, or route specific apps to different outputs, plus customize the 6 themes & reactive bezel Edge Glow visualizer."
                        )
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxHeight: 280)
            }

            Divider()

            HStack(spacing: 10) {
                Button {
                    store.openSystemAudioCapturePrivacySettings()
                } label: {
                    Label("Open Audio Recording Setting", systemImage: "lock.shield")
                }

                if #available(macOS 14.2, *) {
                    Button {
                        if !store.isSystemLoopbackActive {
                            store.toggleSystemLoopback()
                        }
                        if store.isSystemLoopbackActive {
                            store.completeOnboarding()
                        }
                    } label: {
                        Label(
                            store.isSystemLoopbackActive ? "System DSP Active" : "Start Driverless System DSP",
                            systemImage: "waveform.path.ecg"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(store.accentOrPrimary(tokens))
                }

                Spacer()

                Button("Got It") {
                    store.completeOnboarding()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 610)
    }

    private func guideStep(num: String, title: String, detail: String) -> some View {
        guideStep(num: num, title: title, detail: detail) { EmptyView() }
    }

    private func guideStep<Action: View>(
        num: String,
        title: String,
        detail: String,
        @ViewBuilder action: () -> Action
    ) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(num)
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .frame(width: 22, height: 22)
                .background(Circle().fill(tokens.accentPrimary.opacity(0.22)))
                .foregroundStyle(tokens.accentPrimary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                action()
            }
        }
    }
}

private extension EquiliserStore {
    func accentOrPrimary(_ tokens: MacThemeTokens) -> Color {
        isSystemLoopbackActive ? tokens.accentSecondary : tokens.accentPrimary
    }
}
