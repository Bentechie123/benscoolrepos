# iOS 10.3 is the newest SDK that can still build armv7 (32-bit devices).
# Runs on iOS 5.0 and up. No arm64e: no arm64e device ever ran iOS 10 or older.
TARGET := iphone:clang:10.3:5.0
ARCHS = armv7 arm64
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = bensrenamer

bensrenamer_FILES = Tweak.x
bensrenamer_CFLAGS = -fobjc-arc
bensrenamer_FRAMEWORKS = UIKit

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
