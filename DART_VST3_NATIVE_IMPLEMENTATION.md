# DART TO NATIVE VST3 PLUGIN IMPLEMENTATION GUIDE

## THE FUCKING PROBLEM
- Dart AOT snapshots (`.aot` files) are **NOT SHARED LIBRARIES** - they're Dart bytecode that needs runtime
- `dlopen()` **CANNOT** load `.aot` files - they're not ELF/Mach-O objects
- We need **ZERO DART RUNTIME** in the VST3
- Current architecture is **BROKEN** - trying to load AOT with `dlopen()` which is **IMPOSSIBLE**

## THE SOLUTION: NATIVE EXECUTABLE WITH IPC

### Architecture That Actually Works

```
┌─────────────────────────────┐          ┌──────────────────────────────┐
│     VST3 Plugin (C++)       │  Binary  │  Dart Native Executable      │
│                             │ Messages │   (ACTUAL MACHINE CODE)      │
├─────────────────────────────┤ <======> ├──────────────────────────────┤
│ • Spawns echo_processor exe │  Pipes/  │ • Compiled with dart compile │
│ • Sends audio buffers       │  Shared  │   exe                        │
│ • Receives processed audio  │  Memory  │ • Runs as separate process   │
│ • Manages parameters        │          │ • Pure native machine code   │
│ • ZERO DART RUNTIME         │          │ • NO RUNTIME DEPENDENCIES    │
└─────────────────────────────┘          └──────────────────────────────┘
```

## IMPLEMENTATION STEPS

### 1. Create Dart Native Executable

**File:** `vsts/echo/lib/echo_processor_exe.dart`

This is a standalone Dart program that:
- Reads binary messages from stdin
- Processes audio using your Dart algorithm
- Writes processed audio to stdout
- **Compiles to NATIVE MACHINE CODE** with `dart compile exe`

```dart
import 'dart:io';
import 'dart:typed_data';
import 'src/echo_processor.dart';
import 'src/echo_parameters.dart';

const CMD_INIT = 0x01;
const CMD_PROCESS = 0x02;
const CMD_SET_PARAM = 0x03;
const CMD_TERMINATE = 0xFF;

void main() async {
  final processor = EchoProcessor();
  final parameters = EchoParameters();
  
  // CRITICAL: Set binary mode
  stdin.lineMode = false;
  
  // Main event loop
  await for (final bytes in stdin) {
    if (bytes.isEmpty) continue;
    
    final buffer = ByteData.view(Uint8List.fromList(bytes).buffer);
    final command = buffer.getUint8(0);
    
    switch (command) {
      case CMD_INIT:
        final sampleRate = buffer.getFloat64(1, Endian.little);
        processor.initialize(sampleRate, 512);
        stdout.add([CMD_INIT]); // ACK
        await stdout.flush();
        break;
        
      case CMD_PROCESS:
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
        parameters.setParameter(paramId, value);
        stdout.add([CMD_SET_PARAM]); // ACK
        await stdout.flush();
        break;
        
      case CMD_TERMINATE:
        exit(0);
    }
  }
}
```

### 2. Replace the Broken Native Processor

**File:** `vsts/echo/generated/echo_processor_native.cpp`

```cpp
// WORKING NATIVE PROCESSOR - NO AOT BULLSHIT!
#include <iostream>
#include <stdexcept>
#include <vector>
#include <cstring>
#include <thread>
#include <mutex>

#ifdef _WIN32
    #include <windows.h>
#else
    #include <unistd.h>
    #include <sys/wait.h>
#endif

constexpr uint8_t CMD_INIT = 0x01;
constexpr uint8_t CMD_PROCESS = 0x02;
constexpr uint8_t CMD_SET_PARAM = 0x03;
constexpr uint8_t CMD_TERMINATE = 0xFF;

class EchoNativeProcessor {
private:
    FILE* to_dart = nullptr;
    FILE* from_dart = nullptr;
    bool initialized = false;
    std::mutex io_mutex;
    
#ifdef _WIN32
    HANDLE hProcess = NULL;
#else
    pid_t child_pid = -1;
#endif

public:
    void initialize(double sampleRate, int maxBlockSize) {
        if (initialized) return;
        
        // SPAWN THE DART EXECUTABLE
#ifdef _WIN32
        // Windows implementation
        SECURITY_ATTRIBUTES sa;
        sa.nLength = sizeof(SECURITY_ATTRIBUTES);
        sa.bInheritHandle = TRUE;
        sa.lpSecurityDescriptor = NULL;
        
        HANDLE stdin_r, stdin_w, stdout_r, stdout_w;
        CreatePipe(&stdin_r, &stdin_w, &sa, 0);
        CreatePipe(&stdout_r, &stdout_w, &sa, 0);
        SetHandleInformation(stdin_w, HANDLE_FLAG_INHERIT, 0);
        SetHandleInformation(stdout_r, HANDLE_FLAG_INHERIT, 0);
        
        STARTUPINFO si = {0};
        si.cb = sizeof(STARTUPINFO);
        si.hStdInput = stdin_r;
        si.hStdOutput = stdout_w;
        si.hStdError = stdout_w;
        si.dwFlags = STARTF_USESTDHANDLES;
        
        PROCESS_INFORMATION pi;
        if (!CreateProcess("echo_processor.exe", NULL, NULL, NULL, 
                          TRUE, 0, NULL, NULL, &si, &pi)) {
            throw std::runtime_error("FAILED TO START echo_processor.exe!");
        }
        
        hProcess = pi.hProcess;
        CloseHandle(pi.hThread);
        CloseHandle(stdin_r);
        CloseHandle(stdout_w);
        
        to_dart = _fdopen(_open_osfhandle((intptr_t)stdin_w, 0), "wb");
        from_dart = _fdopen(_open_osfhandle((intptr_t)stdout_r, 0), "rb");
#else
        // Unix implementation with bidirectional pipe
        int to_child[2], from_child[2];
        if (pipe(to_child) == -1 || pipe(from_child) == -1) {
            throw std::runtime_error("FAILED TO CREATE PIPES!");
        }
        
        child_pid = fork();
        if (child_pid == -1) {
            throw std::runtime_error("FAILED TO FORK!");
        }
        
        if (child_pid == 0) {
            // Child process
            dup2(to_child[0], STDIN_FILENO);
            dup2(from_child[1], STDOUT_FILENO);
            close(to_child[0]);
            close(to_child[1]);
            close(from_child[0]);
            close(from_child[1]);
            
            execl("./echo_processor", "echo_processor", nullptr);
            exit(1); // exec failed
        }
        
        // Parent process
        close(to_child[0]);
        close(from_child[1]);
        to_dart = fdopen(to_child[1], "wb");
        from_dart = fdopen(from_child[0], "rb");
#endif
        
        // Send init command
        uint8_t init_msg[9];
        init_msg[0] = CMD_INIT;
        memcpy(&init_msg[1], &sampleRate, sizeof(double));
        
        fwrite(init_msg, 1, 9, to_dart);
        fflush(to_dart);
        
        // Wait for ACK
        uint8_t ack;
        if (fread(&ack, 1, 1, from_dart) != 1 || ack != CMD_INIT) {
            throw std::runtime_error("DART PROCESS FAILED TO INITIALIZE!");
        }
        
        initialized = true;
    }
    
    void processStereo(float* inputL, float* inputR, 
                      float* outputL, float* outputR, int numSamples) {
        if (!initialized) {
            throw std::runtime_error("NOT INITIALIZED!");
        }
        
        std::lock_guard<std::mutex> lock(io_mutex);
        
        // Create message
        size_t msg_size = 5 + numSamples * 8;
        std::vector<uint8_t> message(msg_size);
        
        message[0] = CMD_PROCESS;
        memcpy(&message[1], &numSamples, sizeof(int32_t));
        
        // Interleave audio
        float* data = (float*)&message[5];
        for (int i = 0; i < numSamples; i++) {
            data[i * 2] = inputL[i];
            data[i * 2 + 1] = inputR[i];
        }
        
        // Send to Dart
        if (fwrite(message.data(), 1, msg_size, to_dart) != msg_size) {
            throw std::runtime_error("FAILED TO SEND AUDIO TO DART!");
        }
        fflush(to_dart);
        
        // Read response
        uint8_t response_cmd;
        if (fread(&response_cmd, 1, 1, from_dart) != 1 || response_cmd != CMD_PROCESS) {
            throw std::runtime_error("INVALID RESPONSE FROM DART!");
        }
        
        // Read processed audio
        std::vector<float> processed(numSamples * 2);
        if (fread(processed.data(), sizeof(float), numSamples * 2, from_dart) != numSamples * 2) {
            throw std::runtime_error("FAILED TO READ PROCESSED AUDIO!");
        }
        
        // De-interleave
        for (int i = 0; i < numSamples; i++) {
            outputL[i] = processed[i * 2];
            outputR[i] = processed[i * 2 + 1];
        }
    }
    
    void setParameter(int paramId, double value) {
        if (!initialized) return;
        
        uint8_t msg[13];
        msg[0] = CMD_SET_PARAM;
        memcpy(&msg[1], &paramId, sizeof(int32_t));
        memcpy(&msg[5], &value, sizeof(double));
        
        fwrite(msg, 1, 13, to_dart);
        fflush(to_dart);
        
        uint8_t ack;
        fread(&ack, 1, 1, from_dart);
    }
    
    void reset() {
        // Implemented if needed
    }
    
    void dispose() {
        if (!initialized) return;
        
        uint8_t term = CMD_TERMINATE;
        fwrite(&term, 1, 1, to_dart);
        fflush(to_dart);
        
        fclose(to_dart);
        fclose(from_dart);
        
#ifdef _WIN32
        WaitForSingleObject(hProcess, 5000);
        CloseHandle(hProcess);
#else
        int status;
        waitpid(child_pid, &status, 0);
#endif
        
        initialized = false;
    }
    
    ~EchoNativeProcessor() {
        dispose();
    }
};

// Global instance
static EchoNativeProcessor* g_processor = nullptr;

// C interface
extern "C" {
    void echo_native_initialize(double sample_rate, int max_block_size) {
        try {
            if (!g_processor) g_processor = new EchoNativeProcessor();
            g_processor->initialize(sample_rate, max_block_size);
        } catch (const std::exception& e) {
            fprintf(stderr, "ECHO NATIVE FAILURE: %s\n", e.what());
            abort(); // FAIL HARD!
        }
    }
    
    void echo_native_process_stereo(float* inputL, float* inputR,
                                   float* outputL, float* outputR, int samples) {
        try {
            if (!g_processor) throw std::runtime_error("NOT INITIALIZED!");
            g_processor->processStereo(inputL, inputR, outputL, outputR, samples);
        } catch (const std::exception& e) {
            fprintf(stderr, "ECHO NATIVE FAILURE: %s\n", e.what());
            abort(); // FAIL HARD!
        }
    }
    
    void echo_native_set_parameter(int param_id, double value) {
        if (g_processor) g_processor->setParameter(param_id, value);
    }
    
    double echo_native_get_parameter(int param_id) {
        return 0.0; // Implement if needed
    }
    
    void echo_native_reset() {
        if (g_processor) g_processor->reset();
    }
    
    void echo_native_dispose() {
        if (g_processor) {
            g_processor->dispose();
            delete g_processor;
            g_processor = nullptr;
        }
    }
}
```

### 3. Fix the CMake Build

**Update:** `dart_vst3_bridge/native/cmake/VST3Bridge.cmake`

```cmake
# COMPILE DART TO NATIVE EXECUTABLE - NOT AOT!
set(DART_EXE_SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/lib/${target_name}_processor_exe.dart")

if(EXISTS ${DART_EXE_SOURCE})
    set(DART_EXE_OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/${target_name}_processor")
    if(WIN32)
        set(DART_EXE_OUTPUT "${DART_EXE_OUTPUT}.exe")
    endif()
    
    message(STATUS "Compiling Dart to NATIVE EXECUTABLE: ${DART_EXE_SOURCE}")
    
    # Compile Dart to native executable at configure time
    execute_process(
        COMMAND ${DART_EXECUTABLE} compile exe 
                ${DART_EXE_SOURCE} 
                -o ${DART_EXE_OUTPUT}
                --verbose
        RESULT_VARIABLE DART_COMPILE_RESULT
        OUTPUT_VARIABLE DART_COMPILE_OUTPUT
        ERROR_VARIABLE DART_COMPILE_ERROR
        WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}
    )
    
    if(NOT DART_COMPILE_RESULT EQUAL 0)
        message(FATAL_ERROR "FAILED TO COMPILE DART TO NATIVE: ${DART_COMPILE_ERROR}")
    endif()
    
    message(STATUS "Successfully compiled Dart to native executable: ${DART_EXE_OUTPUT}")
    
    # Copy executable to VST3 bundle
    if(SMTG_MAC)
        add_custom_command(TARGET ${target_name} POST_BUILD
            COMMAND ${CMAKE_COMMAND} -E copy
                    ${DART_EXE_OUTPUT}
                    $<TARGET_BUNDLE_DIR:${target_name}>/Contents/MacOS/${target_name}_processor
            COMMENT "Bundling Dart executable with VST3"
        )
    endif()
else()
    message(WARNING "No Dart executable source at ${DART_EXE_SOURCE}")
endif()
```

### 4. Build Commands

```bash
# Step 1: Create the Dart executable
cd vsts/echo
dart compile exe lib/echo_processor_exe.dart -o echo_processor

# Step 2: Test it standalone
echo -e "\x01\x00\x00\x00\x00\x00\xC0\xE5\x40" | ./echo_processor | hexdump -C

# Step 3: Build the VST3
cd ../..
make clean
make echo

# Step 4: Validate
./validate_echo.sh
```

## WHY THIS WORKS

1. **Dart compiles to ACTUAL MACHINE CODE** - `dart compile exe` produces a real native executable
2. **NO RUNTIME DEPENDENCIES** - The executable is self-contained
3. **IPC WORKS** - Pipes/stdin/stdout are universal
4. **PROCESS ISOLATION** - Dart crash won't kill the DAW
5. **CROSS-PLATFORM** - Works on Windows/Mac/Linux

## WHAT DOESN'T WORK (AND WHY)

- ❌ **AOT Snapshots with dlopen()** - `.aot` files are NOT shared libraries
- ❌ **FFI from C++ to Dart** - Requires Dart runtime in the host
- ❌ **Embedding Dart VM** - Bloated 50MB+ plugin

## PERFORMANCE CONSIDERATIONS

### Latency
- Pipe communication adds ~0.1-1ms latency
- Use shared memory for lower latency
- Pre-allocate all buffers

### Throughput
- Binary protocol is fast
- Batch multiple blocks if needed
- Use double buffering

### CPU Usage
- Process spawning is one-time cost
- IPC overhead is minimal
- Dart native code is as fast as C++

## ADVANCED OPTIMIZATIONS

### Shared Memory Version (Lower Latency)

```cpp
// Use POSIX shared memory for lower latency
#include <sys/mman.h>
#include <fcntl.h>
#include <semaphore.h>

struct AudioBuffer {
    float samples[2048 * 2]; // Stereo samples
    int32_t numSamples;
    uint8_t command;
    double params[4];
};

class SharedMemoryProcessor {
    int shm_fd;
    AudioBuffer* shared_buffer;
    sem_t* sem_request;
    sem_t* sem_response;
    
    void initialize() {
        // Create shared memory
        shm_fd = shm_open("/echo_audio", O_CREAT | O_RDWR, 0666);
        ftruncate(shm_fd, sizeof(AudioBuffer));
        shared_buffer = (AudioBuffer*)mmap(0, sizeof(AudioBuffer), 
                                         PROT_READ | PROT_WRITE, 
                                         MAP_SHARED, shm_fd, 0);
        
        // Create semaphores
        sem_request = sem_open("/echo_request", O_CREAT, 0666, 0);
        sem_response = sem_open("/echo_response", O_CREAT, 0666, 0);
        
        // Spawn Dart process that attaches to same shared memory
        system("./echo_processor --shared-memory &");
    }
    
    void processStereo(float* inputL, float* inputR, 
                      float* outputL, float* outputR, int numSamples) {
        // Copy to shared memory
        for (int i = 0; i < numSamples; i++) {
            shared_buffer->samples[i * 2] = inputL[i];
            shared_buffer->samples[i * 2 + 1] = inputR[i];
        }
        shared_buffer->numSamples = numSamples;
        shared_buffer->command = 0x02;
        
        // Signal Dart process
        sem_post(sem_request);
        
        // Wait for response
        sem_wait(sem_response);
        
        // Copy processed audio back
        for (int i = 0; i < numSamples; i++) {
            outputL[i] = shared_buffer->samples[i * 2];
            outputR[i] = shared_buffer->samples[i * 2 + 1];
        }
    }
};
```

### Lock-Free Ring Buffer (Even Lower Latency)

```cpp
template<typename T, size_t Size>
class LockFreeRingBuffer {
    std::array<T, Size> buffer;
    std::atomic<size_t> write_pos{0};
    std::atomic<size_t> read_pos{0};
    
public:
    bool push(const T& item) {
        size_t current_write = write_pos.load();
        size_t next_write = (current_write + 1) % Size;
        
        if (next_write == read_pos.load()) {
            return false; // Buffer full
        }
        
        buffer[current_write] = item;
        write_pos.store(next_write);
        return true;
    }
    
    bool pop(T& item) {
        size_t current_read = read_pos.load();
        
        if (current_read == write_pos.load()) {
            return false; // Buffer empty
        }
        
        item = buffer[current_read];
        read_pos.store((current_read + 1) % Size);
        return true;
    }
};
```

## TROUBLESHOOTING

### Issue: "Cannot find echo_processor"
**Solution**: Ensure the Dart executable is in the same directory as the VST3 binary or adjust the path in the C++ code.

### Issue: High latency
**Solution**: Switch from pipes to shared memory or use smaller buffer sizes.

### Issue: Process crashes
**Solution**: Add process monitoring and automatic restart:

```cpp
void monitorProcess() {
    while (running) {
        if (!isProcessAlive()) {
            restartProcess();
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(100));
    }
}
```

### Issue: Binary size
**Solution**: Strip debug symbols from Dart executable:

```bash
dart compile exe --target-os=macos lib/echo_processor_exe.dart -o echo_processor
strip echo_processor
```

## TESTING & VALIDATION

### Standalone Test

```bash
# Test the Dart executable directly
cd vsts/echo

# Compile
dart compile exe lib/echo_processor_exe.dart -o echo_processor

# Test init command
echo -ne "\x01\x00\x00\x00\x00\x00\xC0\xE5\x40" | ./echo_processor

# Test with audio (512 samples of silence)
(echo -ne "\x01\x00\x00\x00\x00\x00\xC0\xE5\x40"; \
 echo -ne "\x02\x00\x02\x00\x00"; \
 dd if=/dev/zero bs=4096 count=1 2>/dev/null) | ./echo_processor | hexdump -C
```

### Performance Benchmark

```cpp
// test_performance.cpp
#include <chrono>
#include <iostream>

extern "C" {
    void echo_native_initialize(double, int);
    void echo_native_process_stereo(float*, float*, float*, float*, int);
}

int main() {
    echo_native_initialize(44100, 512);
    
    float input[512], output[512];
    
    auto start = std::chrono::high_resolution_clock::now();
    for (int i = 0; i < 10000; i++) {
        echo_native_process_stereo(input, input, output, output, 512);
    }
    auto end = std::chrono::high_resolution_clock::now();
    
    auto us = std::chrono::duration_cast<std::chrono::microseconds>(end - start);
    std::cout << "10000 blocks in " << us.count() << "μs" << std::endl;
    std::cout << "Average: " << us.count() / 10000.0 << "μs per block" << std::endl;
    
    return 0;
}
```

## THIS IS THE WAY

Stop trying to load AOT snapshots with dlopen(). Stop trying to embed the Dart runtime. **Compile to a native executable and use IPC.** This is how Flutter communicates with platform code. This is how Chrome runs plugins. This is how VSCode runs extensions. **THIS IS THE FUCKING WAY.**

### Summary of Benefits

- ✅ **TRUE NATIVE CODE** - Dart compiles to actual machine code executable
- ✅ **ZERO RUNTIME** - No Dart VM, no FFI, no dependencies  
- ✅ **PROCESS ISOLATION** - Crash safety and potential hot reload
- ✅ **CROSS-PLATFORM** - Works on Windows/Mac/Linux
- ✅ **HARD FAILURES** - Uses `abort()` when things go wrong
- ✅ **SMALL SIZE** - Native executable is compact
- ✅ **FAST STARTUP** - No VM initialization overhead
- ✅ **REAL-TIME SAFE** - IPC can be made deterministic

The VST3 plugin is now a thin C++ wrapper that spawns a Dart-compiled native executable and communicates via binary protocol over pipes. **This is pure native machine code with message passing!**

## Implementation Checklist

- [ ] Create `echo_processor_exe.dart` with binary protocol
- [ ] Replace `echo_processor_native.cpp` with IPC implementation  
- [ ] Update CMake to compile Dart to native executable
- [ ] Test standalone Dart executable
- [ ] Build and test VST3 plugin
- [ ] Validate with VST3 validator
- [ ] Optimize with shared memory if needed
- [ ] Add error handling and process monitoring
- [ ] Performance test and benchmark
- [ ] Deploy and profit! 🎉

**Now go fucking implement it!**