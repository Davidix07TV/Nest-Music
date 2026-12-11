/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens.wrapped

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.VerticalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.nestmusic.music.LocalNavController
import com.nestmusic.music.R
import com.nestmusic.music.ui.screens.Screens
import com.nestmusic.music.ui.screens.wrapped.components.WrappedErrorPage
import com.nestmusic.music.ui.screens.wrapped.components.WrappedStatusPage
import com.nestmusic.music.ui.screens.wrapped.pages.ConclusionPage
import com.nestmusic.music.ui.screens.wrapped.pages.PlaylistPage
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedIntro
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedMinutesScreen
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedMinutesTease
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedTop5AlbumsScreen
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedTop5ArtistsScreen
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedTop5SongsScreen
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedTopAlbumScreen
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedTopArtistScreen
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedTopSongScreen
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedTotalAlbumsScreen
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedTotalArtistsScreen
import com.nestmusic.music.ui.screens.wrapped.pages.WrappedTotalSongsScreen
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.launch

sealed class WrappedScreenType {
    object Welcome : WrappedScreenType()

    object MinutesTease : WrappedScreenType()

    object MinutesReveal : WrappedScreenType()

    object TotalSongs : WrappedScreenType()

    object TopSongReveal : WrappedScreenType()

    object Top5Songs : WrappedScreenType()

    object TotalAlbums : WrappedScreenType()

    object TopAlbumReveal : WrappedScreenType()

    object Top5Albums : WrappedScreenType()

    object TotalArtists : WrappedScreenType()

    object TopArtistReveal : WrappedScreenType()

    object Top5Artists : WrappedScreenType()

    object Playlist : WrappedScreenType()

    object Conclusion : WrappedScreenType()
}

@Composable
fun WrappedScreen() {
    val context = LocalContext.current
    val manager = remember { provideWrappedManager(context) }

    CompositionLocalProvider(LocalWrappedManager provides manager) {
        WrappedScreenContent()
    }
}

@Composable
fun WrappedScreenContent() {
    val navController = LocalNavController.current
    val context = LocalContext.current
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    val manager = LocalWrappedManager.current
    val audioService = remember { WrappedAudioService(context) }
    val lifecycleOwner = LocalLifecycleOwner.current

    val onClose: () -> Unit =
        remember(navController) {
            {
                // Remember the dismissal on both possible return entries so the card does
                // not come back on the next Home visit, then get out of the way.
                runCatching {
                    navController.previousBackStackEntry?.savedStateHandle?.set("wrapped_seen", true)
                }
                runCatching {
                    navController.getBackStackEntry(Screens.Home.route).savedStateHandle["wrapped_seen"] = true
                }
                if (!navController.popBackStack()) {
                    navController.navigate(Screens.Home.route) {
                        popUpTo(Screens.Home.route) { inclusive = true }
                    }
                }
            }
        }

    BackHandler(onBack = onClose)

    DisposableEffect(Unit) {
        val window = (view.context as? android.app.Activity)?.window
        val controller = window?.let { WindowCompat.getInsetsController(it, view) }
        val previousLightStatusBars = controller?.isAppearanceLightStatusBars
        val previousLightNavigationBars = controller?.isAppearanceLightNavigationBars

        // The page is black in either theme, so the system icons have to stay light while it
        // is on screen and go back to whatever the rest of the app uses afterwards.
        controller?.apply {
            isAppearanceLightStatusBars = false
            isAppearanceLightNavigationBars = false
        }

        val observer =
            LifecycleEventObserver { _, event ->
                when (event) {
                    Lifecycle.Event.ON_PAUSE -> audioService.pause()
                    Lifecycle.Event.ON_RESUME -> audioService.resume()
                    else -> Unit
                }
            }
        lifecycleOwner.lifecycle.addObserver(observer)

        onDispose {
            lifecycleOwner.lifecycle.removeObserver(observer)
            audioService.release()
            previousLightStatusBars?.let { controller?.isAppearanceLightStatusBars = it }
            previousLightNavigationBars?.let { controller?.isAppearanceLightNavigationBars = it }
        }
    }

    val screens =
        remember {
            listOf(
                WrappedScreenType.Welcome,
                WrappedScreenType.MinutesTease,
                WrappedScreenType.MinutesReveal,
                WrappedScreenType.TotalSongs,
                WrappedScreenType.TopSongReveal,
                WrappedScreenType.Top5Songs,
                WrappedScreenType.TotalAlbums,
                WrappedScreenType.TopAlbumReveal,
                WrappedScreenType.Top5Albums,
                WrappedScreenType.TotalArtists,
                WrappedScreenType.TopArtistReveal,
                WrappedScreenType.Top5Artists,
                WrappedScreenType.Playlist,
                WrappedScreenType.Conclusion,
            )
        }
    val pagerState = rememberPagerState(pageCount = { screens.size })
    val state by manager.state.collectAsStateWithLifecycle()
    val isMuted by audioService.isMuted.collectAsStateWithLifecycle()

    val messagePairSaver =
        Saver<MessagePair, List<Any>>(
            save = { listOf(it.range.first, it.range.last, it.teaseRes, it.revealRes) },
            restore = {
                MessagePair(
                    range = (it[0] as Long)..(it[1] as Long),
                    teaseRes = it[2] as Int,
                    revealRes = it[3] as Int,
                )
            },
        )
    val messagePair =
        rememberSaveable(state.totalMinutes, saver = messagePairSaver) {
            WrappedRepository.getMessage(state.totalMinutes)
        }

    var chromeVisible by remember { mutableStateOf(true) }

    LaunchedEffect(Unit) { manager.prepare() }

    LaunchedEffect(pagerState, state.trackMap) {
        if (state.trackMap.isEmpty()) return@LaunchedEffect

        snapshotFlow { pagerState.currentPage }.distinctUntilChanged().collect { page ->
            audioService.playTrack(state.trackMap[screens[page]])
        }
    }

    Box(
        modifier =
            Modifier
                .fillMaxSize()
                .background(Color.Black)
                // A tap on empty space hides the controls so the artwork can breathe; taps on
                // buttons and rows are consumed by those children first.
                .pointerInput(Unit) {
                    detectTapGestures { chromeVisible = !chromeVisible }
                },
    ) {
        VerticalPager(
            state = pagerState,
            modifier = Modifier.fillMaxSize(),
            pageSpacing = 0.dp,
        ) { page ->
            val screen = screens[page]
            // A page without numbers must not look like a page of zeros: while the year is being
            // counted every data slide says so, and if reading the year failed the reader gets a
            // retry right there instead of an empty poster.
            val pageMode =
                if (screen is WrappedScreenType.Welcome) {
                    // The intro needs no numbers: it is the page that explains the wait.
                    WrappedPageMode.Content
                } else {
                    wrappedPageMode(state.status)
                }
            when (pageMode) {
                WrappedPageMode.Error -> {
                    WrappedErrorPage(
                        eyebrow = wrappedEyebrow(screen),
                        onRetry = { scope.launch { manager.retry() } },
                    )
                }

                WrappedPageMode.Loading -> {
                    WrappedStatusPage(eyebrow = wrappedEyebrow(screen))
                }

                WrappedPageMode.Content -> WrappedPageContent(
                    screen = screen,
                    state = state,
                    messagePair = messagePair,
                    pagerState = pagerState,
                    page = page,
                    onIntroNext = { scope.launch { pagerState.animateScrollToPage(1) } },
                    onClose = onClose,
                )
            }
        }

        AnimatedVisibility(
            visible = chromeVisible,
            enter = fadeIn(tween(220)),
            exit = fadeOut(tween(160)),
            modifier = Modifier.align(Alignment.TopCenter),
        ) {
            WrappedChrome(
                page = pagerState.currentPage,
                pageCount = screens.size,
                isMuted = isMuted,
                onClose = onClose,
                onToggleMute = { audioService.toggleMute() },
            )
        }

        AnimatedVisibility(
            visible = chromeVisible,
            enter = fadeIn(tween(220)),
            exit = fadeOut(tween(160)),
            modifier = Modifier.align(Alignment.BottomCenter),
        ) {
            WrappedProgress(
                progress = (pagerState.currentPage + 1f) / screens.size.toFloat(),
            )
        }
    }
}

/**
 * One data slide. Split out of the pager lambda so the loading/failure gate above stays readable
 * and each page keeps exactly the props it had before.
 */
@Composable
private fun WrappedPageContent(
    screen: WrappedScreenType,
    state: WrappedState,
    messagePair: MessagePair?,
    pagerState: PagerState,
    page: Int,
    onIntroNext: () -> Unit,
    onClose: () -> Unit,
) {
    when (screen) {
        is WrappedScreenType.Welcome -> {
            WrappedIntro(
                isDataReady = state.isDataReady,
                onNext = onIntroNext,
            )
        }

        is WrappedScreenType.MinutesTease -> {
            WrappedMinutesTease(
                messagePair = messagePair,
                isDataReady = state.isDataReady,
            )
        }

        is WrappedScreenType.MinutesReveal -> {
            WrappedMinutesScreen(
                messagePair = messagePair,
                totalMinutes = state.totalMinutes,
                isVisible = pagerState.settledPage == page,
            )
        }

        is WrappedScreenType.TotalSongs -> {
            WrappedTotalSongsScreen(
                uniqueSongCount = state.uniqueSongCount,
                isVisible = pagerState.settledPage == page,
            )
        }

        is WrappedScreenType.TopSongReveal -> {
            WrappedTopSongScreen(
                topSong = state.topSongs.firstOrNull(),
                isVisible = pagerState.settledPage == page,
            )
        }

        is WrappedScreenType.Top5Songs -> {
            WrappedTop5SongsScreen(
                topSongs = state.topSongs.take(5),
                isVisible = pagerState.settledPage == page,
            )
        }

        is WrappedScreenType.TotalAlbums -> {
            WrappedTotalAlbumsScreen(
                uniqueAlbumCount = state.totalAlbums,
                isVisible = pagerState.settledPage == page,
            )
        }

        is WrappedScreenType.TopAlbumReveal -> {
            WrappedTopAlbumScreen(
                topAlbum = state.topAlbum,
                isVisible = pagerState.settledPage == page,
            )
        }

        is WrappedScreenType.Top5Albums -> {
            WrappedTop5AlbumsScreen(
                topAlbums = state.top5Albums,
                isVisible = pagerState.settledPage == page,
            )
        }

        is WrappedScreenType.TotalArtists -> {
            WrappedTotalArtistsScreen(
                uniqueArtistCount = state.uniqueArtistCount,
                isVisible = pagerState.settledPage == page,
            )
        }

        is WrappedScreenType.TopArtistReveal -> {
            WrappedTopArtistScreen(
                topArtist = state.topArtists.firstOrNull(),
                isVisible = pagerState.settledPage == page,
            )
        }

        is WrappedScreenType.Top5Artists -> {
            WrappedTop5ArtistsScreen(
                topArtists = state.topArtists,
                isVisible = pagerState.settledPage == page,
            )
        }

        is WrappedScreenType.Playlist -> {
            PlaylistPage(isVisible = pagerState.settledPage == page)
        }

        is WrappedScreenType.Conclusion -> {
            ConclusionPage(
                isVisible = pagerState.settledPage == page,
                onClose = onClose,
            )
        }
    }
}

/**
 * The eyebrow for a slide that cannot show its number yet. It names the section the reader is on
 * (listening time, top songs…), never a placeholder, so loading and failure still read in context.
 */
@Composable
private fun wrappedEyebrow(screen: WrappedScreenType): String =
    when (screen) {
        is WrappedScreenType.Welcome -> stringResource(R.string.wrapped_intro_title)
        is WrappedScreenType.MinutesTease, is WrappedScreenType.MinutesReveal ->
            stringResource(R.string.wrapped_eyebrow_minutes)
        is WrappedScreenType.TotalSongs -> stringResource(R.string.wrapped_eyebrow_you_played)
        is WrappedScreenType.TopSongReveal -> stringResource(R.string.wrapped_eyebrow_top_song)
        is WrappedScreenType.Top5Songs -> stringResource(R.string.wrapped_eyebrow_top5_songs)
        is WrappedScreenType.TotalAlbums -> stringResource(R.string.wrapped_eyebrow_you_visited)
        is WrappedScreenType.TopAlbumReveal -> stringResource(R.string.wrapped_eyebrow_top_album)
        is WrappedScreenType.Top5Albums -> stringResource(R.string.wrapped_eyebrow_top5_albums)
        is WrappedScreenType.TotalArtists -> stringResource(R.string.wrapped_eyebrow_you_followed)
        is WrappedScreenType.TopArtistReveal -> stringResource(R.string.wrapped_eyebrow_top_artist)
        is WrappedScreenType.Top5Artists -> stringResource(R.string.wrapped_eyebrow_top5_artists)
        is WrappedScreenType.Playlist -> stringResource(R.string.wrapped_eyebrow_playlist)
        is WrappedScreenType.Conclusion -> stringResource(R.string.wrapped_eyebrow_end)
    }

/** Thin top bar: close on the left, page counter in the middle, sound on the right. */
@Composable
private fun WrappedChrome(
    page: Int,
    pageCount: Int,
    isMuted: Boolean,
    onClose: () -> Unit,
    onToggleMute: () -> Unit,
) {
    val closeLabel = stringResource(R.string.close)
    val muteLabel = stringResource(if (isMuted) R.string.wrapped_unmute else R.string.wrapped_mute)

    Row(
        modifier =
            Modifier
                .fillMaxWidth()
                .windowInsetsPadding(WindowInsets.statusBars.only(WindowInsetsSides.Top))
                .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        ChromeButton(
            icon = R.drawable.close,
            contentDescription = closeLabel,
            onClick = onClose,
        )

        Spacer(Modifier.weight(1f))

        Text(
            text = "%02d / %02d".format(page + 1, pageCount),
            style = WrappedStyle.caption().copy(fontSize = 12.sp),
        )

        Spacer(Modifier.weight(1f))

        ChromeButton(
            icon = if (isMuted) R.drawable.volume_off else R.drawable.volume_up,
            contentDescription = muteLabel,
            onClick = onToggleMute,
        )
    }
}

@Composable
private fun ChromeButton(
    icon: Int,
    contentDescription: String,
    onClick: () -> Unit,
) {
    Box(
        modifier =
            Modifier
                .size(40.dp)
                .clip(CircleShape)
                .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            painter = painterResource(icon),
            contentDescription = contentDescription,
            tint = WrappedStyle.Ink.copy(alpha = 0.86f),
            modifier = Modifier.size(20.dp),
        )
    }
}

/** Two-pixel progress rule at the very bottom, above the navigation bar inset. */
@Composable
private fun WrappedProgress(
    progress: Float,
    modifier: Modifier = Modifier,
) {
    val clamped = progress.coerceIn(0f, 1f)
    Column(
        modifier =
            modifier
                .fillMaxWidth()
                .windowInsetsPadding(WindowInsets.navigationBars.only(WindowInsetsSides.Bottom)),
    ) {
        Box(
            modifier =
                Modifier
                    .fillMaxWidth()
                    .padding(horizontal = WrappedStyle.PageHorizontalPadding, vertical = 14.dp)
                    .height(2.dp)
                    .clip(RoundedCornerShape(percent = 50))
                    .background(WrappedStyle.Hairline),
        ) {
            Spacer(
                modifier =
                    Modifier
                        .fillMaxWidth(clamped)
                        .height(2.dp)
                        .clip(RoundedCornerShape(percent = 50))
                        .background(WrappedStyle.Ink.copy(alpha = 0.75f)),
            )
        }
    }
}
