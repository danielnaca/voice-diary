# Voice Diary

A minimalist iOS voice transcription app running NVIDIA's Parakeet TDT v3 model on-device via FluidAudio for offline-first, multilingual transcription.

## About

Voice Diary is designed to be the simplest possible way to capture thoughts via voice, automatically transcribed to searchable text. Built exclusively for iOS 26+, it focuses on privacy, performance, and simplicity.

### Key Features

- Single-tap voice recording
- On-device transcription (25 European languages)
- Offline-first operation
- CloudKit sync (coming soon)
- Privacy-focused — audio never leaves the device

## Technical Details

- **Platform**: iOS 26+ exclusively
- **UI Framework**: SwiftUI
- **Speech Processing**: FluidAudio + Parakeet TDT v3 (CoreML, on-device)
- **Storage**: CloudKit + Core Data (coming soon)
- **Architecture**: MVVM with @Observable

## Development Status

Currently in early proof-of-concept stage:
- ✅ One-tap recording UI
- ✅ On-device transcription (Parakeet v3)
- ✅ First-launch model download with progress + cellular warning
- 📋 Persistence (Core Data) — planned
- 📋 List/detail views — planned
- 📋 CloudKit sync — planned

## Requirements

- Xcode 15.0+
- iOS 26.0+
- Swift 6.0+

## Installation

1. Clone the repository
2. Open `Voice diary.xcodeproj` in Xcode
3. Add the FluidAudio Swift Package: File → Add Package Dependencies → `https://github.com/FluidInference/FluidAudio`
4. Build and run

On first launch the app downloads ~460 MB of speech models from HuggingFace and compiles them for CoreML. Subsequent launches are instant.

## Privacy

Voice Diary is designed with privacy in mind:
- All speech processing is done on-device
- No third-party analytics
- No data collection
- Optional CloudKit sync (user's iCloud account only)

## License

[License details to be added]
