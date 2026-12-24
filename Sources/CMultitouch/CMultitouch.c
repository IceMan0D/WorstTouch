#include "CMultitouch.h"
#include <dispatch/dispatch.h>
#include <dlfcn.h>

static struct {
    CFArrayRef (*createList)(void);
    int (*surface)(MTDevice, int *, int *);
    int (*deviceID)(MTDevice, uint64_t *);
    void (*registerCallback)(MTDevice, MTFrameCallback);
    void (*unregisterCallback)(MTDevice, MTFrameCallback);
    int (*start)(MTDevice, int);
    int (*stop)(MTDevice);
    CFTypeRef (*actuatorCreate)(uint64_t);
    int (*actuatorOpen)(CFTypeRef);
    int (*actuatorClose)(CFTypeRef);
    int (*actuate)(CFTypeRef, int32_t, uint32_t, float, float);
    int (*getBrightness)(uint32_t, float *);
    int (*setBrightness)(uint32_t, float);
} api;

static void load(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *mt = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW);
        if (mt) {
            api.createList = dlsym(mt, "MTDeviceCreateList");
            api.surface = dlsym(mt, "MTDeviceGetSensorSurfaceDimensions");
            api.deviceID = dlsym(mt, "MTDeviceGetDeviceID");
            api.registerCallback = dlsym(mt, "MTRegisterContactFrameCallback");
            api.unregisterCallback = dlsym(mt, "MTUnregisterContactFrameCallback");
            api.start = dlsym(mt, "MTDeviceStart");
            api.stop = dlsym(mt, "MTDeviceStop");
            api.actuatorCreate = dlsym(mt, "MTActuatorCreateFromDeviceID");
            api.actuatorOpen = dlsym(mt, "MTActuatorOpen");
            api.actuatorClose = dlsym(mt, "MTActuatorClose");
            api.actuate = dlsym(mt, "MTActuatorActuate");
        }
        void *ds = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW);
        if (ds) {
            api.getBrightness = dlsym(ds, "DisplayServicesGetBrightness");
            api.setBrightness = dlsym(ds, "DisplayServicesSetBrightness");
        }
    });
}

bool es_multitouch_available(void) {
    load();
    return api.createList && api.surface && api.registerCallback && api.unregisterCallback
        && api.start && api.stop;
}

CFArrayRef es_devices_create(void) {
    return es_multitouch_available() ? api.createList() : NULL;
}

bool es_device_surface(MTDevice device, int *width, int *height) {
    return api.surface(device, width, height) == 0;
}

bool es_device_start(MTDevice device, MTFrameCallback callback) {
    api.registerCallback(device, callback);
    return api.start(device, 0) == 0;
}

void es_device_stop(MTDevice device, MTFrameCallback callback) {
    api.unregisterCallback(device, callback);
    api.stop(device);
}

CFTypeRef es_actuator_open(MTDevice device) {
    load();
    uint64_t identifier = 0;
    if (!api.deviceID || !api.actuatorCreate || !api.actuatorOpen || !api.actuatorClose || !api.actuate) return NULL;
    if (api.deviceID(device, &identifier) != 0) return NULL;
    CFTypeRef actuator = api.actuatorCreate(identifier);
    if (!actuator) return NULL;
    if (api.actuatorOpen(actuator) != 0) {
        CFRelease(actuator);
        return NULL;
    }
    return actuator;
}

bool es_actuator_tick(CFTypeRef actuator, int32_t pattern) {
    return api.actuate(actuator, pattern, 0, 0, 0) == 0;
}

void es_actuator_close(CFTypeRef actuator) {
    api.actuatorClose(actuator);
}

bool es_allow_background_cursor_control(void) {
    void *sl = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW);
    if (!sl) return false;
    int (*connection)(void) = dlsym(sl, "SLSMainConnectionID");
    int (*setProperty)(int, int, CFStringRef, CFTypeRef) = dlsym(sl, "SLSSetConnectionProperty");
    if (!connection || !setProperty) return false;
    return setProperty(connection(), connection(), CFSTR("SetsCursorInBackground"), kCFBooleanTrue) == 0;
}

bool es_brightness_get(uint32_t display, float *value) {
    load();
    return api.getBrightness && api.getBrightness(display, value) == 0;
}

bool es_brightness_set(uint32_t display, float value) {
    load();
    return api.setBrightness && api.setBrightness(display, value) == 0;
}
