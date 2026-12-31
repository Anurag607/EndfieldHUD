# Account Linking removed

Aster has no Account Linking module, Connect control, credential reader, account
synchronization, Sanity gauge or recovery popover on macOS. Personal Profile
remains an editable, local-only card. Game-related fields are cosmetic values
entered by the user and are never locked by a sync provider.

Existing caches and Keychain entries are preserved and unused. Windows excludes
the Account Linking owner from application registration/navigation; its historical
libraries and isolated fixtures remain in the repository. Native Windows testing
was skipped at the user’s request.

See [removed features](../REMOVED_FEATURES.md) for restoration requirements and
[feature catalog](feature-catalog.md) for retained local functions.
