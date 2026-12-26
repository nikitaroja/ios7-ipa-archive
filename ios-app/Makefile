TARGET = iphone:clang:latest:5.0
ARCHS = armv7 armv7s arm64

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = IPAArchive
IPAArchive_FILES = main.m IPAArchiveAppDelegate.m IPAArchiveViewController.m IPAInstallOperation.m
IPAArchive_FRAMEWORKS = UIKit Foundation
IPAArchive_CFLAGS += -fblocks
IPAArchive_RESOURCE_DIRS = Resources
IPAArchive_INSTALL_PATH = /Applications

TOOL_NAME = ipa-archive-installer
ipa-archive-installer_FILES = installer/main.c
ipa-archive-installer_INSTALL_PATH = /usr/libexec

include $(THEOS_MAKE_PATH)/application.mk
include $(THEOS_MAKE_PATH)/tool.mk
