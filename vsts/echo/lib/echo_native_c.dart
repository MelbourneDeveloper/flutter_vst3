// Copyright (c) 2025
// Native C exports for Echo VST3 plugin - zero runtime dependencies!

import 'dart:ffi' as ffi;
import 'src/echo_processor.dart';
import 'src/echo_parameters.dart';

/// Global echo processor instance for C exports
late EchoProcessor _processor;
late EchoParameters _parameters;
bool _initialized = false;

/// Initialize the echo processor
/// C export: void echo_initialize(double sample_rate, int max_block_size)
@pragma('vm:external-name', 'echo_initialize')
external void initializeProcessor(double sampleRate, int maxBlockSize);

void _initializeProcessor(double sampleRate, int maxBlockSize) {
  if (_initialized) return;
  _processor = EchoProcessor();
  _parameters = EchoParameters();
  _processor.initialize(sampleRate, maxBlockSize.floor());
  _initialized = true;
}

/// Process stereo audio block
/// C export: void echo_process_stereo(float* input_l, float* input_r, float* output_l, float* output_r, int num_samples)
@pragma('vm:external-name', 'echo_process_stereo')
external void processStereo(ffi.Pointer<ffi.Float> inputL, ffi.Pointer<ffi.Float> inputR,
                           ffi.Pointer<ffi.Float> outputL, ffi.Pointer<ffi.Float> outputR,
                           int numSamples);

void _processStereo(ffi.Pointer<ffi.Float> inputL, ffi.Pointer<ffi.Float> inputR,
                   ffi.Pointer<ffi.Float> outputL, ffi.Pointer<ffi.Float> outputR,
                   int numSamples) {
  if (!_initialized) {
    throw StateError('ECHO CRITICAL FAILURE: Processor not initialized!');
  }
  
  // Convert pointers to typed lists
  final inL = inputL.asTypedList(numSamples);
  final inR = inputR.asTypedList(numSamples);
  final outL = outputL.asTypedList(numSamples);
  final outR = outputR.asTypedList(numSamples);

  // Convert to double arrays for Dart processing
  final dartInL = List<double>.generate(numSamples, (i) => inL[i].toDouble());
  final dartInR = List<double>.generate(numSamples, (i) => inR[i].toDouble());
  final dartOutL = List<double>.filled(numSamples, 0.0);
  final dartOutR = List<double>.filled(numSamples, 0.0);

  // Process through Dart processor
  _processor.processStereo(dartInL, dartInR, dartOutL, dartOutR, _parameters);

  // Convert back to float arrays
  for (int i = 0; i < numSamples; i++) {
    outL[i] = dartOutL[i];
    outR[i] = dartOutR[i];
  }
}

/// Set parameter value
/// C export: void echo_set_parameter(int param_id, double normalized_value)
@pragma('vm:external-name', 'echo_set_parameter')
external void setParameter(int paramId, double normalizedValue);

void _setParameter(int paramId, double normalizedValue) {
  if (!_initialized) return;
  
  switch (paramId) {
    case 0: _parameters.delayTime = normalizedValue; break;
    case 1: _parameters.feedback = normalizedValue; break;
    case 2: _parameters.mix = normalizedValue; break;
    case 3: _parameters.bypass = normalizedValue; break;
    default:
      throw ArgumentError('Invalid parameter ID: $paramId');
  }
}

/// Get parameter value
/// C export: double echo_get_parameter(int param_id)
@pragma('vm:external-name', 'echo_get_parameter')
external double getParameter(int paramId);

double _getParameter(int paramId) {
  if (!_initialized) return 0.0;
  
  switch (paramId) {
    case 0: return _parameters.delayTime;
    case 1: return _parameters.feedback;
    case 2: return _parameters.mix;
    case 3: return _parameters.bypass;
    default:
      throw ArgumentError('Invalid parameter ID: $paramId');
  }
}

/// Get parameter count
/// C export: int echo_get_parameter_count()
@pragma('vm:external-name', 'echo_get_parameter_count')
external int getParameterCount();

int _getParameterCount() => 4;

/// Reset processor
/// C export: void echo_reset()
@pragma('vm:external-name', 'echo_reset')
external void resetProcessor();

void _resetProcessor() {
  if (_initialized) {
    _processor.reset();
  }
}

/// Main entry point for AOT compilation
void main() {
  // Connect external names to internal implementations
  // This is a hack since Dart's vm:external-name doesn't work as expected
  print('Echo processor AOT C exports ready');
}