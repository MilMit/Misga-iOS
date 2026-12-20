# Troubleshooting

If Misga is absent from the Messages filter selector, check that the installed host contains PlugIns/MessageFilter.appex, both targets were signed for their actual bundle IDs, and Messages filtering is enabled. Inspect the device console for registration errors without exporting message text.

If Test Lab matches but a live message is unaffected, check message type, sender eligibility and the selected extension. If a custom rule only works inside the app, verify the App Group entitlement and provisioning of both targets. A shared-storage warning means custom configuration may be unavailable to the extension.

If an update fails, check network connectivity and that the latest public fork release has both rule assets. Schema, signature, hash or minimum-version mismatches reject the candidate. Embedded or previously installed rules remain available.
