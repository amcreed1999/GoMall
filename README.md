# GoMall — Conversation Coach

**GoMall** is a free, open-source, offline personal prototype: a native iPhone + Apple Watch app that helps you notice and correct excessive speaking pace and long monologues. Processing is strictly on-device — no backend, no account, no cloud inference, and no monetisation.

This project is released under the [MIT License](LICENSE).

The Xcode targets are `ConversationCoach` (iOS 26+), `ConversationCoachWatchApp` (watchOS companion), `ConversationCoachCore` (pure Swift), and `ConversationCoachTests` (Swift Testing).

## Requirements

- macOS with **Xcode 26** or later
- [Tuist 4](https://docs.tuist.dev/en/docs/install)
- iPhone running iOS 26+ (physical device recommended for microphone, SpeechAnalyzer, and WatchConnectivity)
- Apple Watch running watchOS 26+ for discreet haptic coaching

This repository does **not** check in generated `.xcodeproj` / `.xcworkspace` files. Generate them locally with Tuist.

## Generate the Xcode project

On macOS:

```bash
tuist install
tuist generate
```

Then open `ConversationCoach.xcworkspace` (or the generated project) in Xcode 26, select the `ConversationCoach` scheme, and run on a simulator or device.

`tuist install` is safe to run even when this project has no third-party Swift packages; Tuist uses it to prepare the generation environment.

## Run core tests without Xcode

The metrics, coaching, and export logic lives in the pure-Swift `ConversationCoachCore` module. On a machine with a Swift 6 toolchain:

```bash
swift test
```

That command uses the root `Package.swift` and does not require Tuist or Xcode. Full app, Watch, SpeechAnalyzer, SwiftData, and WatchConnectivity verification still needs `tuist generate` and Xcode 26 on macOS.

## What the app does

1. Optionally enroll your voice in Settings. GoMall stores only an on-device embedding and discards the enrollment recording.
2. Start a local session from Home.
3. The iPhone captures microphone audio with `AVAudioEngine` and transcribes it with `SpeechAnalyzer` / `SpeechTranscriber` / `SpeechDetector`. Enrolled sessions match each transcript slice to that embedding and label **You** or **Other speaker**.
4. `MetricsEngine` computes a 15-second rolling speaking pace (silence excluded), speaking-turn duration, average/peak WPM, and longest turn. After a speaker is identified, those figures and Watch haptics follow your speech only.
5. `CoachingEngine` raises a pace event after 5 seconds above the WPM threshold (default 170) and a duration event after 60 seconds of continuous speech, with a 30-second cooldown.
6. Coaching events are delivered to the Watch as haptics when it is reachable; otherwise the iPhone plays a fallback haptic. Stale events expire and are not delivered late.
7. After the session, review the report, copy the transcript, export plain text or Markdown, or copy the transcript with the AI coaching prompt.

Unattributed speech is labeled **conversation-wide**. Metrics describe the conversation as a whole unless a speaker has been identified.

## Default coaching rules

| Setting | Default |
| --- | --- |
| Max words per minute | 170 |
| Max speaking duration | 60 seconds |
| Feedback cooldown | 30 seconds |
| Pace window | 15 seconds |
| Pace violation hold | 5 seconds |
| Silence turn reset | 2 seconds |

Raw audio retention is **off** by default. Transcripts stay on device according to the retention setting.

## Project layout

```
ConversationCoach/App/          iOS app entry and composition
Features/{Home,LiveSession,SessionReport,History,Settings}/
Core/{Audio,Speech,Speaker,Metrics,Coaching,Persistence,WatchConnectivity,Export,Session}/
Models/                         Domain models shared by the core module
WatchApp/                       watchOS companion
Tests/                          Swift Testing unit tests
```

Tuist manifests: `Tuist.swift`, `Project.swift`. `Package.swift` exists so `swift test` can build `ConversationCoachCore` on Linux or macOS.

## Privacy

All audio, transcripts, metrics, settings, and the optional voice embedding remain on the device. Enrollment and session audio are processed in memory and are not stored. There is no network client in this MVP.
