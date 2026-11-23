import 'dart:io';
import 'dart:typed_data';
import 'dart:async';
import 'dart:isolate';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'src/echo_processor.dart';
import 'src/echo_parameters.dart';

const CMD_INIT = 0x01;
const CMD_PROCESS = 0x02;
const CMD_SET_PARAM = 0x03;
const CMD_TERMINATE = 0xFF;

// Global state shared between audio processing and Flutter UI - SAME ISOLATE!
late EchoProcessor globalProcessor;
late EchoParameters globalParameters;
late StreamController<ParameterUpdate> parameterUpdates;

class ParameterUpdate {
  final int id;
  final double value;
  ParameterUpdate(this.id, this.value);
}

/// Main entry point - runs BOTH audio processing AND Flutter UI in SAME process
void main() async {
  // Initialize shared state
  globalProcessor = EchoProcessor();
  globalParameters = EchoParameters();
  parameterUpdates = StreamController<ParameterUpdate>.broadcast();
  
  print('Starting Echo VST3 process with Flutter UI + Audio Processing');
  
  // Start audio processing in background isolate communication
  // But keep everything in the SAME isolate for shared state!
  unawaited(_runAudioProcessingLoop());
  
  // Start Flutter UI in the SAME process/isolate
  runApp(const EchoVSTApp());
}

/// Audio processing loop - runs in SAME isolate, communicates via stdin/stdout
Future<void> _runAudioProcessingLoop() async {
  // CRITICAL: Set binary mode for stdin/stdout IPC
  try {
    stdin.lineMode = false;
  } catch (e) {
    // Ignore if stdin is not a terminal
  }
  
  // Main IPC event loop with VST C++ plugin
  await for (final bytes in stdin) {
    if (bytes.isEmpty) continue;
    
    final buffer = ByteData.view(Uint8List.fromList(bytes).buffer);
    final command = buffer.getUint8(0);
    
    switch (command) {
      case CMD_INIT:
        final sampleRate = buffer.getFloat64(1, Endian.little);
        globalProcessor.initialize(sampleRate, 512);
        stdout.add([CMD_INIT]); // ACK
        await stdout.flush();
        print('Audio processor initialized at ${sampleRate}Hz');
        break;
        
      case CMD_PROCESS:
        final numSamples = buffer.getInt32(1, Endian.little);
        // Read interleaved stereo from C++ VST plugin
        final audioData = Float32List(numSamples * 2);
        for (int i = 0; i < numSamples * 2; i++) {
          audioData[i] = buffer.getFloat32(5 + i * 4, Endian.little);
        }
        
        // Split to L/R
        final inputL = List<double>.generate(numSamples, 
            (i) => audioData[i * 2].toDouble());
        final inputR = List<double>.generate(numSamples, 
            (i) => audioData[i * 2 + 1].toDouble());
        
        final outputL = List<double>.filled(numSamples, 0.0);
        final outputR = List<double>.filled(numSamples, 0.0);
        
        // PROCESS WITH DART CODE - SAME ISOLATE AS UI!
        globalProcessor.processStereo(inputL, inputR, outputL, outputR, globalParameters);
        
        // Send processed audio back to VST plugin via stdout
        final response = ByteData(1 + numSamples * 8);
        response.setUint8(0, CMD_PROCESS);
        for (int i = 0; i < numSamples; i++) {
          response.setFloat32(1 + i * 8, outputL[i], Endian.little);
          response.setFloat32(1 + i * 8 + 4, outputR[i], Endian.little);
        }
        
        stdout.add(response.buffer.asUint8List());
        await stdout.flush();
        break;
        
      case CMD_SET_PARAM:
        final paramId = buffer.getInt32(1, Endian.little);
        final value = buffer.getFloat64(5, Endian.little);
        
        // Update parameters - SHARED WITH UI IN SAME ISOLATE!
        globalParameters.setParameter(paramId, value);
        
        // Notify Flutter UI of parameter change (same isolate!)
        parameterUpdates.add(ParameterUpdate(paramId, value));
        
        stdout.add([CMD_SET_PARAM]); // ACK
        await stdout.flush();
        break;
        
      case CMD_TERMINATE:
        await parameterUpdates.close();
        exit(0);
    }
  }
}

/// Flutter App - runs in SAME process/isolate as audio processing
class EchoVSTApp extends StatelessWidget {
  const EchoVSTApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Echo VST3 - IN-PROCESS UI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const EchoControlPanel(),
    );
  }
}

/// Flutter UI Control Panel - shares state with audio processing
class EchoControlPanel extends StatefulWidget {
  const EchoControlPanel({super.key});

  @override
  State<EchoControlPanel> createState() => _EchoControlPanelState();
}

class _EchoControlPanelState extends State<EchoControlPanel> {
  late StreamSubscription<ParameterUpdate> _parameterSubscription;
  
  @override
  void initState() {
    super.initState();
    
    // Listen for parameter changes from audio processing - SAME ISOLATE!
    _parameterSubscription = parameterUpdates.stream.listen((update) {
      if (mounted) {
        setState(() {
          // Parameters automatically updated since it's the same object reference
        });
      }
    });
  }
  
  @override
  void dispose() {
    _parameterSubscription.cancel();
    super.dispose();
  }
  
  void _updateParameter(int paramId, double value) {
    // Update shared parameters directly - SAME ISOLATE!
    setState(() {
      globalParameters.setParameter(paramId, value);
    });
    
    // Note: In a real implementation, you might want to send parameter 
    // changes back to the VST host, but that requires more complex IPC
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A1A),
      appBar: AppBar(
        title: const Text('Echo VST3 - Same Process/Isolate'),
        backgroundColor: const Color(0xFF16213E),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            colors: [
              Color(0xFF1A1A2E),
              Color(0xFF0A0A1A),
            ],
          ),
        ),
        child: Center(
          child: Container(
            width: 520,
            height: 380,
            decoration: BoxDecoration(
              color: const Color(0xFF16213E).withAlpha(230),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.cyan.withAlpha(77),
                width: 1,
              ),
            ),
            child: Column(
              children: [
                // Header
                Container(
                  height: 80,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                    gradient: LinearGradient(
                      colors: [
                        Colors.cyan.withAlpha(38),
                        Colors.blue.withAlpha(38),
                      ],
                    ),
                  ),
                  child: const Center(
                    child: Text(
                      'ECHO FX - IN-PROCESS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w300,
                        letterSpacing: 6,
                      ),
                    ),
                  ),
                ),
                
                const SizedBox(height: 30),
                
                // Parameter controls accessing shared state
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildKnob('Delay', 0, globalParameters.delayTime, Colors.cyan),
                      _buildKnob('Feedback', 1, globalParameters.feedback, Colors.purple),
                      _buildKnob('Mix', 2, globalParameters.mix, Colors.orange),
                    ],
                  ),
                ),
                
                const SizedBox(height: 30),
                
                // Status indicator
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.green.withAlpha(26),
                    border: Border.all(color: Colors.green.withAlpha(128)),
                  ),
                  child: const Text(
                    '✓ Flutter UI + Dart Audio in SAME Process/Isolate',
                    style: TextStyle(
                      color: Colors.green,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildKnob(String label, int paramId, double value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 16),
        
        GestureDetector(
          onPanUpdate: (details) {
            final delta = -details.delta.dy / 120;
            final newValue = (value + delta).clamp(0.0, 1.0);
            _updateParameter(paramId, newValue);
          },
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF2A2A3A),
                  const Color(0xFF1A1A2A),
                ],
              ),
              border: Border.all(
                color: color.withAlpha(77),
                width: 2,
              ),
            ),
            child: Center(
              child: Text(
                '${(value * 100).toStringAsFixed(0)}%',
                style: TextStyle(
                  color: color,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}