package com.iovargasjeff.gestor_pagos

import android.appwidget.AppWidgetManager
import android.content.Context
import android.graphics.*
import android.os.SystemClock
import android.util.DisplayMetrics
import android.widget.RemoteViews
import kotlin.math.*

/** Draw directly on Android, avoiding a Dart-to-Android RGBA copy per frame. */
internal object PageTurn {
    private const val SIDE = 512
    private const val DURATION_MS = 260L
    private const val FRAME_MS = 20L

    fun play(c: Context, id: Int, old: Bitmap, next: Bitmap, reverse: Boolean, selected: () -> Boolean) {
        val front = if (reverse) next else old
        val under = if (reverse) old else next
        val frame = Bitmap.createBitmap(SIDE, SIDE, Bitmap.Config.ARGB_8888)
        frame.density = DisplayMetrics.DENSITY_DEFAULT
        val canvas = Canvas(frame)
        val manager = AppWidgetManager.getInstance(c)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        val bounds = Rect(0, 0, SIDE, SIDE)
        val radius = SIDE * .06f
        val clip = Path().apply {
            addRoundRect(SIDE * .009f, SIDE * .031f, SIDE * .991f, SIDE * .969f,
                radius, radius, Path.Direction.CW)
        }
        val start = SystemClock.uptimeMillis()
        try {
            while (selected()) {
                val elapsed = SystemClock.uptimeMillis() - start
                if (elapsed >= DURATION_MS - 10) break
                val t = (elapsed + 14f) / (DURATION_MS + 14f)
                val phase = if (reverse) 1f - t else t
                frame.eraseColor(Color.TRANSPARENT)
                canvas.drawBitmap(under, null, bounds, paint)
                canvas.save()
                canvas.clipPath(clip)
                fold(canvas, front, phase, paint)
                canvas.restore()
                val views = RemoteViews(c.packageName, R.layout.balance)
                views.setImageViewBitmap(R.id.card, frame)
                if (!selected()) break
                manager.partiallyUpdateAppWidget(id, views)

                // Pace by elapsed time. Never enqueue delayed frames to catch up.
                val wait = min(FRAME_MS, DURATION_MS - elapsed) -
                    (SystemClock.uptimeMillis() - start - elapsed)
                if (wait > 0) SystemClock.sleep(wait)
            }
        } finally {
            frame.recycle()
        }
    }

    // Only the visible part of the paper curl fits inside the launcher's square.
    // The binding stays in place as the printed surface rolls up from the right.
    private fun fold(canvas: Canvas, front: Bitmap, phase: Float, paint: Paint) {
        val p = phase * (1.35f - .35f * phase)
        val depth = sin(phase * PI).toFloat()
        val hinge = .061f * SIDE
        val height = (.976f * SIDE - hinge) * (1f - p)
        val slope = -.08f * depth
        val bottom = height - slope * SIDE / 2
        val curl = depth * (.15f + .19f * phase) * SIDE
        val srcTop = (front.height * .061f).roundToInt()
        val srcHeight = ((front.height * .976f - srcTop) * (1f - p).pow(.64f)).roundToInt()

        canvas.save()
        canvas.translate(0f, hinge)
        canvas.clipRect(0f, 0f, SIDE.toFloat(), SIDE.toFloat())
        canvas.skew(0f, slope)
        val src = Rect(0, srcTop, front.width, srcTop + srcHeight)
        canvas.drawBitmap(front, src, RectF(0f, 0f, SIDE.toFloat(), bottom), paint)
        val y = bottom - curl
        val shade = 1f + SIDE * .024f * depth
        paint.shader = LinearGradient(0f, bottom, 0f, bottom + shade,
            Color.argb((58 * depth).toInt(), 0, 0, 0), Color.TRANSPARENT, Shader.TileMode.CLAMP)
        canvas.drawRect(0f, bottom, SIDE.toFloat(), bottom + shade, paint)
        paint.shader = LinearGradient(0f, y, 0f, bottom,
            intArrayOf(0xffdcdcdf.toInt(), Color.WHITE, 0xfff7f7f6.toInt(), 0xffc6c6c9.toInt()),
            floatArrayOf(0f, .2f, .62f, 1f), Shader.TileMode.CLAMP)
        canvas.drawRoundRect(-3f, y, SIDE + 3f, bottom, 12f * depth, 12f * depth, paint)
        paint.shader = null
        canvas.restore()
    }
}
