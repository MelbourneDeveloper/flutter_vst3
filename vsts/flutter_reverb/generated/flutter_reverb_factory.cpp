// Copyright (c) 2025
// Auto-generated VST3 factory for Reverb
// This file is generated automatically by dart_vst3_bridge at build time.
// DO NOT EDIT - any changes will be overwritten.

#include "../include/flutter_reverb_ids.h"
#include "public.sdk/source/main/pluginfactory.h"

// Forward declarations from generated files
FUnknown* createFlutterReverbProcessor(void*);
FUnknown* createFlutterReverbController(void*);

using namespace Steinberg::Vst;

// Factory entry point
BEGIN_FACTORY_DEF("Dart VST", "https://github.com/your-repo", "mailto:dev@example.com")

    // Define the VST3 plugin
    DEF_CLASS2(INLINE_UID_FROM_FUID(kFlutterReverbProcessorUID),
               PClassInfo::kManyInstances,
               kVstAudioEffectClass,
               "Reverb",
               Vst::kDistributable,
               "Fx",
               "1.0.0",
               kVstVersionString,
               createFlutterReverbProcessor)

    // Define the controller
    DEF_CLASS2(INLINE_UID_FROM_FUID(kFlutterReverbControllerUID),
               PClassInfo::kManyInstances,
               kVstComponentControllerClass,
               "Reverb Controller",
               0,
               "",
               "1.0.0",
               kVstVersionString,
               createFlutterReverbController)

END_FACTORY