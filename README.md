# Urkai — Discord iOS dylib

Native port of the Urkai mic processor. Hooks Discord's audio path and runs the loudness chain (gain, parallel comp, harmonic, sub, punch, tube, upward comp, power drive, bass slam, density, clip push, super loud, maximizer, out boost) on the mic buffer.

Logo and banner are installed to:
`/Library/Application Support/Urkai/`

## Build (jailbroken device toolchain)

On a Mac or Linux box with [Theos](https://theos.dev):

```bash
export THEOS=~/theos
cd UrkaiTweak
make package
```

Install the `.deb` from `packages/` on the device (Sileo / Filza / `dpkg -i`).

## Settings

Edit `/var/mobile/Library/Preferences/com.urkai.discord.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>enabled</key><true/>
    <key>micGain</key><real>2.0</real>
    <key>superLoud</key><real>0.4</real>
    <key>maximizer</key><real>0.7</real>
    <key>outBoost</key><real>2.0</real>
    <key>peakProtect</key><false/>
</dict>
</plist>
```

Values are 0–1 for effects (except micGain / outBoost which are linear multipliers). Kill Discord after editing.

## Why this is not the JS injector

Discord iOS does not run `injector.js`. Voice is native WebRTC / AVAudio. This tweak is the native equivalent: process the mic frames before Discord sends them.

If a Discord update moves the mic path, the `AVAudioPCMBuffer` hook may miss it. In that case class-dump Discord and add a hook on the WebRTC record callback, calling `urk_process(...)` from `Process.h`.
