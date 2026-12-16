app = Bar\ Humbug.app
bin = $(app)/Contents/MacOS/BarHumbug
resources = $(app)/Contents/Resources
icon = BarHumbug.icon

$(bin): BarHumbug.m Info.plist Makefile $(icon)/icon.json $(wildcard $(icon)/Assets/*)
	mkdir -p $(app)/Contents/MacOS $(resources)
	cp Info.plist $(app)/Contents/
	clang -fobjc-arc -framework Cocoa -Wall -o "$@" "$<"
	@set -e; tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT; \
	if xcrun --find actool >/dev/null 2>&1; then \
		xcrun actool $(icon) --compile $(resources) --app-icon BarHumbug \
			--platform macosx --target-device mac --minimum-deployment-target 27.0 \
			--output-partial-info-plist "$$tmp/icons.plist"; \
	else \
		echo "Using the Icon Composer artwork with Command Line Tools"; \
		png=$(icon)/Assets/$$(plutil -extract groups.0.layers.0.image-name raw $(icon)/icon.json); \
		mkdir "$$tmp/App.iconset"; \
		for size in 16 32 128 256 512; do \
			base="$$tmp/App.iconset/icon_$${size}x$$size"; \
			sips -Z $$size "$$png" --out "$$base.png" >/dev/null; \
			sips -Z $$((size * 2)) "$$png" --out "$$base@2x.png" >/dev/null; \
		done; \
		iconutil -c icns "$$tmp/App.iconset" -o $(resources)/BarHumbug.icns; \
	fi
	codesign --force --sign - $(app)

.PHONY: run
run: $(bin)
	open $(app)
