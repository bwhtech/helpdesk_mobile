package io.github.kaulith.helpdeskanalytics.domain.model.report

/** One decimal place in the device locale, rounding half up. */
internal expect fun formatOneDecimal(v: Double): String
