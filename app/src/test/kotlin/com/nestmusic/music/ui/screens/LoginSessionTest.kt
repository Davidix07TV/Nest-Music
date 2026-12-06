package com.nestmusic.music.ui.screens

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Pins what the login screen accepts as a usable YouTube Music session. The old flow only
 * checked "the cookie jar is not empty", which is true for anonymous visitors too, so it
 * validated sign-in before an account was ever picked.
 */
class LoginSessionTest {

    @Test
    fun `anonymous cookie jar is not a session`() {
        assertFalse(hasSignedInSession(null))
        assertFalse(hasSignedInSession(""))
        assertFalse(hasSignedInSession("VISITOR_INFO1_LIVE=abc123; YSC=def456"))
    }

    @Test
    fun `a cookie carrying SAPISID is a session`() {
        assertTrue(
            hasSignedInSession(
                "SID=g.a000; HSID=Af; SSID=Aa; APISID=zz; SAPISID=deadbeef; __Secure-1PAPISID=deadbeef",
            ),
        )
    }

    @Test
    fun `SAPISID must be a cookie key, not a substring of the value`() {
        assertFalse(hasSignedInSession("VISITOR_INFO1_LIVE=SAPISID_IS_NOT_SET_HERE"))
    }
}
