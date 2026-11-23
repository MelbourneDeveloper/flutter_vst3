/// Main entry point for Echo VST3 plugin - FAILS HARD if callbacks not registered
/// 
/// This file provides the entry point that registers the echo processor
/// with the VST3 bridge, enabling the pure Dart echo processor to be
/// called from the VST3 plugin.

import 'package:dart_vst3_bridge/dart_vst3_bridge.dart';
import 'src/echo_vst3_processor.dart';

/// Initialize the Echo plugin
/// This MUST be called when the VST3 plugin is loaded or the plugin will FAIL HARD
void main() {
  try {
    // Register the echo processor with the VST3 bridge
    VST3Bridge.registerProcessor(EchoVST3Processor());
    
    // CRITICAL: Register VST3 callbacks with C++ layer - PLUGIN WILL NOT WORK WITHOUT THIS!
    registerVST3Callbacks(pluginId: 'echo');
    
    print('Echo plugin initialization SUCCESS - callbacks registered');
  } catch (e, stackTrace) {
    print('FATAL ECHO PLUGIN INITIALIZATION FAILURE!');
    print('Error: $e');
    print('Stack trace: $stackTrace');
    throw StateError('Echo plugin failed to initialize: $e');
  }
}

/// Entry point called from C++ when VST3 plugin initializes
/// This ensures the Dart VM and processor are properly set up
void initializeDartEcho() {
  main();
}