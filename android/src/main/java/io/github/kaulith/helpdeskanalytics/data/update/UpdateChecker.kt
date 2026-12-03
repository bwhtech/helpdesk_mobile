package io.github.kaulith.helpdeskanalytics.data.update

import io.github.kaulith.helpdeskanalytics.util.Constants
import okhttp3.OkHttpClient
import retrofit2.Retrofit
import io.github.kaulith.helpdeskanalytics.data.remote.frappeJson
import okhttp3.MediaType.Companion.toMediaType
import retrofit2.converter.kotlinx.serialization.asConverterFactory
import retrofit2.http.GET
import retrofit2.http.Path
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

data class AppUpdate(val versionName: String, val releaseUrl: String)

@Serializable
private data class GithubReleaseDto(
    @SerialName("tag_name") val tagName: String?,
    @SerialName("html_url") val htmlUrl: String?,
    @SerialName("draft") val draft: Boolean = false,
    @SerialName("prerelease") val prerelease: Boolean = false
)

private interface GithubReleaseService {
    @GET("repos/{owner}/{repo}/releases/latest")
    suspend fun latestRelease(
        @Path("owner") owner: String,
        @Path("repo") repo: String
    ): GithubReleaseDto
}

/**
 * Reads the newest published release off GitHub so the app can point at it. The
 * APK is installed by the user from the release page; the app never fetches or
 * installs it, which keeps REQUEST_INSTALL_PACKAGES off the manifest.
 */
class UpdateChecker(
    private val installedVersionName: String,
    private val httpClient: OkHttpClient
) {

    private val service: GithubReleaseService by lazy {
        Retrofit.Builder()
            .baseUrl(Constants.GITHUB_API_URL)
            .client(httpClient)
            .addConverterFactory(frappeJson.asConverterFactory("application/json".toMediaType()))
            .build()
            .create(GithubReleaseService::class.java)
    }

    suspend fun availableUpdate(): AppUpdate? {
        val release = runCatching {
            service.latestRelease(Constants.RELEASES_OWNER, Constants.RELEASES_REPO)
        }.getOrNull() ?: return null

        if (release.draft || release.prerelease) return null

        val version = release.tagName?.trim()?.removePrefix("v").orEmpty()
        val releaseUrl = release.htmlUrl.orEmpty()
        if (version.isEmpty() || releaseUrl.isEmpty()) return null

        return AppUpdate(version, releaseUrl).takeIf { isNewerVersion(version, installedVersionName) }
    }
}

internal fun isNewerVersion(candidate: String, installed: String): Boolean {
    val left = versionParts(candidate)
    val right = versionParts(installed)
    repeat(maxOf(left.size, right.size)) { index ->
        val a = left.getOrElse(index) { 0 }
        val b = right.getOrElse(index) { 0 }
        if (a != b) return a > b
    }
    return false
}

// Build suffixes (-debug, -internal) are not part of the ordering.
private fun versionParts(version: String): List<Int> =
    version.substringBefore('-').split('.').map { it.toIntOrNull() ?: 0 }
