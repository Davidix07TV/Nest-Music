# Wrapped — redesign + "discreet" behaviour

Local draft only: nothing was committed, pushed, or released. Working tree is dirty on
`arena/dbfaaa49-nest-music`.

## What changed

### 1. One design language instead of twelve one-off pages

New shared kit under `ui/screens/wrapped/`:

| File | Role |
| --- | --- |
| `WrappedStyle.kt` | The Wrapped palette and type scale: OLED black, one crimson accent (`NestAppleRed` #FA2D48, the app accent), ink `#F7F7F9`, muted `#9A9AA2`, hairline `#2A2A2E`, surfaces `#1C1C1E`. All text uses `SFProDisplayFamily` (the app body face). |
| `components/WrappedBackdrop.kt` | Per-slide backdrop: black, a single radial bloom that fades in once, and — on the "number one" slides — the cover itself at 22 % alpha under a black scrim so each page is tinted by its own track. No drifting shapes, no `Random` in composition. |
| `components/WrappedPage.kt` | Page shell (`Reveal` fade+slide, hairline rule, `WrappedCountUp`, `WrappedCover`, `WrappedRankRow`). |

Pages rewritten on top of the kit (`pages/`):

- `WrappedIntro.kt` — year in the app typeface inside a soft bloom, brand eyebrow, one white pill CTA. The pill stays tappable while stats load (a small ring spins next to the label) so the flow is never a dead end.
- `WrappedMinutesTease.kt` / `WrappedMinutesScreen.kt` — same shell; minutes count up, `**bold**` runs render as bright semibold text.
- `WrappedTotalPages.kt` — the three "how much" slides share one layout (label → count-up → hairline → one line).
- `WrappedRevealPages.kt` — top song / album / artist: cover (square 20 dp radius, circle for artists), title, hard measure line, minutes.
- `WrappedTop5Pages.kt` — the three top-five lists share a hairline-separated row (rank `01…05`, 44 dp cover, title, supporting line). Old files `WrappedTop5SongsScreen.kt`, `WrappedTop5ArtistsScreen.kt`, `WrappedTopSongScreen.kt`, `WrappedTopArtistScreen.kt`, `WrappedTotalSongsScreen.kt`, `WrappedTotalArtistsScreen.kt`, `AlbumPages.kt` were folded into these three files.
- `PlaylistPage.kt` — cover, title, one action that morphs Idle → "Saving…" → saved, in place.
- `ConclusionPage.kt` — logo mark, thank-you, credits, close pill.

Hard-coded `RoundedCornerShape(3.dp)` is gone; covers/lists use 10–20 dp or `CircleShape` (the app rule: never sharp corners). Deleted `components/AnimatedBackground.kt`, `AnimatedDecorativeElement.kt`, `AutoResizingText.kt` — the `Random.nextInt()` calls inside composition were what made Wrapped feel unstable.

### 2. Chrome (`WrappedScreen.kt`)

- No more `Scaffold`/`TopAppBar`: a transparent overlay with **close** (left), `NN / 14` counter (centre), **mute** (right), and a 2 dp progress rule at the bottom.
- Tap anywhere toggles that chrome, so the pages can breathe full screen. The system status/nav bar icon appearance is saved, forced light while Wrapped is on screen and restored on exit.
- Pages reveal on `settledPage` (not mid-flight), so a swipe never triggers half-animations.
- Audio, lifecycle pause/resume, `BackHandler` and the "mark as seen" back stack signalling are unchanged in behaviour.

### 3. Wrapped is now discreet

- **No self-advance.** `WrappedMinutesTease` used to jump forward after 3500 ms. The timer is gone: every page waits for the reader.
- **The Home card is a suggestion, not a banner.** `WrappedHomeCard.kt` replaces the old full-width "YOUR WRAPPED IS READY!" card with a single quiet row (year chip, title, subtitle, Open pill, "Not now"). It disappears as soon as the flow is opened *or* dismissed.
- **One showing per year.** `showWrappedCard` (`HomeViewModel`) now goes through the pure `WrappedVisibility.shouldOfferCard(wantsReminder, seenYear, year, inYearEndWindow)`: `wantsReminder && inYearEndWindow && seenYear != year`. The old "toggle forces the card forever" escape hatch is gone; opening the card now also marks the year seen.
- **Replay stays.** Settings → Content → **View Wrapped** (`view_wrapped`) still opens the flow at any time. The switch is now labelled **Yearly Wrapped reminder** with the description "Get a single quiet card on Home when a new yearly Wrapped is available" (default on).
- **Snackbars reduced to one**, and only when the reader explicitly taps "Not now": *"You can replay Wrapped any time from Settings → Content"*.

### 4. Strings

38 new English strings (plus one renamed label) in `app/src/main/res/values/metrolist_strings.xml` only (no `values-*/` touched): eyebrows, units, captions, card strings, mute/unmute, replay hint, playlist cover description. No `versionCode`/`versionName` change, no new dependency, no schema change.

### 5. Test added

`app/src/test/kotlin/com/nestmusic/music/ui/screens/wrapped/WrappedVisibilityTest.kt` pins the discreet rules: offered once in the year-end window, never for a seen year, offered again for a new year, never outside the window, never when the reminder is off.

## Verification performed

Could not build: this environment has **no JDK, no Android SDK, no Gradle dependencies** (`which java javac` → nothing), so `./gradlew :app:assembleFossDebug`, `:app:testFossDebugUnitTest` and Compose previews could not run. Everything below is static.

- `python3 -c "xml.etree…parse(metrolist_strings.xml)"` → valid XML; no duplicate `<string name>`; no collisions with any `values-*/` file.
- Script check over every touched Kotlin file: no unbalanced braces/parentheses; no unused imports; no `R.string.*` reference that does not exist (`MISSING: []`); no leftover references to the deleted composables (`AnimatedBackground`, `AnimatedDecorativeElement`, `AutoResizingText`, `onPlayTop`, `onNavigateForward`, `wrapped_ready_title`).
- All touched files decode as UTF-8 (repo CI enforces it for changed files).
- `grep` for `RoundedCornerShape(3.dp)` / `RectangleShape` in `ui/screens/wrapped` → none.

## How to test (on a device/emulator)

1. `./gradlew :app:assembleFossDebug` then install; also run `./gradlew :app:testFossDebugUnitTest --tests "*WrappedVisibilityTest*"`.
2. Settings → Content → **View Wrapped**: swipe through all 14 pages. Check that each page fades in only when the page settles, that the counter goes `01 / 14 → 14 / 14`, that the close and mute buttons work, and that a tap hides/shows the chrome.
3. Leave the app mid-flow and come back: audio pauses/resumes, the page stays where it was.
4. On the playlist page press **Create playlist**: button → "Saving…" → "Saved"; the playlist appears in the library with the year cover.
5. Press Back or the close X from any page: you land on Home with no snackbar, and re-entering Settings → View Wrapped works as before.
6. Discreteness: with the app in a December/January window (or by setting the device clock so `WrappedConstants.IS_IN_YEAR_END_WINDOW` is true) and `wrapped_seen_year` cleared, Home shows the single card once. Tap **Not now** → card gone + one snackbar. Return to Home → the card does not come back. Turn **Yearly Wrapped reminder** off → no card at all next window. Turn it back on → the card returns only for a year not yet seen.
7. While the card shows a spinner (stats still computing), tap **Open**: Wrapped opens and pages fill in as data lands; no dead end.
8. Light theme: system status/nav icons stay legible (light) inside Wrapped and revert after closing.

---

# Round 2 — family type, honest states, real share

This round changes behaviour and layout again, not just values. Everything below is local only:
no commit, no push, no workflow.

## 1. Wrapped now speaks the app's typeface

`WrappedStyle` used `SFProDisplayFamily` while every other screen runs on Outfit, so Wrapped looked
like a guest poster inside the app. All five text roles (eyebrow, title, display number, body,
caption) now use `OutfitFamily`, and the tracking was retuned for it: eyebrow 11 sp / 2.0 sp
letterspacing, titles SemiBold with −0.5 sp, numbers SemiBold with −2.0 sp. The scale and the
poster-sized numbers stay; only the voice changed. `Font.kt`'s comment no longer claims that
Wrapped or the lyrics player import SF Pro.

## 2. One wash instead of a glow

`WrappedBackdrop` drew an off-centre **radial** crimson bloom. A radial halo behind big numbers is
exactly the "glow" the Nest language avoids, so it is now a vertical wash that falls off to the
opposite edge (`drawWash`, linear gradient at 0.10 alpha). The blurred cover behind the content and
its black scrim are unchanged. `WrappedIntro` lost the 220 dp radial circle behind the year: the
number, a hairline and the brand line now carry the opening page.

## 3. Loading and failure are pages, not zeros

`WrappedManager.prepare()` used to have no failure path: a thrown query escaped into the caller and
`isDataReady` stayed `false` forever, so every slide would have shown its empty state. Now:

- `WrappedState.status: WrappedDataStatus` (`Idle` / `Preparing` / `Ready` / `Failed`).
- `prepare()` is re-entrant safe (a second caller no longer runs the eight queries again), catches
  failures into `Failed`, and `retry()` re-runs the year from `Idle`.
- The gate is a pure function, `wrappedPageMode(status)`, tested in `WrappedPageModeTest`.
- Every slide except the intro renders `WrappedStatusPage` (spinner + "Counting your year") or
  `WrappedErrorPage` (statement + **Try again**), keeping the slide's own eyebrow so the reader
  always knows which section they are in.
- `HomeViewModel` now waits for `Ready` *or* `Failed`; waiting only for ready would have hung.
- Two real crashes fixed on the way: `topSongs.subList(5, size)` and `subList(2, 5)` throw on a year
  with fewer tracks; both ranges are clamped.

## 4. Empty top-five is a sentence, not five blank rows

`WrappedTopListPage` takes `emptyRes` and, when the list is empty, shows one line of copy plus the
usual caption. No invented data, no placeholder covers.

## 5. Share on the last page

`ConclusionPage` gained a secondary, outline-style **Share your year** pill above the filled Close
button (still one filled action per page). It sends a plain-text summary built from state already on
screen — minutes, songs, artists, top song — with `wrapped_share_empty_song` when there is no top
song. `Intent.ACTION_SEND` + chooser, no image generation library, no new permission.

## 6. Home card and player brought into the same language

- `WrappedHomeCard`: radial glow behind the year chip → flat `NestAppleRed@16%` disc; local
  `RoundedCornerShape(18.dp)` and 16 dp padding → `NestCorners.rowShape()` / `NestSpacing.gutter`.
- `Player.kt`: the transport played in `NestTangerine` (≈ the accent) while the rest of the sheet and
  the nested controls use `primary`; both now read `MaterialTheme.colorScheme.primary`. The play disc
  used `NestSunsetBrush` behind the icon (invisible, since a nested `background` painted over it)
  and a 24/36 dp corner animation; it is now one flat circle in every background style, so the
  sheet has a single accent. Secondary actions (share, like, more, lyrics-menu) moved from
  `textButtonColor` to `surfaceContainerHighest` so they stop competing with the play disc; spacing
  between them is 8 dp on Nest and `NestSpacing.rowGap` otherwise. The artist line dropped from
  16 sp `titleMedium` (identical to the title) to `bodyMedium` at 72 % ink, so title → artist reads
  as hierarchy. Title↔seek gap tightened from 24 dp to 18 dp on Nest.

## New strings

`wrapped_loading_title`, `wrapped_loading_hint`, `wrapped_error_title`, `wrapped_error_hint`,
`wrapped_error_retry`, `wrapped_share_summary`, `wrapped_share_chooser`, `wrapped_share_text`,
`wrapped_share_empty_song`, `wrapped_empty_top_songs`, `wrapped_empty_top_albums`,
`wrapped_empty_top_artists` — all in `metrolist_strings.xml`.

## Still not verified

No JDK/Gradle/Android SDK in this environment: nothing was compiled, no unit test was executed and
no screen was rendered. Verified statically only: brace/paren balance on every touched file, XML
well-formedness and no duplicate string names, `R.string` references all resolve, no new unused
imports (compared against `HEAD` per file).

---

# Round 3 — the Apple Music player is excluded from the redesign

The Apple Music Now Playing (`AppleMusicPlayer` + `ui/player/nest/**`) was adapted from the original
Apple Music layout, and it was designed against the **pre-redesign** theme. Rather than refactoring
it, its original variants are isolated so the redesign cannot leak into it — and so the screen does
not become a second design system for everything else.

## What is isolated, and how

1. **Typography** — `theme/Type.kt` keeps `AppTypography` (Nest/Outfit) and gains
   `AppleMusicTypography`: the exact SF Pro Display scale (48 → 11 sp, bold displays, near-zero
   tracking on body) this app shipped before the redesign. `Theme.kt` selects it only for the
   Apple player appearance when Nest UI is enabled.
   Contrast: `LegacyTypography` (in `NestUi.kt`) is the stock Material 3 scale for the *classic*
   interface, not the Apple Music one — they are different things.
2. **Colour ramp** — `theme/NestPalette.kt` gains `AppleMusicDarkScheme` /
   `AppleMusicLightScheme`, the pre-redesign neutral ramp (`#070708/#0E0E10/#161618/#1C1C1E/#2C2C2E`,
   outline `#48484A`, red `secondary`), selected through
   `nestColorScheme(..., appleMusicPlayer = true)`. Default is `false`, so every other caller is
   unchanged.
3. **Scope** — `Theme.kt` provides `LocalAppleMusicAppearance`, reconstructed from the original
   dark/light, pure-black and accent **inputs**. Nest UI uses the original palette, SF Pro type and
   `AppleMusicShapes` (10/16/22/30/40 dp); classic UI preserves its original Material You/custom-seed
   palette, `LegacyTypography` and inherited shapes. `Player.kt` applies this appearance in
   the `PlayerStyle.APPLE_MUSIC` branch and forwards it only to player-owned global overlays. The previous dark/pure-black locals are superseded.
4. **Mini-player exception (corrected after audit)** — previously it actually inherited the Apple
   theme; the earlier report was incorrect. `AppleMusicPlayer.kt` now has just a theme slot around
   its existing collapsed `MiniPlayer` call. `Player.kt` captures the app palette, typography,
   shapes, text style, selection colours and indication **before** entering Apple scope and
   restores them inside that slot only. `MiniPlayer.kt` is unchanged in this audit; the expanded
   Apple controls, lyrics, queue and local dialogs remain in Apple scope.
5. **Queue panel** (`nest/NestQueuePanel.kt`) — the header label and the compact list are back to
   the original type (`18 sp` bold "Playing Next", `4 dp` row rhythm, `12 dp`/`8 dp` corners,
   `48 dp` cover). The **localised** wording stays (`playing_next`, `n_song` plurals): wording is not
   a visual variant, and the old `"%d tracks"` was English-only and wrong for a queue of one.
6. **Controls** (`nest/NestPlayerControls.kt`) — credits metrics are back to the original
   (`17 sp` artist at 73 %, bold `22 sp` title with `-0.3 sp` tracking). The added `contentDescription`s
   on the star, ellipsis, transport and play/pause stay: accessibility is a fix, not a style.

Everything else keeps the Nest design: `Player.kt` (classic sheet), `MiniPlayer`, all other screens,
`Type.kt`/`NestPalette.kt` defaults, `NestCorners`/`NestSpacing`.

## Playback behaviour is untouched

Nothing in `MusicService.kt`, `MainActivity.kt` or `TaskRemovalPolicy.kt` changed in this round or in
this redesign. The recents-dismissal rule stands as written: `TaskRemovalPolicy.plan(isCasting)`
always returns `stopPlayback = true`, `removeNotification = true`, and `disconnectCast = isCasting`,
with no playback-state input at all — so a swipe removes the task and the media card even while
paused and while casting, while Home/background never reaches `onTaskRemoved`.

## Release workflow: a dry run now uploads nothing

`.github/workflows/release.yml` has exactly three steps that can write outside the run, and all three
carry the same string-based guard, `!(github.event_name == 'workflow_dispatch' &&
github.event.inputs.dry_run == 'true')`:

| Step | Writes | dry_run=true | push to master / non-dry dispatch |
|---|---|---|---|
| `Upload APK artifacts` | workflow artifact (APK) | skipped | runs |
| `Upload build logs` (`if: failure()`) | workflow artifact (log) | skipped | runs on failure |
| `Publish release` | tag + GitHub release | skipped (also requires `github.ref == refs/heads/master`) | publishes |

`github.event.inputs.dry_run` is read as a string, so it cannot be confused by boolean coercion;
`inputs.dry_run` (used before) is the typed boolean context.


## Follow-up audit before commit

See `docs/apple-player-isolation-audit.md` for the exhaustive controls/queue call-site comparison,
theme inheritance proof, shared dependency boundaries, static results and outstanding device checks.
The earlier claim of zero duplicate imports was also incorrect: `Player.kt` already has three
duplicated SleepTimer imports at HEAD. This audit adds no new duplicates.


### Player-owned global overlays (latest follow-up)

Player/lyrics menus, nested dialogs and media details now carry the original Apple appearance to
the existing global sheet hosts via scoped MenuState/BottomSheetPageState handles. Shared item,
cover, settings-row and handle variants select original metrics only in that scope. Mini-player
menus restore unscoped handles; normal navigation destinations keep the app redesign. Four new
state-routing JUnit tests are written but unrun. See the audit and `docs/preflight-local.md` for
static checks, path inventory, cache protection and the publication preflight status.
