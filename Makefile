APP := build/SSH Manager.app
DEST ?= /Applications

.PHONY: app install run clean

app:
	./scripts/build-app.sh

install: app
	-osascript -e 'quit app "SSH Manager"'
	rm -rf "$(DEST)/SSH Manager.app"
	cp -R "$(APP)" "$(DEST)/"
	open "$(DEST)/SSH Manager.app"

run: app
	open "$(APP)"

clean:
	rm -rf .build build
