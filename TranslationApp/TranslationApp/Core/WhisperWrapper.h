//
//  WhisperWrapper.h
//  TranslationApp
//
//  Objective-C wrapper for whisper.cpp to avoid ggml header conflicts
//  with llama.cpp (both use ggml internally)
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Result from whisper transcription
@interface WhisperTranscriptionResult : NSObject
@property (nonatomic, copy) NSString *text;
@property (nonatomic, copy) NSString *language;
@property (nonatomic, assign) double duration;
@end

/// Wrapper around whisper.cpp context
@interface WhisperContext : NSObject

/// Initialize with path to ggml model file
- (nullable instancetype)initWithModelPath:(NSString *)modelPath;

/// Transcribe audio samples (16kHz mono float32)
/// @param samples Audio samples array
/// @param count Number of samples
/// @param language Optional language hint (nil for auto-detect)
/// @return Transcription result or nil on error
- (nullable WhisperTranscriptionResult *)transcribeSamples:(const float *)samples
                                                     count:(NSInteger)count
                                                  language:(nullable NSString *)language;

/// Check if context is valid
@property (nonatomic, readonly) BOOL isValid;

@end

NS_ASSUME_NONNULL_END
