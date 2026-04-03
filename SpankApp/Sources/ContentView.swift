import SwiftUI

// MARK: - Design Tokens

struct Theme {
    static let accentGradient = LinearGradient(
        colors: [Color(hue: 0.80, saturation: 0.7, brightness: 0.9),
                 Color(hue: 0.92, saturation: 0.7, brightness: 0.9)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    static let cardBg = Color(nsColor: .controlBackgroundColor).opacity(0.5)
    static let cardStroke = Color.white.opacity(0.08)
    static let radius: CGFloat = 12
}

// MARK: - Content View

struct ContentView: View {
    @ObservedObject var manager: SpankManager
    @State private var showEvents = true

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 14) {
                headerSection
                if !manager.isInstalled {
                    installSection
                } else {
                    statusSection
                    modeSection
                    settingsSection
                    controlSection
                    if showEvents && !manager.events.isEmpty {
                        eventsSection
                    }
                }
                quitSection
            }
            .padding(20)
        }
        .frame(width: 450, height: 600)
    }

    // MARK: Install

    private var installSection: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 44))
                .foregroundStyle(Theme.accentGradient)
                .padding(.top, 10)

            Text("One-time Setup")
                .font(.system(size: 18, weight: .bold, design: .rounded))

            Text("Spank My Mac needs to install a small helper so it can access the accelerometer.\n\nYou'll enter your password **once** — never again after that.")
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            actionButton("Install Helper", icon: "lock.open.fill", color: Color(hue: 0.83, saturation: 0.7, brightness: 0.9)) {
                manager.install { success, error in
                    if !success { print("Install error: \(error)") }
                }
            }

            Text("Installs to /usr/local/bin/spank")
                .font(.system(size: 10))
                .foregroundColor(.secondary.opacity(0.6))
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: Theme.radius)
            .fill(Theme.cardBg)
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.cardStroke)))
    }

    // MARK: Header

    private var headerSection: some View {
        HStack(spacing: 10) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Theme.accentGradient)
            Text("SPANK MY MAC")
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundStyle(Theme.accentGradient)
            Spacer()
            Text("macOS")
                .font(.caption2)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Color.secondary.opacity(0.15)))
                .foregroundColor(.secondary)
        }
    }

    // MARK: Status

    private var statusSection: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(manager.isRunning ? Color.green : Color.gray)
                .frame(width: 8, height: 8)
                .shadow(color: manager.isRunning ? .green.opacity(0.6) : .clear, radius: 4)
            Text(manager.statusMessage)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundColor(.primary)
            Spacer()
            if manager.isRunning {
                Label("\(manager.slapCount)", systemImage: "hand.tap.fill")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.accentGradient)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.radius)
            .fill(Theme.cardBg)
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.cardStroke)))
    }

    // MARK: Mode Selector

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("MODE")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(.secondary)
            HStack(spacing: 6) {
                ForEach(SoundMode.allCases) { mode in
                    modeButton(mode)
                }
            }

            // Show sub-options when Pain is selected
            if manager.mode == .pain {
                HStack(spacing: 8) {
                    Image(systemName: "shuffle")
                        .foregroundColor(.secondary)
                        .font(.system(size: 12))
                    Text("Ouch & What are you doing?")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Toggle("", isOn: $manager.comboOnly)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondary.opacity(0.08)))
                .disabled(manager.isRunning)
            }

            // Show folder picker when Custom is selected
            if manager.mode == .custom {
                HStack(spacing: 8) {
                    Image(systemName: "folder.fill")
                        .foregroundColor(.secondary)
                        .font(.system(size: 12))
                    if manager.customSoundPath.isEmpty {
                        Text("No folder selected")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary.opacity(0.6))
                    } else {
                        Text((manager.customSoundPath as NSString).lastPathComponent)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Button("Browse") {
                        let panel = NSOpenPanel()
                        panel.canChooseFiles = false
                        panel.canChooseDirectories = true
                        panel.allowsMultipleSelection = false
                        panel.message = "Choose a folder of MP3 files"
                        panel.prompt = "Select"
                        if panel.runModal() == .OK, let url = panel.url {
                            manager.customSoundPath = url.path
                        }
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.accentGradient)
                    .disabled(manager.isRunning)
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondary.opacity(0.08)))
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.radius)
            .fill(Theme.cardBg)
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.cardStroke)))
    }

    private func modeButton(_ mode: SoundMode) -> some View {
        let selected = manager.mode == mode
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) { manager.mode = mode }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: mode.icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(mode.rawValue)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(selected ? AnyShapeStyle(Theme.accentGradient) : AnyShapeStyle(Color.clear))
            )
            .foregroundColor(selected ? .white : .secondary)
        }
        .buttonStyle(.plain)
        .disabled(manager.isRunning)
    }

    // MARK: Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SETTINGS")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(.secondary)

            settingSlider(
                label: "Sensitivity",
                value: $manager.sensitivity,
                range: 0.01...0.50,
                format: "%.3f",
                icon: "waveform.path"
            )
            settingSlider(
                label: "Cooldown",
                value: $manager.cooldownMs,
                range: 100...2000,
                format: "%.0f ms",
                icon: "clock.fill"
            )
            settingSlider(
                label: "Speed",
                value: $manager.speedRatio,
                range: 0.3...2.0,
                format: "%.1fx",
                icon: "gauge.open.with.lines.needle.33percent"
            )

            Divider().opacity(0.3)

            Toggle(isOn: $manager.fastMode) {
                Label("Fast Mode", systemImage: "hare.fill")
                    .font(.system(size: 12, weight: .medium))
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .disabled(manager.isRunning)

            Toggle(isOn: $manager.volumeScaling) {
                Label("Volume Scaling", systemImage: "speaker.wave.3.fill")
                    .font(.system(size: 12, weight: .medium))
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .disabled(manager.isRunning)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.radius)
            .fill(Theme.cardBg)
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.cardStroke)))
    }

    private func settingSlider(label: String, value: Binding<Double>,
                               range: ClosedRange<Double>, format: String,
                               icon: String) -> some View {
        VStack(spacing: 2) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(.secondary)
            }
            Slider(value: value, in: range)
                .controlSize(.small)
                .disabled(manager.isRunning)
        }
    }

    // MARK: Controls

    private var controlSection: some View {
        HStack(spacing: 10) {
            if manager.isRunning {
                actionButton("Stop", icon: "stop.fill", color: .red) {
                    manager.stop()
                }
                actionButton("Restart", icon: "arrow.triangle.2.circlepath",
                             color: .orange) {
                    manager.restart()
                }
            } else {
                actionButton("Start", icon: "play.fill", color: .green) {
                    manager.start()
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.radius)
            .fill(Theme.cardBg)
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.cardStroke)))
    }

    private func actionButton(_ title: String, icon: String,
                              color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold))
                Text(title).font(.system(size: 13, weight: .semibold, design: .rounded))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(color.opacity(0.15))
                    .overlay(RoundedRectangle(cornerRadius: 8)
                        .stroke(color.opacity(0.3), lineWidth: 1))
            )
            .foregroundColor(color)
        }
        .buttonStyle(.plain)
    }

    // MARK: Events log

    private var eventsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("RECENT EVENTS")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(manager.events.count)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Capsule().fill(Color.secondary.opacity(0.12)))
            }
            ForEach(manager.events.prefix(8)) { event in
                eventRow(event)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.radius)
            .fill(Theme.cardBg)
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.cardStroke)))
    }

    private func eventRow(_ event: SlapEvent) -> some View {
        HStack(spacing: 8) {
            Text("#\(event.number)")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(.primary)
            severityBadge(event.severity)
            Text(String(format: "%.3fg", event.amplitude))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(.secondary)
            Spacer()
            Text(timeAgo(event.timestamp))
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.secondary.opacity(0.7))
        }
        .padding(.vertical, 3)
    }

    private func severityBadge(_ severity: String) -> some View {
        let color: Color = {
            switch severity.uppercased() {
            case "LIGHT":    return .blue
            case "MODERATE": return .orange
            case "HARD":     return .red
            case "EXTREME":  return Color(hue: 0.95, saturation: 0.8, brightness: 0.8)
            default:         return .gray
            }
        }()
        return Text(severity)
            .font(.system(size: 9, weight: .bold, design: .rounded))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.18)))
            .foregroundColor(color)
    }

    private func timeAgo(_ date: Date) -> String {
        let s = Int(Date().timeIntervalSince(date))
        if s < 2 { return "now" }
        if s < 60 { return "\(s)s ago" }
        return "\(s / 60)m ago"
    }

    // MARK: Quit

    private var quitSection: some View {
        VStack(spacing: 6) {
            if manager.isInstalled {
                Button {
                    manager.uninstall()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "trash").font(.system(size: 10))
                        Text("Uninstall Helper")
                    }
                    .font(.system(size: 11, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .foregroundColor(.red.opacity(0.7))
                }
                .buttonStyle(.plain)
                .disabled(manager.isRunning)
            }

            Button {
                if manager.isRunning { manager.stop() }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { NSApp.terminate(nil) }
            } label: {
                Text("Quit Spank My Mac")
                    .font(.system(size: 12, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
        }
    }
}
