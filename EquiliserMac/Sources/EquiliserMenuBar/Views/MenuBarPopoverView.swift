import AppKit
import SwiftUI

private struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

public struct MenuBarPopoverView: View {
    @ObservedObject var viewModel: MenuBarViewModel
    @ObservedObject var dspEngine: M4AudioDspEngine

    public init(viewModel: MenuBarViewModel) {
        self.viewModel = viewModel
        self.dspEngine = viewModel.dspEngine
    }

    public var body: some View {
        let theme = viewModel.config.theme
        let textPrimary = theme.isLight ? Color.black : Color.white
        let textMuted = theme.isLight ? Color.black.opacity(0.60) : Color.white.opacity(0.65)
        let cardBg = theme.isLight ? Color.black.opacity(0.05) : Color.white.opacity(0.06)

        ZStack {
            VisualEffectBackground(material: theme.isLight ? .headerView : .hudWindow)
            theme.surfaceTint

            VStack(spacing: 10) {
                headerRow(theme: theme, textPrimary: textPrimary, textMuted: textMuted)
                presetAndCallBar(theme: theme, textPrimary: textPrimary, textMuted: textMuted, cardBg: cardBg)
                frequencyResponseCanvas(theme: theme, cardBg: cardBg)
                bandSlidersRow(theme: theme, textPrimary: textPrimary, textMuted: textMuted, cardBg: cardBg)
                dynamicsRow(theme: theme, textPrimary: textPrimary, textMuted: textMuted, cardBg: cardBg)
                footerRow(theme: theme, textPrimary: textPrimary, textMuted: textMuted)
            }
            .padding(14)
        }
        .frame(width: 390, height: 530)
        .onAppear {
            viewModel.setPopoverVisible(true)
        }
        .onDisappear {
            viewModel.setPopoverVisible(false)
        }
    }

    @ViewBuilder
    private func headerRow(theme: MenuBarTheme, textPrimary: Color, textMuted: Color) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("EQUILISER PRO")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundColor(textPrimary)

                    Text("M4 SILICON")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.accentPrimary.opacity(0.18))
                        .foregroundColor(theme.accentPrimary)
                        .clipShape(Capsule())
                }
                Text(dspEngine.activeOutputDevice)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(textMuted)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                viewModel.config.dspEnabled.toggle()
            } label: {
                Image(systemName: "power.circle.fill")
                    .font(.system(size: 26))
                    .foregroundColor(viewModel.config.dspEnabled ? theme.accentSecondary : textMuted)
            }
            .buttonStyle(.plain)
            .help(viewModel.config.dspEnabled ? "DSP Enabled" : "DSP Bypassed")
        }
    }

    @ViewBuilder
    private func presetAndCallBar(theme: MenuBarTheme, textPrimary: Color, textMuted: Color, cardBg: Color) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(viewModel.allPresets) { preset in
                        Button {
                            viewModel.selectPreset(id: preset.id)
                        } label: {
                            if preset.id == viewModel.config.activePresetId {
                                Label(preset.name, systemImage: "checkmark")
                            } else {
                                Text(preset.name)
                            }
                        }
                    }
                } label: {
                    HStack {
                        Text(viewModel.activePreset?.name ?? "Custom EQ Curve")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(theme.accentPrimary)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(textMuted)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                Button {
                    viewModel.toggleAutoGenreMode()
                } label: {
                    Label("Auto", systemImage: "sparkles")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(viewModel.config.autoGenrePresetMode ? .black : textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(viewModel.config.autoGenrePresetMode ? theme.accentPrimary : cardBg)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .help("Smart Auto Preset Mode (adapts to playing song)")

                Button("Flat") {
                    viewModel.resetFlat()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    viewModel.config.callClarityMode = viewModel.config.callClarityMode == .alwaysOn ? .off : .alwaysOn
                } label: {
                    Label(
                        viewModel.config.callClarityMode == .alwaysOn ? "Call Boost" : "Voice",
                        systemImage: "phone.wave.2.fill"
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(viewModel.config.callClarityMode == .alwaysOn ? .black : textPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(viewModel.config.callClarityMode == .alwaysOn ? theme.accentSecondary : cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }

            // Compact Theme Switcher Strip
            HStack(spacing: 4) {
                ForEach(MenuBarTheme.allCases) { item in
                    let selected = item == viewModel.config.theme
                    Button {
                        viewModel.config.theme = item
                    } label: {
                        Circle()
                            .fill(item.accentPrimary)
                            .frame(width: 12, height: 12)
                            .overlay(
                                Circle().stroke(selected ? textPrimary : Color.clear, lineWidth: 1.8)
                            )
                            .padding(3)
                    }
                    .buttonStyle(.plain)
                    .help(item.title)
                }

                Spacer()

                Text(String(format: "Preamp %+.1f dB", viewModel.config.effectivePreampDb()))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.accentSecondary)
            }
        }
    }

    @ViewBuilder
    private func frequencyResponseCanvas(theme: MenuBarTheme, cardBg: Color) -> some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let midY = h / 2.0

            // Spectrum bars behind curve (active only while popover is open)
            let bins = dspEngine.spectrumLevels
            if !bins.isEmpty {
                let barW = (w - CGFloat(bins.count - 1) * 3) / CGFloat(bins.count)
                for (i, amp) in bins.enumerated() {
                    let barH = max(2.0, CGFloat(amp) * h * 0.72)
                    let x = CGFloat(i) * (barW + 3)
                    let rect = CGRect(x: x, y: h - barH, width: barW, height: barH)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(theme.accentSecondary.opacity(0.22)))
                }
            }

            // 0 dB center grid line
            var zeroLine = Path()
            zeroLine.move(to: CGPoint(x: 0, y: midY))
            zeroLine.addLine(to: CGPoint(x: w, y: midY))
            ctx.stroke(zeroLine, with: .color(Color.gray.opacity(0.32)), lineWidth: 1)

            // Composite RBJ parametric response curve
            let steps = 80
            let minLog = log10(20.0)
            let maxLog = log10(20000.0)
            var curve = Path()
            for s in 0...steps {
                let frac = Double(s) / Double(steps)
                let hz = pow(10.0, minLog + frac * (maxLog - minLog))
                let db = M4AudioDspEngine.evaluateResponseDb(
                    hz: hz,
                    bands: viewModel.config.bands,
                    bassBoostPercent: viewModel.config.bassBoostPercent
                )
                let clampedDb = max(-14.0, min(14.0, db))
                let x = CGFloat(frac) * w
                let y = midY - CGFloat(clampedDb / 14.0) * (h * 0.44)
                if s == 0 {
                    curve.move(to: CGPoint(x: x, y: y))
                } else {
                    curve.addLine(to: CGPoint(x: x, y: y))
                }
            }

            ctx.stroke(
                curve,
                with: .linearGradient(
                    Gradient(colors: [theme.accentPrimary, theme.accentSecondary]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: w, y: 0)
                ),
                style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(height: 82)
        .padding(6)
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private func bandSlidersRow(theme: MenuBarTheme, textPrimary: Color, textMuted: Color, cardBg: Color) -> some View {
        HStack(spacing: 4) {
            ForEach(viewModel.config.bands) { band in
                VStack(spacing: 4) {
                    Text(String(format: "%+.0f", band.gainDb))
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(band.gainDb >= 0 ? theme.accentPrimary : textMuted)

                    MenuBarVerticalFader(
                        value: Binding(
                            get: { band.gainDb },
                            set: { viewModel.updateBandGain(index: band.index, gainDb: $0) }
                        ),
                        accent: theme.accentPrimary
                    )
                    .frame(height: 120)

                    Text(MenuBarDspConstants.isoShortLabels[band.index])
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(textPrimary.opacity(0.85))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private func dynamicsRow(theme: MenuBarTheme, textPrimary: Color, textMuted: Color, cardBg: Color) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text("Sub-Bass Shelf")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(textPrimary)
                Slider(value: $viewModel.config.bassBoostPercent, in: 0...100)
                    .tint(theme.accentPrimary)
                Text("\(Int(viewModel.config.bassBoostPercent))%")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(theme.accentPrimary)
                    .frame(width: 34, alignment: .trailing)
            }

            HStack {
                Toggle("Auto-Preamp", isOn: $viewModel.config.autoPreamp)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .foregroundColor(textPrimary)
                Spacer()
                Toggle("8D Orbit", isOn: $viewModel.config.orbit3dEnabled)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .foregroundColor(textPrimary)
                Spacer()
                Toggle("-0.1 Limiter", isOn: $viewModel.config.limiterEnabled)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .foregroundColor(textPrimary)
            }
        }
        .padding(10)
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private func footerRow(theme: MenuBarTheme, textPrimary: Color, textMuted: Color) -> some View {
        VStack(spacing: 6) {
            if let banner = viewModel.statusBanner {
                Text(banner)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(theme.accentSecondary)
                    .lineLimit(1)
            }
            HStack {
                Toggle(
                    "Launch at Login",
                    isOn: Binding(
                        get: { viewModel.launchAtLogin },
                        set: { viewModel.toggleLaunchAtLogin($0) }
                    )
                )
                .toggleStyle(.switch)
                .controlSize(.mini)
                .font(.system(size: 11))
                .foregroundColor(textMuted)

                Spacer()

                Button("Import") { viewModel.importJsonPresetBackup() }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))

                Button("Export") { viewModel.exportJsonPresetBackup() }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .foregroundColor(.red)
            }
        }
    }
}

private struct MenuBarVerticalFader: View {
    @Binding var value: Double
    let accent: Color

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height
            let normalized = (value - MenuBarDspConstants.minGainDb) / (MenuBarDspConstants.maxGainDb - MenuBarDspConstants.minGainDb)
            let thumbY = (1.0 - max(0.0, min(1.0, normalized))) * (height - 12) + 6

            ZStack {
                Capsule()
                    .fill(Color.gray.opacity(0.28))
                    .frame(width: 4)

                Capsule()
                    .fill(accent)
                    .frame(width: 4, height: abs(thumbY - height / 2))
                    .position(x: geo.size.width / 2, y: (thumbY + height / 2) / 2)

                Circle()
                    .fill(accent)
                    .frame(width: 12, height: 12)
                    .shadow(color: accent.opacity(0.5), radius: 3)
                    .position(x: geo.size.width / 2, y: thumbY)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let frac = 1.0 - max(0.0, min(1.0, (drag.location.y - 6) / max(1, height - 12)))
                        let db = MenuBarDspConstants.minGainDb + frac * (MenuBarDspConstants.maxGainDb - MenuBarDspConstants.minGainDb)
                        value = (db * 10).rounded() / 10.0
                    }
            )
        }
    }
}
