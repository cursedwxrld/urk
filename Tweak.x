#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <substrate.h>
#import "Process.h"

static UrkaiParams gParams;
static UIWindow *gBadge;

static void showBadge(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gBadge) return;
        CGRect b = [UIScreen mainScreen].bounds;
        gBadge = [[UIWindow alloc] initWithFrame:CGRectMake(b.size.width - 92, 54, 76, 76)];
        gBadge.windowLevel = UIWindowLevelAlert + 1;
        gBadge.backgroundColor = [UIColor clearColor];
        gBadge.userInteractionEnabled = NO;

        UIImageView *iv = [[UIImageView alloc] initWithFrame:gBadge.bounds];
        iv.contentMode = UIViewContentModeScaleAspectFit;
        NSString *path = @"/Library/Application Support/Urkai/logo.jpg";
        iv.image = [UIImage imageWithContentsOfFile:path];
        iv.layer.cornerRadius = 12;
        iv.clipsToBounds = YES;
        [gBadge addSubview:iv];

        UILabel *tag = [[UILabel alloc] initWithFrame:CGRectMake(0, 58, 76, 16)];
        tag.text = @"URKAI";
        tag.textAlignment = NSTextAlignmentCenter;
        tag.font = [UIFont boldSystemFontOfSize:9];
        tag.textColor = [UIColor colorWithRed:1 green:0.2 blue:0.25 alpha:1];
        [gBadge addSubview:tag];

        gBadge.hidden = NO;
    });
}

// Process any float buffer Discord / WebRTC hands us.
static void processBuffer(float *data, int frames, int channels) {
    if (!gParams.enabled || !data || frames <= 0) return;
    urk_process(data, frames, channels, &gParams);
}

// ---- Hook AVAudioEngine tap path some builds use ----
%hook AVAudioEngine
- (void)startAndReturnError:(NSError **)outError {
    %orig;
    showBadge();
}
%end

// ---- Hook AVAudioPCMBuffer so any engine that renders into one gets processed ----
%hook AVAudioPCMBuffer
- (float **)floatChannelData {
    float **ch = %orig;
    if (!ch || !gParams.enabled) return ch;
    AVAudioFormat *fmt = self.format;
    int frames = (int)self.frameLength;
    int nch = (int)fmt.channelCount;
    if (frames > 0 && nch > 0 && ch[0]) {
        if (nch == 1) urk_process_planar(ch[0], NULL, frames, &gParams);
        else urk_process_planar(ch[0], ch[1], frames, &gParams);
    }
    return ch;
}
%end

%ctor {
    urk_params_default(&gParams);
    // Load overrides from plist if present
    NSDictionary *cfg = [NSDictionary dictionaryWithContentsOfFile:
        @"/var/mobile/Library/Preferences/com.urkai.discord.plist"];
    if (cfg) {
        if (cfg[@"micGain"])      gParams.micGain = [cfg[@"micGain"] floatValue];
        if (cfg[@"superLoud"])    gParams.superLoud = [cfg[@"superLoud"] floatValue];
        if (cfg[@"maximizer"])    gParams.maximizer = [cfg[@"maximizer"] floatValue];
        if (cfg[@"outBoost"])     gParams.outBoost = [cfg[@"outBoost"] floatValue];
        if (cfg[@"enabled"])      gParams.enabled = [cfg[@"enabled"] boolValue];
        if (cfg[@"peakProtect"])  gParams.peakProtect = [cfg[@"peakProtect"] boolValue];
    }
    %init;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ showBadge(); });
}
