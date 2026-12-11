# Apple Music player isolation — pre-commit audit

Baseline: `c62299cd7a0b575a6f0fa0752697301041e18f2c` (HEAD before the redesign).
Local working branch: `arena/dbfaaa49-nest-music`. No commit, push or workflow dispatch.

## 1. Exhaustive controls and queue use-site comparison

Searched all Kotlin sources under `app/src`, including all flavors and tests, for **every function**
declared in `NestPlayerControls.kt` and `NestQueuePanel.kt`, not only their file names/imports.

| Function | All callers outside its declaring file |
|---|---|
| `NestPlayerTopStrip` | `AppleMusicPlayer` |
| `NestPortraitCredits` | `AppleMusicPlayer` |
| `NestMorphingArtwork` | `AppleMusicPlayer` |
| `NestAudioQualityBadge` | `AppleMusicPlayer` |
| `NestTransportRow` | `AppleMusicPlayer` |
| `NestVolumeRow` | `AppleMusicPlayer` |
| `NestPlayerActionRow` | `AppleMusicPlayer` |
| `NestQueuePanel` | `AppleMusicPlayer` |
| `NestExplicitBadge` | `NestQueuePanel` |
| `NestMarqueeText`, `NestTransportModeGlyph`, `NestPillSegment`, `NestBottomGlyph`, `NestCircleGlyph`, `NestTactileGlyph`, `QueueModePill` | Only callers in their declaring files |

**No caller in the classic player, mini-player or another screen.** Restoring these metrics does not
change a component those screens call. An extra appearance flag/duplicate implementation would
have no non-Apple caller today, so none was introduced. Accessibility descriptions and localized
queue text/counts remain. Removed the redesign's forced `.uppercase()` from the queue heading too.
The original English caption/count were hardcoded; localization can legitimately change text width.

## 2. Theme inheritance: defect and correction

Before this audit, the actual composition path was:

`Player.kt → MaterialTheme(Apple) → AppleMusicPlayer → BottomSheet.collapsedContent → MiniPlayer`.

`BottomSheet` does not reset MaterialTheme, and neither variant selected by `MiniPlayer` restores
an app theme. Consequently **both new and legacy mini-player variants inherited Apple typography
and palette**. The previous report claiming app-theme isolation was wrong.

Now `Player.kt` captures the surrounding app palette, typography, shapes, `LocalTextStyle`,
`LocalTextSelectionColors` and `LocalIndication` before entering Apple scope. A composable
`miniPlayerTheme` slot wraps only the existing collapsed `MiniPlayer` invocation, restoring those
values there. Its position/duration states, click handler, layout and design preference are unchanged.
The classic player's separate `MiniPlayer` call remains outside Apple scope and is untouched.

`AppleMusicPlayer.kt` is no longer byte-identical to HEAD: its only changes are that slot parameter
and the wrapper at the collapsed call. No expanded controls or screen layout were rewritten.

## 3. Pre-redesign appearance, not merely colours

The previous isolation missed original shapes, one pure-black colour, and the classic interface path.
They are corrected:

- `AppleMusicTypography`: all **15 TextStyle definitions** equal the original `AppTypography`
  (SF Pro Display family, sizes, weights, line heights and tracking).
- `AppleMusicShapes`: original **10/16/22/30/40 dp** slots, rather than redesigned 10/16/18/28/34.
  Default `NestShapes` and `coverShape()` retain the redesign for other screens.
- Apple palette: all explicitly assigned original dark/light roles match the baseline after
  applying the Apple overrides. Original pure-black container steps and `surfaceBright = #2C2C30`
  are restored. Light mode still ignores pure-black, as before.
- Accent seed, dark/light and pure-black inputs are captured in `MetrolistTheme`, rather than
  trying to reconstruct the seed from an already-resolved `primary`. The accent classification,
  luminance/contrast decisions and blend implementation are unchanged from HEAD.
- With `nestUi=false`, Apple retains the existing classic Material You/custom-seed palette,
  `LegacyTypography` and inherited Material shapes. The earlier unconditional Nest palette/SF Pro
  override was incorrect for this preference. The classic palette helper itself is unchanged.

`LocalAppleMusicAppearance` carries these three original theme values. It replaces the earlier
`LocalNestDarkTheme`/`LocalNestPureBlack` pair. Only the Apple branch reads it; the app's default
MaterialTheme still selects the redesign values.

### Other composition locals and shared dependencies

The Apple player and its nest components use `LocalPlayerInk`, `LocalPlayerInkGlow`,
`LocalPlayerAlphas`, context/density, haptics, lifecycle, player/database/listen-together connections,
menu state and bottom-sheet-page state. None of their definitions, provider values or usages was
changed in this audit. Ink/glow/alphas are still supplied inside AppleMusicPlayer from artwork and
player state, independently of MaterialTheme. The mini-player does not read those three locals.

The mini-player also reads layout direction, configuration/window info, glass backdrop and liquid
glass preference. The theme slot does **not** restore an entire saved composition context, so it
cannot accidentally replace sheet/backdrop, density, lifecycle or service locals. Material motion,
content colour and platform locals continue to inherit as before; Material palette/type/shapes and
text/selection/indication are explicitly scoped as described above. These are source-level checks,
not runtime instrumentation of the Compose library.

The expanded screen's `BottomSheet`, liquid-glass implementation, artwork/canvas pipeline,
transport glyphs, sliders, playback error UI, lyric loader and remaining `ui/player/nest/**` files
are unchanged against HEAD. Their fixed dimensions/shapes remain original. The nest implementation
has no direct `OutfitFamily`, `coverShape`, `NestCorners` or `NestSpacing` dependency. Its
Material typography reads inherit the original scale only while in Apple scope. The shared
standalone lyrics host used by the classic player still inherits the app theme, not this override.

**Global overlays (follow-up implemented):** the source audit confirmed that Apple-owned PlayerMenu,
lyrics options and media details belong to the player's UI. `PlayerAppearanceTheme` now scopes
`LocalMenuState` and `LocalBottomSheetPageState` with forwarding handles. Their `show` calls store
an appearance snapshot/origin marker on the **existing** global host state. The hosts resolve
the live `LocalAppleMusicAppearance` while open (snapshot fallback for isolated previews), so
dark/pure-black/accent changes are not frozen at opening. The two host composables apply it
around the whole sheet, including background, content colour, Material shapes and drag handle.
Nested openings inherit scoped handles too. Visibility, dismissal and content still forward to the
same host; ModalBottomSheet state is remembered outside the appearance branch. Appearance survives
the exit animation and resets on the next unscoped `show`, so app openings cannot inherit Apple.

Only the original-player flag enables original shared variants: menu handle (original gradient,
48×5 dp / 3 dp radius in Nest UI; 40×4 dp / 2 dp radius in classic UI), list/grid metrics and type,
thumbnail/cover shapes, media-detail settings groups/rows/icons, and loading placeholder corners.
`Menu.kt`, `NewMenuComponents.kt`, PlayerMenu and LyricsMenu implementations otherwise remain at HEAD.
Playlist picker rows are included because AddToPlaylistDialog is composed inside PlayerMenu.

The mini-player slot explicitly restores the **unscoped** menu/page handles and clears the original
appearance flag as well as restoring the app Material values. Its menus therefore keep the redesign.
Navigation targets (artist/album/library/equalizer/settings etc.) compose under the normal NavHost,
not under these overlay providers. No destination screens or MainActivity were changed this turn.
Local audio output/pipeline dialogs were already composed inside Apple and remain there.

This propagation is verified by source tracing, not runtime instrumentation. Four new
`PlayerOverlayStateTest` cases cover forwarding, shared visibility/dismissal, nested handles,
appearance retention and reset in state; they are **written but not executed** here. Live overlay
animations, navigation and pixel equivalence still require device/Compose verification.

## 4. Checks actually run (updated after overlay isolation)

All results below are **static**, compared with the local HEAD baseline:

- Automated normalized comparison: all 15 typography styles and 5 shape slots match.
- Automated comparison: explicit palette roles match for light/dark × pure-black off/on;
  custom-accent/contrast/blend source logic matches. This is not Kotlin execution or rendering.
- Exhaustive controls/queue use-site scan: no non-Apple external caller.
- Delimiter heuristic and tree-sitter Kotlin syntax parsing: 75 modified/untracked Kotlin files
  pass. Neither check performs Kotlin type checking or compilation.
- Unused-import heuristic versus HEAD: no newly unused imports reported (delegated get/set excluded).
- No new duplicate imports. Three duplicate SleepTimer imports already exist in Player.kt at HEAD;
  the previous report's stronger zero-duplicates claim was incorrect.
- Changed text files decode as UTF-8; default-values XML parses with no duplicated string/plural
  names; Kotlin string/plural references under app/src resolve to default resources.
- All 8 GitHub workflow YAML files parse; `git diff --check` passes.
- Playback sources, AppleMusicPlayer and MiniPlayer are byte-identical to the start of the latest
  overlay audit. Release workflow received additional dry-run-only cache protection (see preflight).

**Build/JUnit/lint: not run.** This environment has no java/javac/Gradle/Kotlin installation or
Android SDK. These static checks cannot establish compilation or runtime correctness.

**Visual verification: not run.** No emulator/device/screenshots were available. Required next:
compare expanded Apple screen, queue, lyrics and local audio dialogs against the baseline in light,
dark, pure-black and custom accent modes, with Nest UI both on and off; compare both mini-player
design preferences, classic player and standalone lyrics; check large text, portrait/landscape and
global menu/page overlays. The theme slot must remain app-styled through collapse/expand transitions.

Playback behavior is not changed by this audit. Device checks are still needed for recents dismissal
while playing/paused/casting, and for normal Home/background continuation. No Android build, APK
upload, workflow run, release, branch switch, commit or push was performed.


## 5. Publication status

See `docs/preflight-local.md` for the complete path inventory, local dry-run conditions, external
action/cache audit, remote branch check and the publication preflight status and latest security-permission blocker. No commit
or run SHA exists for these changes. The local HEAD remains the baseline listed above.
