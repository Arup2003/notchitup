ADAPTER := Vendor/MediaRemoteAdapter
FRAMEWORK := .build/MediaRemoteAdapter.framework
VERSION := $(FRAMEWORK)/Versions/A
SOURCES := $(filter-out $(ADAPTER)/src/test/%,$(wildcard $(ADAPTER)/src/*/*.m))

.PHONY: app run
app: $(VERSION)/MediaRemoteAdapter
	swift build
	mkdir -p Notchitup.app/Contents/MacOS Notchitup.app/Contents/Frameworks Notchitup.app/Contents/Resources
	ditto $(FRAMEWORK) Notchitup.app/Contents/Frameworks/MediaRemoteAdapter.framework
	cp $(ADAPTER)/bin/mediaremote-adapter.pl Notchitup.app/Contents/Resources/
	cp $(ADAPTER)/LICENSE Notchitup.app/Contents/Resources/MediaRemoteAdapter-LICENSE
	cp Info.plist Notchitup.app/Contents/
	cp .build/debug/Notchitup Notchitup.app/Contents/MacOS/
	# Pin the identity to the bundle ID so Accessibility access survives rebuilds.
	codesign --force --sign - --requirements '=designated => identifier "local.notchitup.app"' Notchitup.app

run: app
	open Notchitup.app

$(VERSION)/MediaRemoteAdapter: $(SOURCES) $(wildcard $(ADAPTER)/src/*/*.h $(ADAPTER)/include/*.h) Makefile
	mkdir -p $(VERSION)/Resources
	ln -sfn A $(FRAMEWORK)/Versions/Current
	ln -sfn Versions/Current/Resources $(FRAMEWORK)/Resources
	ln -sfn Versions/Current/MediaRemoteAdapter $(FRAMEWORK)/MediaRemoteAdapter
	plutil -create xml1 $(VERSION)/Resources/Info.plist
	plutil -insert CFBundleIdentifier -string com.vandenbe.MediaRemoteAdapter $(VERSION)/Resources/Info.plist
	plutil -insert CFBundleExecutable -string MediaRemoteAdapter $(VERSION)/Resources/Info.plist
	plutil -insert CFBundlePackageType -string FMWK $(VERSION)/Resources/Info.plist
	xcrun clang -dynamiclib -fobjc-arc -O2 -mmacosx-version-min=14.0 -I$(ADAPTER)/include -I$(ADAPTER)/src \
		-framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
		-install_name @rpath/MediaRemoteAdapter.framework/Versions/A/MediaRemoteAdapter $(SOURCES) -o $@
	codesign --force --sign - $(FRAMEWORK)
