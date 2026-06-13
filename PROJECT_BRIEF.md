# Voice Diary App - Project Brief

## Role and mindset
- You are an iOS developer with deep knowledge of Swift, SwiftUI, iOS 26 APIs (CloudKit, BGTaskScheduler, WidgetKit), and on-device ML via CoreML.
- Prioritize simplicity, performance, and privacy. Default to Apple-native frameworks where they fit; the only third-party dependency is FluidAudio for speech recognition.

## Executive Summary
A minimalist iOS 26+ voice transcription app leveraging FluidAudio + NVIDIA's Parakeet TDT v3 model (running locally via CoreML) for offline-first, high-quality multilingual transcription with intelligent summarization capabilities.

## Core Philosophy
- **Simplicity over complexity**: Every feature must justify its existence
- **Performance over polish**: Prioritize functionality and speed
- **Privacy-first**: Local processing wherever possible
- **Progressive enhancement**: Ship working versions, iterate deliberately

## Technical Constraints
- **iOS Version**: 26.0+ exclusively (no backward compatibility)
- **Speech**: FluidAudio (Swift package) running Parakeet TDT v3 via CoreML on-device. Model bundle is ~460 MB, downloaded once at first launch.
- **Device Support**: iPhone only initially
- **Offline-First**: All transcription is on-device. Internet only required for the one-time model download.
- **External Dependencies**: FluidAudio only. Everything else is Apple frameworks.

## Architecture Principles
1. **Single Responsibility**: Each class/struct does ONE thing
2. **Dependency Injection**: All dependencies passed explicitly
3. **Protocol-Oriented**: Define contracts before implementations
4. **Value Types**: Prefer structs over classes where sensible
5. **Fail Fast**: Crash in development, gracefully handle in production

## Data Flow
```
User Speech → AVAudioEngine (file) → FluidAudio AsrManager → Transcription Model → CloudKit/CoreData
                                                                       ↓
                                                                 Summary Service → LLM API
                                                                       ↓
                                                                   View Models → SwiftUI Views
```

## Version 1.0 Features
### Core Functionality
- Single-tap recording with visual feedback
- Automatic transcription using SpeechAnalyzer
- Basic list view of transcriptions
- CloudKit storage with offline caching
- 

### Technical Implementation
- `TranscriptionService`: Wraps FluidAudio's AsrManager; owns model readiness and record/transcribe lifecycle
- `OnboardingView`: First-launch model download screen with progress and cellular warning
- `Recording` (`@Model`): SwiftData entity synced via private CloudKit (`iCloud.co.uk.cursive.Voice-diary`). All properties have defaults — CloudKit's "no NOT NULL" constraint.
- `CloudAccountService`: monitors `CKAccountStatus`. App hard-gates first launch until iCloud is available.
- `TranscriptionListView`: Simple SwiftUI list
- `TranscriptionDetailView`: Full text display

### Proof of Concept Milestones
1. ✅ One-tap recording → Parakeet TDT v3 transcription
2. Store and retrieve from CloudKit
3. Complete list/detail navigation
4. Polish and error handling
5. Testing and bug fixes

## Version 2.0 Features (Action Button)
### Enhancement
- Action Button integration for quick capture
- Background transcription capability
- Widget showing last transcription

### Technical Additions
- `ActionButtonHandler`: App launch and state management
- `BackgroundTranscriptionTask`: BGTaskScheduler integration
- Simple widget using WidgetKit

## Version 3.0 Features (AI Summaries)
### Intelligence Layer
- Day/Week/Month view segmentation
- AI-powered summaries per time period
- Smart categorization of content

### Technical Additions
- `SummaryService`: LLM abstraction layer
- `TimeSegmentedDataSource`: Efficient data grouping
- `SummaryCache`: Prevent redundant API calls

## Version 4.0 Features (Natural Language search)
### Advanced Interaction
- "Show me what I said about X"
- "Summarize yesterday's meetings"
- Export and share capabilities

### Technical Additions
- `NaturalLanguageProcessor`: Query parsing
- `SearchIndex`: Core Spotlight integration
- `ExportManager`: Multiple format support

## Non-Functional Requirements
### Performance
- Recording starts < 100ms from tap
- Transcription begins within 1 second
- List scrolls at 60 FPS with 1000+ items

### Reliability
- Graceful offline mode
- Automatic retry for failed syncs
- Clear error messages (no generic "Something went wrong")

### Security
- All transcriptions encrypted at rest
- No third-party analytics
- Clear privacy policy in-app

## Code Style Guidelines
### Swift Specific
- Use `guard` for early returns
- Prefer `let` over `var`
- No force unwrapping in production
- Explicit types only when necessary
- Comments only for "why", not "what"

### Naming Conventions
- Clear over clever: `transcriptionList` not `tList`
- Boolean properties start with `is`, `has`, `should`
- Functions describe actions: `saveTranscription()` not `transcription()`

## Testing Strategy
- Unit tests for business logic only
- Integration tests for CloudKit sync
- UI tests for critical user paths only
- Manual testing for Action Button integration

## Review Checkpoints
Before each version release:
1. Does it work offline?
2. Does it feel instant?
3. Can my parent use it?
4. Is the code embarrassingly simple?

## Success Metrics
- Version 1: Successfully transcribe and save 100 recordings
- Version 2: Action Button works 99% of the time
- Version 3: Summaries are actually useful (user feedback)
- Version 4: Natural language queries have 80%+ success rate

## What We're NOT Building
- Android version
- iPad optimization
- Apple Watch app
- Social features
- Subscription model
- Complex settings
- Themes or customization
- File import/export (until v4)
- Multi-language UI (transcription yes, UI no)