# Decisions

These decisions were established before the Codex adaptation. This log preserves their rationale and scope; acceptance does not mean every feature is implemented. Check [ROADMAP.md](ROADMAP.md) for delivery status.

## Accepted product and architecture decisions

- **Members**: one shared space per instance with any number of members (a couple, a family, friends). Roles: `owner` and `member`; equal rights on content, owners manage members and settings. No multiple spaces per instance.
- **Reminders**: delivered by email through the owners' own SMTP server. No Web Push (it routes through browser vendors' services) and no messenger bots.
- **Places**: plain-text name plus optional coordinates on events, and a map of memories. Tiles are self-hosted PMTiles rendered with MapLibre – no external tile, style or font requests. Place search uses a bundled GeoNames gazetteer. GPS from a photo's EXIF is offered as a suggestion for the event's coordinates at upload, then stripped from the files, including the originals – no stored, exported or downloaded file contains location data.
- **Notes**: limited Markdown, rendered and sanitized on the server.
- **ICS feed**: not planned. Data stays inside the app.
- **Imports**: only bulk photo/video upload (plus restoring Herbarium's own export). No Google Takeout or ICS import.
- **Encryption at rest**: kept for the database and all media. A lost master key means lost data; setup warns about this.
- **2FA**: optional TOTP per user with recovery codes.
- **PWA**: installable, no offline mode, no user data cached on devices.
- **Styling**: own CSS on design tokens, no CSS framework.
- **First-run setup**: guarded by a one-time code the app writes to `setup-code` on the data volume (never logged), deleted once the owner exists.
- **Referrer policy**: `same-origin` instead of `no-referrer`, because `no-referrer` makes browsers send `Origin: null` on form posts and breaks the CSRF origin check.

## Agent context

Status: accepted.

Use root `AGENTS.md` as the authoritative instructions for Codex and other coding agents. Keep `CLAUDE.md` as a secondary entry point that imports it. This preserves Claude compatibility while avoiding two copies of project policy that can drift. Update shared guidance only in `AGENTS.md`.

## Recording future decisions

For a significant change to architecture, security, dependencies, data formats or product scope, append a record with:

- A stable heading and status: proposed, accepted or superseded.
- Context: the concrete problem and constraints.
- Decision: the selected approach and why it was selected.
- Alternatives: relevant options and why they were set aside.
- Consequences: costs, limitations, migration needs and affected documentation.

Do not invent historical rationale or approval dates. Mark proposals clearly. Keep superseded decisions with a link to their replacement. Small implementation details belong in code or a commit message.

## Compiled translations and saved member locales

Status: accepted.

Replace the interim TypeScript dictionaries with Paraglide JSON catalogs and a typed adapter that preserves the existing component API. Paraglide and its message-format plugin are MIT-licensed development dependencies, justified by typed message generation and locale-specific plural variants. Load the format plugin from the installed package rather than a CDN to keep builds reproducible and runtime traffic local.

Pass the locale explicitly to every generated message call. A global locale would risk mixing languages across concurrent server requests. Preserve the small adapter rather than rewriting every auth component; adding a message now requires a catalog entry and an adapter entry.

Store a nullable locale on the encrypted user record. Null preserves browser-language detection for existing accounts; an explicit preference follows the member across devices. A server form action changes only the authenticated member's preference and redirects, preserving operation without client JavaScript. No public locale endpoint or extra cookie is needed. English uses the CLDR default Sunday week start; Belarusian and Russian use Monday.

## Local typography and device appearance

Status: accepted.

Use bundled DejaVu Serif and Sans, distributed under their included permissive font license, for full Belarusian Cyrillic coverage without runtime font requests or another npm dependency. The fonts add approximately 1.1 MiB of static assets; `font-display: swap` keeps text visible while they load.

Keep appearance on the device with an allowlisted localStorage preference. System appearance remains the default and works without JavaScript. A small external same-origin script applies manual overrides before paint under the existing strict CSP. Language remains an account preference. A database theme column would add a migration and require authentication for a preference also useful on login and setup screens.

Use native date, month and four-digit year inputs for the initial precision picker. This provides browser keyboard support and progressive form submission without introducing a date-picker dependency. Event validation and normalization belong to phase 3 server schemas.

## Event date precision, DST and restricted notes

Status: accepted.

Use `@js-temporal/polyfill` (ISC), rather than custom offset calculations, to validate real calendar dates and convert local inputs under IANA zone rules. Reject nonexistent clock times. Ask for an explicit earlier/later occurrence for repeated times, independently for start and end, and preserve the selected instants when editing. Date-only values remain strings; approximate dates normalize to the first day of the selected period. Date-only plans finish only after the final UTC date/month/year boundary has elapsed; timed plans finish at their end instant, or their start when no end is supplied.

Use markdown-it and sanitize-html (both MIT) for event notes. Parser restrictions provide the small supported syntax; a separate explicit HTML allowlist provides the security boundary. Store Markdown source, render on the server, forbid raw HTML/images and force safe link relations. These dependencies replace fragile custom Markdown or HTML parsing and are kept out of client bundles.

Start with one optional fixed category (`trip`, `date`, `milestone`) rather than a tag-management service. The event table retains one identity when a plan becomes a moment. A local sort date permits indexed year filtering without interpreting date-only values as instants.

## Server-first event forms and deletion

Status: accepted.

Event forms use explicit text date formats with separate mode and precision selectors. This keeps every create/edit flow usable without JavaScript, including approximate dates and arbitrary time zones. The shared native DatePicker remains available for progressively enhanced feature screens; it is not the event validation boundary. Server errors preserve bounded known fields, reject duplicate and unknown fields and never echo passwords.

Every member can edit or delete any event, preserving the circle's equal content access. Deletion is permanent. The original password requirement was superseded by the shared content deletion decision below. Record only the event identifier, actor and client address in the audit log, atomically with deletion; never include title, notes, place or coordinates. Completing a plan changes its kind in place, and the edit path enforces the same elapsed-period rule.

## Occasion rules and local-date expansion

Status: accepted.

Store an RFC 5545 frequency and interval on the original encrypted event row. The BSD-3-Clause `rrule` library generates candidate dates within the requested range. The editor exposes yearly and monthly presets and custom daily, weekly, monthly and yearly intervals. Keeping the supported rule fields bounded limits query cost and makes every supported rule editable and summarizable in all three locales.

Use the original date and local clock as the anchor. For yearly February 29 occasions, choose the last of February 28 and 29 so the occasion occurs once every selected year. For timed occasions, resolve each candidate with Temporal in the saved time zone, skip gaps and use the earlier instant for future folds. Preserve the original instant and the elapsed duration of timed events. Date-only event spans retain their original number of days.

## Temporary Picomatch fork for build tooling

Status: accepted.

CVE-2026-112366 affects Picomatch through version 4.0.7, and the advisory lists no fixed release. Vite, Vitest, Svelte Check and Paraglide bring it into the development dependency tree. Use a local MIT-licensed fork of 4.0.7 for those tools until a fixed upstream release is available. The fork rejects repeated extglobs before producing their regular expressions. Ordinary wildcards, brace alternatives and non-repeating extglobs remain available.

The override resolves to the tracked source under `vendor/picomatch`, which GitHub Actions and Docker both install with `npm ci`. The fork is development-only. Keep the full audit at its existing severity threshold. npm identifies the fork separately, so maintainers must track upstream Picomatch advisories while the override is present. After a patched upstream version is available, remove the local dependency and override, regenerate the lockfile and verify the full audit, tests and Docker build.

## Media processing and encrypted files

Status: accepted.

Use one random AES-256-GCM key per original, preview and thumbnail. A tagged header and 256 KiB authenticated segments let the server verify and return only the bytes requested by a browser. Wrap file keys in SQLite and keep ciphertext on the data volume. Write and sync the files before publishing their rows in one transaction. A restart can reclaim encrypted files left outside that transaction.

Use Busboy (MIT) for bounded streaming multipart parsing and `sharp` (Apache-2.0, with LGPL-compatible libvips) for image derivatives. Some image and video readers need seekable input. A Python helper passes anonymous Linux memory files to ExifTool, FFmpeg and `sharp` so tools can seek without creating plaintext files on the data volume. Each tool process runs with Landlock, seccomp and resource limits. Uploads run one at a time to bound aggregate memory. Supported videos use H.264 or HEVC in MP4 or MOV, with an H.264/AAC derivative for browser playback.

Image originals preserve compressed data, orientation, capture timestamps, color profiles and allowlisted camera settings. Video originals preserve compressed picture and audio samples, creation time and display rotation. Opaque tags, metadata tracks and supplementary video messages can carry location, so the cleaning step removes those carriers. This can discard some non-location camera or video metadata. Downloaded originals are the cleaned originals.

## Reminder email and durable delivery claims

Status: accepted.

Use Nodemailer (MIT-0) for authenticated SMTP, certificate-verified TLS and plain-text MIME composition. Only the operator's configured relay receives connections, and its credentials come from a mounted secret file. Members opt in with an email address and time zone. A shared event can have several reminder offsets, but each delivery belongs to a single member and local event occurrence.

Keep both pending deliveries and completed or ambiguous claims in SQLCipher. SMTP acceptance and a local database update cannot be atomic. Saving the claim before submission prevents a duplicate after a crash. This can omit a reminder when the process dies after claiming it or the relay disconnects after receiving the message. Retry explicit temporary rejections and known pre-submission failures. Keep claim records until the event or member is deleted so changing the same occurrence's settings cannot send the same reminder twice.

## Timeline anchors and pagination

Status: accepted.

Use the shared event's original local start date for its timeline position, including for occasions. This gives each event one entry in the story while the calendar expands recurring dates. Order ties by event ID and preserve the original precision in the visible date label. Use the existing categories for filtering.

Fetch 24 events at a time and use the indexed date and ID pair as the boundary in either direction. This bounds the rendered entries per request, works without JavaScript and lets the link continue working if its anchor is deleted. A year can span multiple batches. Each event shows at most one thumbnail, so opening a timeline page keeps its media requests bounded.

## Offline basemap and place search

Status: accepted.

Use Protomaps v4 MVT archives in PMTiles v3 so operators can pick the coverage and maximum zoom for their volume. MapLibre GL JS and the PMTiles client are BSD-3-Clause. The full upstream Protomaps layer set now replaces the original hand-picked layers so existing archives can display their buildings, addresses, paths and points of interest. Herbarium applies its own Linen and Kupalle colors to the upstream style and serves its glyphs and sprites alongside the event markers. The asset endpoint streams fixed files under session checks and sends an ETag for the open archive. Replacing the archive by rename lets a request finish against the file it opened.

MapLibre 6 supports a locally bundled module worker. `worker-src 'self'` works on the initial document and after SvelteKit client navigation. The map makes same-origin requests for every resource under the existing CSP.

Bundle a read-only GeoNames SQLite FTS5 snapshot for Belarus and worldwide cities from the GeoNames cities5000 extract. Keep the public dataset separate from SQLCipher so the app can replace it with the build and keep member records and backups independent of the gazetteer. A reproducible importer indexes alternate names in the three supported locales where GeoNames provides them. Place search does not require a basemap archive.

## Dashboard and the time-together anchor

Status: accepted.

Use the earliest started occasion of type Anniversary as the time-together anchor. Its original date already records a milestone the circle chose to celebrate. This reuses shared event editing and avoids a separate instance preference. Circles with several anniversaries use the earliest one, and editing or deleting it can change the count. The anniversary highlight uses the next occurrence across all anniversaries.

Upcoming shows the next start per occasion so frequent recurrences leave room for other events. The dashboard uses the member's calendar day and shows timed starts in that member's time zone. On this day recalls original dates, so a recurring occasion contributes its original entry and a leap-day entry is recalled on February 29. Recent memories follow upload order. The Memories gallery follows capture order within each event group.

## Portable content archives

**Status:** Accepted.

A versioned ZIP of JSON and cleaned originals is the portable copy of the shared chronicle. It includes event coordinates, author display names, original filenames, album memberships and reminder offsets. Account credentials, login usernames, SMTP preferences, sessions, invites, audit history and internal key material stay out of a member's export. An encrypted volume backup serves as the complete operational backup.

An operator restores a ZIP with the app stopped after setting up the first owner on an empty destination. Rebuilding derivatives and encrypting under the destination key keeps the archive independent of the original server and its master key. Imported attribution profiles have disabled sign-in. The owner can invite members to the new instance.

## Resumable startup key rotation

**Status:** Accepted.

At startup a migration transaction re-wraps media keys and re-seals TOTP fields. A keyed fingerprint ties that transaction to the intended new master key. The database retains the fingerprint across the separate SQLCipher rekey transaction. Startup clears the marker only after reopening with the intended new key. This keeps the existing media ciphertext and lets operators recover with both key files after an interruption. The deployed process uses a rollback journal during rekey and requires exclusive access to the volume.

## File-level media import receipts

**Status:** Accepted.

Bulk import reuses the individual upload pipeline and commits each clean original before a member reviews organization. This makes completed files durable and keeps partial raw files in anonymous memory. Members can pause and resume the queue or reselect the same files after reopening it. An interrupted file starts again. The database stores an instance-keyed HMAC of raw uploads for duplicate detection and an import-scoped receipt to skip completed transfers. The random HMAC key lives inside SQLCipher, so encrypted volume restores and master key rotation preserve duplicate detection. Portable exports contain cleaned originals and omit upload fingerprints and import state. GPS offers stay in page memory and follow the same consent rule as individual uploads.

## Undated plans and their reminder schedules

**Status:** Accepted.

A plan can be stored with an explicit undated mode and null date, time zone and sort fields. Assigning, changing or clearing its date updates the same event row, including when it already has memories or a place. The database checks that only plans can be undated. The migration rebuilds the event table with referential actions suspended and checks the foreign keys before committing.

The Events list can filter for undated plans. Calendar, timeline, countdowns and reminder scheduling operate on saved dates. Pinned undated plans may appear on the map in views without a year filter. Plans retain their saved reminder offsets while undated, and schedule changes discard pending deliveries while retaining prior claims and receipts. Portable archives use manifest version 2 and the restore command accepts version 1 for existing dated records.

## Upload receipts for a selected destination

**Status:** Accepted.

Uploads started from an event, album or the Memories gallery reuse the bounded, encrypted one-file pipeline. The browser sends one request per selected file with a random receipt key. The server commits the memory, album membership when applicable, and a member- and destination-bound receipt together. Retrying the same selection reuses that key, including after a response is lost. Receipts are operational data and stay in the encrypted database.

Members can place an existing memory in a different event or keep it in the gallery without changing album memberships. A location offer from an event upload is bound to that event as well as the memory and session. Bulk import can use its separate unbound offer only when it creates an event for the reviewed group.

## Event groups in Memories

**Status:** Accepted.

Use the existing event link to give photos and videos shared context in the Memories gallery. Include unlinked files in their own group. Sort groups by their newest memory and paginate the resulting order so even a large event can be browsed with a bounded number of thumbnails per page. Show member-written captions in the gallery and lightbox. Keep original filenames available on the details page and on downloads.

## Shared places and event history

Saved places form a circle-wide address book in the encrypted database. The original design copied its label and coordinates into the event. The saved place links decision below supersedes that part of the design. The original event location remains its first stop, including for photo suggestions. Additional stops have an explicit order and share the event's lifetime. Portable archive version 3 includes both collections and restores archives from versions 1 and 2.

## Events, Plans and Memories in the navigation

Status: accepted.

Use Events for past moments and recurring occasions, Plans for ideas and activities the circle is organizing, and Memories for photos, videos and albums. Give these sections their own starting actions. Calendar and Map can show entries from multiple sections together. A plan ready to record becomes a moment once a member confirms it. The same event ID preserves bookmarks, authorship and media attachments, and existing plan filters redirect to Plans. This change requires no data migration.

## Restrict the container media tool dependencies

Status: accepted.

Alpine 3.25 supplies updated BusyBox and musl packages. Its full FFmpeg packages also pull in networking and streaming libraries, including librist and cJSON. The upload worker processes local media through inherited descriptors and does not need those libraries. Build FFmpeg 9.1 from its verified upstream release with network support and automatic external library detection disabled. Retain the required H.264, AAC, JPEG and PNG encoders, native decoders, and zlib, and enable only the formats, protocols and filters needed for media processing and its verification. The source archive is distributed alongside the binaries. Future FFmpeg security releases require updating the source version and checksum and verifying media processing.

The December 2026 Docker Scout report also lists CVE-2025-25469, which FFmpeg's [security release history](https://ffmpeg.org/security.html) records as fixed in 8.0, and CVE-2026-119586, which Alpine [backports in sqlite 3.54.1-r1](https://gitlab.alpinelinux.org/alpine/aports/-/blob/3.25-stable/main/sqlite/APKBUILD). Installed package versions and the actual backport are evidence of remediation when a scanner uses an upstream version range.

## Confirming shared content deletion

Status: accepted. Supersedes password confirmation for routine content deletion.

Members can already edit shared content. For a single event, plan, memory, album or saved place, show the consequence in a disclosure and require a deliberate submit from a current member session. Validate the confirmation field and reject cross-site form posts. Keep the audit entry atomic with the database deletion. A person who already has access to an unlocked member session can confirm these deletions. Operations on credentials, two-factor settings, exports and keys keep their password verification.

## Saved place links

Status: accepted.

Store the saved place ID alongside each linked event location. A rename updates the name on linked primary locations and additional stops in the same transaction. A stop keeps the coordinates recorded when the place was chosen, so moving the address-book entry preserves the route of earlier events. Deleting the saved place clears its linked IDs and preserves the last saved names and coordinates. Members can enter a custom location on any stop.

When upgrading an existing database or restoring an older archive, recover links whose name and coordinates match exactly one saved place. Older entries with changed locations or more than one match remain custom. Archive version 4 preserves explicit links and custom locations.
