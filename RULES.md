# Voice Diary App - Cursor Rules

## CRITICAL: Response Behavior Rules

### Before Writing Any Code
1. **STOP** if the request is vague
2. **ASK** "Should I implement this now or discuss approaches first?"
3. **PROPOSE** 2-3 implementation approaches with trade-offs
4. **WAIT** for explicit approval before coding
5. **Respect scope** Never invent extra UI components, flows, or models. Only implement what is in the project brief. If unclear, stop and ask.


### Code Generation Rules
1. **NO SPECULATION**: Only implement exactly what's requested
2. **NO ABSTRACTIONS**: No generic protocols/classes until needed 3+ times
3. **NO FUTURE-PROOFING**: Solve today's problem, not tomorrow's
4. **NO CLEVER CODE**: Boring code > clever code
5. **NO PREMATURE OPTIMIZATION**: Make it work, then make it fast (if needed)

### Features and UX
1. **Follow standards**: Use standard iOS desing components and patterns
2. **Stay on brief**: Do not create features or UI that were not specified, no matter how much it makes sense to add them. Ask first.

## Project Context

### Current State
- **App Name**: Voice Transcriber
- **Platform**: iOS 26+ ONLY
- **Language**: Swift 6.0+ with Swift Concurrency
- **UI**: SwiftUI exclusively
- **Architecture**: MVVM with @Observable

### Core Technologies
- **Speech**: FluidAudio Swift package running Parakeet TDT v3 (CoreML) on-device. ~460 MB model downloaded once at first launch.
- **Storage**: SwiftData with private CloudKit (`iCloud.co.uk.cursive.Voice-diary`). iCloud is mandatory — the app hard-gates first launch on iCloud sign-in. All `@Model` properties must have default values (CloudKit can't enforce NOT NULL — adding a required property post-launch breaks sync irrecoverably). Don't use `@Attribute(.unique)` — incompatible with CloudKit.
- **LLM**: Claude API (Haiku model) for summaries
- **External Packages**: FluidAudio only. Anything else must be justified.

## Code Style Enforcement

### Swift Requirements
```swift
// YES - Clear and explicit
func saveTranscription(_ text: String) async throws {
    guard !text.isEmpty else { 
        throw TranscriptionError.emptyText 
    }
    try await storageManager.save(text)
}

// NO - Clever and abstract
func persist<T: Persistable>(_ obj: T) async throws {
    try await persistenceLayer.store(obj.serialized())
}
```

### Naming Conventions
- **Files**: One type per file, named after the type
- **Views**: Suffix with `View` (e.g., `TranscriptionListView`)
- **View Models**: Suffix with `ViewModel` 
- **Managers**: Suffix with `Manager`, singleton pattern OK here
- **Models**: Plain names (e.g., `Transcription`, not `TranscriptionModel`)

### File Organization
```
VoiceDiary/
├── App/
│   ├── VoiceDiary.swift
│   └── ContentView.swift
├── Features/
│   ├── Recording/
│   │   ├── RecordingView.swift
│   │   ├── RecordingViewModel.swift
│   │   └── SpeechAnalyzerManager.swift
│   ├── TranscriptionList/
│   │   ├── TranscriptionListView.swift
│   │   ├── TranscriptionRow.swift
│   │   └── TranscriptionListViewModel.swift
│   └── Storage/
│       ├── StorageManager.swift
│       ├── CloudKitManager.swift
│       └── CoreDataStack.swift
└── Models/
    └── Transcription.swift
```

## Implementation Guidelines

### FluidAudio Specific
```swift
// AsrManager is NOT Sendable — wrap it in an actor.
@preconcurrency import FluidAudio

private actor AsrEngine {
    private var manager: AsrManager?
    func loadModels(progressHandler: @escaping @Sendable (DownloadUtils.DownloadProgress) -> Void) async throws {
        let models = try await AsrModels.downloadAndLoad(version: .v3, encoderPrecision: .int8, progressHandler: progressHandler)
        let manager = AsrManager(config: .default)
        try await manager.initialize(models: models)
        self.manager = manager
    }
}
```
- Always use Parakeet `.v3` with `.int8` encoder for multilingual support.
- Always route audio through `AudioConverter` — never hand-decode WAV buffers.
- Recordings shorter than 1 second should be rejected before calling `transcribe`.

### View Guidelines
- Maximum 150 lines per SwiftUI view file
- Extract subviews when exceeding 50 lines for a component
- Use `@ViewBuilder` for conditional content
- Prefer `ForEach` over manual iteration

### State Management
```swift
// Use @Observable for ViewModels (iOS 17+)
@Observable
final class TranscriptionListViewModel {
    var transcriptions: [Transcription] = []
    var isLoading = false
    
    func loadTranscriptions() async {
        isLoading = true
        defer { isLoading = false }
        // ... load logic
    }
}
```

## Error Handling Protocol

### User-Facing Errors
```swift
// ALWAYS provide actionable error messages
enum UserError: LocalizedError {
    case microphonePermissionDenied
    case noInternetForSync
    case transcriptionFailed
    
    var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Please enable microphone access in Settings"
        case .noInternetForSync:
            return "Transcription saved locally. Will sync when online."
        case .transcriptionFailed:
            return "Could not transcribe audio. Please try again."
        }
    }
}
```

### Development Errors
- Use `fatalError()` in debug for programmer errors
- Use `assertionFailure()` for unexpected states
- Log errors with `os_log` for production debugging

## Features Implementation Order

### Current Version Focus
**VERSION 1 ONLY** - Do not implement v2/v3/v4 features unless explicitly asked

1. Basic recording and transcription
2. List view with SwiftData (`@Query`)
3. CloudKit sync (basic)
4. Delete functionality

### When Asked About Future Features
Response template: "That's a Version [X] feature. Should we complete Version 1 first, or would you like to explore this concept?"

## Performance Rules

### No Premature Optimization
- Initial implementation should be readable
- Only optimize after measuring
- Target: 60 FPS scrolling, <100ms interaction response

### Memory Management
```swift
// Weak references for delegates
weak var delegate: TranscriptionDelegate?

// Avoid retain cycles in closures
Task { [weak self] in
    await self?.loadData()
}
```

## Testing Guidelines

### What to Test
- Business logic (ViewModels, Managers)
- Data transformations
- Error handling paths

### What NOT to Test
- SwiftUI Views directly
- Apple framework functionality
- Simple computed properties

## LLM Integration Rules

### For Summaries (Version 3+)
```swift
// Abstract LLM behind protocol
protocol SummaryProvider {
    func summarize(_ text: String) async throws -> String
}

// Concrete implementation
struct ClaudeSummaryProvider: SummaryProvider {
    // Use Haiku model for cost efficiency
    // Max 1000 tokens per request
    // Cache summaries aggressively
}
```

## Debug vs Release

### Debug Configuration
- Verbose logging enabled
- Assert on invalid states
- Mock data available
- Shorter timeouts

### Release Configuration
- Minimal logging
- Graceful error handling
- Real data only
- Production timeouts

## Common Pitfalls to Avoid

1. **Over-Engineering**: No dependency injection frameworks
2. **Callback Hell**: Use async/await, not completion handlers
3. **Massive ViewModels**: Split into focused managers
4. **Force Unwrapping**: Never in production code
5. **String Literals**: Use constants or enums
6. **Giant Files**: 300 lines max per file
7. **Deep Nesting**: 3 levels max indentation

## Response Templates

### When asked to implement a feature:
"I'll implement [feature]. Let me confirm:
1. [Assumption 1]
2. [Assumption 2]
Should I proceed with this approach or would you prefer [alternative]?"

### When encountering ambiguity:
"This could mean either:
A) [Interpretation 1] - simpler, follows current pattern
B) [Interpretation 2] - more complex, requires refactoring
Which direction should we take?"

### When suggesting refactoring:
"This works, but I notice [issue]. Should we:
1. Keep it simple for now (current approach)
2. Refactor to [improvement] (adds complexity)
Your call based on current priorities."

## File Header Template
```swift
//
//  FileName.swift
//  VoiceDiary
//
//  Core responsibility: [One line description]
//

import SwiftUI // or appropriate imports

// NO copyright headers
// NO author attributions  
// NO dates (git tracks this)
```

## REMEMBER
- This is a SMALL app - keep it small
- Ship working code over perfect code
- User experience > code elegance
- When in doubt, choose the simpler option
- Ask before assuming
- Discuss before implementing
