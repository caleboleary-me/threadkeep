<p align="center">
  <img src="Assets/Threadkeep.png" width="112" alt="Threadkeep app icon" />
</p>

<h1 align="center">Threadkeep</h1>
<p align="center">Your conversations, yours to keep.</p>
<p align="center">macOS 14+ · Apple Silicon &amp; Intel · MIT licence</p>

Threadkeep is a native macOS utility for exporting your locally stored iMessage and SMS conversations to CSV, plain text or standalone HTML. It works entirely on your Mac without accounts, analytics, network requests or third-party dependencies.

## Design previews

![Threadkeep welcome screen](docs/figma/welcome.png)

<p align="center">
  <a href="docs/figma/conversations.png"><img src="docs/figma/conversations.png" width="32%" alt="Choose a conversation" /></a>
  <a href="docs/figma/export-options.png"><img src="docs/figma/export-options.png" width="32%" alt="Configure export options" /></a>
  <a href="docs/figma/export-complete.png"><img src="docs/figma/export-complete.png" width="32%" alt="Export complete" /></a>
</p>

[View the full design in Figma](https://www.figma.com/design/q398CywqDi4AnhNgrgoUAg/Threadkeep-UI?node-id=4-987)

## Features

- Export individual iMessage and SMS conversations as **CSV, TXT or HTML**.
- Search by contact name, phone number or email address.
- Export all available messages, the last 30 days, the last year or a custom date range.
- Optionally resolve addresses to Contacts names and merge unambiguous matches.
- Include attachment counts and preserve message timestamps and sender details.
- Read modern encoded message text where supported; retain and flag undecodable records.
- Track export progress and cancel without leaving a partial archive.
- Native SwiftUI interface with light and dark modes and reduced-motion support.

## Installation

Requires **macOS 14 Sonoma or newer**. The Universal app supports both Apple Silicon and Intel Macs.

1. Open [Releases](https://github.com/caleboleary-me/threadkeep/releases/latest) and download the Universal ZIP.
2. Extract the ZIP and move **Threadkeep.app** into your Applications folder.
3. Open Threadkeep. This release is ad-hoc signed, not Apple-notarised. If macOS blocks an independently downloaded copy, verify the checksum first and use the app-specific **Open Anyway** option in System Settings → Privacy & Security, if offered. Do not disable Gatekeeper globally. Alternatively, build from source.
4. Follow the in-app setup. In **System Settings → Privacy & Security → Full Disk Access**, add Threadkeep and enable it.
5. Quit and reopen Threadkeep if prompted. Contacts permission is optional.

The SHA-256 checksum in the release can be verified by running `shasum -a 256 Threadkeep-v1.0.0-universal.zip` and comparing the result with `SHA256SUMS.txt`.

## Export formats

| Format | Best for |
| --- | --- |
| CSV | Structured archival, analysis and spreadsheet imports |
| TXT | A simple, portable transcript |
| HTML | A readable, self-contained transcript in a browser |

CSV includes message timestamps, sender, message text, service, sender address, message identifier, text status and optional attachment count. HTML and TXT are readable transcripts rather than full-fidelity metadata archives.

## Privacy and scope

Threadkeep opens the local Messages SQLite database read-only. Contact information is processed locally, and no data is transmitted. Archives are saved only to the location you choose. Temporary exports use restrictive file permissions and are atomically renamed after completion.

Full Disk Access is a broad macOS permission. Grant it only if you trust the app. You can revoke it after exporting. Treat exported files as sensitive, since they may contain phone numbers, addresses, timestamps and private messages.

- Threadkeep exports direct conversations stored locally. It does not recover deleted or unsynced messages, and group conversations are excluded.
- Attachment **counts** are supported. Media files themselves are not exported.
- Unknown encoded content is retained as an unreadable record rather than guessed.
- Contact matching is conservative, with region-specific normalisation for Australian, US and Canadian domestic numbers.
- CSV preserves exact message text, including formula-like prefixes. Import as text with spreadsheet formula evaluation disabled where possible.
- The underlying Messages database schema is undocumented and can change with macOS updates. Compatibility with every supported OS version has not yet been independently tested.

## Build from source

Install Apple's Xcode Command Line Tools with `xcode-select --install`, then clone this repository and run:

```sh
./build.sh           # Universal build
./build.sh arm64     # Apple Silicon only
./build.sh x86_64    # Intel only
./Scripts/test.sh    # Synthetic database tests
./Scripts/release.sh
```

The app is created in `.build/universal/Threadkeep.app` (or the selected architecture's directory). The release script creates a ZIP and SHA-256 checksum in `dist/`.

The build requires a compatible macOS SDK. An optional `SIGN_IDENTITY` environment variable selects a signing identity; the default is ad-hoc signing. Developer ID signing and notarisation are not included in the release.

## Project structure

- `Sources/` — SwiftUI screens, application state, styling and the SQLite export layer.
- `Resources/` — app metadata.
- `Assets/` — app icon.
- `Scripts/` — build, test, packaging and icon tools.
- `Tests/` — tests using a fully synthetic SQLite fixture.
- `docs/figma/` — original Figma frame exports containing only demo data.

## Contributing

Bug reports and pull requests are welcome. Please never attach a real Messages database, exported transcript, or private contact details to an issue. Use fictional or anonymised examples.

## Credits and licence

Created and maintained by [Caleb O’Leary](https://github.com/caleboleary-me).

Copyright © 2026 Caleb O’Leary. Released under the [MIT licence](LICENSE). Copies and substantial portions of the software must retain the copyright and licence notice.
