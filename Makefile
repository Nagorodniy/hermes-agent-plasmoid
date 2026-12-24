PKG_ID := org.viktor.hermesagent
KPKG := kpackagetool6 --type Plasma/Applet
PACKAGE := dist/$(PKG_ID).plasmoid
MO := contents/locale/ru/LC_MESSAGES/plasma_applet_$(PKG_ID).mo

.PHONY: all translations check package install uninstall clean

all: check package

translations:
	msgfmt --check -o $(MO) po/ru.po

check:
	python3 tools/check.py
	msgfmt --check -o /dev/null po/ru.po

package: translations
	python3 tools/build.py

install: package
	-$(KPKG) --upgrade $(PACKAGE) >/dev/null 2>&1 || $(KPKG) --install $(PACKAGE)
	@echo "Installed. Restart plasmashell to reload: systemctl --user restart plasma-plasmashell.service"

uninstall:
	-$(KPKG) --remove $(PKG_ID)

clean:
	rm -rf dist contents/scripts/__pycache__
