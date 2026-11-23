#pragma once
#include "pluginterfaces/base/funknown.h"

using namespace Steinberg;

// Parameter IDs for Flutter Reverb
enum FlutterReverbParameters {
    kRoomsizeParam = 0,
    kDampingParam = 1,
    kWetlevelParam = 2,
    kDrylevelParam = 3,
    kNumParameters = 4
};

// Plugin UIDs as proper FUID objects (generate proper GUIDs in production)
static const FUID kFlutterReverbProcessorUID(0xF9D0C991, 0x074C8404, 0x4D825FC5, 0x21E8F92B);
static const FUID kFlutterReverbControllerUID(0xA0115732, 0x16F06596, 0x4B9846B6, 0x007933D0);
