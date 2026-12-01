package pl.kreska.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.widget.RemoteViews

/**
 * Szybki licznik bez otwierania aplikacji: kafelek w szybkich ustawieniach (dostępny też z ekranu blokady)
 * i widżet na ekranie głównym. Oba pokazują licznik wybrany w Ustawieniach (domyślnie pierwszy).
 */
object QuickAccess {
    fun counter(ctx: Context): Counter? {
        val all = Repo.counters()
        val id = Prefs.quickCounterId(ctx)
        return all.firstOrNull { it.id == id } ?: all.firstOrNull()
    }

    /** Po każdej zmianie danych: odśwież widżety i kafelek. */
    fun update(ctx: Context) {
        try {
            val mgr = AppWidgetManager.getInstance(ctx)
            val ids = mgr.getAppWidgetIds(ComponentName(ctx, CounterWidget::class.java))
            if (ids.isNotEmpty()) mgr.updateAppWidget(ids, CounterWidget.views(ctx))
        } catch (_: Exception) {
        }
        try {
            TileService.requestListeningState(ctx, ComponentName(ctx, CounterTile::class.java))
        } catch (_: Exception) {
        }
    }

    fun label(ctx: Context): Pair<String, String> {
        val c = counter(ctx) ?: return "Kreska" to "Dodaj licznik w aplikacji"
        val t = Repo.todayTotal(c.id)
        val goal = c.goal
        return c.name to (if (goal != null) "${Num.fmt(t)} / ${Num.fmt(goal)} dziś" else "${Num.fmt(t)} dziś")
    }
}

class CounterTile : TileService() {
    override fun onStartListening() {
        Repo.init(this)
        refresh()
    }

    override fun onClick() {
        Repo.init(this)
        val c = QuickAccess.counter(this) ?: return
        Prefs.touch(this)
        Repo.increment(c.id)
        refresh()
    }

    private fun refresh() {
        val t = qsTile ?: return
        val (name, value) = QuickAccess.label(this)
        val c = QuickAccess.counter(this)
        t.label = if (c != null) "+${Num.fmt(c.step)} $name" else name
        if (Build.VERSION.SDK_INT >= 29) t.subtitle = value
        t.contentDescription = "$name: $value"
        t.icon = Icon.createWithResource(this, R.drawable.ic_stat_tally)
        t.state = if (c != null) Tile.STATE_ACTIVE else Tile.STATE_UNAVAILABLE
        t.updateTile()
    }
}

class CounterWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        Repo.init(ctx)
        mgr.updateAppWidget(ids, views(ctx))
    }

    companion object {
        fun views(ctx: Context): RemoteViews {
            val v = RemoteViews(ctx.packageName, R.layout.widget_counter)
            val (name, value) = QuickAccess.label(ctx)
            val c = QuickAccess.counter(ctx)
            v.setTextViewText(R.id.w_name, name)
            v.setTextViewText(R.id.w_value, value)
            v.setTextViewText(R.id.w_plus, if (c != null) "+${Num.fmt(c.step)}" else "+")
            val open = PendingIntent.getActivity(
                ctx, 9001, Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            v.setOnClickPendingIntent(R.id.w_text, open)
            if (c != null) {
                val inc = PendingIntent.getBroadcast(
                    ctx, 9002,
                    Intent(ctx, ActionReceiver::class.java).setAction(ACTION_INC).putExtra(EXTRA_ID, c.id),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                )
                v.setOnClickPendingIntent(R.id.w_plus, inc)
            }
            return v
        }
    }
}
