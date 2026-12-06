/**
 * Metrolist Project (C) 2026
 * Licensed under GPL-3.0 | See git history for contributors
 */

package com.nestmusic.music.ui.screens

import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.Bitmap
import android.os.Message
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.net.toUri
import androidx.navigation.NavController
import com.nestmusic.innertube.YouTube
import com.nestmusic.innertube.utils.parseCookieString
import com.nestmusic.music.LocalPlayerAwareWindowInsets
import com.nestmusic.music.R
import com.nestmusic.music.constants.AccountChannelHandleKey
import com.nestmusic.music.constants.AccountEmailKey
import com.nestmusic.music.constants.AccountNameKey
import com.nestmusic.music.constants.DataSyncIdKey
import com.nestmusic.music.constants.InnerTubeCookieKey
import com.nestmusic.music.constants.VisitorDataKey
import com.nestmusic.music.ui.component.IconButton
import com.nestmusic.music.utils.reportException
import com.nestmusic.music.utils.safeDataStoreEdit
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import timber.log.Timber
import kotlin.coroutines.resume

private const val COOKIE_URL = "https://music.youtube.com"
private const val SIGN_IN_URL = "https://accounts.google.com/ServiceLogin?continue=https%3A%2F%2Fmusic.youtube.com"

/** Hosts the sign-in flow is allowed to navigate to. Everything else is blocked. */
private val TRUSTED_HOSTS =
    listOf(
        "music.youtube.com",
        "accounts.google.com",
        "accounts.youtube.com",
        "myaccount.google.com",
        "consent.youtube.com",
    )

private fun isTrustedLoginHost(host: String?): Boolean {
    if (host.isNullOrBlank()) return false
    val normalized = host.lowercase()
    return TRUSTED_HOSTS.any { normalized == it || normalized.endsWith(".$it") } ||
        normalized.endsWith(".google.com") ||
        normalized.endsWith(".youtube.com") ||
        normalized == "google.com" ||
        normalized == "youtube.com"
}

/**
 * A YouTube Music session is only usable when the cookie carries the SAPISID auth cookie.
 * The visitor cookie alone is handed out to anonymous visitors, so checking for "any cookie"
 * (as the old flow did) validated sign-in before the user had even picked an account.
 */
internal fun hasSignedInSession(cookie: String?): Boolean =
    !cookie.isNullOrBlank() && "SAPISID" in parseCookieString(cookie)

/** `evaluateJavascript` returns JSON: either `"value"`, `null` or `undefined`. */
private fun String?.jsValue(): String? =
    this?.trim()
        ?.removeSurrounding("\"")
        ?.takeUnless { it.isEmpty() || it == "null" || it == "undefined" }

@SuppressLint("SetJavaScriptEnabled")
@Composable
fun LoginScreen(navController: NavController) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    // Avoid the white flash before the Google page paints.
    val webViewBackground = MaterialTheme.colorScheme.surface

    var webView by remember { mutableStateOf<WebView?>(null) }
    var isLoading by remember { mutableStateOf(true) }
    var isVerifying by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var loginCompleted by remember { mutableStateOf(false) }

    // Values scraped from the page; the JS bridge fills them in as pages load and the
    // on-demand read below refreshes them right before the session is validated.
    val visitorDataFromWeb = remember { mutableStateOf("") }
    val dataSyncIdFromWeb = remember { mutableStateOf("") }

    val noSessionMessage = stringResource(R.string.login_no_session)
    val failureMessage = stringResource(R.string.login_error_generic)
    val currentNoSessionMessage by rememberUpdatedState(noSessionMessage)
    val currentFailureMessage by rememberUpdatedState(failureMessage)

    fun fail(message: String) {
        errorMessage = message
        isVerifying = false
    }

    fun restartIntoApp() {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
        if (intent == null) {
            navController.navigateUp()
            return
        }
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        try {
            context.startActivity(intent)
        } catch (e: ActivityNotFoundException) {
            Timber.e(e, "Login: cannot relaunch the app")
            navController.navigateUp()
        }
    }

    // Must be called from the main thread: WebView methods are main-thread only.
    suspend fun readConfigValue(script: String, fallback: () -> String): String =
        withTimeoutOrNull(2_000) {
            suspendCancellableCoroutine<String?> { continuation ->
                val view = webView ?: return@suspendCancellableCoroutine continuation.resume(null)
                // evaluateJavascript must run on the UI thread; this coroutine already is.
                view.evaluateJavascript(script) { value ->
                    if (continuation.isActive) continuation.resume(value.jsValue())
                }
            }
        } ?: fallback()

    suspend fun completeLogin() {
        if (isVerifying || loginCompleted) return

        isVerifying = true
        errorMessage = null

        try {
            val cookie = CookieManager.getInstance().getCookie(COOKIE_URL).orEmpty()
            if (!hasSignedInSession(cookie)) {
                fail(currentNoSessionMessage)
                return
            }

            val visitorData =
                readConfigValue("window.yt && window.yt.config_ ? window.yt.config_.VISITOR_DATA : null") {
                    visitorDataFromWeb.value
                }
            val dataSyncId =
                readConfigValue("window.yt && window.yt.config_ ? window.yt.config_.DATASYNC_ID : null") {
                    dataSyncIdFromWeb.value
                }.substringBefore("||")

            YouTube.cookie = cookie
            YouTube.visitorData = visitorData.takeIf { it.isNotBlank() }
            YouTube.dataSyncId = dataSyncId.takeIf { it.isNotBlank() }

            val info =
                try {
                    YouTube.accountInfo().getOrThrow()
                } catch (e: CancellationException) {
                    throw e
                } catch (e: Exception) {
                    Timber.e(e, "Login: account validation failed")
                    reportException(e)
                    fail(currentFailureMessage)
                    return
                }

            val saved =
                withContext(Dispatchers.IO) {
                    context.safeDataStoreEdit { settings ->
                        settings[InnerTubeCookieKey] = cookie
                        settings[VisitorDataKey] = visitorData
                        settings[DataSyncIdKey] = dataSyncId
                        settings[AccountNameKey] = info.name
                        settings[AccountEmailKey] = info.email.orEmpty()
                        settings[AccountChannelHandleKey] = info.channelHandle.orEmpty()
                    }
                }

            if (!saved) {
                fail(currentFailureMessage)
                return
            }

            Timber.d("Login: signed in as ${info.name}")
            loginCompleted = true
            withContext(Dispatchers.Main) { restartIntoApp() }
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            // The screen must never take the app down with it.
            Timber.e(e, "Login: unexpected failure")
            reportException(e)
            fail(currentFailureMessage)
        } finally {
            isVerifying = false
        }
    }

    fun observePage(url: String?) {
        val onYouTubeMusic = url?.toUri()?.let { it.scheme == "https" && it.host == "music.youtube.com" } == true
        if (!onYouTubeMusic || isVerifying || loginCompleted) return

        // Landing back on YouTube Music after choosing an account is the moment the
        // session becomes usable; validate it without waiting for a manual tap.
        val cookie = CookieManager.getInstance().getCookie(COOKIE_URL)
        if (hasSignedInSession(cookie)) {
            scope.launch { completeLogin() }
        }
    }

    fun releaseWebView() {
        val view = webView ?: return
        webView = null
        view.removeJavascriptInterface("Android")
        view.stopLoading()
        (view.parent as? ViewGroup)?.removeView(view)
        view.destroy()
    }

    DisposableEffect(Unit) {
        onDispose { releaseWebView() }
    }

    Column(
        modifier =
            Modifier
                .fillMaxSize()
                .background(MaterialTheme.colorScheme.background)
                .windowInsetsPadding(
                    LocalPlayerAwareWindowInsets.current.only(WindowInsetsSides.Horizontal),
                ),
    ) {
        LoginHeader(
            modifier = Modifier.windowInsetsPadding(WindowInsets.statusBars.only(WindowInsetsSides.Top)),
            canFinish = !isVerifying && !loginCompleted,
            onBack = { navController.navigateUp() },
            onFinish = { scope.launch { completeLogin() } },
        )

        if (isLoading || isVerifying) {
            LinearProgressIndicator(
                modifier =
                    Modifier
                        .fillMaxWidth()
                        .height(2.dp),
            )
        }

        Box(
            modifier =
                Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .windowInsetsPadding(LocalPlayerAwareWindowInsets.current.only(WindowInsetsSides.Bottom)),
        ) {
            AndroidView(
                modifier = Modifier.fillMaxSize(),
                factory = { viewContext ->
                    WebView(viewContext).apply {
                        val loginView: WebView = this
                        setBackgroundColor(webViewBackground.toArgb())
                        webViewClient =
                            object : WebViewClient() {
                                override fun onPageStarted(
                                    view: WebView,
                                    url: String?,
                                    favicon: Bitmap?,
                                ) {
                                    isLoading = true
                                }

                                override fun onPageFinished(
                                    view: WebView,
                                    url: String?,
                                ) {
                                    isLoading = false
                                    view.evaluateJavascript(
                                        "Android.onRetrieveVisitorData(window.yt && window.yt.config_ ? window.yt.config_.VISITOR_DATA : null)",
                                        null,
                                    )
                                    view.evaluateJavascript(
                                        "Android.onRetrieveDataSyncId(window.yt && window.yt.config_ ? window.yt.config_.DATASYNC_ID : null)",
                                        null,
                                    )
                                    observePage(url)
                                }

                                override fun onReceivedError(
                                    view: WebView,
                                    request: WebResourceRequest?,
                                    error: WebResourceError?,
                                ) {
                                    if (request?.isForMainFrame != true) return
                                    isLoading = false
                                    Timber.w("Login: main frame failed (${error?.errorCode})")
                                    if (!isVerifying) errorMessage = currentFailureMessage
                                }

                                override fun shouldOverrideUrlLoading(
                                    view: WebView,
                                    request: WebResourceRequest,
                                ): Boolean {
                                    if (!request.isForMainFrame) return false
                                    val uri = request.url
                                    val allowed = uri.scheme.equals("https", true) && isTrustedLoginHost(uri.host)
                                    if (!allowed) {
                                        Timber.w("Login: blocked navigation to ${uri.host}")
                                    }
                                    return !allowed
                                }
                            }

                        webChromeClient =
                            object : WebChromeClient() {
                                // Google's account picker opens in a popup window; without a
                                // chrome client the WebView silently drops it and the flow hangs.
                                override fun onCreateWindow(
                                    view: WebView,
                                    isDialog: Boolean,
                                    isUserGesture: Boolean,
                                    resultMsg: Message,
                                ): Boolean {
                                    val transport = resultMsg.obj as? WebView.WebViewTransport ?: return false
                                    val popup =
                                        WebView(view.context).apply {
                                            settings.configureForLogin(WebSettings.getDefaultUserAgent(view.context))
                                            CookieManager.getInstance().setAcceptThirdPartyCookies(this, true)
                                            webViewClient =
                                                object : WebViewClient() {
                                                    override fun shouldOverrideUrlLoading(
                                                        popupView: WebView,
                                                        request: WebResourceRequest,
                                                    ): Boolean {
                                                        if (!request.isForMainFrame) return false
                                                        val uri = request.url
                                                        val allowed =
                                                            uri.scheme.equals("https", true) &&
                                                                isTrustedLoginHost(uri.host)
                                                        // The chooser is rendered inside the main view: one
                                                        // history, one place where the session is detected.
                                                        if (allowed) view.loadUrl(uri.toString())
                                                        popupView.post {
                                                            popupView.stopLoading()
                                                            popupView.destroy()
                                                        }
                                                        return true
                                                    }
                                                }
                                        }
                                    transport.webView = popup
                                    resultMsg.sendToTarget()
                                    return true
                                }
                            }

                        settings.configureForLogin(WebSettings.getDefaultUserAgent(viewContext))
                        CookieManager.getInstance().apply {
                            setAcceptCookie(true)
                            setAcceptThirdPartyCookies(loginView, true)
                        }

                        addJavascriptInterface(
                            object {
                                @JavascriptInterface
                                fun onRetrieveVisitorData(value: String?) {
                                    value.jsValue()?.let { visitorDataFromWeb.value = it }
                                }

                                @JavascriptInterface
                                fun onRetrieveDataSyncId(value: String?) {
                                    value.jsValue()?.let { dataSyncIdFromWeb.value = it.substringBefore("||") }
                                }
                            },
                            "Android",
                        )

                        webView = loginView
                        loadUrl(SIGN_IN_URL)
                    }
                },
            )

            if (isVerifying) {
                VerifyingOverlay(modifier = Modifier.align(Alignment.Center))
            }

            errorMessage?.let { message ->
                LoginErrorCard(
                    message = message,
                    onRetry = {
                        errorMessage = null
                        isLoading = true
                        webView?.reload()
                    },
                    onDismiss = {
                        errorMessage = null
                        navController.navigateUp()
                    },
                )
            }
        }
    }

    BackHandler {
        val view = webView
        if (view != null && view.canGoBack()) {
            view.goBack()
        } else {
            navController.navigateUp()
        }
    }
}

private fun WebSettings.configureForLogin(userAgent: String) {
    javaScriptEnabled = true
    domStorageEnabled = true
    databaseEnabled = true
    // Google's sign-in opens the account chooser in a separate window.
    setSupportMultipleWindows(true)
    javaScriptCanOpenWindowsAutomatically = true
    mediaPlaybackRequiresUserGesture = true
    allowFileAccess = false
    allowContentAccess = false
    mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
    cacheMode = WebSettings.LOAD_DEFAULT
    setSupportZoom(true)
    builtInZoomControls = true
    displayZoomControls = false
    userAgentString = userAgent
}

@Composable
private fun LoginHeader(
    modifier: Modifier = Modifier,
    canFinish: Boolean,
    onBack: () -> Unit,
    onFinish: () -> Unit,
) {
    Row(
        modifier =
            modifier
                .fillMaxWidth()
                .padding(start = 8.dp, end = 8.dp, top = 4.dp, bottom = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        IconButton(
            onClick = onBack,
            onLongClick = onBack,
        ) {
            Icon(
                painter = painterResource(R.drawable.arrow_back),
                contentDescription = stringResource(R.string.back),
                modifier = Modifier.size(22.dp),
            )
        }

        Spacer(Modifier.width(4.dp))

        Text(
            text = stringResource(R.string.login),
            style = MaterialTheme.typography.titleMedium,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )

        // Enabled as soon as the WebView is on YouTube Music: the validator itself tells the
        // user when the account has not been picked yet, which is more useful than a dead button.
        TextButton(
            onClick = onFinish,
            enabled = canFinish,
        ) {
            Text(stringResource(R.string.login_done))
        }
    }
}

@Composable
private fun VerifyingOverlay(modifier: Modifier = Modifier) {
    Surface(
        shape = RoundedCornerShape(18.dp),
        color = MaterialTheme.colorScheme.surfaceContainerHigh,
        modifier = modifier,
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
            modifier = Modifier.padding(horizontal = 20.dp, vertical = 18.dp),
        ) {
            CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp)
            Text(
                text = stringResource(R.string.login_verifying),
                style = MaterialTheme.typography.bodyMedium,
            )
        }
    }
}

@Composable
private fun BoxScope.LoginErrorCard(
    message: String,
    onRetry: () -> Unit,
    onDismiss: () -> Unit,
) {
    Surface(
        shape = RoundedCornerShape(22.dp),
        color = MaterialTheme.colorScheme.surfaceContainerHigh,
        modifier =
            Modifier
                .align(Alignment.Center)
                .padding(24.dp)
                .fillMaxWidth()
                .heightIn(max = 360.dp),
    ) {
        Column(modifier = Modifier.padding(20.dp)) {
            Text(
                text = stringResource(R.string.login_error_title),
                style = MaterialTheme.typography.titleMedium,
            )
            Spacer(Modifier.height(8.dp))
            Text(
                text = message,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            Spacer(Modifier.height(12.dp))
            Row(
                horizontalArrangement = Arrangement.spacedBy(4.dp),
                modifier = Modifier.align(Alignment.End),
            ) {
                TextButton(onClick = onDismiss) {
                    Text(stringResource(R.string.cancel))
                }
                TextButton(onClick = onRetry) {
                    Text(stringResource(R.string.try_again))
                }
            }
        }
    }
}
