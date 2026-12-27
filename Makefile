APP := build/ArtistSSH.app
DEST ?= /Applications

.PHONY: app install run dmg release clean

app:
	./scripts/build-app.sh

install: app
	-osascript -e 'quit app "ArtistSSH"'
	-osascript -e 'quit app "SSH Manager"'
	rm -rf "$(DEST)/SSH Manager.app"
	rm -rf "$(DEST)/ArtistSSH.app"
	cp -R "$(APP)" "$(DEST)/"
	open "$(DEST)/ArtistSSH.app"

run: app
	open "$(APP)"

dmg: app
	./scripts/make-dmg.sh

release:
	./scripts/release.sh

clean:
	rm -rf .build build
