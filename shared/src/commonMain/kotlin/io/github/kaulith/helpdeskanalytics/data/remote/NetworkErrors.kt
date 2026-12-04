package io.github.kaulith.helpdeskanalytics.data.remote

import io.github.kaulith.helpdeskanalytics.util.NetworkError
import io.ktor.client.network.sockets.ConnectTimeoutException
import io.ktor.client.network.sockets.SocketTimeoutException
import io.ktor.client.plugins.HttpRequestTimeoutException
import io.ktor.client.plugins.ResponseException
import kotlinx.io.IOException

fun Throwable.toNetworkError(): Exception = when (this) {
    is ResponseException -> when (response.status.value) {
        401, 403 -> NetworkError.Unauthorized
        else -> NetworkError.ApiError(response.status.value, response.status.description)
    }
    is SocketTimeoutException, is ConnectTimeoutException, is HttpRequestTimeoutException -> NetworkError.Timeout
    is IOException -> NetworkError.NoInternet
    else -> NetworkError.Unknown(this)
}
