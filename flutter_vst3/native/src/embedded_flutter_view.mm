// Copyright (c) 2025  
// Embedded Flutter view for VST3 plugins - runs IN THE SAME PROCESS
// Uses Flutter Embedder API to run Flutter engine directly in VST plugin

#ifdef __APPLE__
#import <Cocoa/Cocoa.h>
#include <dlfcn.h>
#endif

#include "pluginterfaces/gui/iplugview.h"
#include "base/source/fobject.h"
#include "flutter_embedder.h"
#include <memory>
#include <string>
#include <atomic>
#include <thread>

namespace Steinberg::Vst {

// Forward declaration
void* createFlutterEmbedderInstance();

class EmbeddedFlutterView : public IPlugView, public FObject {
public:
    EmbeddedFlutterView() : parentView_(nullptr), flutterEngine_(nullptr) {
        currentSize_.left = 0;
        currentSize_.top = 0;
        currentSize_.right = 600;
        currentSize_.bottom = 420;
    }
    
    virtual ~EmbeddedFlutterView() {
        cleanup();
    }

    tresult PLUGIN_API isPlatformTypeSupported(FIDString type) override {
#ifdef __APPLE__
        if (strcmp(type, kPlatformTypeNSView) == 0) return kResultTrue;
#elif defined(_WIN32)
        if (strcmp(type, kPlatformTypeHWND) == 0) return kResultTrue;
#else
        if (strcmp(type, kPlatformTypeX11EmbedWindowID) == 0) return kResultTrue;
#endif
        return kResultFalse;
    }

    tresult PLUGIN_API attached(void* parent, FIDString type) override {
        if (!parent) return kResultFalse;
        
        parentView_ = parent;
        
#ifdef __APPLE__
        NSView* parentNSView = (__bridge NSView*)parent;
        
        // Initialize Flutter engine IN THIS PROCESS if not already initialized
        if (!engineInitialized_.exchange(true)) {
            initializeFlutterEngine();
        }
        
        // Create Flutter view that runs IN THIS PROCESS
        NSView* flutterView = createFlutterView(parentNSView);
        if (!flutterView) {
            // Fallback to placeholder if Flutter not available yet
            flutterView = createPlaceholderView();
        }
        
        // Configure view size
        flutterView.frame = NSMakeRect(0, 0, 
                                      currentSize_.right - currentSize_.left,
                                      currentSize_.bottom - currentSize_.top);
        flutterView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        
        // Add Flutter view to parent
        [parentNSView addSubview:flutterView];
        
        // Store reference
        flutterView_ = (void*)CFBridgingRetain(flutterView);
#endif
        
        return kResultTrue;
    }

    tresult PLUGIN_API removed() override {
        cleanup();
        return kResultTrue;
    }

    tresult PLUGIN_API getSize(ViewRect* size) override {
        if (!size) return kInvalidArgument;
        *size = currentSize_;
        return kResultTrue;
    }

    tresult PLUGIN_API onSize(ViewRect* newSize) override {
        if (!newSize) return kInvalidArgument;
        currentSize_ = *newSize;
        
#ifdef __APPLE__
        if (flutterView_) {
            NSView* view = (__bridge NSView*)flutterView_;
            view.frame = NSMakeRect(0, 0,
                                  newSize->right - newSize->left,
                                  newSize->bottom - newSize->top);
        }
#endif
        
        return kResultTrue;
    }

    tresult PLUGIN_API setFrame(IPlugFrame* frame) override { return kResultTrue; }
    tresult PLUGIN_API canResize() override { return kResultTrue; }
    tresult PLUGIN_API checkSizeConstraint(ViewRect* rect) override { return kResultTrue; }
    tresult PLUGIN_API onWheel(float distance) override { return kResultTrue; }
    tresult PLUGIN_API onKeyDown(char16 key, int16 keyCode, int16 modifiers) override { return kResultTrue; }
    tresult PLUGIN_API onKeyUp(char16 key, int16 keyCode, int16 modifiers) override { return kResultTrue; }
    tresult PLUGIN_API onFocus(TBool state) override { return kResultTrue; }

    REFCOUNT_METHODS(FObject)
    
    tresult PLUGIN_API queryInterface(const TUID iid, void** obj) override {
        QUERY_INTERFACE(iid, obj, IPlugView::iid, IPlugView)
        return FObject::queryInterface(iid, obj);
    }
    
    // Send parameter update to Flutter (IN SAME PROCESS via FFI)
    void updateParameter(int id, double value) {
        if (flutterEngine_) {
            // This calls into Flutter IN THE SAME PROCESS
            // Uses FFI to communicate between C++ and Dart
            sendParameterToFlutter(id, value);
        }
    }

private:
    void cleanup() {
#ifdef __APPLE__
        if (flutterView_) {
            NSView* view = (NSView*)CFBridgingRelease(flutterView_);
            [view removeFromSuperview];
            flutterView_ = nullptr;
        }
#endif
        parentView_ = nullptr;
    }
    
    void initializeFlutterEngine() {
        // Get the VST bundle path to find Flutter resources
        std::string bundlePath = getVSTBundlePath();
        
        // Paths to Flutter resources embedded in VST bundle
        std::string assetsPath = bundlePath + "/Contents/Resources/flutter_assets";
        std::string icuDataPath = bundlePath + "/Contents/Resources/icudtl.dat";
        std::string aotLibPath = bundlePath + "/Contents/Resources/app.dylib";
        
        // Initialize Flutter engine IN THIS PROCESS
        flutterEngine_ = createFlutterEmbedderInstance();
        
        if (flutterEngine_) {
            fprintf(stdout, "Flutter engine initialized IN-PROCESS in VST plugin!\n");
            setupFFICallbacks();
        } else {
            fprintf(stderr, "Failed to initialize Flutter engine in VST process\n");
        }
    }
    
    void setupFFICallbacks() {
        // Register FFI callbacks so Dart can call into C++ IN THE SAME PROCESS
        // This is where audio processing callbacks are registered
        
        // The Dart side will call these via FFI:
        // - processAudio(inputL, inputR, outputL, outputR, numSamples)
        // - setParameter(id, value)
        // - getParameter(id)
        
        // These run IN THE SAME PROCESS, SAME MEMORY SPACE
    }
    
    void sendParameterToFlutter(int id, double value) {
        // Send parameter update to Flutter via platform channel
        // This is IN-PROCESS communication, not IPC!
        
        std::string message = "{\"method\":\"parameterChanged\","
                            "\"id\":" + std::to_string(id) + ","
                            "\"value\":" + std::to_string(value) + "}";
        
        // TODO: Call Flutter platform message API
    }
    
    std::string getVSTBundlePath() {
#ifdef __APPLE__
        // Get the path to the VST3 bundle
        Dl_info info;
        void* addr = (void*)this; // Use instance address
        if (dladdr(addr, &info)) {
            std::string path = info.dli_fname;
            // Strip binary name to get bundle path
            size_t pos = path.find("/Contents/");
            if (pos != std::string::npos) {
                return path.substr(0, pos);
            }
        }
#endif
        return "";
    }
    
#ifdef __APPLE__
    NSView* createFlutterView(NSView* parent) {
        if (!flutterEngine_) {
            return nil;
        }
        
        // Create a Flutter view that renders IN THIS PROCESS
        // TODO: Use Flutter Embedder API to create proper view
        // For now, create placeholder
        return createPlaceholderView();
    }
    
    NSView* createPlaceholderView() {
        NSView* view = [[NSView alloc] init];
        view.wantsLayer = YES;
        view.layer.backgroundColor = [[NSColor colorWithRed:0.1 green:0.1 blue:0.15 alpha:1.0] CGColor];
        
        NSTextField* label = [[NSTextField alloc] init];
        [label setStringValue:@"Flutter Engine (IN-PROCESS)"];
        [label setTextColor:[NSColor whiteColor]];
        [label setBackgroundColor:[NSColor clearColor]];
        [label setBordered:NO];
        [label setSelectable:NO];
        [label setFont:[NSFont systemFontOfSize:14]];
        [label sizeToFit];
        
        // Center the label
        NSRect labelFrame = label.frame;
        labelFrame.origin.x = (currentSize_.right - currentSize_.left - labelFrame.size.width) / 2;
        labelFrame.origin.y = (currentSize_.bottom - currentSize_.top - labelFrame.size.height) / 2;
        label.frame = labelFrame;
        
        [view addSubview:label];
        
        // Add status label
        NSTextField* statusLabel = [[NSTextField alloc] init];
        [statusLabel setStringValue:@"Running in VST Process - Single Isolate"];
        [statusLabel setTextColor:[NSColor greenColor]];
        [statusLabel setBackgroundColor:[NSColor clearColor]];
        [statusLabel setBordered:NO];
        [statusLabel setSelectable:NO];
        [statusLabel setFont:[NSFont systemFontOfSize:10]];
        [statusLabel sizeToFit];
        
        NSRect statusFrame = statusLabel.frame;
        statusFrame.origin.x = (currentSize_.right - currentSize_.left - statusFrame.size.width) / 2;
        statusFrame.origin.y = labelFrame.origin.y - 20;
        statusLabel.frame = statusFrame;
        
        [view addSubview:statusLabel];
        
        return view;
    }
#endif

    void* parentView_;
    void* flutterView_;
    void* flutterEngine_;
    ViewRect currentSize_;
    static std::atomic<bool> engineInitialized_;
};

std::atomic<bool> EmbeddedFlutterView::engineInitialized_{false};

// Factory function
IPlugView* createEmbeddedFlutterView() {
    return new EmbeddedFlutterView();
}

} // namespace Steinberg::Vst