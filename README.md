# Misga for iOS

Misga is an offline Persian SMS/MMS filter for unknown senders. The UIKit app configures the IdentityLookup extension and includes a local Test Lab. The maintained Android source and its original credits are preserved in [Upstream/Android](Upstream/Android/README.md). [فارسی](README.fa.md)

<p align="center">
  <img src="Screenshots/home.png" alt="Misga home screen on the iPhone 17 Pro simulator" width="280">
  <img src="Screenshots/filter-studio.png" alt="Misga Filter Studio on the iPhone 17 Pro simulator" width="280">
</p>

[Download the iOS release](https://github.com/MilMit/Misga-iOS/releases/latest). Legacy targets iOS 12 and Modern targets iOS 15. Both build ARM64 device binaries. The release includes unsigned IPAs and three Debian packages. Hardware verification is pending. [Installation](INSTALLATION.md) · [Build](BUILD.md) · [Test results](TEST_REPORT.md)

## Using the filter

1. Install a provisioned build, open Misga and complete the setup guide. Enable unknown sender filtering and select Misga in the Messages filtering settings.
2. Use Filter Studio to add, preview, prioritise or disable a rule. Test Lab accepts a synthetic sender and sample message and explains the decision.
3. Use Import and export to transfer rules or settings through Files. A complete backup replaces the preferences. Rule files merge by ID.
4. Use Rule updates to check for a signed database from this fork. The app can also check daily when active. Local rules remain available offline.

Messages controls which incoming messages reach the extension. Known contacts and iMessage are outside this API. Misga has no access to the inbox or global message counts. [Apple’s SMS and MMS filtering documentation](https://developer.apple.com/documentation/identitylookup/sms-and-mms-message-filtering)

## Source

The host lives in App, the extension in MessageFilterExtension and the decision engine in SharedCore. Rules contains the signed catalogue. Tests, Scripts, Jailbreak and the GitHub workflows cover verification and packaging. GPL-3.0-only. The Persian presets and app icon derive from the original Misga project. [Third-party notices](THIRD_PARTY_NOTICES.md)
