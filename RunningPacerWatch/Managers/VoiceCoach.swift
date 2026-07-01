import Foundation
import AVFoundation

/// 목표 페이스 대비 현재 페이스를 한국어 음성으로 안내한다.
final class VoiceCoach {

    private let synthesizer = AVSpeechSynthesizer()

    /// 운동 시작 시 오디오 세션을 음성 안내용으로 구성한다.
    /// (다른 앱의 음악은 잠깐 볼륨을 낮췄다가 안내 후 복귀 — duckOthers)
    func activateAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            print("[VoiceCoach] 오디오 세션 설정 실패: \(error)")
        }
    }

    func deactivateAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        } catch {
            print("[VoiceCoach] 오디오 세션 해제 실패: \(error)")
        }
    }

    func speak(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "ko-KR")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
    }

    /// 페이스 안내 문장을 조립한다.
    /// - Parameters:
    ///   - distanceMeters: 현재까지 누적 거리
    ///   - currentPace: 방금 구간의 페이스(초/km)
    ///   - targetPace: 목표 페이스(초/km)
    func paceSentence(distanceMeters: Double, currentPace: Double, targetPace: Double) -> String {
        var parts: [String] = []
        parts.append(PaceFormatter.spokenDistance(meters: distanceMeters) + " 지점")

        let diff = currentPace - targetPace   // 목표보다 느리면 diff > 0
        let absSec = Int(abs(diff).rounded())

        if !currentPace.isFinite || currentPace <= 0 {
            parts.append("페이스 측정 중, 목표 페이스 " + PaceFormatter.spokenKorean(secondsPerKm: targetPace))
        } else {
            parts.append("현재 페이스 " + PaceFormatter.spokenKorean(secondsPerKm: currentPace))
            if absSec < 5 {
                parts.append("목표 페이스에 잘 맞추고 있습니다")
            } else if diff > 0 {
                parts.append("목표보다 \(absSec)초 느립니다. 속도를 조금 올리세요")
            } else {
                parts.append("목표보다 \(absSec)초 빠릅니다. 페이스를 유지하세요")
            }
        }
        return parts.joined(separator: ", ")
    }

    /// 심박 존 안내 문장을 조립한다.
    /// - Parameters:
    ///   - hr: 현재 심박수(bpm)
    ///   - currentZone: 현재 존(0~5)
    ///   - targetZone: 목표 존(1~5)
    func heartRateSentence(hr: Double, currentZone: Int, targetZone: Int) -> String {
        guard hr > 0 else { return "심박수 측정 중" }
        var parts = ["심박수 \(Int(hr.rounded()))"]
        if currentZone == targetZone {
            parts.append("목표 존 \(targetZone)에 있습니다")
        } else if currentZone < targetZone {
            parts.append("현재 존 \(currentZone), 목표보다 낮습니다. 강도를 높이세요")
        } else {
            parts.append("현재 존 \(currentZone), 목표보다 높습니다. 강도를 낮추세요")
        }
        return parts.joined(separator: ", ")
    }
}
