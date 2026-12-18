TARGET := iphone:9.3:6.0
ARCHS := armv7

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = RetroStore
RetroStore_FILES = src/main.m src/RSAppDelegate.m src/RSDataStore.m src/RSHomeVC.m src/RSCategoriesVC.m src/RSAppListVC.m src/RSAppDetailVC.m
RetroStore_FRAMEWORKS = UIKit Foundation QuartzCore

include $(THEOS_MAKE_PATH)/application.mk
