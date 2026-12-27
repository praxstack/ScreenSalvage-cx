// Compile the production bridge against an in-process Carbon test double.
// No global keyboard shortcut is touched, even on a Mac with a live rescue app.
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
#include <assert.h>
static int handlers, releases, claims;
static bool busy, releaseDenied;
static OSStatus installStub(EventHandlerRef *out) {
    ++handlers;
    *out = (EventHandlerRef)&handlers;
    return noErr;
}
static OSStatus claimStub(EventHotKeyRef *out) {
    ++claims;
    if (busy) return -1;
    *out = (EventHotKeyRef)&claims;
    return noErr;
}
static OSStatus releaseStub(EventHotKeyRef ref) {
    assert(ref == (EventHotKeyRef)&claims);
    if (releaseDenied) return -1;
    ++releases;
    return noErr;
}
#undef InstallApplicationEventHandler
#define InstallApplicationEventHandler(fn, n, type, ctx, out) installStub(out)
#define RegisterEventHotKey(key, mods, id, dest, flags, out) claimStub(out)
#define UnregisterEventHotKey(ref) releaseStub(ref)
#import "../Sources/Bridge/Bridge.m"
static void callback(void) {}
int main(void) {
    busy = true;
    assert(!registerStop(callback) && !stopKey);
    busy = false;
    for (int i=0; i<100; ++i) {
        assert(registerStop(callback) && registerStop(callback));
        releaseDenied = true;
        assert(!unregisterStop() && !onStop);
        releaseDenied = false;
        assert(unregisterStop() && unregisterStop() && !stopKey);
    }
    assert(handlers == 1 && releases == 100 && claims == 101);
    puts("PASS bridge: collision, 100 acquire/release cycles, failed release retry, one handler (Carbon double)");
}
