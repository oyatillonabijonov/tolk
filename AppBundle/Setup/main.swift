import AppKit
import Carbon
import Combine
import CoreText
import SwiftUI

private let canvas = Color(red: 12.0 / 255, green: 12.0 / 255, blue: 16.0 / 255)
private let surface = Color(red: 19.0 / 255, green: 19.0 / 255, blue: 24.0 / 255)
private let outlineColor = Color(red: 44.0 / 255, green: 44.0 / 255, blue: 55.0 / 255)
private let mist = Color(red: 165.0 / 255, green: 162.0 / 255, blue: 181.0 / 255)
private let accent = Color(red: 199.0 / 255, green: 186.0 / 255, blue: 250.0 / 255)
private let accentInk = Color(red: 35.0 / 255, green: 24.0 / 255, blue: 60.0 / 255)
private let accentSurface = Color(red: 39.0 / 255, green: 34.0 / 255, blue: 57.0 / 255)
private let latruSource = "org.latru.inputmethod.LatRu"

private func googleSans(_ size: CGFloat) -> Font {
    .custom("GoogleSans-Regular", size: size)
}

private struct SetupButton: ButtonStyle {
    var primary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(googleSans(14))
            .padding(.horizontal, 14).frame(minHeight: 42)
            .foregroundStyle(primary ? accentInk : .white)
            .background(primary ? accent : surface, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(primary ? .clear : outlineColor))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

@main
struct TolkSetup: App {
    init() {
        if let font = Bundle.main.url(forResource: "GoogleSans-Regular", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil)
        }
    }

    var body: some Scene {
        WindowGroup("Tolk Setup") {
            SetupView()
                .frame(width: 540)
                .fixedSize(horizontal: false, vertical: true)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}

private struct SetupView: View {
    private enum Stage: Equatable { case start, installing, installed, active, failed }

    @State private var stage = Stage.start
    @State private var sample = ""
    @State private var shortcutStatus: ShortcutStatus?
    @State private var feedback: String?
    @State private var hasFocusedSample = false
    @FocusState private var sampleFocused: Bool
    private let keyboardSettings = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!
    private let statusTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private let inputMonitoring = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!

    var body: some View {
        VStack(alignment: .leading, spacing: 21) {
            HStack(spacing: 9) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().frame(width: 33, height: 33).accessibilityHidden(true)
                Text("Tolk").font(googleSans(24)).tracking(0.1)
                Spacer()
                Text("macOS").font(googleSans(13)).foregroundStyle(mist)
            }

            steps

            VStack(alignment: .leading, spacing: 7) {
                heading.font(googleSans(34)).tracking(-0.15).accessibilityAddTraits(.isHeader)
                Text(message).tracking(0.15).foregroundStyle(mist)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if stage == .start || stage == .installing {
                preview
            } else if stage == .active {
                sampleField
                shortcutControls
            }
            if let feedback {
                Text(feedback).foregroundStyle(mist).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.updatesFrequently)
            }

            HStack(spacing: 10) {
                if stage == .installing {
                    ProgressView().controlSize(.small)
                }
                Button(action: next) {
                    Label(actionTitle, systemImage: actionIcon)
                }
                .buttonStyle(SetupButton(primary: true))
                .keyboardShortcut(.defaultAction)
                .disabled(stage == .installing)
                .opacity(stage == .installing ? 0.55 : 1)

                if stage == .installed {
                    Button("Keyboard sozlamalari") { NSWorkspace.shared.open(keyboardSettings) }
                        .buttonStyle(SetupButton())
                }
            }
        }
        .font(googleSans(15))
        .padding(28)
        .background(canvas)
        .preferredColorScheme(.dark)
        .tint(accent)
        .onReceive(statusTimer) { _ in
            if stage == .active { shortcutStatus = ShortcutStatus.current() }
        }
    }

    private var currentStep: Int {
        switch stage {
        case .start, .installing, .failed: 0
        case .installed: 1
        case .active: 2
        }
    }

    private var steps: some View {
        HStack(spacing: 0) {
            ForEach(Array(["O‘rnatish", "Yoqish", "Sinash"].enumerated()), id: \.offset) { index, title in
                HStack(spacing: 6) {
                    Image(systemName: index < currentStep ? "checkmark" : "\(index + 1).circle")
                        .accessibilityHidden(true)
                    Text(title).tracking(0.15)
                }
                .frame(maxWidth: .infinity, minHeight: 35)
                .background(index == currentStep ? accentSurface : .clear, in: RoundedRectangle(cornerRadius: 7))
                .foregroundStyle(index <= currentStep ? accent : mist)
                .accessibilityAddTraits(index == currentStep ? .isSelected : [])
            }
        }
        .font(googleSans(13))
        .padding(4)
        .background(surface, in: RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(outlineColor))
    }

    private var preview: some View {
        HStack(spacing: 10) {
            previewCell("Lotincha", phrase: "Do vstrechi", color: surface)
            previewCell("Kirillcha", phrase: "До встречи", color: accentSurface)
        }
        .overlay {
            Image(systemName: "arrow.right")
                .font(.system(size: 11, weight: .regular))
                .foregroundStyle(accent)
                .frame(width: 27, height: 27)
                .background(canvas, in: Circle())
                .overlay(Circle().strokeBorder(outlineColor))
                .accessibilityHidden(true)
        }
    }

    private func previewCell(_ label: String, phrase: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(googleSans(13)).tracking(0.2).foregroundStyle(mist)
            Text(phrase).font(googleSans(22)).tracking(0.15)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 11)
        .padding(.horizontal, 14)
        .background(color, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(outlineColor))
    }

    private var sampleField: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("utro yozing va probel bosing", text: $sample)
                .font(googleSans(20))
                .textFieldStyle(.plain)
                .padding(13)
                .background(surface, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(sampleFocused ? accent : outlineColor))
                .accessibilityLabel("Tolk sinov maydoni")
                .focused($sampleFocused)
                .onAppear { sampleFocused = true }
                .onChange(of: sampleFocused) { focused in
                    guard focused, !hasFocusedSample else { return }
                    DispatchQueue.main.async {
                        guard let context = NSTextInputContext.current else { return }
                        context.selectedKeyboardInputSource = latruSource
                        hasFocusedSample = true
                    }
                }
            if sample.contains("утро") {
                Label("Ishladi. Endi boshqa ilovalarda ham yozishingiz mumkin.", systemImage: "checkmark.circle")
                    .foregroundStyle(accent)
            } else if sample.lowercased().contains("utro ") {
                Text("Matn lotincha chiqdi. Mac klaviatura menyusidan Tolk’ni tanlab, qayta yozib ko‘ring.")
                    .foregroundStyle(mist)
            }
        }
    }

    private var shortcutControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("O‘ng Shift × 2", systemImage: "shift").foregroundStyle(accent)
            switch shortcutStatus {
            case .ready:
                Text("Tilni almashtirish uchun o‘ng Shift’ni ketma-ket ikki marta bosing.")
                    .foregroundStyle(mist)
            case .waitingForPermission:
                Text("Tez tugma uchun Input Monitoring’da Tolk’ga ruxsat bering.")
                    .foregroundStyle(mist)
                HStack {
                    Button("Ruxsat so‘rash", action: requestShortcutAccess)
                        .buttonStyle(SetupButton())
                    Button("Input Monitoring") { NSWorkspace.shared.open(inputMonitoring) }
                        .buttonStyle(SetupButton())
                }
            case .unavailable:
                Text("Tez tugma ishga tushmadi. Input Monitoring’da Tolk ruxsatini tekshiring.")
                    .foregroundStyle(mist)
                Button("Input Monitoring") { NSWorkspace.shared.open(inputMonitoring) }
                    .buttonStyle(SetupButton())
            case nil:
                Text("Tez tugma holati tekshirilmoqda…").foregroundStyle(mist)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(surface, in: RoundedRectangle(cornerRadius: 10))
    }

    private func requestShortcutAccess() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = ["kill", "SIGUSR1", "gui/\(getuid())/\(ShortcutStatus.agentLabel)"]
        do {
            try process.run()
        } catch {
            NSWorkspace.shared.open(inputMonitoring)
        }
    }

    private var heading: Text {
        switch stage {
        case .start, .installing: Text("Ruscha yozing.\n\(Text("Lotin tugmalarida.").foregroundColor(mist))")
        case .installed: Text("Klaviaturani yoqing")
        case .active: Text("Tolk yozishga tayyor")
        case .failed: Text("O‘rnatishda xato yuz berdi")
        }
    }

    private var message: String {
        switch stage {
        case .start, .installing: "Tolk’ni Mac klaviaturalari ro‘yxatiga qo‘shing."
        case .installed: "Tolk o‘rnatildi. Uni hozir yoqing yoki Keyboard sozlamalarida Input Sources → Edit → + → Russian → Tolk orqali qo‘shing."
        case .active: "Quyidagi maydonda yozib ko‘ring. Tilni Mac klaviatura menyusidan almashtirasiz."
        case .failed: "Faylni qayta ochib sinang. Muammo takrorlansa, o‘rnatuvchi bergan xato matnini saqlang."
        }
    }

    private var actionTitle: String {
        switch stage {
        case .start: "Tolk’ni o‘rnatish"
        case .installing: "O‘rnatilyapti…"
        case .installed: "Tolk’ni yoqish"
        case .active: "Yopish"
        case .failed: "Qayta urinish"
        }
    }

    private var actionIcon: String {
        switch stage {
        case .start, .installing: "arrow.down"
        case .installed: "keyboard"
        case .active: "checkmark"
        case .failed: "arrow.clockwise"
        }
    }

    private func next() {
        feedback = nil
        switch stage {
        case .start, .failed: install()
        case .installing: break
        case .installed: enable()
        case .active: NSApplication.shared.terminate(nil)
        }
    }

    private func install() {
        stage = .installing
        guard let script = Bundle.main.url(forResource: "install", withExtension: "sh", subdirectory: "scripts") else {
            stage = .failed
            feedback = "O‘rnatish fayli topilmadi. Arxivni qayta yuklab oling."
            return
        }
        Task {
            let failure = await Task.detached(priority: .userInitiated) { () -> String? in
                let process = Process()
                let output = Pipe()
                process.executableURL = URL(fileURLWithPath: "/bin/bash")
                process.arguments = [script.path, "--prebuilt"]
                process.standardOutput = output
                process.standardError = output
                do {
                    try process.run()
                    let data = output.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    guard process.terminationStatus == 0 else {
                        return String(decoding: data, as: UTF8.self).split(separator: "\n").last.map(String.init)
                            ?? "O‘rnatish kodi: \(process.terminationStatus)"
                    }
                    return nil
                } catch {
                    return error.localizedDescription
                }
            }.value
            stage = failure == nil ? .installed : .failed
            feedback = failure
        }
    }

    private func enable() {
        let filter = [kTISPropertyInputSourceID as String: latruSource] as CFDictionary
        let sources = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource]
        if let source = sources?.first,
           TISEnableInputSource(source) == noErr,
           TISSelectInputSource(source) == noErr {
            shortcutStatus = ShortcutStatus.current()
            stage = .active
        } else {
            feedback = "Keyboard sozlamalarida Tolk’ni qo‘shing. Ro‘yxatda ko‘rinmasa, akkauntingizdan chiqib, qayta kiring."
        }
    }
}
