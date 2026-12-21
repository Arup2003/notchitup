ADAPTER := Vendor/MediaRemoteAdapter
FRAMEWORK := .build/MediaRemoteAdapter.framework
VERSION := $(FRAMEWORK)/Versions/A
SOURCES := $(filter-out $(ADAPTER)/src/test/%,$(wildcard $(ADAPTER)/src/*/*.m))
CONFIG ?= debug
APP_VERSION := $(shell /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
ZIP := .build/Notchitup.zip
DMG := .build/Notchitup.dmg

.PHONY: app run zip dmg release
app: $(VERSION)/MediaRemoteAdapter
	swift build -c $(CONFIG)
	mkdir -p Notchitup.app/Contents/MacOS Notchitup.app/Contents/Frameworks Notchitup.app/Contents/Resources
	ditto $(FRAMEWORK) Notchitup.app/Contents/Frameworks/MediaRemoteAdapter.framework
	cp $(ADAPTER)/bin/mediaremote-adapter.pl Notchitup.app/Contents/Resources/
	cp $(ADAPTER)/LICENSE Notchitup.app/Contents/Resources/MediaRemoteAdapter-LICENSE
	cp Info.plist Notchitup.app/Contents/
	cp assets/AppIcon.icns Notchitup.app/Contents/Resources/
	cp .build/$(CONFIG)/Notchitup Notchitup.app/Contents/MacOS/
	# Pin the identity to the bundle ID so Accessibility access survives rebuilds.
	codesign --force --sign - --requirements '=designated => identifier "local.notchitup.app"' Notchitup.app

run: app
	open Notchitup.app

# Optimized build, zipped for distribution.
zip:
	$(MAKE) app CONFIG=release
	rm -f $(ZIP)
	ditto -c -k --keepParent Notchitup.app $(ZIP)
	@echo "Built $(ZIP)"

# Disk image with the app beside an Applications shortcut, to drag it across.
dmg: zip
	rm -rf .build/dmg $(DMG)
	mkdir -p .build/dmg
	ditto Notchitup.app .build/dmg/Notchitup.app
	ln -s /Applications .build/dmg/Applications
	hdiutil create -volname "Notchitup $(APP_VERSION)" -srcfolder .build/dmg -fs HFS+ -format UDZO -ov $(DMG)
	@echo "Built $(DMG)"

# Bump CFBundleShortVersionString in Info.plist and commit first; this tags v$(APP_VERSION) and publishes it.
release: dmg
	@git diff --quiet HEAD || (echo "Commit your changes before releasing." && exit 1)
	@git rev-parse -q --verify refs/tags/v$(APP_VERSION) >/dev/null && (echo "v$(APP_VERSION) already exists: bump the version in Info.plist." && exit 1) || true
	git push
	gh release create v$(APP_VERSION) $(DMG) $(ZIP) --title "Notchitup $(APP_VERSION)" $(if $(wildcard .build/release-notes.md),--notes-file .build/release-notes.md,--generate-notes)
