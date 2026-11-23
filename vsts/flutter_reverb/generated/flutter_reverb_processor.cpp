// Copyright (c) 2025
// Auto-generated VST3 processor for Flutter Reverb
// This file is generated automatically by dart_vst3_bridge at build time.
// DO NOT EDIT - any changes will be overwritten.

#include "../include/flutter_reverb_ids.h"
#include "pluginterfaces/vst/ivstparameterchanges.h"
#include "pluginterfaces/vst/ivstprocesscontext.h"
#include "pluginterfaces/base/ibstream.h"
#include "public.sdk/source/vst/vstaudioeffect.h"
#include "base/source/fstreamer.h"
#include "dart_vst3_bridge.h"
#include <cstring>
#include <stdexcept>

using namespace Steinberg;
using namespace Steinberg::Vst;

// Processor for the Flutter Reverb plugin
class FlutterReverbProcessor : public AudioEffect {
public:
    FlutterReverbProcessor();
    virtual ~FlutterReverbProcessor() = default;

    tresult PLUGIN_API initialize(FUnknown* context) override;
    tresult PLUGIN_API terminate() override;
    tresult PLUGIN_API setActive(TBool state) override;
    tresult PLUGIN_API process(ProcessData& data) override;
    tresult PLUGIN_API setupProcessing(ProcessSetup& setup) override;
    tresult PLUGIN_API setBusArrangements(SpeakerArrangement* inputs, int32 numIns,
                                          SpeakerArrangement* outputs, int32 numOuts) override;
    tresult PLUGIN_API setState(IBStream* state) override;
    tresult PLUGIN_API getState(IBStream* state) override;
    tresult PLUGIN_API getControllerClassId(TUID classId) override;

private:

    double sampleRate = 44100.0;
    
    // Dart VST3 bridge instance
    DartVST3Instance* dartInstance = nullptr;
};

FlutterReverbProcessor::FlutterReverbProcessor() {
    setControllerClass(kFlutterReverbControllerUID);
    
    // Create Dart VST3 bridge instance
    dartInstance = dart_vst3_create_instance("flutter_reverb");
        // Initialize with defaults
}

tresult FlutterReverbProcessor::initialize(FUnknown* context) {
    tresult result = AudioEffect::initialize(context);
    if (result != kResultTrue) return result;

    // Configure audio buses - stereo in/out by default
    addAudioInput(STR16("Stereo In"), SpeakerArr::kStereo);
    addAudioOutput(STR16("Stereo Out"), SpeakerArr::kStereo);

    return kResultTrue;
}

tresult FlutterReverbProcessor::terminate() {
    if (dartInstance) {
        dart_vst3_dispose(dartInstance);
        dart_vst3_destroy_instance(dartInstance);
        dartInstance = nullptr;
    }
    return AudioEffect::terminate();
}

tresult FlutterReverbProcessor::setActive(TBool state) {
    if (state) {
        // Plugin activated - initialize Dart processor
        if (dartInstance) {
            dart_vst3_initialize(dartInstance, sampleRate, 512);
        }
    } else {
        // Plugin deactivated - reset Dart processor
        if (dartInstance) {
            dart_vst3_reset(dartInstance);
        }
    }
    return AudioEffect::setActive(state);
}

tresult FlutterReverbProcessor::setupProcessing(ProcessSetup& setup) {
    sampleRate = setup.sampleRate;
    return AudioEffect::setupProcessing(setup);
}

tresult FlutterReverbProcessor::setBusArrangements(SpeakerArrangement* inputs, int32 numIns,
                                                          SpeakerArrangement* outputs, int32 numOuts) {
    // Only accept stereo input/output
    if (numIns == 1 && numOuts == 1 && inputs[0] == SpeakerArr::kStereo && outputs[0] == SpeakerArr::kStereo) {
        return AudioEffect::setBusArrangements(inputs, numIns, outputs, numOuts);
    }
    return kResultFalse;
}

tresult FlutterReverbProcessor::process(ProcessData& data) {
    // Process parameter changes
    if (data.inputParameterChanges) {
        int32 numParamsChanged = data.inputParameterChanges->getParameterCount();
        for (int32 i = 0; i < numParamsChanged; i++) {
            IParamValueQueue* paramQueue = data.inputParameterChanges->getParameterData(i);
            if (paramQueue) {
                ParamValue value;
                int32 sampleOffset;
                int32 numPoints = paramQueue->getPointCount();
                
                if (paramQueue->getPoint(numPoints - 1, sampleOffset, value) == kResultTrue) {
                    // Forward parameter changes to Dart processor
                    if (dartInstance) {
                        dart_vst3_set_parameter(dartInstance, paramQueue->getParameterId(), value);
                    }
                }
            }
        }
    }

    // Process audio
    if (data.numInputs == 0 || data.numOutputs == 0) {
        return kResultOk;
    }

    AudioBusBuffers* input = &data.inputs[0];
    AudioBusBuffers* output = &data.outputs[0];
    
    int32 numChannels = input->numChannels;
    int32 sampleFrames = data.numSamples;
    
    if (numChannels > 0 && sampleFrames > 0) {
        if (dartInstance && numChannels >= 2) {
            // Process stereo audio through Dart
            Sample32* inputL = input->channelBuffers32[0];
            Sample32* inputR = input->channelBuffers32[1];
            Sample32* outputL = output->channelBuffers32[0];
            Sample32* outputR = output->channelBuffers32[1];
            
            dart_vst3_process_stereo(dartInstance, inputL, inputR, outputL, outputR, sampleFrames);
        } else {
            // NO FALLBACKS! FAIL HARD!
            throw std::runtime_error("VST3 PROCESSOR CRITICAL FAILURE: Dart instance is null or audio is not stereo! Plugin cannot function without proper Dart processor!");
        }
    }

    return kResultOk;
}

tresult FlutterReverbProcessor::setState(IBStream* state) {
    if (!state) return kResultFalse;

    // Read parameter values
        // No parameters to read

    return kResultOk;
}

tresult FlutterReverbProcessor::getState(IBStream* state) {
    if (!state) return kResultFalse;

    // Write parameter values
        // No parameters to write

    return kResultOk;
}

tresult FlutterReverbProcessor::getControllerClassId(TUID classId) {
    memcpy(classId, kFlutterReverbControllerUID, sizeof(TUID));
    return kResultTrue;
}

// Factory functions in proper namespace  
namespace Steinberg {
namespace Vst {
namespace FlutterReverb {
    FUnknown* createProcessorInstance(void*) {
        return (IAudioProcessor*)new FlutterReverbProcessor();
    }
}
}
}