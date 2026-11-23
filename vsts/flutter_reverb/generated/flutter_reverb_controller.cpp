// Copyright (c) 2025
// Auto-generated VST3 controller for Flutter Reverb
// This file is generated automatically by dart_vst3_bridge at build time.
// DO NOT EDIT - any changes will be overwritten.

#include "../include/flutter_reverb_ids.h"
#include "pluginterfaces/base/ibstream.h"
#include "pluginterfaces/base/ustring.h"
#include "pluginterfaces/vst/ivstmidicontrollers.h"
#include "public.sdk/source/vst/vsteditcontroller.h"

using namespace Steinberg;
using namespace Steinberg::Vst;

// Controller for the Flutter Reverb plugin
class FlutterReverbController : public EditController {
public:
    FlutterReverbController() = default;
    
    tresult PLUGIN_API initialize(FUnknown* context) override {
        tresult result = EditController::initialize(context);
        if (result != kResultTrue) return result;

        // Add parameters to controller
    parameters.addParameter(STR16("Roomsize"), STR16("0% = small room, 100% = large hall"), 
                            0, 0.5, ParameterInfo::kCanAutomate, 0);
    parameters.addParameter(STR16("Damping"), STR16("0% = bright, 100% = dark"), 
                            0, 0.5, ParameterInfo::kCanAutomate, 1);
    parameters.addParameter(STR16("Wetlevel"), STR16(""), 
                            0, 0.3, ParameterInfo::kCanAutomate, 2);
    parameters.addParameter(STR16("Drylevel"), STR16("unprocessed"), 
                            0, 0.7, ParameterInfo::kCanAutomate, 3);

        return kResultTrue;
    }

    tresult PLUGIN_API setComponentState(IBStream* state) override {
        if (!state) return kResultFalse;

        // Read parameter values from processor state
        for (int32 i = 0; i < 4; ++i) {
            double value = 0.0;
            int32 bytesRead = 0;
            if (state->read(&value, sizeof(value), &bytesRead) == kResultTrue) {
                setParamNormalized(i, value);
            }
        }

        return kResultTrue;
    }

    tresult PLUGIN_API setState(IBStream* state) override {
        return setComponentState(state);
    }

    tresult PLUGIN_API getState(IBStream* state) override {
        if (!state) return kResultFalse;

        // Write current parameter values
        for (int32 i = 0; i < 4; ++i) {
            double value = getParamNormalized(i);
            int32 bytesWritten = 0;
            state->write(&value, sizeof(value), &bytesWritten);
        }

        return kResultTrue;
    }

    // Convert normalized parameter values to display strings
    tresult PLUGIN_API getParamStringByValue(ParamID id, ParamValue valueNormalized, String128 string) override {
        return false; // Not implemented
        return EditController::getParamStringByValue(id, valueNormalized, string);
    }

    // Convert display strings to normalized parameter values  
    tresult PLUGIN_API getParamValueByString(ParamID id, TChar* string, ParamValue& valueNormalized) override {
        return false; // Not implemented
        return EditController::getParamValueByString(id, string, valueNormalized);
    }

    // Create view (UI) for the plugin - integrates with Flutter UI
    IPlugView* PLUGIN_API createView(FIDString name) override {
        if (strcmp(name, ViewType::kEditor) == 0) {
            // TODO: Return Flutter-based UI view
            // For now, return nullptr to use generic host UI
            return nullptr;
        }
        return nullptr;
    }
};

// Factory functions in proper namespace
namespace Steinberg {
namespace Vst {
namespace FlutterReverb {
    FUnknown* createControllerInstance(void*) {
        return (IEditController*)new FlutterReverbController();
    }
}
}
}