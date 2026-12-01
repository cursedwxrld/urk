// Standalone dylib for KSign injection. No CydiaSubstrate.
// Build on a Mac with Xcode, then add the .dylib in KSign → Dylibs.

#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
#include "Process.h"

static UrkaiParams gParams;

static void (*orig_setFrameLength)(id, SEL, AVAudioFrameCount);

static void hooked_setFrameLength(id self, SEL _cmd, AVAudioFrameCount len) {
    if (orig_setFrameLength) orig_setFrameLength(self, _cmd, len);
    if (!gParams.enabled) return;
    AVAudioPCMBuffer *buf = (AVAudioPCMBuffer *)self;
    float **ch = (float **)buf.floatChannelData;
    if (!ch || !ch[0]) return;
    int frames = (int)buf.frameLength;
    int nch = (int)buf.format.channelCount;
    if (frames <= 0) return;
    if (nch <= 1) urk_process_planar(ch[0], NULL, frames, &gParams);
    else urk_process_planar(ch[0], ch[1], frames, &gParams);
}

static void showBadge(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *w = [[UIWindow alloc] initWithFrame:CGRectMake(UIScreen.mainScreen.bounds.size.width - 88, 50, 72, 72)];
        w.windowLevel = UIWindowLevelAlert + 2;
        w.backgroundColor = UIColor.clearColor;
        w.userInteractionEnabled = NO;
        UIImageView *iv = [[UIImageView alloc] initWithFrame:w.bounds];
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.image = [UIImage imageWithContentsOfFile:@"/var/mobile/Containers/Data/Application/Urkai/logo.jpg"];
        if (!iv.image) {
            // fallback: solid mark if logo path is not in the IPA
            iv.backgroundColor = [UIColor colorWithRed:0.55 green:0.05 blue:0.08 alpha:0.9];
            iv.layer.cornerRadius = 14;
        }
        [w addSubview:iv];
        w.hidden = NO;
        // keep alive
        static UIWindow *keep;
        keep = w;
    });
}

__attribute__((constructor))
static void urkai_init(void) {
    urk_params_default(&gParams);
    Class cls = objc_getClass("AVAudioPCMBuffer");
    if (cls) {
        Method m = class_getInstanceMethod(cls, @selector(setFrameLength:));
        if (m) {
            orig_setFrameLength = (void (*)(id, SEL, AVAudioFrameCount))method_getImplementation(m);
            method_setImplementation(m, (IMP)hooked_setFrameLength);
        }
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ showBadge(); });
}
