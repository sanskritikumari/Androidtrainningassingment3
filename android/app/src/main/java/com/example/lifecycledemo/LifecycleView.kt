package com.example.lifecycledemo

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.view.View
import com.example.lifecycledemo.LifecycleLog.Layer

/**
 * VIEW LIFECYCLE, the Android counterpart of iOS's UIView callbacks.
 *   constructor → onAttachedToWindow → onWindowVisibilityChanged → onMeasure
 *   → onSizeChanged → onLayout → onDraw → … → onDetachedFromWindow
 * onMeasure/onLayout/onDraw are logged once per attach cycle (they repeat every frame).
 *
 * JOBS: onAttachedToWindow starts the pulse animation and onDetachedFromWindow cancels it
 * (no leaks), onSizeChanged computes size-based geometry, and onDraw only draws (no allocations).
 */
class LifecycleView(context: Context) : View(context) {

    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val box = RectF()
    private var cornerRadius = 0f
    private var pulse: ValueAnimator? = null

    init {
        LifecycleLog.log(Layer.VIEW, TAG, "<init> (constructor)")
        LifecycleLog.job(TAG, "Create paint objects once", "never allocate inside onDraw")
        contentDescription = "LifecycleView"
    }

    override fun onAttachedToWindow() {
        LifecycleLog.resetCycle(TAG)
        LifecycleLog.log(Layer.VIEW, TAG, "onAttachedToWindow", "now part of a window")
        super.onAttachedToWindow()
        pulse = ValueAnimator.ofFloat(1f, 0.6f).apply {
            duration = 800
            repeatMode = ValueAnimator.REVERSE
            repeatCount = ValueAnimator.INFINITE
            addUpdateListener { alpha = it.animatedValue as Float }
            start()
        }
        LifecycleLog.job(TAG, "Start pulse animation", "view is now in a window")
    }

    override fun onWindowVisibilityChanged(visibility: Int) {
        val v = when (visibility) { VISIBLE -> "VISIBLE"; INVISIBLE -> "INVISIBLE"; else -> "GONE" }
        LifecycleLog.log(Layer.VIEW, TAG, "onWindowVisibilityChanged", v)
        super.onWindowVisibilityChanged(visibility)
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        LifecycleLog.logOnce(Layer.VIEW, TAG, "onMeasure", "parent proposes a size")
        super.onMeasure(widthMeasureSpec, heightMeasureSpec)
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        LifecycleLog.log(Layer.VIEW, TAG, "onSizeChanged", "${oldw}x$oldh → ${w}x$h")
        super.onSizeChanged(w, h, oldw, oldh)
        box.set(0f, 0f, w.toFloat(), h.toFloat())
        cornerRadius = h * 0.2f
        LifecycleLog.job(TAG, "Size-based geometry", "corner radius = 20% of height = ${cornerRadius.toInt()}px")
    }

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        LifecycleLog.logOnce(Layer.VIEW, TAG, "onLayout", "changed=$changed")
        super.onLayout(changed, left, top, right, bottom)
    }

    override fun onDraw(canvas: Canvas) {
        LifecycleLog.logOnce(Layer.VIEW, TAG, "onDraw", "first frame drawn")
        LifecycleLog.logOnce(Layer.JOB, TAG, "Custom drawing", "rounded box + title, using prepared objects")
        super.onDraw(canvas)
        paint.color = Color.rgb(0, 150, 136)
        canvas.drawRoundRect(box, cornerRadius, cornerRadius, paint)
        paint.color = Color.WHITE
        paint.textSize = 44f
        paint.textAlign = Paint.Align.CENTER
        canvas.drawText(TAG, width / 2f, height / 2f + 16f, paint)
    }

    override fun onDetachedFromWindow() {
        LifecycleLog.log(Layer.VIEW, TAG, "onDetachedFromWindow", "removed from the window")
        pulse?.cancel()
        pulse = null
        LifecycleLog.job(TAG, "Cancel pulse animation", "prevents a leak after the view is gone")
        super.onDetachedFromWindow()
    }

    private companion object { const val TAG = "LifecycleView" }
}
