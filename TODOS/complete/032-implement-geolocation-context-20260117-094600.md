# TODO [032]: Implement Geolocation Context for Translation

**Created**: 2026-01-17 09:46:00 UTC
**Status**: complete
**Priority**: medium
**Phase**: 2 (Polish)

## Description
Integrate LocationService with the translation pipeline to provide contextual translations based on user's current location. The translation prompt should include city/country information for culturally-aware translations.

## Requirements
- [x] Verify LocationService requests location permission on launch
- [x] Implement reverse geocoding (coordinates → city, country)
- [x] Build context-aware translation prompt with location
- [x] Integrate location context with TranslateGemmaRunner
- [x] Add UI indicator showing current location/context
- [x] Handle location unavailable gracefully
- [x] Test with different location scenarios

## Execution Log

**2026-01-17**: Verified all geolocation functionality already implemented:

1. **LocationService.swift** - Complete implementation with:
   - Permission request on app launch via `requestPermission()`
   - Reverse geocoding via `CLGeocoder`
   - Country-to-language mapping for 50+ countries
   - 1-hour cache to minimize tracking
   - Privacy-first design (on-device only)

2. **TranslateGemmaRunner.swift** - Location context integration:
   - `updateLocation(city:country:)` method
   - `buildPrompt()` includes location context in translation prompt
   - Context-aware prompt: "User's current location: {city}, {country}"

3. **TranslationViewModel.swift** - Full integration:
   - Observes LocationService changes via Combine
   - Updates TranslateGemmaRunner when location changes
   - Exposes `locationContext` string for UI

4. **UI Integration** - Added LocationContextIndicator:
   - TopBarView now shows location context (city, country)
   - LocationContextIndicator component with pin icon
   - Graceful handling when location unavailable (nil)

## Implementation Notes

**Current state:**
- `LocationService.swift` exists but may need verification
- `TranslateGemmaRunner.swift` has translate method
- MASTER_DESIGN specifies context-aware prompting

**Context-aware prompt template (from MASTER_DESIGN):**
```
You are a professional [SOURCE_LANG] → [TARGET_LANG] translator.

Your user is currently in: [CITY], [COUNTRY]
Local language/culture: [CULTURAL_CONTEXT]

Your goal:
1. Accurately convey meaning and nuances of the original text
2. Adapt phrasing to sound natural in [TARGET_LANG]
3. Consider cultural sensitivities and local expressions
4. Use colloquialisms appropriate to the region when helpful
5. Produce ONLY the translation without commentary

Translate the following:
```

**LocationService needs:**
```swift
func getCurrentContext() async -> LocationContext? {
    guard let location = currentLocation else { return nil }

    // Reverse geocode
    let geocoder = CLGeocoder()
    let placemarks = try? await geocoder.reverseGeocodeLocation(location)

    guard let placemark = placemarks?.first else { return nil }

    return LocationContext(
        city: placemark.locality ?? "Unknown",
        country: placemark.country ?? "Unknown",
        countryCode: placemark.isoCountryCode ?? "XX",
        primaryLanguage: inferPrimaryLanguage(from: placemark)
    )
}
```

**TranslateGemmaRunner modification:**
```swift
func translate(_ text: String,
               from sourceLang: Language,
               to targetLang: Language,
               context: LocationContext? = nil) async throws -> String {
    let prompt = buildPrompt(text: text,
                            source: sourceLang,
                            target: targetLang,
                            context: context)
    return try await generate(prompt: prompt)
}
```

## Completion Criteria
- Location permission requested on first launch
- Reverse geocoding provides city/country
- Translation prompts include location context
- UI shows current context (optional indicator)
- Fallback works when location unavailable
- Translations reflect local context when available

## References
- TranslationApp/Core/LocationService.swift (current implementation)
- TranslationApp/Core/TranslateGemmaRunner.swift (translation API)
- MASTER_DESIGN.md:175-220 (context-aware translation spec)
- MASTER_DESIGN.md:453-509 (geolocation system spec)
