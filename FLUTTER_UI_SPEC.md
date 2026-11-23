# Flutter VST3 UI Integration Specification

## Core Architecture Requirements

### CRITICAL: Same Process/Isolate Execution
**The Flutter UI and Dart audio processing code MUST execute in the SAME process and SAME Dart isolate.** This is non-negotiable for proper VST3 integration.

The existing flutter_vst3 implementation compiles Dart to a separate native executable that communicates via stdin/stdout. This executable should contain the Flutter UI! This process uses IPC so that there is two way communication with C++
