//
//  WhisperWrapper.m
//  TranslationApp
//
//  Objective-C wrapper implementation for whisper.cpp
//  This file is compiled separately with whisper headers to avoid
//  ggml.h conflicts with llama.cpp.
//

#import "WhisperWrapper.h"

// whisper.h is included via OTHER_CFLAGS for this file only
// See project.yml for per-file header search path configuration
#include "whisper.h"

@implementation WhisperTranscriptionResult
@end

@interface WhisperContext ()
@property (nonatomic, assign) struct whisper_context *ctx;
@end

@implementation WhisperContext

- (nullable instancetype)initWithModelPath:(NSString *)modelPath {
    self = [super init];
    if (self) {
        struct whisper_context_params params = whisper_context_default_params();
        params.use_gpu = true;  // Use Metal acceleration

        _ctx = whisper_init_from_file_with_params([modelPath UTF8String], params);

        if (_ctx == NULL) {
            NSLog(@"WhisperWrapper: Failed to load model from %@", modelPath);
            return nil;
        }

        NSLog(@"WhisperWrapper: Model loaded successfully");
    }
    return self;
}

- (void)dealloc {
    if (_ctx != NULL) {
        whisper_free(_ctx);
        _ctx = NULL;
    }
}

- (BOOL)isValid {
    return _ctx != NULL;
}

- (nullable WhisperTranscriptionResult *)transcribeSamples:(const float *)samples
                                                     count:(NSInteger)count
                                                  language:(nullable NSString *)language {
    if (_ctx == NULL) {
        NSLog(@"WhisperWrapper: Context not initialized");
        return nil;
    }

    // Set up whisper parameters
    struct whisper_full_params params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);

    // Configure for translation app use case
    params.print_realtime = false;
    params.print_progress = false;
    params.print_timestamps = false;
    params.print_special = false;
    params.translate = false;  // Transcribe, don't translate
    params.single_segment = true;  // For faster single-utterance transcription
    params.no_context = true;
    params.no_timestamps = true;

    // Language setting
    if (language != nil) {
        params.language = [language UTF8String];
    } else {
        params.language = "auto";  // Auto-detect language
    }

    // Thread configuration
    params.n_threads = 4;

    // Run inference
    int result = whisper_full(_ctx, params, samples, (int)count);

    if (result != 0) {
        NSLog(@"WhisperWrapper: Transcription failed with code %d", result);
        return nil;
    }

    // Collect results
    int nSegments = whisper_full_n_segments(_ctx);
    if (nSegments == 0) {
        NSLog(@"WhisperWrapper: No segments found");
        return nil;
    }

    NSMutableString *fullText = [NSMutableString string];
    for (int i = 0; i < nSegments; i++) {
        const char *segmentText = whisper_full_get_segment_text(_ctx, i);
        if (segmentText != NULL) {
            [fullText appendString:[NSString stringWithUTF8String:segmentText]];
        }
    }

    // Get detected language
    int langId = whisper_full_lang_id(_ctx);
    const char *detectedLang = whisper_lang_str(langId);
    NSString *langStr = detectedLang ? [NSString stringWithUTF8String:detectedLang] : @"unknown";

    // Create result
    WhisperTranscriptionResult *transcription = [[WhisperTranscriptionResult alloc] init];
    transcription.text = [fullText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    transcription.language = langStr;
    transcription.duration = (double)count / 16000.0;  // Assume 16kHz sample rate

    return transcription;
}

@end
