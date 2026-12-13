# KloksSW

Reusable Service Blocks (`Kloks`) for Swift / iOS in the **ULTRST Armada** ecosystem.

## Responsibilities
- SSE event parser & reconnect backoff (`SseParser`)
- Bearer / Luth authentication session manager (`AuthSessionManager`)
- App update manifest parser & semver checker (`UpdateChecker`)
- Portable `KeyValueStore` protocol & in-memory adapter

## Layering
`GutSW` -> `KrnlSW` -> `FrnlSW` -> `KloksSW` -> `FloksSW` -> `SkipoSW`.

## Build & Test
```bash
swift test
```
