app = Bar\ Humbug.app
bin = $(app)/Contents/MacOS/BarHumbug

$(bin): BarHumbug.m Info.plist Makefile
	mkdir -p $(app)/Contents/MacOS
	cp Info.plist $(app)/Contents/
	clang -fobjc-arc -framework Cocoa -Wall -o "$@" "$<"
	codesign --force --sign - $(app)

.PHONY: run
run: $(bin)
	open $(app)
