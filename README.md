# Voice Diary

A minimalist iOS voice transcription app leveraging Apple's SpeechAnalyzer API for offline-first, high-quality transcription.

## About

Voice Diary is designed to be the simplest possible way to capture thoughts via voice, automatically transcribed to searchable text. Built exclusively for iOS 26+, it focuses on privacy, performance, and simplicity.

### Key Features

- Single-tap voice recording
- Real-time transcription
- Offline-first operation
- CloudKit sync (coming soon)
- Privacy-focused (all processing done on device)
- No external dependencies

## Technical Details

- **Platform**: iOS 26+ exclusively
- **UI Framework**: SwiftUI
- **Speech Processing**: Apple SpeechAnalyzer API
- **Storage**: CloudKit + Core Data (coming soon)
- **Architecture**: MVVM with @Observable

## Development Status

Currently in early proof-of-concept stage:
- ✅ Basic UI implementation
- ✅ Speech recognition initialization
- ✅ Language asset management
- 🚧 Recording functionality (in progress)
- 📋 CloudKit integration (planned)
- 📋 Core Data storage (planned)

## Requirements

- Xcode 15.0+
- iOS 26.0+
- Swift 6.0+

## Installation

1. Clone the repository
2. Open `Voice diary.xcodeproj` in Xcode
3. Build and run

## Privacy

Voice Diary is designed with privacy in mind:
- All speech processing is done on-device
- No third-party analytics
- No data collection
- Optional CloudKit sync (user's iCloud account only)

## License

[License details to be added]
