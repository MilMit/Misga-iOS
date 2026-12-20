# Sileo packages

Choose the Legacy rootful build for the iOS 12 target or one of the Modern rootful and rootless packages for firmware 15.0 and later. Both rootful packages use iphoneos-arm Debian metadata and carry ARM64 binaries. The rootless package uses iphoneos-arm64 and installs in /var/jb/Applications. Each has the same package ID, so choose one layout.

Open the matching local DEB in Sileo. The scripts ask uicache to register or unregister only the Misga bundle. Confirm that the host can open and that the extension appears in Messages settings. Registration and shared-container behavior require device verification.

Misga-Sileo.zip contains legacy/, rootful/ and rootless/ flat repository layouts. Each includes a Release file, compressed and plain Packages indices, an icon, a depiction and the referenced binary. To host them, extract the archive to an HTTPS static site and point Sileo at the selected directory including its trailing slash. Use a separate feed for each layout.
