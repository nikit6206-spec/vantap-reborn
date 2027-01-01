# VanTap Reborn — theos / roothide layout
# build: make package (needs Theos + iOS SDK)
TARGET := iphone:clang:latest:15.0
ARCHS  := arm64
INSTALL_TARGET_PROCESSES := VanTapReborn

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = VanTapReborn
VanTapReborn_FILES = $(wildcard src/*.m) $(wildcard src/*.mm) $(wildcard src/cheat/*.cpp)
VanTapReborn_FRAMEWORKS = UIKit Foundation Metal MetalKit QuartzCore CoreGraphics
VanTapReborn_CFLAGS = -fobjc-arc -Isrc -Ithird_party/imgui -Ithird_party/imgui/backends -Ioffsets
VanTapReborn_LDFLAGS = -lz

include $(THEOS_MAKE_PATH)/application.mk
