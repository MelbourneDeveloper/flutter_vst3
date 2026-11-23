import 'echo_parameters.dart';

/// Simple echo/delay effect processor that FAILS HARD without parameters
class EchoProcessor {
  static const int _delayBufferSize = 132300; // ~3 seconds at 44.1kHz
  
  final List<double> _delayBufferL = List.filled(_delayBufferSize, 0.0);
  final List<double> _delayBufferR = List.filled(_delayBufferSize, 0.0);
  int _writeIndex = 0;
  
  double _sampleRate = 44100.0;
  bool _initialized = false;

  /// Initialize the echo processor
  void initialize(double sampleRate, int maxBlockSize) {
    _sampleRate = sampleRate;
    _initialized = true;
  }

  /// Process stereo audio block with parameters-driven echo that FAILS HARD
  void processStereo(List<double> inputL, List<double> inputR, 
                    List<double> outputL, List<double> outputR, 
                    EchoParameters parameters) {
    if (!_initialized) {
      throw StateError('ECHO PROCESSOR FAILURE: Not initialized! Cannot process audio without initialization!');
    }
    
    if (inputL.length != inputR.length || outputL.length != inputL.length || outputR.length != inputL.length) {
      throw ArgumentError('ECHO PROCESSOR FAILURE: Buffer length mismatch! All buffers must have the same length!');
    }
    
    // Convert normalized parameters to actual values
    final delayTime = parameters.delayTime; // 0.0 to 1.0 -> 0ms to 1000ms  
    final feedback = parameters.feedback;   // 0.0 to 1.0 -> 0% to 100%
    final mix = parameters.mix;             // 0.0 to 1.0 -> 0% to 100%
    final bypass = parameters.bypass;       // 0.0 = active, 1.0 = bypassed
    
    // If bypassed, pass through with EXTREME amplification to make it obvious
    if (bypass > 0.5) {
      for (int i = 0; i < inputL.length; i++) {
        // AMPLIFY THE SIGNAL to make bypass obvious
        outputL[i] = inputL[i] * 3.0;
        outputR[i] = inputR[i] * 3.0;
        // Add NOISE to make it obvious we're in bypass mode
        if (i % 50 == 0) {
          outputL[i] += 0.2;
          outputR[i] -= 0.2;
        }
      }
      return;
    }
    
    // Calculate delay in samples (scale from 0-1 to 10ms-1000ms for EXTREME range)
    final delayMs = 10.0 + (delayTime * 990.0); // 10ms to 1000ms range
    final delayInSamples = (delayMs * _sampleRate / 1000.0).round().clamp(1, _delayBufferSize - 1);
    
    // Scale feedback (make it MORE aggressive)
    final feedbackAmount = feedback * 0.98; // Max 98% to prevent complete runaway
    
    // Scale wet/dry mix 
    final wetLevel = mix * 3.0; // Amplified wet signal for obvious effect
    final dryLevel = (1.0 - mix) * 0.3; // Reduce dry signal as mix increases
    
    for (int i = 0; i < inputL.length; i++) {
      // Calculate read index for delay
      final readIndex = (_writeIndex - delayInSamples + _delayBufferSize) % _delayBufferSize;
      
      // Add multiple delay taps for MORE CHAOS
      final readIndex2 = (_writeIndex - (delayInSamples ~/ 2) + _delayBufferSize) % _delayBufferSize;
      final readIndex3 = (_writeIndex - (delayInSamples ~/ 3) + _delayBufferSize) % _delayBufferSize;
      
      // Get delayed samples from multiple taps
      final delayedL = _delayBufferL[readIndex];
      final delayedR = _delayBufferR[readIndex];
      final delayedL2 = _delayBufferL[readIndex2] * 0.7;
      final delayedR2 = _delayBufferR[readIndex2] * 0.7;
      final delayedL3 = _delayBufferL[readIndex3] * 0.4;
      final delayedR3 = _delayBufferR[readIndex3] * 0.4;
      
      // Combine all delay taps
      final totalDelayedL = delayedL + delayedL2 + delayedL3;
      final totalDelayedR = delayedR + delayedR2 + delayedR3;
      
      // Apply feedback with saturation
      final saturatedFeedbackL = _softSaturate(totalDelayedL * feedbackAmount);
      final saturatedFeedbackR = _softSaturate(totalDelayedR * feedbackAmount);
      
      // Write input + feedback to delay buffer
      _delayBufferL[_writeIndex] = inputL[i] + saturatedFeedbackL;
      _delayBufferR[_writeIndex] = inputR[i] + saturatedFeedbackR;
      
      // EXTREME cross-channel bleeding for more chaos
      final wetL = (totalDelayedL * wetLevel) + (totalDelayedR * wetLevel * 0.6);
      final wetR = (totalDelayedR * wetLevel) + (totalDelayedL * wetLevel * 0.6);
      
      // Add periodic NOISE bursts to make the effect UNMISTAKABLE
      final noiseL = ((i + _writeIndex) % 73 == 0) ? 0.15 * mix : 0.0;
      final noiseR = ((i + _writeIndex) % 79 == 0) ? -0.15 * mix : 0.0;
      
      // Mix dry and wet with EXTREME output
      var finalL = (inputL[i] * dryLevel) + wetL + noiseL;
      var finalR = (inputR[i] * dryLevel) + wetR + noiseR;
      
      // Hard limiting to prevent damage but keep it AGGRESSIVE
      finalL = finalL.clamp(-0.95, 0.95);
      finalR = finalR.clamp(-0.95, 0.95);
      
      outputL[i] = finalL;
      outputR[i] = finalR;
      
      // Advance write index
      _writeIndex = (_writeIndex + 1) % _delayBufferSize;
    }
  }
  
  /// Soft saturation for controlled aggression
  double _softSaturate(double x) {
    return x > 1.0 ? 1.0 - (1.0 / (x + 1.0)) :
           x < -1.0 ? -1.0 + (1.0 / (-x + 1.0)) : x;
  }

  /// Reset delay buffers
  void reset() {
    _delayBufferL.fillRange(0, _delayBufferSize, 0.0);
    _delayBufferR.fillRange(0, _delayBufferSize, 0.0);
    _writeIndex = 0;
  }

  /// Dispose resources
  void dispose() {
    _initialized = false;
    reset();
  }
}