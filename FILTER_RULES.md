# Rules and updates

Schema 1 stores an independent semantic rule-pack version and individually identifiable rules. Sender, body, literal and regex targets are supported. A sender restriction on a body rule makes both conditions necessary. Unicode normalization and optional compact literal matching leave regex syntax intact.

In the default mode, essential message structure and allow rules precede sender preferences and user block rules. Built-in block signals accumulate confidence points. Safe, Balanced and Strict thresholds are 90, 65 and 50. Explanations include category, matched IDs and score. Compatibility mode reproduces upstream preset decisions. iOS 12 maps promotional decisions to junk and transactional decisions to allow.

To update the feed, raise the rule-pack version, validate it, and generate the matching manifest using `python3 Scripts/sign-rules.py /path/to/private-key --notes 'Changes'`. Publish both JSON files as assets of the fork's latest public release. Clients verify the signature over the exact manifest payload, SHA-256 of the rules, schema, minimum app version and rule compilation before installing a newer version. Each latest release must carry both assets. Installing a rule update preserves user settings and retains the previous rule pack for rollback.
