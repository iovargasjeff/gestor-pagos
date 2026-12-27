package com.iovargasjeff.gestor_pagos

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import java.io.File
import java.io.IOException
import java.util.Calendar
import java.util.GregorianCalendar
import java.util.concurrent.Executors

/**
 * Flutter remains the source of every page, including dates, currency and icons.
 * The launcher can navigate between prepared PNGs without starting a Dart isolate.
 * All cache I/O, decoding and animation work runs on the same worker.
 */
internal object CalendarPages {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private const val VERSION = "calendar.pageVersion"
    const val LIMIT = 12
    private var warming = false

    fun version(c: Context, invalidate: Boolean = false): String {
        val prefs = c.options()
        if (invalidate) prefs.edit().putLong(VERSION, System.currentTimeMillis()).apply()
        val day = GregorianCalendar()
        return "${day.get(Calendar.YEAR)}-${day.get(Calendar.DAY_OF_YEAR)}-${prefs.getLong(VERSION, 0)}"
    }

    private fun file(c: Context, version: String, month: Int) =
        File(c.cacheDir, "widget-pages/$version-$month.png")

    private fun cache(c: Context, version: String, pages: Map<Int, ByteArray>) {
        val directory = File(c.cacheDir, "widget-pages")
        if (!directory.isDirectory && !directory.mkdirs()) return
        for ((month, png) in pages) {
            val target = file(c, version, month)
            if (target.exists()) continue
            val temp = File(directory, "writing")
            temp.writeBytes(png)
            if (!temp.renameTo(target)) temp.delete()
        }
        val files = directory.listFiles() ?: return
        files.filterNot { it.name.startsWith("$version-") }.forEach { it.delete() }
        files.filter { it.name.startsWith("$version-") }
            .sortedByDescending { it.lastModified() }.drop(LIMIT).forEach { it.delete() }
    }

    private fun read(c: Context, version: String, month: Int): Bitmap? {
        val page = file(c, version, month)
        if (!page.isFile) return null
        page.setLastModified(System.currentTimeMillis())
        return BitmapFactory.decodeFile(page.path) ?: run { page.delete(); null }
    }

    private fun show(c: Context, id: Int, version: String, target: Int, next: Bitmap, animate: Boolean) {
        val prefs = c.options()
        val today = currentMonth()
        val from = prefs.getInt(shownKey(id), today)
        fun selected() = c.month(id, today) == target
        try {
            if (!selected() || version(c) != version) return
            if (animate && from != target &&
                Settings.Global.getFloat(c.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) > 0f) {
                val old = read(c, version, from)
                if (old != null) {
                    try {
                        PageTurn.play(c, id, old, next, target < from, ::selected)
                    } catch (e: RuntimeException) {
                        // Some launchers only accept full updates.
                        Log.w("CalendarPages", "Skipping partial updates", e)
                    } finally {
                        old.recycle()
                    }
                }
            }
            if (selected() && version(c) == version) showCalendar(c, id, target, next)
        } finally {
            next.recycle()
        }
    }

    // A speculative refresh must never keep the tap broadcast open. If the OS
    // reclaims the process, the next miss follows the normal full render path.
    fun move(
        c: Context, id: Int,
        prefetch: (Map<String, Any>, () -> Unit) -> Unit,
        complete: (Boolean) -> Unit
    ) {
        val today = currentMonth()
        val target = c.month(id, today)
        worker.execute {
            var refresh = true
            try {
                if (c.month(id, today) != target) {
                    refresh = false
                    return@execute
                }
                val version = version(c)
                val from = c.options().getInt(shownKey(id), today)
                val page = read(c, version, target) ?: return@execute
                val step = target.compareTo(from)
                val missing = (1..5).map { target + it * step }.filter {
                    it in FIRST_MONTH..LAST_MONTH && !file(c, version, it).isFile
                }
                if (missing.isNotEmpty() && kotlin.math.abs(missing.first() - target) <= 2) {
                    main.post {
                        if (!warming && version(c) == version && c.month(id, today) == target) {
                            warming = true
                            val plan = mapOf("months" to missing, "agenda" to false, "pageVersion" to version)
                            prefetch(plan) { warming = false }
                        }
                    }
                }
                show(c, id, version, target, page, true)
                refresh = false
            } catch (e: RuntimeException) {
                Log.w("CalendarPages", "Refreshing calendar", e)
            } finally {
                main.post { complete(refresh) }
            }
        }
    }

    fun publish(c: Context, data: Map<*, *>, only: Int?, ids: IntArray, done: () -> Unit) {
        val version = data["pageVersion"] as? String ?: return done()
        val pages = mutableMapOf<Int, ByteArray>()
        for ((key, value) in data) {
            if (key is String && key.startsWith("calendar:") && value is ByteArray) {
                pages[key.substringAfter(':').toInt()] = value
            }
        }
        worker.execute {
            try {
                if (version(c) != version) return@execute
                try {
                    cache(c, version, pages)
                } catch (e: IOException) {
                    Log.w("CalendarPages", "Page cache unavailable", e)
                }
                for (id in ids) {
                    if (only != null && id != only) continue
                    val target = c.month(id, currentMonth())
                    val png = pages[target] ?: continue
                    if (only != null && c.options().getInt(shownKey(id), -1) == target) continue
                    val bitmap = BitmapFactory.decodeByteArray(png, 0, png.size) ?: continue
                    show(c, id, version, target, bitmap, only != null)
                }
            } catch (e: RuntimeException) {
                Log.w("CalendarPages", "Cannot publish calendar", e)
            } finally {
                main.post(done)
            }
        }
    }
}
