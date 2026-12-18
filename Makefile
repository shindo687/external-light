SHELL := /bin/bash
export MACOSX_DEPLOYMENT_TARGET := 13.0
CC := xcrun clang
FLAGS := -Wall -O2 -fobjc-arc -ISources -framework AppKit
APP := build/外屏亮度.app
BIN := $(APP)/Contents/MacOS
RES := $(APP)/Contents/Resources
DDC := Vendor/m1ddc
CORE := Sources/LightControl.m Sources/Transport.m
VERSION := $(shell plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
ZIP := build/ExternalLight-v$(VERSION)-arm64.zip

.PHONY: all build test status check-display test-hardware package clean
all: build

build: build/m1ddc build/Light.icns
	@mkdir -p "$(BIN)" "$(RES)"
	plutil -lint Resources/Info.plist
	cp Resources/Info.plist "$(APP)/Contents/"
	cp build/Light.icns "$(RES)/"
	cp $(DDC)/LICENSE "$(RES)/m1ddc-LICENSE.txt"
	cp build/m1ddc "$(BIN)/"
	$(CC) $(FLAGS) -framework Carbon -framework ServiceManagement $(CORE) Sources/Main.m -o "$(BIN)/ExternalLight"
	codesign --force --sign - --options runtime --timestamp=none "$(BIN)/m1ddc"
	codesign --force --sign - --options runtime --timestamp=none "$(APP)"
	codesign --verify --strict --deep "$(APP)"

build/m1ddc: $(wildcard $(DDC)/sources/*.m $(DDC)/headers/*.h) Makefile
	@test "$$(uname -m)" = arm64 || { echo 'Use a native Apple silicon shell.'; exit 1; }
	@mkdir -p build
	$(CC) -O2 -Wall -fmodules -I$(DDC)/headers $(DDC)/sources/*.m -framework CoreDisplay -o $@

build/Light.icns: Scripts/Icon.m Makefile
	@mkdir -p build/Light.iconset
	$(CC) $(FLAGS) $< -o build/make-icon
	cd build && ./make-icon && iconutil -c icns Light.iconset

# Unit tests have a separate executable directory. The real helper is never copied there.
test:
	@mkdir -p build/tests
	install -m 755 Tests/MockDDC.sh build/tests/m1ddc
	$(CC) $(FLAGS) Sources/Transport.m Tests/TransportTests.m -o build/tests/transport-tests
	./build/tests/transport-tests

status: build
	"$(BIN)/ExternalLight" --status

build/display-tests: Tests/DisplayTests.m $(CORE) Sources/LightControl.h Sources/Transport.h build/m1ddc
	$(CC) $(FLAGS) -framework Carbon $(CORE) Tests/DisplayTests.m -o $@

check-display: build/display-tests
	./build/display-tests

test-hardware: build/display-tests
	./build/display-tests --hardware

package: build test
	ditto -c -k --norsrc --keepParent "$(APP)" "$(ZIP)"
	cd build && shasum -a 256 "$(notdir $(ZIP))" > "$(notdir $(ZIP)).sha256"

clean:
	rm -rf ./build
