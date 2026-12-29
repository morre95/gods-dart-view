package io.github.morre95.gods_dart_view

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class GlobePolicyTest {
    private val origin = "https://appassets.androidplatform.net"

    @Test fun onlyPackagedGetRequestsAreAllowed() {
        assertTrue(GlobePolicy.asset("$origin/assets/globe/index.html", "GET"))
        assertTrue(GlobePolicy.asset("$origin/assets/globe/cesium/Workers/test.js", "GET"))
        assertFalse(GlobePolicy.asset("$origin/assets/globe/scene.js", "POST"))
        assertFalse(GlobePolicy.asset("$origin/assets/other/index.html", "GET"))
        assertFalse(GlobePolicy.asset("https://example.org/assets/globe/index.html", "GET"))
        assertFalse(GlobePolicy.asset("file:///assets/globe/index.html", "GET"))
    }

    @Test fun onlyBoundedMessagesFromTheMainPageAreAccepted() {
        assertTrue(GlobePolicy.message(origin, true, "{}"))
        assertFalse(GlobePolicy.message(origin, false, "{}"))
        assertFalse(GlobePolicy.message("https://example.org", true, "{}"))
        assertFalse(GlobePolicy.message(origin, true, "x".repeat(2049)))
    }
}
