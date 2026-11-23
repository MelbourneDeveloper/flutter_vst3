// Copyright (c) 2025
// Auto-generated VST3 factory for echo
// This file is generated automatically by dart_vst3_bridge at build time.
// DO NOT EDIT - any changes will be overwritten.

#include "../include/echo_ids.h"
#include "pluginterfaces/vst/ivstcomponent.h"
#include "pluginterfaces/vst/ivstaudioprocessor.h"
#include "pluginterfaces/vst/ivsteditcontroller.h"
#include "public.sdk/source/main/pluginfactory.h"

#define stringCompanyName "{{COMPANY_NAME}}"
#define stringCompanyWeb "{{PLUGIN_URL}}"  
#define stringCompanyEmail "{{PLUGIN_EMAIL}}"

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
                "echo",
                Vst::kDistributable,
                "{{PLUGIN_CATEGORY}}",
                "{{PLUGIN_VERSION}}",
                kVstVersionString,
                Steinberg::Vst::Echo::createProcessorInstance)

    // Define the VST3 plugin controller  
    DEF_CLASS2 (INLINE_UID_FROM_FUID(kEchoControllerUID),
                PClassInfo::kManyInstances,
                kVstComponentControllerClass,
                "echo Controller",
                0,
                "",
                "{{PLUGIN_VERSION}}",
                kVstVersionString,
                Steinberg::Vst::Echo::createControllerInstance)

END_FACTORY