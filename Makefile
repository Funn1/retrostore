TARGET = iphone:6.0:9.3
ARCHS = armv7

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = RetroStore
RetroStore_FILES = src/*.m
RetroStore_FRAMEWORKS = UIKit Foundation CoreFoundation
RetroStore_RESOURCES = Resources

include $(THEOS_MAKE_PATH)/application.mk
