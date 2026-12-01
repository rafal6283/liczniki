package pl.kreska.app

import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.DayOfWeek
import java.time.LocalDate

class PatternsTest {
    @Test
    fun poniedzialki_i_kawa() {
        val start = LocalDate.of(2026, 9, 7) // poniedziałek
        val days = (0 until 56).map { start.plusDays(it.toLong()) }
        val coffee = days.associate { it.toString() to mapOf("coffee" to if (it.dayOfMonth % 3 == 0) 2.0 else 0.0) }
        val values = days.map { d ->
            (if (d.dayOfWeek == DayOfWeek.MONDAY) 8f else 3f) + (if (d.dayOfMonth % 3 == 0) 3f else 0f)
        }
        val out = Patterns.describe(days, values, mapOf("dziennik-talerza" to coffee))
        assertTrue(out.joinToString(), out.any { it.contains("poniedziałki") })
        assertTrue(out.joinToString(), out.any { it.startsWith("Dni z kawą") })
    }
}
