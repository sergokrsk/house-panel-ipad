TARGET := iphone:clang:latest:12.0
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME := HousePanel
HousePanel_FILES := main.m AppDelegate.m ViewController.m KeychainStore.m
HousePanel_FRAMEWORKS := UIKit WebKit Security Foundation
HousePanel_CFLAGS := -fobjc-arc

include $(THEOS_MAKE_PATH)/application.mk
