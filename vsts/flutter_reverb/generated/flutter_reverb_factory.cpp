// Copyright (c) 2025
// Auto-generated VST3 factory for Flutter Reverb
// This file is generated automatically by dart_vst3_bridge at build time.
// DO NOT EDIT - any changes will be overwritten.

#include "../include/flutter_reverb_ids.h"
#include "pluginterfaces/vst/ivstcomponent.h"
#include "pluginterfaces/vst/ivstaudioprocessor.h"
#include "pluginterfaces/vst/ivsteditcontroller.h"
#include "public.sdk/source/main/pluginfactory.h"

#define stringCompanyName "Flutter VST3"
#define stringCompanyWeb "https://flutter.dev"  
#define stringCompanyEmail "noreply@flutter.dev"

using namespace Steinberg::Vst;

// Forward declarations - these are implemented in generated processor/controller files
namespace Steinberg {
namespace Vst {
namespace FlutterReverb {
    FUnknown* createProcessorInstance(void*);
    FUnknown* createControllerInstance(void*);
}
}
}

//------------------------------------------------------------------------
//  VST Plug-in Entry
//------------------------------------------------------------------------
BEGIN_FACTORY_DEF (stringCompanyName, stringCompanyWeb, stringCompanyEmail)

    // Define the VST3 plugin processor
    DEF_CLASS2 (INLINE_UID_FROM_FUID(kFlutterReverbProcessorUID),
                PClassInfo::kManyInstances,
                kVstAudioEffectClass,
                "Flutter Reverb",
                Vst::kDistributable,
                "kFxReverb",
                "1.0.0",
                kVstVersionString,
                Steinberg::Vst::FlutterReverb::createProcessorInstance)

    // Define the VST3 plugin controller  
    DEF_CLASS2 (INLINE_UID_FROM_FUID(kFlutterReverbControllerUID),
                PClassInfo::kManyInstances,
                kVstComponentControllerClass,
                "Flutter Reverb Controller",
                0,
                "",
                "1.0.0",
                kVstVersionString,
                Steinberg::Vst::FlutterReverb::createControllerInstance)

END_FACTORY