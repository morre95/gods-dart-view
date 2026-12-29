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

    @Test fun allowOnlyApprovedTilePaths() {
        val nasa = "https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/BlueMarble_ShadedRelief_Bathymetry/default/GoogleMapsCompatible_Level8/"
        val terrain = "https://terrain.reearth.land/cesium-mesh/ellipsoid/"
        assertTrue(GlobePolicy.tile(nasa + "4/6/9.jpeg", "GET"))
        assertTrue(GlobePolicy.tile(terrain + "layer.json", "GET"))
        assertTrue(GlobePolicy.tile(terrain + "1/2/0.terrain", "GET"))
        assertFalse(GlobePolicy.tile(terrain + "layer.json", "POST"))
        assertFalse(GlobePolicy.tile(nasa + "9/1/1.jpeg", "GET"))
        assertFalse(GlobePolicy.tile(terrain + "layer.json?x=y", "GET"))
        assertFalse(GlobePolicy.tile(nasa + "script.js", "GET"))
        assertFalse(GlobePolicy.tile("https://example.com/0/0/0.jpeg", "GET"))
    }
}
