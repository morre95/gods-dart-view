package io.github.morre95.gods_dart_view

internal object GlobePolicy {
    const val origin = "https://appassets.androidplatform.net"
    const val page = "$origin/assets/globe/index.html"

    fun asset(url: String, method: String): Boolean {
        val path = url.removePrefix("$origin/assets/globe/")
        return method == "GET" && path != url && path.isNotEmpty() &&
            path.split('/').none { it == ".." || it.contains('%') }
    }

    fun message(source: String, mainFrame: Boolean, text: String) =
        mainFrame && source == origin && text.length <= 2048
}
