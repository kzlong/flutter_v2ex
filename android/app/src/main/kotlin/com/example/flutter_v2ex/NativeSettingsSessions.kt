package com.guozhigq.vvex

import java.lang.ref.WeakReference
import io.flutter.plugin.common.BinaryMessenger

internal data class NativeSettingsSession(
    val id: Int,
    val messenger: BinaryMessenger,
    val state: Map<*, *>,
    var activity: WeakReference<CouiSettingsActivity>? = null,
    var closeRequested: Boolean = false,
)

internal object NativeSettingsSessions {
    private val sessions = mutableMapOf<Int, NativeSettingsSession>()
    fun add(session: NativeSettingsSession) { sessions[session.id] = session }
    fun get(id: Int): NativeSettingsSession? = sessions[id]
    fun remove(id: Int) { sessions.remove(id) }
    fun close(id: Int) {
        sessions[id]?.let {
            it.closeRequested = true
            it.activity?.get()?.finish()
        }
    }
}
