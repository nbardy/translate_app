//
//  LlamaBridge.h
//  TranslationApp
//
//  Bridging header for llama.cpp and whisper.cpp C APIs
//

#ifndef LlamaBridge_h
#define LlamaBridge_h

// llama.cpp for translation (exposes ggml types)
#include <llama.h>

// Whisper.cpp is accessed through Objective-C wrapper to avoid ggml redefinition
// (both llama.cpp and whisper.cpp use ggml internally with potentially different versions)
#import "WhisperWrapper.h"

#endif /* LlamaBridge_h */
