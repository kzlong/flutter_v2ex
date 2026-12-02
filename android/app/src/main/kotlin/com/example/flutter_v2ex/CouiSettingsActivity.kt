package com.guozhigq.vvex

import android.content.Intent
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.os.Bundle
import androidx.activity.enableEdgeToEdge
import androidx.fragment.app.FragmentActivity
import java.lang.ref.WeakReference

/** Owns the native window and return transition; no Flutter PlatformView. */
class CouiSettingsActivity : FragmentActivity() {
    private var content: CouiSettingsContent? = null
    private var session: NativeSettingsSession? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val binding = NativeSettingsSessions.get(intent.getIntExtra("session", -1))
        if (binding == null || binding.closeRequested) {
            // The process may have been reclaimed while this window was stopped.
            finish()
            return
        }
        session = binding
        binding.activity = WeakReference(this)
        enableEdgeToEdge()
        window.setBackgroundDrawable(ColorDrawable(
            if (binding.state["dark"] == true) Color.BLACK else Color.rgb(240, 241, 242)))
        content = CouiSettingsContent(this, binding.messenger, binding.id, binding.state) { action ->
            if (!isFinishing) {
                setResult(RESULT_OK, Intent().putExtra("action", action))
                finish()
            }
        }
        setContentView(content!!.getView())
    }

    override fun onDestroy() {
        content?.dispose()
        content = null
        session?.let { if (it.activity?.get() === this) it.activity = null }
        super.onDestroy()
    }
}
