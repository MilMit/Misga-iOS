# Signing

Register the host and nested extension bundle IDs with the same Apple development team and enable the same App Group on both. The defaults are net.milmit.misga, net.milmit.misga.messagefilter and group.net.milmit.misga. Generate matching provisioning profiles. A valid host profile alone is insufficient for the extension.

With both profiles and the corresponding identity installed, set TEAM_ID, APP_PROFILE, EXT_PROFILE, SIGN_IDENTITY and EXPORT_METHOD and run `Scripts/signed-archive.sh`. MISGA_BUNDLE_ID, MISGA_APP_GROUP and MINIMUM_OS are optional overrides. The manually triggered Provisioned IPA workflow reads signing material from the ios-signing environment. Its YAML lists the expected certificate, password, profiles and variables. Validate entitlements on the exported host and extension before device installation.

Rule packages use a separate P-256 key. Only its public representation ships in the binary. Keep the private signing key outside the repository and protect its backup. Changing the trusted key requires shipping an app update.
