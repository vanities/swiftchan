# Contributor Guidelines

`CLAUDE.md` is a compatibility symlink to this file.

Swiftchan is a SwiftUI imageboard app using MVVM, SwiftData, and Swift Package Manager. The app requires iOS 18.0 or later. Video playback uses KSPlayer and FFmpegKit; CocoaPods and MobileVLCKit are no longer used.

## iPad testing

Read [docs/ipad-testing.md](docs/ipad-testing.md) for regular-width reading and catalog navigation, native orientation preparation, fixture safety, and simulator videos. Check iPad mini portrait and iPad Pro landscape, and adapt to the available window. Capture native main display 1 and verify actual window/PNG geometry. Use `uv run` for Python helpers; keep `CLAUDE.md` linked to this file.

## iPhone Duo testing

Read [docs/iphone-duo-testing.md](docs/iphone-duo-testing.md) before Duo layout, pose, or recording work. Native `agent-device@0.21.20` hinge control is verified for open, book, and closed; use the scoped Duo toolchain and confirm angle plus app-visible geometry. A manual tabletop quarter-turn is verified; automated physical rotation remains unverified. Capture the lit panel explicitly and distinguish live continuity from saved-state reopening. Use `uv run` for Python helpers. Keep `CLAUDE.md` as the compatibility symlink to this file.

Keep the catalog's OP card grid across devices. Compact phones, the closed Duo, and an active native Duo division use two columns; flat Duo and iPad derive additional columns from the full catalog width (`FoldLayout`: a card is at least 200 pt on a display that unfolds, four across a flat Duo, and at least 140 pt elsewhere). The boards list pairs its rows on a flat or book-pose Duo and stays one list everywhere else, the accessibility text sizes included. A screen covered by a pushed one is told about no fold, so take the pose from `FoldLayout.Memory`, never straight from `GeometryProxy.foldPose`. Tapping a card pushes a full-screen thread on every device, including Tabletop and iPad. Do not keep the catalog above or beside the selected thread. Back must restore the catalog's scroll position. Check the real two-to-more-to-two fold transition and background/foreground restoration of a visible reply. In the gallery, media at rest may use the strip beside the closed Duo's camera but never sits under the camera, and gallery controls, a video's transport bar included, stay in the safe area. A zoomed image is drawn past its frame, as on every device, so it can pass under the camera while the reader pans it. Give every toolbar item a title and a symbol, and leave the ellipsis symbol to the system's overflow menu.

## Setup and validation

- Use Xcode 26.6 (CI uses this version); updated packages require at least Swift 6.2 / Xcode 26.
- iPhone Duo layouts compile only against the iOS 27.1 or 27.2 SDK (`IPHONE_DUO_LAYOUTS`), so GitHub Actions on Xcode 26.6 builds and tests without them. Xcode Cloud archives with its latest release Xcode (27.2 on 2026-12-14), so TestFlight builds include them. Check Duo changes locally with Xcode 27.2.
- Always open and build `swiftchan.xcworkspace`.
- Run `bundle install` for Fastlane. Use `bundle update` when intentionally updating the Ruby dependency lockfile.
- Resolve packages with `xcodebuild -resolvePackageDependencies -workspace swiftchan.xcworkspace -scheme swiftchan -clonedSourcePackagesDirPath build/SourcePackages -onlyUsePackageVersionsFromResolvedFile`.
- Run tests with `bundle exec fastlane tests`. The default simulator is iPhone 17; override it with `TEST_DEVICE="iPhone Air" bundle exec fastlane tests`.
- Install SwiftLint with `brew install swiftlint`. Before committing, run `swiftlint lint --fix` on changed Swift files, then `swiftlint lint`. Builds only lint; they must not rewrite source files or dependencies.
- If macOS/Xcode is unavailable, state that tests could not be run in the PR summary.
- Keep changes on a branch and use a pull request. Keep commit messages concise.

## Architecture

- `swiftchan/swiftchanApp.swift`: entry point, Kingfisher limits, SwiftData model container.
- `swiftchan/Environment/AppState.swift`: observable app state and navigation.
- `swiftchan/Environment/UserSettings.swift`: preferences and sorting notifications.
- `swiftchan/ViewModels/`: observable main-actor models for boards, catalogs, threads, and recurring favorites.
- `swiftchan/Services/FourchanService.swift`: legacy API helpers and reply indexing; current loaders use the FourChan package's async interface.
- `swiftchan/Services/FourplebsService.swift`: archive retrieval.
- `swiftchan/Services/CacheService.swift`: local media cache and video header validation.
- `swiftchan/Services/Prefetcher.swift` and `swiftchan/Services/VideoPrefetcher.swift`: image and video prefetching.
- `swiftchan/Views/Media/Video/`: KSPlayer integration and playback controls.
- `swiftchan/Views/Media/Gallery/`: gallery paging and transitions.
- `swiftchan/Models/FavoriteThread.swift` and `swiftchan/Models/RecurringFavorite.swift`: persisted favorites. Consider existing stores when changing uniqueness or schema.

## Dependencies

Swift Package Manager manages FourChanAPI, Kingfisher, Defaults, SwiftUI Introspect, ConfettiSwiftUI, and KSPlayer/FFmpegKit. Use HTTPS URLs for public dependencies so contributors and CI do not need SSH keys.

When updating packages, commit identical `Package.resolved` files at `swiftchan.xcworkspace/xcshareddata/swiftpm/Package.resolved` and `swiftchan.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`. Xcode Cloud's existing archive workflow opens the project and requires the second path. After resolving from the top-level workspace, copy its lockfile to the project path. CI checks that they match and resolves both entry points with automatic updates disabled.

KSPlayer is intentionally pinned to `bb6d367c02f3247ef3f328dc0cfea34e77aef7c5` following an Xcode Cloud Metal compilation failure. Review that constraint before changing the revision. Consult current KSPlayer documentation and verify WebM/MP4 playback, paging, seeking, and gallery dismissal when changing playback behavior.

## Tests and releases

- Unit tests live in `swiftchanTests/`; ensure new files belong to the Xcode test target.
- UI tests live in `swiftchanUITests/`. The shared scheme runs `BrowsingUITests` for following/editing generals, link validation, reading restoration, and unread navigation. These tests use a debug-only in-memory favorites store (`--ui-testing`); Thread UI tests opt into a deterministic debug-only fixture with `--ui-thread-fixture`; older live-network UI tests remain excluded.
- Add focused regressions for behavior fixes. Prefer fixtures and injected loaders over live network dependencies.
- GitHub Actions builds and runs unit and focused UI tests for pull requests.
- The build/test step has a 35-minute limit within the 40-minute job. A cold hosted build plus the full UI suite exceeded the earlier 25-minute limit while tests were still passing; keep time for compilation and slower simulator interaction. Gallery paging returns to the post associated with the selected media; test that post after dismissing the gallery instead of expecting the first post to remain onscreen. Allow up to 60 seconds for the first Files picker on a cold hosted simulator; captured failures showed its remote view empty after the earlier 20-second wait. Favorites export checks must identify the actual `Browse View (Picker)` plus either `DOCPicker.filenameTextField` or Save. Verify the expected backup filename whenever its field is exposed. Captured hosted runs show that Browse can expose the filename without Save, while a folder can expose Save without the filename field.
- `bundle exec fastlane beta` signs and uploads a TestFlight release, then bumps the build number. Run it only when releasing is requested.
- Certificates are managed with Fastlane match (`make renew_certs` / `make get_certs`).
