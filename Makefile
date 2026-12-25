TARGET_DYLIB = libCoreMetrics.dylib
SDK = $(shell xcrun --sdk iphoneos --show-sdk-path)
CC = $(shell xcrun --sdk iphoneos --find clang++)

CFLAGS = -arch arm64 \
         -isysroot $(SDK) \
         -miphoneos-version-min=13.0 \
         -fobjc-arc \
         -std=c++17 \
         -O2 \
         -dynamiclib \
         -install_name @rpath/$(TARGET_DYLIB) \
         -framework UIKit \
         -framework Foundation \
         -framework CoreGraphics \
         -framework QuartzCore \
         -framework Security

all: $(TARGET_DYLIB)

$(TARGET_DYLIB): TownshipMod.mm
	$(CC) $(CFLAGS) -o $@ $<
	codesign --force --sign - $@ || true

clean:
	rm -f $(TARGET_DYLIB)
