TARGET := iphone:clang:latest:14.0
ARCHS = arm64 arm64e
INSTALL_TARGET_PROCESSES = Discord

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Urkai

Urkai_FILES = Tweak.x Process.mm
Urkai_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
Urkai_FRAMEWORKS = UIKit AVFoundation AudioToolbox CoreGraphics
Urkai_LIBRARIES = substrate

include $(THEOS_MAKE_PATH)/tweak.mk
