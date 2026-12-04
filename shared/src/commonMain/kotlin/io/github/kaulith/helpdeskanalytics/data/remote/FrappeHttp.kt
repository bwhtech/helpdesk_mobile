package io.github.kaulith.helpdeskanalytics.data.remote

import io.ktor.client.HttpClient
import io.ktor.client.request.HttpRequestBuilder
import io.ktor.client.request.header
import io.ktor.client.request.request
import io.ktor.client.request.setBody
import io.ktor.client.statement.bodyAsText
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.URLBuilder
import io.ktor.http.Url
import io.ktor.http.appendEncodedPathSegments
import io.ktor.http.appendPathSegments
import io.ktor.http.content.TextContent
import io.ktor.http.encodeURLParameter
import io.ktor.http.withCharset
import io.ktor.utils.io.charsets.Charsets

/**
 * [path] is already encoded and relative to [baseUrl]; [segment] is encoded as one
 * path segment. Null query values are left out and the rest percent-encoded,
 * space as %20, as Retrofit sent them.
 */
fun endpoint(
    baseUrl: String,
    path: String,
    segment: String? = null,
    query: List<Pair<String, Any?>> = emptyList()
): Url = URLBuilder(baseUrl).apply {
    appendEncodedPathSegments(path.split('/'))
    segment?.let { appendPathSegments(it, encodeSlash = true) }
    query.forEach { (name, value) ->
        if (value != null) encodedParameters.append(name, value.toString().encodeURLParameter())
    }
}.build()

// Decoded whatever the response's content type, as Retrofit's converter did.
suspend inline fun <reified T> HttpClient.frappeRequest(
    method: HttpMethod,
    url: Url,
    authorization: String? = null,
    crossinline configure: HttpRequestBuilder.() -> Unit = {}
): T {
    val response = request(url) {
        this.method = method
        authorization?.let { header(HttpHeaders.Authorization, it) }
        configure()
    }
    return frappeJson.decodeFromString(response.bodyAsText())
}

inline fun <reified B> HttpRequestBuilder.jsonBody(body: B) {
    setBody(TextContent(frappeJson.encodeToString(body), ContentType.Application.Json.withCharset(Charsets.UTF_8)))
}
