import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_vst3/flutter_vst3.dart';
import 'src/echo_processor.dart';
import 'src/echo_parameters.dart';
import 'src/echo_vst3_processor.dart';
import 'ui/echo_ui.dart';

// Binary IPC command codes for audio processing AND UI commands
const cmdInit = 0x01;
const cmdProcess = 0x02;
const cmdSetParam = 0x03;
const cmdTerminate = 0xFF;

// Binary UI command codes (ALL BINARY IPC!)
const cmdInitUI = 0x10;
const cmdResize = 0x11;
const cmdGetWindow = 0x12;

void main(List<String> args) async {
  // Check for UI flag - CRITICAL: Same process/isolate for UI and audio
  if (args.contains('--ui')) {
    await runFlutterUI();
    return;
  }
  
  await runAudioProcessor();
}

/// Run Flutter UI in same process/isolate as audio processing
/// CRITICAL: This process contains BOTH UI AND audio processing as per spec
/// Follows VST3 distributed architecture with IPC communication to C++ controller
Future<void> runFlutterUI() async {
  // SAME PROCESS/ISOLATE: Register BOTH VST3 processor AND Flutter UI
  final processor = EchoVST3Processor();
  VST3Bridge.registerProcessor(processor);
  
  // Initialize audio processor for same-process execution
  final audioProcessor = EchoProcessor();
  final parameters = EchoParameters();
  
  // Start UNIFIED IPC listener handling BOTH UI commands AND audio processing
  _startUnifiedIPCListener(audioProcessor, parameters);
  
  // Launch Flutter app (runs in SAME process as audio processing)
  runApp(MaterialApp(
    title: 'Echo VST3',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      useMaterial3: true,
    ),
    home: const EchoUI(),
    debugShowCheckedModeBanner: false,
  ));
}

/// UNIFIED BINARY IPC listener handling BOTH UI commands AND audio processing  
/// CRITICAL: Same process/isolate contains UI AND audio as per spec
/// ALL COMMUNICATION IS BINARY IPC as per spec requirements
void _startUnifiedIPCListener(EchoProcessor audioProcessor, EchoParameters parameters) {
  // Set binary mode for ALL commands (audio + UI)
  try {
    stdin.lineMode = false;
  } catch (e) {
    // Ignore if stdin is not a terminal
  }
  
  // Listen for ALL BINARY commands (audio processing AND UI commands)
  stdin.listen((bytes) async {
    if (bytes.isEmpty) return;
    
    // ALL commands are binary - no text commands!
    await _handleBinaryCommand(bytes, audioProcessor, parameters);
  });
}

/// Handle ALL BINARY commands (BOTH audio processing AND UI commands)
/// CRITICAL: Same process/isolate handles BOTH audio and UI via binary IPC
Future<void> _handleBinaryCommand(List<int> bytes, EchoProcessor processor, EchoParameters parameters) async {
  final buffer = ByteData.view(Uint8List.fromList(bytes).buffer);
  final command = buffer.getUint8(0);
  
  switch (command) {
    // Audio processing commands
    case cmdInit:
      final sampleRate = buffer.getFloat64(1, Endian.little);
      processor.initialize(sampleRate, 512);
      stdout.add([cmdInit]); // ACK
      await stdout.flush();
      break;
      
    case cmdProcess:
      final numSamples = buffer.getInt32(1, Endian.little);
      // Read interleaved stereo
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
      
      // PROCESS AUDIO IN SAME PROCESS AS UI
      processor.processStereo(inputL, inputR, outputL, outputR, parameters);
      
      // Send back interleaved
      final response = ByteData(1 + numSamples * 8);
      response.setUint8(0, cmdProcess);
      for (int i = 0; i < numSamples; i++) {
        response.setFloat32(1 + i * 8, outputL[i], Endian.little);
        response.setFloat32(1 + i * 8 + 4, outputR[i], Endian.little);
      }
      
      stdout.add(response.buffer.asUint8List());
      await stdout.flush();
      break;
      
    case cmdSetParam:
      final paramId = buffer.getInt32(1, Endian.little);
      final value = buffer.getFloat64(5, Endian.little);
      parameters.setParameter(paramId, value);
      stdout.add([cmdSetParam]); // ACK
      await stdout.flush();
      break;
    
    // UI control commands (ALL BINARY!)  
    case cmdInitUI:
      _handleInitUI();
      break;
      
    case cmdResize:
      final width = buffer.getInt32(1, Endian.little);
      final height = buffer.getInt32(5, Endian.little);
      _handleResize(width, height);
      break;
      
    case cmdGetWindow:
      _sendWindowHandle();
      break;
      
    case cmdTerminate:
      exit(0);
  }
}

void _handleInitUI() {
  // UI initialization complete - send BINARY confirmation to C++ controller
  stdout.add([cmdInitUI]); // Binary ACK
  stdout.flush();
}

void _handleResize(int width, int height) {
  // Handle window resize - would update Flutter window size
  // Send BINARY confirmation with dimensions
  final response = ByteData(9);
  response.setUint8(0, cmdResize);
  response.setInt32(1, width, Endian.little);
  response.setInt32(5, height, Endian.little);
  stdout.add(response.buffer.asUint8List());
  stdout.flush();
}

void _sendWindowHandle() {
  // Send native window handle to C++ controller for embedding (BINARY)
  // Platform-specific implementation required
  final response = ByteData(9);
  response.setUint8(0, cmdGetWindow);
  response.setInt64(1, 0x12345678, Endian.little); // Stub - would send real handle
  stdout.add(response.buffer.asUint8List());
  stdout.flush();
}

/// Run audio processing loop (existing stdin/stdout communication)
Future<void> runAudioProcessor() async {
  final processor = EchoProcessor();
  final parameters = EchoParameters();
  
  // CRITICAL: Set binary mode (only if stdin is a terminal)
  try {
    stdin.lineMode = false;
  } catch (e) {
    // Ignore error if stdin is not a terminal (e.g., when piped)
  }
  
  // Main event loop
  await for (final bytes in stdin) {
    if (bytes.isEmpty) continue;
    
    final buffer = ByteData.view(Uint8List.fromList(bytes).buffer);
    final command = buffer.getUint8(0);
    
    switch (command) {
      case cmdInit:
        final sampleRate = buffer.getFloat64(1, Endian.little);
        processor.initialize(sampleRate, 512);
        stdout.add([cmdInit]); // ACK
        await stdout.flush();
        break;
        
      case cmdProcess:
        final numSamples = buffer.getInt32(1, Endian.little);
        // Read interleaved stereo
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
        
        // PROCESS WITH YOUR DART CODE!
        processor.processStereo(inputL, inputR, outputL, outputR, parameters);
        
        // Send back interleaved
        final response = ByteData(1 + numSamples * 8);
        response.setUint8(0, cmdProcess);
        for (int i = 0; i < numSamples; i++) {
          response.setFloat32(1 + i * 8, outputL[i], Endian.little);
          response.setFloat32(1 + i * 8 + 4, outputR[i], Endian.little);
        }
        
        stdout.add(response.buffer.asUint8List());
        await stdout.flush();
        break;
        
      case cmdSetParam:
        final paramId = buffer.getInt32(1, Endian.little);
        final value = buffer.getFloat64(5, Endian.little);
        parameters.setParameter(paramId, value);
        stdout.add([cmdSetParam]); // ACK
        await stdout.flush();
        break;
        
      case cmdTerminate:
        exit(0);
    }
  }
}