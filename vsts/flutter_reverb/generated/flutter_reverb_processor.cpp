// Copyright (c) 2025
// Auto-generated VST3 processor for Flutter Reverb using AOT-compiled Dart code
// This file is generated automatically by dart_vst3_bridge at build time.
// DO NOT EDIT - any changes will be overwritten.

#include "../include/flutter_reverb_ids.h"
#include "pluginterfaces/vst/ivstparameterchanges.h"
#include "pluginterfaces/vst/ivstprocesscontext.h"
#include "pluginterfaces/base/ibstream.h"
#include "public.sdk/source/vst/vstaudioeffect.h"
#include "base/source/fstreamer.h"
// Using native AOT-compiled Dart processor - NO FFI BRIDGE!
extern "C" {
    void flutter_reverb_native_initialize(double sample_rate, int max_block_size);
    void flutter_reverb_native_process_stereo(float* inputL, float* inputR, float* outputL, float* outputR, int samples);
    void flutter_reverb_native_set_parameter(int param_id, double value);
    double flutter_reverb_native_get_parameter(int param_id);
    void flutter_reverb_native_reset();
    void flutter_reverb_native_dispose();
}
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
    double roomSize = 0.5;
    double damping = 0.5;
    double wetLevel = 0.3;
    double dryLevel = 0.7;
    double sampleRate = 44100.0;
    
    // Native AOT processor - NO MORE DART RUNTIME DEPENDENCY!
    bool nativeProcessorInitialized = false;
};

FlutterReverbProcessor::FlutterReverbProcessor() {
    setControllerClass(kFlutterReverbControllerUID);
    
    // ARCHITECTURE FIXED: Using AOT-compiled native Dart code - NO RUNTIME DEPENDENCY!
    nativeProcessorInitialized = false;
    roomSize = 0.5;
    damping = 0.5;
    wetLevel = 0.3;
    dryLevel = 0.7;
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
    if (nativeProcessorInitialized) {
        flutter_reverb_native_dispose();
        nativeProcessorInitialized = false;
    }
    return AudioEffect::terminate();
}

tresult FlutterReverbProcessor::setActive(TBool state) {
    if (state) {
        // Plugin activated - TRY to initialize native AOT processor and FAIL HARD if it doesn't work
        try {
            flutter_reverb_native_initialize(sampleRate, 512);
            nativeProcessorInitialized = true;
        } catch (const std::exception& e) {
            // FAIL HARD! CRASH THE WHOLE DAW!
            fprintf(stderr, "flutter_reverb CRITICAL FAILURE: AOT processor initialization failed: %s\n", e.what());
            fprintf(stderr, "THIS PLUGIN REQUIRES WORKING AOT COMPILATION!\n");
            fflush(stderr);
            abort(); // CRASH THE DAW - NO SILENT FAILURES!
        }
    } else {
        // Plugin deactivated - reset native processor
        if (nativeProcessorInitialized) {
            try {
                flutter_reverb_native_reset();
            } catch (...) {
                // Even cleanup failures should crash
                abort();
            }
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
                    // Forward parameter changes to native AOT processor
                    if (nativeProcessorInitialized) {
                        flutter_reverb_native_set_parameter(paramQueue->getParameterId(), value);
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
        if (nativeProcessorInitialized && numChannels >= 2) {
            // Process stereo audio through AOT-compiled native Dart code - ZERO FFI OVERHEAD!
            Sample32* inputL = input->channelBuffers32[0];
            Sample32* inputR = input->channelBuffers32[1];
            Sample32* outputL = output->channelBuffers32[0];
            Sample32* outputR = output->channelBuffers32[1];
            
            try {
                flutter_reverb_native_process_stereo(inputL, inputR, outputL, outputR, sampleFrames);
            } catch (const std::exception& e) {
                // FAIL HARD! CRASH THE WHOLE DAW!
                fprintf(stderr, "flutter_reverb CRITICAL FAILURE: Audio processing failed: %s\n", e.what());
                fflush(stderr);
                abort(); // CRASH THE DAW - NO SILENT FAILURES!
            }
        } else {
            // NO FALLBACKS! FAIL HARD! CRASH THE DAW!
            fprintf(stderr, "VST3 PROCESSOR CRITICAL FAILURE: Native AOT processor not initialized or audio is not stereo!\n");
            fprintf(stderr, "nativeProcessorInitialized: %s, numChannels: %d\n", 
                   nativeProcessorInitialized ? "true" : "false", numChannels);
            fflush(stderr);
            abort(); // CRASH THE WHOLE DAW!
        }
    }

    return kResultOk;
}

tresult FlutterReverbProcessor::setState(IBStream* state) {
    if (!state) return kResultFalse;

    // Read parameter values
    int32 bytesRead = 0;
    // Read roomSize
    if (state->read(&roomSize, sizeof(roomSize), &bytesRead) != kResultTrue) return kResultFalse;
    // Read damping
    if (state->read(&damping, sizeof(damping), &bytesRead) != kResultTrue) return kResultFalse;
    // Read wetLevel
    if (state->read(&wetLevel, sizeof(wetLevel), &bytesRead) != kResultTrue) return kResultFalse;
    // Read dryLevel
    if (state->read(&dryLevel, sizeof(dryLevel), &bytesRead) != kResultTrue) return kResultFalse;

    return kResultOk;
}

tresult FlutterReverbProcessor::getState(IBStream* state) {
    if (!state) return kResultFalse;

    // Write parameter values
    int32 bytesWritten = 0;
    // Write roomSize
    if (state->write(&roomSize, sizeof(roomSize), &bytesWritten) != kResultTrue) return kResultFalse;
    // Write damping
    if (state->write(&damping, sizeof(damping), &bytesWritten) != kResultTrue) return kResultFalse;
    // Write wetLevel
    if (state->write(&wetLevel, sizeof(wetLevel), &bytesWritten) != kResultTrue) return kResultFalse;
    // Write dryLevel
    if (state->write(&dryLevel, sizeof(dryLevel), &bytesWritten) != kResultTrue) return kResultFalse;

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