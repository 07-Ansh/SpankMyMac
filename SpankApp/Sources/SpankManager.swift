import Foundation
import AppKit

// MARK: - Models

enum SoundMode: String, CaseIterable, Identifiable {
    case pain   = "Pain"
    case spicy  = "Spicy"
    case halo   = "Halo"
    case custom = "Custom"
    var id: String { rawValue }

    var icon: String {
        switch self {
        case .pain:   return "bolt.fill"
        case .spicy:  return "flame.fill"
        case .halo:   return "shield.fill"
        case .custom: return "folder.fill"
        }
    }

    var flag: String? {
        switch self {
        case .pain:   return nil
        case .spicy:  return "--spicy"
        case .halo:   return "--halo"
        case .custom: return "--custom"  // needs path appended separately
        }
    }
}

struct SlapEvent: Identifiable {
    let id = UUID()
    let number: Int
    let amplitude: Double
    let severity: String
    let file: String
    let timestamp: Date
}

// MARK: - Manager

final class SpankManager: ObservableObject {
    // State
    @Published var isRunning = false
    @Published var isInstalled = false
    @Published var slapCount = 0
    @Published var lastAmplitude: Double = 0
    @Published var lastSeverity: String = ""
    @Published var events: [SlapEvent] = []
    @Published var statusMessage = "Ready"

    // Settings
    @Published var mode: SoundMode = .pain
    @Published var sensitivity: Double = 0.350
    @Published var cooldownMs: Double = 750
    @Published var speedRatio: Double = 1.0
    @Published var fastMode: Bool = false
    @Published var volumeScaling: Bool = false
    @Published var comboOnly: Bool = false
    @Published var customSoundPath: String = ""

    // Internal
    private var process: Process?
    private var logFileHandle: FileHandle?
    private var logSource: DispatchSourceFileSystemObject?
    private var readBuffer = ""

    private let installedBinaryPath = "/usr/local/bin/spank"
    private let sudoersPath         = "/etc/sudoers.d/spankmymac"
    private let logPath             = "/tmp/spank_gui.log"

    // Regex pattern: slap #42 [MODERATE amp=0.15000g] -> audio/pain/ow1.mp3
    private let slapPattern = try! NSRegularExpression(
        pattern: #"slap #(\d+) \[(\w+) amp=([\d.]+)g\] -> (.+)"#
    )

    var bundledBinaryPath: String {
        Bundle.main.resourceURL!.appendingPathComponent("spank").path
    }

    init() {
        checkInstallation()
    }

    // MARK: - Installation

    func checkInstallation() {
        // Check if the binary exists and passwordless sudo works
        guard FileManager.default.fileExists(atPath: installedBinaryPath) else {
            isInstalled = false
            statusMessage = "Not installed"
            return
        }
        // Test passwordless sudo
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        proc.arguments = ["-n", installedBinaryPath, "--version"]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            proc.waitUntilExit()
            isInstalled = (proc.terminationStatus == 0)
        } catch {
            isInstalled = false
        }
        statusMessage = isInstalled ? "Ready" : "Not installed"
    }

    /// One-time installation: copies spank binary and adds no-password sudoers rule.
    /// Asks for admin password exactly once.
    func install(completion: @escaping (Bool, String) -> Void) {
        let username = NSUserName()
        let bundled  = bundledBinaryPath
        let sudoersLine = "\(username) ALL=(ALL) NOPASSWD: \(installedBinaryPath)"

        // Write a temp install script to avoid all quoting issues with spaces in paths
        let tmpScript = "/tmp/spankmymac_install.sh"
        let scriptContent = """
#!/bin/bash
set -e
mkdir -p /usr/local/bin
cp "\(bundled)" "\(installedBinaryPath)"
chmod 755 "\(installedBinaryPath)"
mkdir -p /etc/sudoers.d
echo '\(sudoersLine)' > \(sudoersPath)
chmod 440 \(sudoersPath)
rm -f \(tmpScript)
"""

        do {
            try scriptContent.write(toFile: tmpScript, atomically: true, encoding: .utf8)
            // Make it executable
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tmpScript)
        } catch {
            statusMessage = "Error writing install script: \(error)"
            completion(false, error.localizedDescription)
            return
        }

        let appleScript = "do shell script \"\(tmpScript)\" with administrator privileges"

        statusMessage = "Installing…"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var error: NSDictionary?
            NSAppleScript(source: appleScript)?.executeAndReturnError(&error)
            DispatchQueue.main.async {
                if let err = error {
                    let msg = err[NSAppleScript.errorMessage] as? String ?? "Installation failed"
                    self?.statusMessage = "Error: \(msg)"
                    completion(false, msg)
                } else {
                    self?.isInstalled = true
                    self?.statusMessage = "Ready"
                    completion(true, "")
                }
            }
        }
    }

    func uninstall() {
        if isRunning { stop() }

        let tmpScript = "/tmp/spankmymac_uninstall.sh"
        let scriptContent = """
#!/bin/bash
set -e
rm -f "\(installedBinaryPath)"
rm -f \(sudoersPath)
rm -f \(tmpScript)
"""
        do {
            try scriptContent.write(toFile: tmpScript, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tmpScript)
        } catch { return }

        let appleScript = "do shell script \"\(tmpScript)\" with administrator privileges"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var error: NSDictionary?
            NSAppleScript(source: appleScript)?.executeAndReturnError(&error)
            DispatchQueue.main.async {
                self?.isInstalled = false
                self?.statusMessage = "Uninstalled"
            }
        }
    }

    // MARK: - Start / Stop  (no password prompt after installation)

    func start() {
        guard !isRunning, isInstalled else { return }

        // Build args
        var args: [String] = [installedBinaryPath]
        if mode == .custom && !customSoundPath.isEmpty {
            args += ["--custom", customSoundPath]
        } else if let flag = mode.flag, mode != .custom {
            args.append(flag)
        }
        if mode == .pain && comboOnly { args.append("--combo") }
        if fastMode { args.append("--fast") }
        if volumeScaling { args.append("--volume-scaling") }
        args += ["--min-amplitude", String(format: "%.4f", sensitivity)]
        args += ["--cooldown", String(Int(cooldownMs))]
        args += ["--speed", String(format: "%.2f", speedRatio)]

        // Clear log
        FileManager.default.createFile(atPath: logPath, contents: nil)
        readBuffer = ""
        statusMessage = "Starting…"

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        proc.arguments = args

        // Redirect stdout+stderr to log file
        if let fh = FileHandle(forWritingAtPath: logPath) {
            proc.standardOutput = fh
            proc.standardError  = fh
        }

        proc.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                self?.isRunning = false
                self?.statusMessage = "Stopped"
                self?.stopLogMonitoring()
            }
        }

        do {
            try proc.run()
            process = proc
            isRunning = true
            slapCount = 0
            events = []
            statusMessage = "Running"
            startLogMonitoring()
        } catch {
            statusMessage = "Error: \(error.localizedDescription)"
        }
    }

    func stop() {
        process?.terminate()
        process = nil
        isRunning = false
        statusMessage = "Stopped"
        stopLogMonitoring()
    }

    func restart() {
        stop()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.start() }
    }

    // MARK: - Log monitoring

    private func startLogMonitoring() {
        stopLogMonitoring()

        if !FileManager.default.fileExists(atPath: logPath) {
            FileManager.default.createFile(atPath: logPath, contents: nil)
        }

        guard let fh = FileHandle(forReadingAtPath: logPath) else { return }
        logFileHandle = fh
        fh.seekToEndOfFile()

        let fd = fh.fileDescriptor
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend],
            queue: .main
        )
        source.setEventHandler { [weak self] in self?.readNewLogData() }
        source.setCancelHandler { [weak self] in
            self?.logFileHandle?.closeFile()
            self?.logFileHandle = nil
        }
        source.resume()
        logSource = source

        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self = self, self.isRunning else { timer.invalidate(); return }
            self.readNewLogData()
        }
    }

    private func stopLogMonitoring() {
        logSource?.cancel()
        logSource = nil
    }

    private func readNewLogData() {
        guard let fh = logFileHandle else { return }
        let data = fh.availableData
        guard !data.isEmpty, let str = String(data: data, encoding: .utf8) else { return }

        readBuffer += str
        while let newlineIdx = readBuffer.firstIndex(of: "\n") {
            let line = String(readBuffer[readBuffer.startIndex..<newlineIdx])
            readBuffer = String(readBuffer[readBuffer.index(after: newlineIdx)...])
            parseLine(line)
        }
    }

    private func parseLine(_ line: String) {
        let range = NSRange(line.startIndex..., in: line)
        guard let match = slapPattern.firstMatch(in: line, range: range) else { return }

        func str(_ i: Int) -> String {
            String(line[Range(match.range(at: i), in: line)!])
        }

        let num       = Int(str(1)) ?? 0
        let severity  = str(2)
        let amplitude = Double(str(3)) ?? 0
        let file      = str(4)

        let event = SlapEvent(number: num, amplitude: amplitude,
                              severity: severity, file: file, timestamp: Date())
        events.insert(event, at: 0)
        if events.count > 50 { events.removeLast() }

        slapCount = num
        lastAmplitude = amplitude
        lastSeverity = severity
    }
}
