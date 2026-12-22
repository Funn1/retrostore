TARGET = iphone:9.3:6.0
ARCHS = armv7

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = RetroStore
RetroStore_FILES = src/main.m src/RSAppDelegate.m src/RSDataStore.m src/RSCategoriesVC.m src/RSAppListVC.m src/RSInstalledVC.m src/RSHomeVC.m src/RSAppDetailVC.m src/RSSearchVC.m src/RSTheme.m src/RSLang.m src/RSThemeSettingsVC.m src/RSThemePickerVC.m src/RSLanguageVC.m src/RSImageCache.m
RetroStore_FRAMEWORKS = UIKit Foundation CoreFoundation QuartzCore
RetroStore_LDFLAGS = -Wl,-weak_framework,CFNetwork
RetroStore_RESOURCES = Resources
RetroStore_CFLAGS = -DRS_BUILD_ID="\"$(shell git rev-parse --short HEAD)\""

include $(THEOS_MAKE_PATH)/application.mk

TOOL_NAME = RetroHelper
RetroHelper_FILES = src/RetroHelper.m
RetroHelper_INSTALL_PATH = /Applications/RetroStore.app

include $(THEOS_MAKE_PATH)/tool.mk

# Путь к deb-файлу TLS-фикса в репозитории (относительный!)
TLSFIX_NAME = com.skyglow.tlsfix_1.3_iphoneos-arm.deb
TLSFIX_DEB = deps/$(TLSFIX_NAME)

after-stage::
	@mkdir -p $(THEOS_STAGING_DIR)/DEBIAN
	@cp deb/postinst $(THEOS_STAGING_DIR)/DEBIAN/postinst
	@chmod 755 $(THEOS_STAGING_DIR)/DEBIAN/postinst
	@if [ -f "$(TLSFIX_DEB)" ]; then \
		mkdir -p $(THEOS_STAGING_DIR)/Applications/RetroStore.app/deps && \
		cp "$(TLSFIX_DEB)" "$(THEOS_STAGING_DIR)/Applications/RetroStore.app/deps/"; \
	fi
