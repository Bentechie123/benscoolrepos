TARGET := iphone:clang:10.3:5.0
ARCHS = armv7 arm64

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = BensRenamerPrefs

BensRenamerPrefs_FILES = BRNRootListController.m
BensRenamerPrefs_INSTALL_PATH = /Library/PreferenceBundles
BensRenamerPrefs_FRAMEWORKS = UIKit
BensRenamerPrefs_PRIVATE_FRAMEWORKS = Preferences
BensRenamerPrefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk

# The PreferenceLoader entry that puts "Ben's Renamer" in the Settings app.
internal-stage::
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/BensRenamerPrefs.plist$(ECHO_END)
