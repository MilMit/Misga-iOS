# Package an Xcode-built app using standard Theos rootless scheme selection.
THEOS_PACKAGE_SCHEME ?= rootful
.PHONY: package legacy
package:
	../Scripts/package-deb.sh $(THEOS_PACKAGE_SCHEME)
legacy:
	../Scripts/package-deb.sh legacy
