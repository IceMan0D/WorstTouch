// Thin wrapper over Apple's private MultitouchSupport, DisplayServices
// and SkyLight frameworks. Everything is resolved at runtime, so a symbol missing from a
// future macOS makes the *_available functions return false instead of
// preventing launch.
#pragma once
#include <CoreFoundation/CoreFoundation.h>
#include <stdbool.h>
#include <stdint.h>

typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint position, velocity; } MTVector;

typedef struct {
    int32_t frame;
    double timestamp;
    int32_t identifier;
    int32_t state;          // 3 = making contact, 4 = touching, 5 = breaking contact
    int32_t fingerID;
    int32_t handID;
    MTVector normalized;    // 0...1, origin at the bottom left
    float size;
    int32_t reserved1;
    float angle, majorAxis, minorAxis;
    MTVector absolute;
    int32_t reserved2[2];
    float density;
} MTTouch;

_Static_assert(sizeof(MTTouch) == 96, "MTTouch must match the framework's layout");

typedef const void *MTDevice;
typedef void (*MTFrameCallback)(MTDevice _Nonnull device, const MTTouch *_Nullable touches,
                                size_t count, double timestamp, size_t frame);

bool es_multitouch_available(void);
CFArrayRef _Nullable es_devices_create(void) CF_RETURNS_RETAINED;
bool es_device_surface(MTDevice _Nonnull device, int *_Nonnull width, int *_Nonnull height); // 1/100 mm
bool es_device_start(MTDevice _Nonnull device, MTFrameCallback _Nonnull callback);
void es_device_stop(MTDevice _Nonnull device, MTFrameCallback _Nonnull callback);

// Opens the trackpad's haptic actuator, or returns NULL.
CFTypeRef _Nullable es_actuator_open(MTDevice _Nonnull device) CF_RETURNS_RETAINED;
bool es_actuator_tick(CFTypeRef _Nonnull actuator, int32_t pattern);
void es_actuator_close(CFTypeRef _Nonnull actuator);

// Lets this process control the cursor while another app is in front.
bool es_allow_background_cursor_control(void);

bool es_brightness_get(uint32_t display, float *_Nonnull value);
bool es_brightness_set(uint32_t display, float value);
