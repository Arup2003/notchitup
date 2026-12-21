ADAPTER := Vendor/MediaRemoteAdapter
FRAMEWORK := .build/MediaRemoteAdapter.framework
VERSION := $(FRAMEWORK)/Versions/A
SOURCES := $(filter-out $(ADAPTER)/src/test/%,$(wildcard $(ADAPTER)/src/*/*.m))
CONFIG ?= debug
APP_VERSION := $(shell /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
ZIP := .build/Notchitup.zip
DMG := .build/Notchitup.dmg

.PHONY: app run zip dmg release local-dmg notarized
app: $(VERSION)/MediaRemoteAdapter
	swift build -c $(CONFIG) $(SWIFT_FLAGS)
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
zip: ZIP := .build/Notchitup-local.zip
zip:
	$(MAKE) app CONFIG=release
	rm -f $(ZIP)
	ditto -c -k --keepParent Notchitup.app $(ZIP)
	@echo "Built $(ZIP)"

# Disk image with the app beside an Applications shortcut, to drag it across.
.PHONY: image
local-dmg: zip
	$(MAKE) image DMG=.build/Notchitup-local.dmg

image:
	rm -rf .build/dmg $(DMG)
	mkdir -p .build/dmg
	ditto Notchitup.app .build/dmg/Notchitup.app
	ln -s /Applications .build/dmg/Applications
	hdiutil create -volname "Notchitup $(APP_VERSION)" -srcfolder .build/dmg -fs HFS+ -format UDZO -ov $(DMG)
	@echo "Built $(DMG)"

# Public downloads require a Developer ID Application certificate and a notarytool profile.
dmg: notarized

notarized:
	@case "$(SIGN_IDENTITY)" in "Developer ID Application: "?*) ;; *) echo "Set SIGN_IDENTITY to your Developer ID Application certificate name."; exit 1;; esac
	@test -n "$(NOTARY_PROFILE)" || (echo "Set NOTARY_PROFILE to your notarytool keychain profile." && exit 1)
	$(MAKE) app CONFIG=release
	codesign --force --timestamp --options runtime --sign "$(SIGN_IDENTITY)" Notchitup.app/Contents/Frameworks/MediaRemoteAdapter.framework
	codesign --force --timestamp --options runtime --sign "$(SIGN_IDENTITY)" Notchitup.app
	codesign --verify --deep --strict --verbose=2 Notchitup.app
	ditto -c -k --keepParent Notchitup.app .build/submission.zip
	xcrun notarytool submit .build/submission.zip --keychain-profile "$(NOTARY_PROFILE)" --wait
	xcrun stapler staple Notchitup.app
	spctl --assess --type execute --verbose Notchitup.app
	ditto -c -k --keepParent Notchitup.app $(ZIP)
	$(MAKE) image
	codesign --timestamp --sign "$(SIGN_IDENTITY)" $(DMG)
	xcrun notarytool submit $(DMG) --keychain-profile "$(NOTARY_PROFILE)" --wait
	xcrun stapler staple $(DMG)
	xcrun stapler validate $(DMG)
	spctl --assess --type open --context context:primary-signature --verbose $(DMG)

release:
	@git diff --quiet HEAD || (echo "Commit your changes before releasing." && exit 1)
	@git rev-parse -q --verify refs/tags/v$(APP_VERSION) >/dev/null && (echo "v$(APP_VERSION) already exists: bump the version in Info.plist." && exit 1) || true
	$(MAKE) notarized
	git push
	gh release create v$(APP_VERSION) $(DMG) $(ZIP) --title "Notchitup $(APP_VERSION)" $(if $(wildcard .build/release-notes.md),--notes-file .build/release-notes.md,--generate-notes)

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
