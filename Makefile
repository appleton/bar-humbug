app = MenuPreference.app
bin = $(app)/Contents/MacOS/MenuPreference

$(bin): MenuPreference.m Info.plist Makefile
	mkdir -p $(app)/Contents/MacOS
	cp Info.plist $(app)/Contents/
	clang -fobjc-arc -framework Cocoa -Wall -o $@ $<
	codesign --force --sign - $(app)

.PHONY: run
run: $(bin)
	open $(app)
