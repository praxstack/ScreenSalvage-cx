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

#import <libproc.h>
#import <sys/stat.h>
bool controllerIsParent(void) {
    char parent[PROC_PIDPATHINFO_MAXSIZE], me[PROC_PIDPATHINFO_MAXSIZE];
    struct stat a, b;
    return getppid() > 1 && proc_pidpath(getppid(),parent,sizeof(parent)) > 0 &&
        proc_pidpath(getpid(),me,sizeof(me)) > 0 && strcmp(parent,me)==0 &&
        !fstat(0,&a) && S_ISFIFO(a.st_mode) && !fstat(1,&b) && S_ISFIFO(b.st_mode);
}

// No link against private classes. A missing selector or rejected mode ends
// only this disposable child. Keep the display alive until process exit.
@protocol VirtualAPI <NSObject>
- (id)initWithDescriptor:(id)descriptor;
- (id)initWithWidth:(NSUInteger)width height:(NSUInteger)height refreshRate:(double)refresh;
- (void)setDispatchQueue:(dispatch_queue_t)queue;
- (BOOL)applySettings:(id)settings;
- (uint32_t)displayID;
@end
static id<VirtualAPI> desktop;
uint32_t createDesktop(uint32_t w, uint32_t h) {
    if (!controllerIsParent() || !hasDisplayAPI() || desktop || w<1600 || h<960 || w>5760 || h>3728) return 0;
    @try {
        id desc = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
        [(id<VirtualAPI>)desc setDispatchQueue:dispatch_get_main_queue()];
        [desc setValuesForKeysWithDictionary:@{
            @"name":@"ScreenSalvage CX", @"vendorID":@0x5353, @"productID":@0x4358,
            @"serialNum":@(arc4random_uniform(0x7ffffffe)+1),
            @"maxPixelsWide":@(w), @"maxPixelsHigh":@(h),
            @"sizeInMillimeters":[NSValue valueWithSize:NSMakeSize(w*25.4/224,h*25.4/224)]
        }];
        desktop = [(id<VirtualAPI>)[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:desc];
        id mode = [(id<VirtualAPI>)[NSClassFromString(@"CGVirtualDisplayMode") alloc]
                   initWithWidth:w/2 height:h/2 refreshRate:60.0];
        id settings = [NSClassFromString(@"CGVirtualDisplaySettings") new];
        [settings setValue:@1 forKey:@"hiDPI"];
        [settings setValue:@[mode] forKey:@"modes"];
        if ([desktop applySettings:settings]) return [desktop displayID];
    } @catch (NSException *error) { return 0; }
    return 0;
}
