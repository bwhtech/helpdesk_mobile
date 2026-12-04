package io.github.kaulith.helpdeskanalytics.domain.model.report

import kotlin.test.Test
import kotlin.test.assertEquals

class FormatOneDecimalTest {

    @Test
    fun `one decimal rounds half up as android's percent point one f does`() {
        mapOf(
            0.15 to "0.2",
            0.25 to "0.3",
            1.25 to "1.3",
            2.45 to "2.5",
            3.14159 to "3.1",
            99.96 to "100.0",
            -1.25 to "-1.3",
            1234567.89 to "1234567.9"
        ).forEach { (value, expected) -> assertEquals(expected, formatOneDecimal(value), "$value") }
    }
}
