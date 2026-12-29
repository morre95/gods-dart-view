package io.github.morre95.gods_dart_view

internal object GlobePolicy {
    const val origin = "https://appassets.androidplatform.net"
    const val page = "$origin/assets/globe/index.html"

    fun asset(url: String, method: String): Boolean {
        val path = url.removePrefix("$origin/assets/globe/")
        return method == "GET" && path != url && path.isNotEmpty() &&
            path.split('/').none { it == ".." || it.contains('%') }
    }

    private val imagery = Regex(
        """https://gibs[.]earthdata[.]nasa[.]gov/wmts/epsg3857/best/BlueMarble_ShadedRelief_Bathymetry/default/GoogleMapsCompatible_Level8/[0-8]/[0-9]{1,3}/[0-9]{1,3}[.]jpeg"""
    )
    private val terrain = Regex(
        """https://terrain[.]reearth[.]land/cesium-mesh/ellipsoid/(layer[.]json|([0-9]|1[0-4])/[0-9]{1,5}/[0-9]{1,5}[.]terrain)"""
    )

    fun tile(url: String, method: String) =
        method == "GET" && (imagery.matches(url) || terrain.matches(url))

    fun message(source: String, mainFrame: Boolean, text: String) =
        mainFrame && source == origin && text.length <= 2048
}
