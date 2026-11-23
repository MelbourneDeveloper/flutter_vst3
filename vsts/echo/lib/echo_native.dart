import 'dart:ffi' as ffi;
import 'src/echo_processor.dart';
import 'src/echo_parameters.dart';

/// Global echo processor instance for native calls
late EchoProcessor _processor;
late EchoParameters _parameters;

/// Initialize the echo processor
/// Called from C++: void echo_initialize(double sample_rate, int max_block_size)
void initializeProcessor(double sampleRate, int maxBlockSize) {
  _processor = EchoProcessor();
  _parameters = EchoParameters();
  _processor.initialize(sampleRate, maxBlockSize);
}

/// Process stereo audio block
/// Called from C++: void echo_process_stereo(float* inputL, float* inputR, float* outputL, float* outputR, int samples)
void processStereoNative(ffi.Pointer<ffi.Float> inputL, ffi.Pointer<ffi.Float> inputR,
                        ffi.Pointer<ffi.Float> outputL, ffi.Pointer<ffi.Float> outputR,
                        int numSamples) {
  // Convert pointers to Dart lists
  final inL = inputL.asTypedList(numSamples);
  final inR = inputR.asTypedList(numSamples);
  final outL = outputL.asTypedList(numSamples);
  final outR = outputR.asTypedList(numSamples);

  // Convert float arrays to double arrays for processing
  final dartInL = List<double>.generate(numSamples, (i) => inL[i].toDouble());
  final dartInR = List<double>.generate(numSamples, (i) => inR[i].toDouble());
  final dartOutL = List<double>.filled(numSamples, 0.0);
  final dartOutR = List<double>.filled(numSamples, 0.0);

  // Process through Dart processor
  _processor.processStereo(dartInL, dartInR, dartOutL, dartOutR, _parameters);

  // Convert back to C float arrays
  for (int i = 0; i < numSamples; i++) {
    outL[i] = dartOutL[i];
    outR[i] = dartOutR[i];
  }
}

/// Set parameter value
/// Called from C++: void echo_set_parameter(int param_id, double normalized_value)
void setParameter(int paramId, double normalizedValue) {
  switch (paramId) {
    case 0: _parameters.delayTime = normalizedValue; break;
    case 1: _parameters.feedback = normalizedValue; break;
    case 2: _parameters.mix = normalizedValue; break;
    case 3: _parameters.bypass = normalizedValue; break;
    default:
      throw ArgumentError('ECHO PARAMETER FAILURE: Invalid parameter ID: $paramId');
  }
}

/// Get parameter value
/// Called from C++: double echo_get_parameter(int param_id)
double getParameter(int paramId) {
  switch (paramId) {
    case 0: return _parameters.delayTime;
    case 1: return _parameters.feedback;
    case 2: return _parameters.mix;
    case 3: return _parameters.bypass;
    default:
      throw ArgumentError('ECHO PARAMETER FAILURE: Invalid parameter ID: $paramId');
  }
}

/// Get parameter count
/// Called from C++: int echo_get_parameter_count()
int getParameterCount() => 4;

/// Reset processor
/// Called from C++: void echo_reset()
void resetProcessor() {
  _processor.reset();
}

/// Dispose processor
/// Called from C++: void echo_dispose()
void disposeProcessor() {
  _processor.dispose();
}

/// Main entry point for AOT compilation
void main() {
  // Initialize with default values
  initializeProcessor(44100.0, 1024);
  print('Echo processor AOT-compiled and ready');
}