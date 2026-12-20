# iOS 12 build

Run `Scripts/build-ipa.sh Legacy` with Xcode 26.6. The script explicitly requests ARM64, the device SDK and deployment target 12.0. It fails if either the host or extension has a different minimum in its Info.plist or Mach-O load commands. The Legacy package carries the Swift runtime libraries selected by Xcode for back deployment.

The Modern artifact uses the same sources with deployment target 15.0. Use a compatible Mac or a self-hosted runner with the recorded Xcode toolchain to repeat these checks when hosted images change. The build validates the deployment metadata. A physical A7 device is still needed to verify launch and extension activation.
