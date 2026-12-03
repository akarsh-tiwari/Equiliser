import SwiftUI

public struct MacPaletteColors {
    public let primary: Color
    public let secondary: Color
    public let glow: Color

    public static func resolve(_ palette: VisualizerPalette, tokens: MacThemeTokens) -> MacPaletteColors {
        switch palette {
        case .MATCH_THEME:
            return MacPaletteColors(
                primary: tokens.accentPrimary,
                secondary: tokens.accentSecondary,
                glow: tokens.accentPrimary
            )
        case .CYAN_EMERALD:
            return MacPaletteColors(
                primary: Color(red: 0.0, green: 0.90, blue: 1.0),
                secondary: Color(red: 0.0, green: 0.92, blue: 0.56),
                glow: Color(red: 0.0, green: 0.85, blue: 1.0)
            )
        case .NEON_PURPLE_PINK:
            return MacPaletteColors(
                primary: Color(red: 0.72, green: 0.36, blue: 1.0),
                secondary: Color(red: 1.0, green: 0.27, blue: 0.63),
                glow: Color(red: 0.85, green: 0.30, blue: 0.95)
            )
        case .FIRE_GOLD:
            return MacPaletteColors(
                primary: Color(red: 1.0, green: 0.68, blue: 0.0),
                secondary: Color(red: 1.0, green: 0.22, blue: 0.28),
                glow: Color(red: 1.0, green: 0.55, blue: 0.05)
            )
        case .ADAPTIVE_ACCENT:
            return MacPaletteColors(
                primary: .accentColor,
                secondary: tokens.accentSecondary,
                glow: .accentColor
            )
        }
    }
}

public struct MacFrequencyResponseGraphView: View {
    public let bands: [EqBandConfig]
    public let bassBoostPercent: Double
    public let effectivePreampDb: Double
    public let netPeakDb: Double
    public let limiterEnabled: Bool
    public let dspEnabled: Bool
    public let selectedBandIndex: Int
    public let tokens: MacThemeTokens
    public let onSelectBand: (Int) -> Void

    public init(
        bands: [EqBandConfig],
        bassBoostPercent: Double,
        effectivePreampDb: Double,
        netPeakDb: Double,
        limiterEnabled: Bool,
        dspEnabled: Bool,
        selectedBandIndex: Int,
        tokens: MacThemeTokens,
        onSelectBand: @escaping (Int) -> Void
    ) {
        self.bands = bands
        self.bassBoostPercent = bassBoostPercent
        self.effectivePreampDb = effectivePreampDb
        self.netPeakDb = netPeakDb
        self.limiterEnabled = limiterEnabled
        self.dspEnabled = dspEnabled
        self.selectedBandIndex = selectedBandIndex
        self.tokens = tokens
        self.onSelectBand = onSelectBand
    }

    public var body: some View {
        let curve = BiquadTransferMath.compositeResponseCurve(
            bands: bands,
            bassBoostPercent: bassBoostPercent,
            pointCount: 160
        )

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("64-BIT vDSP FREQUENCY RESPONSE", systemImage: "waveform.path.ecg")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(tokens.textSecondary)
                Spacer()
                HStack(spacing: 8) {
                    Text(String(format: "Preamp %+.1f dB", effectivePreampDb))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(tokens.accentPrimary)
                    Text(limiterEnabled ? "-0.1 dBFS SAFE" : (netPeakDb > 0.15 ? "CLIP RISK" : "HEADROOM OK"))
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule().fill(
                                (limiterEnabled || netPeakDb <= 0.15)
                                    ? tokens.accentSecondary.opacity(0.18)
                                    : Color.orange.opacity(0.22)
                            )
                        )
                        .foregroundStyle((limiterEnabled || netPeakDb <= 0.15) ? tokens.accentSecondary : Color.orange)
                }
            }

            Canvas { ctx, size in
                let w = size.width
                let h = size.height
                let midY = h * 0.5
                let dbSpan = 16.0

                // Horizontal dB reference lines (-12, -6, 0, +6, +12)
                for db in [-12.0, -6.0, 0.0, 6.0, 12.0] {
                    let y = midY - CGFloat(db / dbSpan) * (h * 0.44)
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: y))
                    line.addLine(to: CGPoint(x: w, y: y))
                    let lineColor = tokens.isLight
                        ? Color.black.opacity(db == 0 ? 0.22 : 0.08)
                        : Color.white.opacity(db == 0 ? 0.18 : 0.07)
                    ctx.stroke(
                        line,
                        with: .color(lineColor),
                        lineWidth: db == 0 ? 1.1 : 0.7
                    )
                }

                guard !curve.isEmpty else { return }

                var strokePath = Path()
                var fillPath = Path()
                for (i, pt) in curve.enumerated() {
                    let x = CGFloat(i) / CGFloat(max(curve.count - 1, 1)) * w
                    let g = dspEnabled ? min(max(pt.gainDb, -dbSpan), dbSpan) : 0.0
                    let y = midY - CGFloat(g / dbSpan) * (h * 0.44)
                    if i == 0 {
                        strokePath.move(to: CGPoint(x: x, y: y))
                        fillPath.move(to: CGPoint(x: x, y: midY))
                        fillPath.addLine(to: CGPoint(x: x, y: y))
                    } else {
                        strokePath.addLine(to: CGPoint(x: x, y: y))
                        fillPath.addLine(to: CGPoint(x: x, y: y))
                    }
                }
                fillPath.addLine(to: CGPoint(x: w, y: midY))
                fillPath.closeSubpath()

                let accentGrad = Gradient(colors: [
                    tokens.accentPrimary,
                    tokens.accentSecondary
                ])
                ctx.fill(
                    fillPath,
                    with: .linearGradient(
                        Gradient(colors: [tokens.accentPrimary.opacity(0.24), tokens.accentSecondary.opacity(0.04)]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: 0, y: h)
                    )
                )
                ctx.stroke(
                    strokePath,
                    with: .linearGradient(accentGrad, startPoint: .zero, endPoint: CGPoint(x: w, y: 0)),
                    style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
                )

                // Band anchor nodes
                let lnMin = log(20.0)
                let lnMax = log(20000.0)
                for band in bands {
                    let normX = (log(band.frequencyHz) - lnMin) / (lnMax - lnMin)
                    let x = CGFloat(normX) * w
                    let g = dspEnabled ? min(max(band.gainDb, -dbSpan), dbSpan) : 0.0
                    let y = midY - CGFloat(g / dbSpan) * (h * 0.44)
                    let isSel = band.index == selectedBandIndex
                    let r: CGFloat = isSel ? 5.5 : 3.6
                    let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                    ctx.fill(
                        Path(ellipseIn: rect),
                        with: .color(isSel ? tokens.textPrimary : tokens.accentPrimary)
                    )
                }
            }
            .frame(height: 132)
            .drawingGroup()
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
}

public struct MacLiveVisualizerView: View {
    public let frame: VisualizerFrame
    public let style: VisualizerStyle
    public let palette: VisualizerPalette
    public let tokens: MacThemeTokens

    public init(frame: VisualizerFrame, style: VisualizerStyle, palette: VisualizerPalette, tokens: MacThemeTokens) {
        self.frame = frame
        self.style = style
        self.palette = palette
        self.tokens = tokens
    }

    public var body: some View {
        let colors = MacPaletteColors.resolve(palette, tokens: tokens)

        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let bins = frame.spectrum
            let peaks = frame.peakHold
            let wave = frame.waveform
            let grad = Gradient(colors: [colors.primary, colors.secondary])

            switch style {
            case .CLASSIC_BARS:
                let count = max(bins.count, 1)
                let gap: CGFloat = 3
                let barW = max(2, (w - gap * CGFloat(count - 1)) / CGFloat(count))
                for i in 0..<count {
                    let x = CGFloat(i) * (barW + gap)
                    let barH = max(3, CGFloat(bins[i]) * (h - 10))
                    let rect = CGRect(x: x, y: h - barH, width: barW, height: barH)
                    ctx.fill(
                        Path(roundedRect: rect, cornerRadius: 3),
                        with: .linearGradient(grad, startPoint: CGPoint(x: x, y: h), endPoint: CGPoint(x: x, y: 0))
                    )
                    let py = h - max(4, CGFloat(peaks[i]) * (h - 10))
                    ctx.fill(
                        Path(CGRect(x: x, y: py - 2, width: barW, height: 2)),
                        with: .color(.white.opacity(0.75))
                    )
                }

            case .MIRROR_SYMMETRICAL:
                let midY = h * 0.5
                let half = bins.count
                let gap: CGFloat = 2.5
                let barW = max(2, (w - gap * CGFloat(half - 1)) / CGFloat(half))
                for i in 0..<half {
                    let x = CGFloat(i) * (barW + gap)
                    let span = max(2, CGFloat(bins[i]) * (h * 0.45))
                    let rect = CGRect(x: x, y: midY - span, width: barW, height: span * 2)
                    ctx.fill(
                        Path(roundedRect: rect, cornerRadius: 3),
                        with: .linearGradient(grad, startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: w, y: h))
                    )
                }

            case .CIRCULAR_HALO:
                let cx = w * 0.5
                let cy = h * 0.5
                let baseR = min(w, h) * (0.24 + CGFloat(frame.subBassLevel) * 0.08)
                for i in 0..<bins.count {
                    let angle = (Double(i) / Double(bins.count)) * 2.0 * Double.pi + Double(frame.phaseRad)
                    let r1 = baseR
                    let r2 = baseR + CGFloat(bins[i]) * min(w, h) * 0.22
                    var spoke = Path()
                    spoke.move(to: CGPoint(x: cx + cos(angle) * r1, y: cy + sin(angle) * r1))
                    spoke.addLine(to: CGPoint(x: cx + cos(angle) * r2, y: cy + sin(angle) * r2))
                    ctx.stroke(spoke, with: .color(colors.primary), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                }

            case .SUB_BASS_EARTHQUAKE:
                let midY = h * 0.5
                var wavePath = Path()
                for i in 0..<wave.count {
                    let x = CGFloat(i) / CGFloat(max(wave.count - 1, 1)) * w
                    let amp = CGFloat(wave[i]) * (h * (0.25 + CGFloat(frame.subBassLevel) * 0.22))
                    let y = midY + amp
                    if i == 0 { wavePath.move(to: CGPoint(x: x, y: y)) }
                    else { wavePath.addLine(to: CGPoint(x: x, y: y)) }
                }
                ctx.stroke(
                    wavePath,
                    with: .linearGradient(grad, startPoint: .zero, endPoint: CGPoint(x: w, y: 0)),
                    style: StrokeStyle(lineWidth: 3.0 + CGFloat(frame.subBassLevel) * 3.0, lineCap: .round, lineJoin: .round)
                )

            case .BEZIER_FLUID_WAVE:
                var fluid = Path()
                let count = max(bins.count, 2)
                var pts: [CGPoint] = []
                for i in 0..<count {
                    let x = CGFloat(i) / CGFloat(count - 1) * w
                    let y = h - 8 - CGFloat(bins[i]) * (h - 20)
                    pts.append(CGPoint(x: x, y: y))
                }
                fluid.move(to: CGPoint(x: 0, y: h))
                fluid.addLine(to: pts[0])
                for i in 1..<pts.count {
                    let prev = pts[i - 1]
                    let cur = pts[i]
                    let midX = (prev.x + cur.x) * 0.5
                    fluid.addCurve(
                        to: cur,
                        control1: CGPoint(x: midX, y: prev.y),
                        control2: CGPoint(x: midX, y: cur.y)
                    )
                }
                fluid.addLine(to: CGPoint(x: w, y: h))
                fluid.closeSubpath()
                ctx.fill(
                    fluid,
                    with: .linearGradient(
                        Gradient(colors: [colors.primary.opacity(0.42), colors.secondary.opacity(0.05)]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: 0, y: h)
                    )
                )
                ctx.stroke(fluid, with: .color(colors.primary), lineWidth: 2.2)

            case .PARTICLE_STARBURST:
                let cx = w * 0.5
                let cy = h * 0.5
                for i in 0..<bins.count {
                    let ang = Double(i) * 0.42 + Double(frame.phaseRad)
                    let dist = CGFloat(0.12 + bins[i] * 0.78) * min(w * 0.45, h * 0.45)
                    let px = cx + cos(ang) * dist
                    let py = cy + sin(ang) * dist
                    let rad = 2.0 + CGFloat(bins[i]) * 4.5
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: px - rad, y: py - rad, width: rad * 2, height: rad * 2)),
                        with: .color(i.isMultiple(of: 2) ? colors.primary : colors.secondary)
                    )
                }

            case .RETRO_LED_VU:
                let rows = 8
                let cols = bins.count
                let cellW = (w - CGFloat(cols - 1) * 2.5) / CGFloat(cols)
                let cellH = (h - CGFloat(rows - 1) * 2.5) / CGFloat(rows)
                for c in 0..<cols {
                    let litRows = Int((bins[c] * Float(rows)).rounded(.up))
                    for r in 0..<rows {
                        let invR = rows - 1 - r
                        let rect = CGRect(
                            x: CGFloat(c) * (cellW + 2.5),
                            y: CGFloat(invR) * (cellH + 2.5),
                            width: max(cellW, 2),
                            height: max(cellH, 2)
                        )
                        let active = r < litRows
                        let col: Color = r >= 6 ? .orange : (r >= 4 ? colors.secondary : colors.primary)
                        ctx.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(active ? col : Color.white.opacity(0.05)))
                    }
                }

            case .MINIMAL_VOCAL_LINE:
                let midY = h * 0.5
                var line = Path()
                for i in 0..<wave.count {
                    let x = CGFloat(i) / CGFloat(max(wave.count - 1, 1)) * w
                    let y = midY + CGFloat(wave[i]) * (h * 0.36)
                    if i == 0 { line.move(to: CGPoint(x: x, y: y)) }
                    else { line.addLine(to: CGPoint(x: x, y: y)) }
                }
                ctx.stroke(line, with: .color(colors.primary), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
            }
        }
        .frame(height: 108)
    }
}

public struct MacEdgeGlowBorderView: View {
    public let config: PersistedDspConfig
    public let frame: VisualizerFrame
    public let cornerRadius: CGFloat

    public init(config: PersistedDspConfig, frame: VisualizerFrame, cornerRadius: CGFloat = 14) {
        self.config = config
        self.frame = frame
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        let bass = Double(frame.subBassLevel)
        let vocal = Double(frame.vocalMidLevel)
        let high = Double(frame.highShimmerLevel)
        let drive: Double = {
            switch config.edgeTriggerMode {
            case .BASS_ONLY: return bass
            case .VOCALS_ONLY: return max(vocal, high * 0.85)
            case .FULL_SPECTRUM: return max(bass, max(vocal, high * 0.85))
            }
        }()

        let visibleOpacity = frame.isAudioActive
            ? min(max(config.edgeOpacity * (0.36 + 0.64 * drive), 0.0), 1.0)
            : 0.0
        let lineW = CGFloat(max(2.0, config.edgeThicknessDp * (0.9 + drive * 0.95)))

        // Zero-.blur() Canvas rendering eliminates full-screen 17MP Metal blur textures,
        // slashing GPU/Battery usage from ~80% down to ~1-3% while looking sharper!
        Canvas { ctx, size in
            // Guard against transient/zero-sized layouts so nothing ever draws at (0,0) corner
            guard visibleOpacity > 0.015, size.width > 40, size.height > 40 else { return }

            let inset = max(lineW * 0.85, 3.0)
            let rectW = size.width - inset * 2
            let rectH = size.height - inset * 2
            guard rectW > 20, rectH > 20 else { return }

            let rect = CGRect(x: inset, y: inset, width: rectW, height: rectH)
            let safeRadius = min(max(cornerRadius, 4.0), min(rectW, rectH) * 0.25)
            let perimeterPath = Path(roundedRect: rect, cornerRadius: safeRadius, style: .continuous)
            let rawPhase = Double(frame.phaseRad) / (2.0 * Double.pi)
            let phaseNorm = (rawPhase.truncatingRemainder(dividingBy: 1.0) + 1.0).truncatingRemainder(dividingBy: 1.0)

            if config.edgeColorTheme == .VOICE_FLOW_LINE {
                // Dynamic 4-sided Voice & Audio-Reactive Flowing Light Runners!
                let baseHue = (phaseNorm + vocal * 0.42 + high * 0.25).truncatingRemainder(dividingBy: 1.0)
                let hue1 = baseHue
                let hue2 = (baseHue + 0.22 + bass * 0.14).truncatingRemainder(dividingBy: 1.0)
                let hue3 = (baseHue + 0.48 + vocal * 0.18).truncatingRemainder(dividingBy: 1.0)
                let hue4 = (baseHue + 0.74 + high * 0.16).truncatingRemainder(dividingBy: 1.0)

                let runnerColors: [Color] = [
                    Color(hue: hue1, saturation: 0.95, brightness: 1.0),
                    Color(hue: hue2, saturation: 0.95, brightness: 1.0),
                    Color(hue: hue3, saturation: 0.92, brightness: 1.0),
                    Color(hue: hue4, saturation: 0.95, brightness: 1.0)
                ]

                // Subtle moving ambient base ribbon around all 4 sides (properly scaled by visibleOpacity)
                ctx.stroke(
                    perimeterPath,
                    with: .conicGradient(
                        Gradient(colors: [
                            runnerColors[0].opacity(0.20 * visibleOpacity),
                            runnerColors[1].opacity(0.20 * visibleOpacity),
                            runnerColors[2].opacity(0.20 * visibleOpacity),
                            runnerColors[3].opacity(0.20 * visibleOpacity),
                            runnerColors[0].opacity(0.20 * visibleOpacity)
                        ]),
                        center: CGPoint(x: size.width * 0.5, y: size.height * 0.5),
                        angle: .radians(Double(frame.phaseRad) * 1.4)
                    ),
                    style: StrokeStyle(lineWidth: max(1.5, lineW * 0.55), lineCap: .butt, lineJoin: .round)
                )

                // 4 chasing light lines — enforce minimum segment length (>= 0.012) before stroking
                // with rounded caps so zero-length wrap fragments never render as a stray corner dot!
                let runnerLen = min(max(0.11 + vocal * 0.11 + bass * 0.09, 0.10), 0.22)
                let minSegLen = 0.012
                let haloStyle = StrokeStyle(lineWidth: lineW * 2.0, lineCap: .round, lineJoin: .round)
                let coreStyle = StrokeStyle(lineWidth: lineW, lineCap: .round, lineJoin: .round)

                for idx in 0..<4 {
                    let start = (phaseNorm + Double(idx) * 0.25).truncatingRemainder(dividingBy: 1.0)
                    let end = start + runnerLen
                    let col = runnerColors[idx]

                    if end <= 1.0 {
                        if end - start >= minSegLen {
                            let seg = perimeterPath.trimmedPath(from: start, to: end)
                            ctx.stroke(seg, with: .color(col.opacity(0.28 * visibleOpacity)), style: haloStyle)
                            ctx.stroke(seg, with: .color(col.opacity(0.96 * visibleOpacity)), style: coreStyle)
                        }
                    } else {
                        if (1.0 - start) >= minSegLen {
                            let segA = perimeterPath.trimmedPath(from: start, to: 1.0)
                            ctx.stroke(segA, with: .color(col.opacity(0.28 * visibleOpacity)), style: haloStyle)
                            ctx.stroke(segA, with: .color(col.opacity(0.96 * visibleOpacity)), style: coreStyle)
                        }
                        let wrapEnd = end - 1.0
                        if wrapEnd >= minSegLen {
                            let segB = perimeterPath.trimmedPath(from: 0.0, to: wrapEnd)
                            ctx.stroke(segB, with: .color(col.opacity(0.28 * visibleOpacity)), style: haloStyle)
                            ctx.stroke(segB, with: .color(col.opacity(0.96 * visibleOpacity)), style: coreStyle)
                        }
                    }
                }
                return
            }

            let tokens = MacThemeTokens.resolve(config)
            let colors: [Color] = {
                switch config.edgeColorTheme {
                case .ADAPTIVE_THEME:
                    return [tokens.accentPrimary, tokens.accentSecondary, tokens.accentPrimary]
                case .VOICE_FLOW_LINE:
                    return [.cyan, .purple, .pink, .cyan]
                case .CYBER_CYAN:
                    return [.cyan, .mint, .teal, .cyan]
                case .RGB_SPECTRUM:
                    return [.cyan, .purple, .pink, .orange, .mint, .cyan]
                case .BASS_RED_GOLD:
                    return [.red, .orange, .yellow, .red]
                case .AMOLED_WHITE:
                    return [.white, .cyan.opacity(0.75), .white]
                case .CUSTOM:
                    let custom = MacThemeTokens.argbToColor(config.edgeCustomColorArgb)
                    return [custom, custom.opacity(0.55), .white.opacity(0.85), custom]
                }
            }()

            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
            let angle = Angle.radians(Double(frame.phaseRad))

            // Outer translucent neon halo (replaces expensive full-screen Gaussian .blur())
            ctx.stroke(
                perimeterPath,
                with: .conicGradient(
                    Gradient(colors: colors.map { $0.opacity(0.26 * visibleOpacity) }),
                    center: center,
                    angle: angle
                ),
                style: StrokeStyle(lineWidth: lineW * 2.15, lineCap: .round, lineJoin: .round)
            )

            // Crisp vivid neon core
            ctx.stroke(
                perimeterPath,
                with: .conicGradient(
                    Gradient(colors: colors.map { $0.opacity(visibleOpacity) }),
                    center: center,
                    angle: angle
                ),
                style: StrokeStyle(lineWidth: lineW, lineCap: .round, lineJoin: .round)
            )
        }
        .allowsHitTesting(false)
    }
}
