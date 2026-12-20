import AVFoundation
import Foundation
import Speech

final class AskDictation: NSObject, AVAudioRecorderDelegate, @unchecked Sendable {
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "fr-FR"))
    private var recorder: AVAudioRecorder?
    private var fileURL: URL?
    private(set) var listening = false

    func start() async throws {
        await MainActor.run { cancel() }
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        guard speech == .authorized else { throw AskDictationError.speechDenied }
        let mic = await AVAudioApplication.requestRecordPermission()
        guard mic else { throw AskDictationError.microphoneDenied }
        guard recognizer?.isAvailable == true else { throw AskDictationError.unavailable }
        #if targetEnvironment(simulator)
        // Core Audio on this simulator aborts or freezes the process when recording starts.
        throw AskDictationError.unavailable
        #else
        try await MainActor.run { try beginRecording() }
        #endif
    }

    func finish() async throws -> String {
        let url = await MainActor.run { () -> URL? in
            recorder?.stop()
            recorder = nil
            listening = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            return fileURL
        }
        guard let url, let recognizer else { throw AskDictationError.unavailable }
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = false
        let text = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
            let gate = DictationResumeGate()
            recognizer.recognitionTask(with: request) { result, error in
                if let error {
                    gate.resume(continuation, .failure(error))
                    return
                }
                guard let result, result.isFinal else { return }
                gate.resume(continuation, .success(result.bestTranscription.formattedString))
            }
        }
        await MainActor.run {
            try? FileManager.default.removeItem(at: url)
            fileURL = nil
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AskDictationError.unavailable }
        return trimmed
    }

    func cancel() {
        recorder?.stop()
        recorder = nil
        listening = false
        if let fileURL {
            try? FileManager.default.removeItem(at: fileURL)
        }
        fileURL = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    @MainActor
    private func beginRecording() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.duckOthers, .defaultToSpeaker])
        try session.setActive(true, options: .notifyOthersOnDeactivation)
        guard session.isInputAvailable else {
            cancel()
            throw AskDictationError.unavailable
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("relay-dictation.wav")
        try? FileManager.default.removeItem(at: url)
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
        ]
        let recorder = try AVAudioRecorder(url: url, settings: settings)
        recorder.delegate = self
        guard recorder.record() else {
            cancel()
            throw AskDictationError.unavailable
        }
        self.recorder = recorder
        fileURL = url
        listening = true
    }
}

private final class DictationResumeGate: @unchecked Sendable {
    private let lock = NSLock()
    private var resumed = false

    func resume(_ continuation: CheckedContinuation<String, Error>, _ result: Result<String, Error>) {
        lock.lock()
        defer { lock.unlock() }
        guard !resumed else { return }
        resumed = true
        continuation.resume(with: result)
    }
}

enum AskDictationError: LocalizedError {
    case speechDenied, microphoneDenied, unavailable

    var errorDescription: String? {
        switch self {
        case .speechDenied: "La reconnaissance vocale est refusée."
        case .microphoneDenied: "Le micro est refusé."
        case .unavailable: "La dictée n’est pas disponible."
        }
    }
}
