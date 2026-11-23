// Copyright (c) 2025
// Auto-generated VST3 processor for echo
// This file is generated automatically by dart_vst3_bridge at build time.
// DO NOT EDIT - any changes will be overwritten.

#include "../include/echo_ids.h"
#include "pluginterfaces/vst/ivstparameterchanges.h"
#include "pluginterfaces/vst/ivstprocesscontext.h"
#include "pluginterfaces/base/ibstream.h"
#include "public.sdk/source/vst/vstaudioeffect.h"
#include "base/source/fstreamer.h"
#include <cstring>

using namespace Steinberg;
using namespace Steinberg::Vst;

// Processor for the echo plugin
class EchoProcessor : public AudioEffect {
public:
    EchoProcessor();
    virtual ~EchoProcessor() = default;

    tresult PLUGIN_API initialize(FUnknown* context) override;
    tresult PLUGIN_API terminate() override;
    tresult PLUGIN_API setActive(TBool state) override;
    tresult PLUGIN_API process(ProcessData& data) override;
    tresult PLUGIN_API setupProcessing(ProcessSetup& setup) override;
    tresult PLUGIN_API setBusArrangements(SpeakerArrangement* inputs, int32 numIns,
                                          SpeakerArrangement* outputs, int32 numOuts) override;
    tresult PLUGIN_API setState(IBStream* state) override;
    tresult PLUGIN_API getState(IBStream* state) override;
    
    static FUnknown* createInstance(void*) {
        return (IAudioProcessor*)new EchoProcessor();
    }

private:
    double sampleRate = 44100.0;
    
    // Plugin-specific processing state
    // TODO: Add your DSP state variables here or in Dart callback
};

EchoProcessor::EchoProcessor() {
    setControllerClass(kEchoControllerUID);
}

tresult EchoProcessor::initialize(FUnknown* context) {
    tresult result = AudioEffect::initialize(context);
    if (result != kResultTrue) return result;

    // Configure audio buses - stereo in/out by default
    addAudioInput(STR16("Stereo In"), SpeakerArr::kStereo);
    addAudioOutput(STR16("Stereo Out"), SpeakerArr::kStereo);

    return kResultTrue;
}

tresult EchoProcessor::terminate() {
    return AudioEffect::terminate();
}

tresult EchoProcessor::setActive(TBool state) {
    if (state) {
        // Plugin activated - initialize DSP
    } else {
        // Plugin deactivated - cleanup DSP
    }
    return AudioEffect::setActive(state);
}

tresult EchoProcessor::setupProcessing(ProcessSetup& setup) {
    sampleRate = setup.sampleRate;
    return AudioEffect::setupProcessing(setup);
}

tresult EchoProcessor::setBusArrangements(SpeakerArrangement* inputs, int32 numIns,
                                          SpeakerArrangement* outputs, int32 numOuts) {
    // Only accept stereo input/output
    if (numIns == 1 && numOuts == 1 && inputs[0] == SpeakerArr::kStereo && outputs[0] == SpeakerArr::kStereo) {
        return AudioEffect::setBusArrangements(inputs, numIns, outputs, numOuts);
    }
    return kResultFalse;
}

tresult EchoProcessor::process(ProcessData& data) {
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
                    // No parameter changes to process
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
        // TODO: Call Dart processing function here
        // For now, just copy input to output (passthrough)
        for (int32 channel = 0; channel < numChannels && channel < output->numChannels; channel++) {
            Sample32* inputChannel = input->channelBuffers32[channel];
            Sample32* outputChannel = output->channelBuffers32[channel];
            
            if (inputChannel != outputChannel) {
                memcpy(outputChannel, inputChannel, sampleFrames * sizeof(Sample32));
            }
        }
    }

    return kResultOk;
}

tresult EchoProcessor::setState(IBStream* state) {
    if (!state) return kResultFalse;
    // No parameters to read
    return kResultOk;
}

tresult EchoProcessor::getState(IBStream* state) {
    if (!state) return kResultFalse;
    // No parameters to write
    return kResultOk;
}

// Factory functions in proper namespace  
namespace Steinberg {
namespace Vst {
namespace Echo {
    FUnknown* createProcessorInstance(void*) {
        return (IAudioProcessor*)new EchoProcessor();
    }
}
}
}