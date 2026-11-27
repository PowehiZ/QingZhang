import Foundation
import SwiftUI
import UniformTypeIdentifiers
import LocalAuthentication

/// 供 fileExporter 使用的纯文本文件（CSV / JSON 备份都走它）。
struct TextFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText, .json, .plainText] }

    var text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        text = String(decoding: data, as: UTF8.self)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

enum BiometricGate {
    /// 只探测一次，避免每次 body 求值都创建 LAContext（模拟器上很慢）。
    static let isAvailable: Bool = {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }()

    static func authenticate(reason: String = "解锁你的账本") async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return false
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)
        } catch {
            return false
        }
    }
}

enum AppInfo {
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    static var commitStamp: String {
        Bundle.main.object(forInfoDictionaryKey: "GitCommitInfo") as? String ?? "local"
    }

    static var fingerprint: String {
        "\(version) · build \(build) · \(commitStamp)"
    }
}
