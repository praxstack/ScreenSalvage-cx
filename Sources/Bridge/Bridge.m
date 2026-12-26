// CGVirtualDisplay selector names adapted from DeskPad's CGVirtualDisplayPrivate.h
// (Khaos Tian, 2021), see DeskPad-LICENSE.md.
#import "Bridge.h"
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>

bool hasDisplayAPI(void) {
    NSDictionary *required = @{
        @"CGVirtualDisplay": @[@"initWithDescriptor:",@"displayID",@"applySettings:"],
        @"CGVirtualDisplayDescriptor": @[@"setName:",@"setMaxPixelsWide:",@"setMaxPixelsHigh:",@"setVendorID:",@"setProductID:",@"setSerialNum:",@"setSizeInMillimeters:",@"setDispatchQueue:"],
        @"CGVirtualDisplaySettings": @[@"setHiDPI:",@"setModes:"],
        @"CGVirtualDisplayMode": @[@"initWithWidth:height:refreshRate:"]
    };
    for (NSString *key in required)
        for (NSString *selector in required[key])
            if (![NSClassFromString(key) instancesRespondToSelector:NSSelectorFromString(selector)]) return false;
    return true;
}
static void (*onStop)(void);
static OSStatus keyHandler(EventHandlerCallRef next, EventRef e, void *ctx) {
    EventHotKeyID ident = {0};
    if (GetEventParameter(e,kEventParamDirectObject,typeEventHotKeyID,NULL,sizeof(ident),NULL,&ident) ||
        ident.signature != 'SSCX' || ident.id != 1) return eventNotHandledErr;
    onStop();
    return noErr;
}
bool registerStop(void (*callback)(void)) {
    EventTypeSpec type = {kEventClassKeyboard,kEventHotKeyPressed};
    EventHotKeyRef ref;
    onStop = callback;
    if (InstallApplicationEventHandler(keyHandler,1,&type,NULL,NULL)) return false;
    return RegisterEventHotKey(kVK_ANSI_S,controlKey|optionKey|cmdKey,(EventHotKeyID){'SSCX',1},
                               GetApplicationEventTarget(),0,&ref) == noErr;
}
