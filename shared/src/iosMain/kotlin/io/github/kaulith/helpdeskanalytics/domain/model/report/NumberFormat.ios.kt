package io.github.kaulith.helpdeskanalytics.domain.model.report

import platform.Foundation.NSNumber
import platform.Foundation.NSNumberFormatter
import platform.Foundation.NSNumberFormatterDecimalStyle
import platform.Foundation.NSNumberFormatterRoundHalfUp

internal actual fun formatOneDecimal(v: Double): String = NSNumberFormatter().apply {
    numberStyle = NSNumberFormatterDecimalStyle
    usesGroupingSeparator = false
    minimumFractionDigits = 1u
    maximumFractionDigits = 1u
    roundingMode = NSNumberFormatterRoundHalfUp
}.stringFromNumber(NSNumber(double = v)).orEmpty()
