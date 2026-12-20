# Building the app

The release build host used Xcode 26.6 (17F113), Apple Swift 6.3.3 and the iOS 26.5 SDK. Use an Xcode installation selected via DEVELOPER_DIR or xcode-select. Both targets use Swift 5 language mode. The checked-in project needs no generator.

```sh
swift test
python3 Scripts/audit.py
Scripts/build-ipa.sh Legacy
Scripts/build-ipa.sh Modern
Scripts/stage-deb.sh Legacy
Scripts/stage-deb.sh Modern
```

The IPA scripts check both Mach-O files, bundle metadata, architectures, library references, resources and ZIP integrity. The staging scripts use macOS codesign and produce app tarballs for the Debian builder. On a host with GNU dpkg-deb, run Scripts/package-deb.sh for each of legacy, rootful and rootless, then python3 Scripts/sileo-index.py and python3 Scripts/release-files.py. Release outputs live in dist.

To run UI tests use xcodebuild with the Misga scheme and an installed iOS simulator as the destination. See .github/workflows/ios.yml for the compiler-pinned differential test and the simulator command.
