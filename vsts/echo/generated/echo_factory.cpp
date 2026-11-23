// Copyright (c) 2025
// Auto-generated VST3 factory for Echo
// This file is generated automatically by dart_vst3_bridge at build time.
// DO NOT EDIT - any changes will be overwritten.

#include "../include/echo_ids.h"
#include "pluginterfaces/vst/ivstcomponent.h"
#include "pluginterfaces/vst/ivstaudioprocessor.h"
#include "pluginterfaces/vst/ivsteditcontroller.h"
#include "public.sdk/source/main/pluginfactory.h"

#define stringCompanyName "CF"
#define stringCompanyWeb "https://cf.com"  
#define stringCompanyEmail "info@cf.com"

using namespace Steinberg::Vst;

// Forward declarations - these are implemented in generated processor/controller files
namespace Steinberg {
namespace Vst {
namespace Echo {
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
    DEF_CLASS2 (INLINE_UID_FROM_FUID(kEchoProcessorUID),
                PClassInfo::kManyInstances,
                kVstAudioEffectClass,
                "Echo",
                Vst::kDistributable,
                "Fx|Delay",
                "1.0.0",
                kVstVersionString,
                Steinberg::Vst::Echo::createProcessorInstance)

    // Define the VST3 plugin controller  
    DEF_CLASS2 (INLINE_UID_FROM_FUID(kEchoControllerUID),
                PClassInfo::kManyInstances,
                kVstComponentControllerClass,
                "Echo Controller",
                0,
                "",
                "1.0.0",
                kVstVersionString,
                Steinberg::Vst::Echo::createControllerInstance)

END_FACTORY