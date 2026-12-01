package pl.kreska.app

import android.content.Context
import org.json.JSONObject
import java.io.File
import java.time.DayOfWeek
import java.time.LocalDate

/**
 * Wzorce licznika: dni tygodnia, weekend, a z plików „czynniki-dnia” (Dziennik talerza, Rytm Snu, Doba – przez Koofr)
 * – dni z kawą, alkoholem, późną kolacją, krótkim snem itd. Tylko gdy różnica jest wyraźna i jest dość dni.
 */
object Patterns {
    private val dayNames = mapOf(
        DayOfWeek.MONDAY to "poniedziałki", DayOfWeek.TUESDAY to "wtorki", DayOfWeek.WEDNESDAY to "środy",
        DayOfWeek.THURSDAY to "czwartki", DayOfWeek.FRIDAY to "piątki", DayOfWeek.SATURDAY to "soboty",
        DayOfWeek.SUNDAY to "niedziele",
    )

    /** Czynnik dnia: etykieta, przesunięcie (−1 = dzień wcześniej), test na wierszu z pliku. */
    class Factor(val label: String, val source: String, val shift: Long, val test: (Map<String, Double>) -> Boolean?)

    val factors = listOf(
        Factor("dni z kawą", "dziennik-talerza", 0) { r -> r["coffee"]?.let { it >= 1 } },
        Factor("dni z 3+ kawami", "dziennik-talerza", 0) { r -> r["coffee"]?.let { it >= 3 } },
        Factor("dni z alkoholem", "dziennik-talerza", 0) { r -> r["alcohol"]?.let { it >= 1 } },
        Factor("dzień po alkoholu", "dziennik-talerza", -1) { r -> r["alcohol"]?.let { it >= 1 } },
        Factor("późna kolacja (po 21)", "dziennik-talerza", 0) { r -> r["last_meal_h"]?.let { it >= 21 } },
        Factor("duży posiłek (900+ kcal)", "dziennik-talerza", 0) { r -> r["big_meal_kcal"]?.let { it >= 900 } },
        Factor("po krótkim śnie (< 6 h)", "rytm-snu", 0) { r -> r["sleep_min"]?.let { it < 360 } },
        Factor("dni z treningiem", "forma", 0) { r -> r["train_min"]?.let { it >= 10 } },
    )

    fun dir(ctx: Context) = File(ctx.filesDir, "wymiana").apply { mkdirs() }

    /** Źródło → data → wartości ze wszystkich pobranych plików „czynniki-dnia”. */
    fun load(ctx: Context): Map<String, Map<String, Map<String, Double>>> {
        val out = HashMap<String, Map<String, Map<String, Double>>>()
        dir(ctx).listFiles()?.filter { it.name.endsWith(".json") }?.forEach { f ->
            try {
                val j = JSONObject(f.readText())
                if (j.optString("format") != "czynniki-dnia") return@forEach
                val days = HashMap<String, Map<String, Double>>()
                val arr = j.optJSONArray("days") ?: return@forEach
                for (i in 0 until arr.length()) {
                    val d = arr.getJSONObject(i)
                    val row = HashMap<String, Double>()
                    d.keys().forEach { k -> val v = d.opt(k); if (v is Number) row[k] = v.toDouble() }
                    days[d.getString("date")] = row
                }
                out[j.optString("source")] = days
            } catch (_: Exception) {
            }
        }
        return out
    }

    private fun avg(xs: List<Float>) = if (xs.isEmpty()) 0f else xs.sum() / xs.size

    /** Zdania o wzorcach dla wartości dziennych [values] (dni [days]). */
    fun describe(days: List<LocalDate>, values: List<Float>, data: Map<String, Map<String, Map<String, Double>>>): List<String> {
        val n = minOf(days.size, values.size)
        if (n < 14) return emptyList()
        val out = ArrayList<String>()
        val all = avg(values.take(n))
        if (all <= 0f) return emptyList()
        val byDow = (0 until n).groupBy({ days[it].dayOfWeek }, { values[it] })
        val dowAvg = byDow.filterValues { it.size >= 2 }.mapValues { avg(it.value) }
        dowAvg.maxByOrNull { it.value }?.let { (d, v) ->
            if (v >= all * 1.3f) out += "Najwięcej w ${dayNames[d]}: średnio ${Num.fmt(v)} (zwykle ${Num.fmt(all)})."
        }
        dowAvg.minByOrNull { it.value }?.let { (d, v) ->
            if (v <= all * 0.7f) out += "Najmniej w ${dayNames[d]}: średnio ${Num.fmt(v)}."
        }
        val we = (0 until n).filter { days[it].dayOfWeek.value >= 6 }.map { values[it] }
        val wd = (0 until n).filter { days[it].dayOfWeek.value < 6 }.map { values[it] }
        if (we.size >= 4 && wd.size >= 8) {
            val r = avg(we) / maxOf(avg(wd), 0.01f)
            if (r >= 1.3f) out += "W weekendy ${pct(r)} więcej niż w tygodniu."
            if (r <= 0.77f) out += "W weekendy ${pct(1 / r)} mniej niż w tygodniu."
        }
        for (f in factors) {
            val src = data[f.source] ?: continue
            val with = ArrayList<Float>()
            val without = ArrayList<Float>()
            for (i in 0 until n) {
                val row = src[days[i].plusDays(f.shift).toString()] ?: continue
                when (f.test(row)) {
                    true -> with += values[i]
                    false -> without += values[i]
                    null -> {}
                }
            }
            if (with.size < 3 || without.size < 3) continue
            val a = avg(with)
            val b = avg(without)
            if (b <= 0f && a <= 0f) continue
            val r = a / maxOf(b, 0.01f)
            if (r >= 1.3f) out += "${f.label.replaceFirstChar { it.uppercase() }}: średnio ${Num.fmt(a)} wobec ${Num.fmt(b)} (${with.size} dni)."
            else if (r <= 0.7f) out += "${f.label.replaceFirstChar { it.uppercase() }}: mniej – ${Num.fmt(a)} wobec ${Num.fmt(b)} (${with.size} dni)."
        }
        return out
    }

    private fun pct(r: Float) = "o ${Math.round((r - 1) * 100)}%"
}
