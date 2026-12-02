package com.guozhigq.vvex

import android.content.Context
import android.content.ContextWrapper
import android.view.View
import android.widget.Toast
import androidx.fragment.app.FragmentActivity
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.clickable
import androidx.compose.ui.Alignment
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.ViewCompositionStrategy
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.lifecycle.setViewTreeLifecycleOwner
import androidx.savedstate.setViewTreeSavedStateRegistryOwner
import com.itos.coui.backdrop.ProvideCouiMenuBackdrop
import com.itos.coui.dialog.CouiSingleChoiceItem
import com.itos.coui.dialog.SingleChoiceDialog
import com.itos.coui.effect.couiButtonFeedback
import com.itos.coui.input.CouiHapticFeedback
import com.itos.coui.input.performCouiHapticFeedback
import com.itos.coui.layout.*
import com.itos.coui.switch.Switch
import com.itos.coui.text.CouiTextKind
import com.itos.coui.text.Text
import com.itos.coui.theme.CouiTheme
import com.itos.coui.theme.LocalCouiTextStyle
import com.itos.coui.topappbar.TopAppBar
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class CouiSettingsFactory(private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        CouiSettingsView(context, messenger, viewId, (args as? Map<*, *>) ?: emptyMap<Any, Any>())
}

private fun Context.activityOwner(): FragmentActivity? {
    var current: Context = this
    while (current is ContextWrapper) {
        if (current is FragmentActivity) return current
        current = current.baseContext
    }
    return current as? FragmentActivity
}

private class CouiSettingsView(
    context: Context, messenger: BinaryMessenger, id: Int, initial: Map<*, *>
) : PlatformView {
    private val channel = MethodChannel(messenger, "vvex/coui_settings/$id")
    private var snapshot by mutableStateOf(initial)
    private val busy = mutableStateMapOf<String, Boolean>()
    private var disposed = false
    private val view = ComposeView(context).apply {
        this.id = View.generateViewId()
        val owner = requireNotNull(context.activityOwner()) { "Settings require FragmentActivity" }
        setViewTreeLifecycleOwner(owner)
        setViewTreeSavedStateRegistryOwner(owner)
        setViewCompositionStrategy(ViewCompositionStrategy.DisposeOnDetachedFromWindowOrReleasedFromPool)
    }

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "replaceState") {
                snapshot = call.arguments as? Map<*, *> ?: snapshot
                result.success(null)
            } else result.notImplemented()
        }
        view.setContent {
            val density = LocalDensity.current.density
            val fontScale = ((snapshot["fontScale"] as? Number)?.toFloat() ?: 1f).coerceIn(.5f, 3f)
            CompositionLocalProvider(LocalDensity provides Density(density, fontScale)) {
                CouiTheme(darkTheme = snapshot["dark"] == true) {
                    SettingsContent()
                }
            }
        }
    }

    private fun request(method: String, args: Any?, key: String) {
        if (disposed || busy[key] == true) return
        busy[key] = true
        channel.invokeMethod(method, args, object : MethodChannel.Result {
            override fun success(result: Any?) {
                if (disposed) return
                busy.remove(key)
                (result as? Map<*, *>)?.let { snapshot = it }
            }
            override fun error(code: String, message: String?, details: Any?) {
                if (disposed) return
                busy.remove(key)
                Toast.makeText(view.context, "操作失败，请重试", Toast.LENGTH_SHORT).show()
            }
            override fun notImplemented() = error("UNSUPPORTED", null, null)
        })
    }

    private fun change(key: String, value: Boolean) =
        request("setBoolean", mapOf("key" to key, "value" to value), key)

    private fun action(key: String) = request("action", key, "action:$key")

    @Composable
    private fun SettingsContent() {
        var showReplyMode by remember { mutableStateOf(false) }
        ProvideCouiMenuBackdrop { windowSource ->
            Box(Modifier.fillMaxSize().then(windowSource)) {
                // Flutter SafeArea consumes system bars outside this PlatformView.
                Scaffold(
                    windowInsets = WindowInsets(0, 0, 0, 0),
                    topBar = {
                        TopAppBar(
                            windowInsets = WindowInsets(0, 0, 0, 0),
                            title = { BasicText("设置", style = LocalCouiTextStyle.current) },
                            navigationIcon = {
                                androidx.compose.foundation.text.BasicText(
                                    "‹",
                                    modifier = Modifier.size(48.dp)
                                        .semantics { contentDescription = "返回" }
                                        .clickable(role = Role.Button) { action("back") }
                                        .wrapContentSize(Alignment.Center),
                                    style = LocalCouiTextStyle.current,
                                )
                            },
                        )
                    },
                ) { padding ->
                    LazyColumn(
                        modifier = Modifier.fillMaxSize().consumeWindowInsets(padding),
                        contentPadding = padding,
                    ) {
                        item {
                            SettingsGroup("常规设置", listOf(
                                RowSpec("节点设置", "调整节点顺序", action = "nodesSort"),
                                RowSpec("浏览器链接打开设置", "管理 V2EX 链接的默认打开方式", action = "linkSettings"),
                                RowSpec("自动签到", "自动领取每日登录奖励", key = "autoSign"),
                                RowSpec("使用应用内浏览器", "在应用内查看外部链接", key = "linkOpenInApp"),
                                RowSpec("接收消息通知", "关闭后收到通知将不再提醒", key = "noticeOn"),
                                RowSpec("侧滑返回", "页面任意位置右滑返回，重启生效", key = "sideslip"),
                            ))
                        }
                        item {
                            SettingsGroup("显示设置", listOf(
                                RowSpec("字体设置", action = "font"),
                                RowSpec("评论显示方式", if (snapshot["replyTreeMode"] == true) "树形" else "平铺", onClick = { showReplyMode = true }),
                                RowSpec("屏幕帧率设置", action = "displayMode"),
                                RowSpec("滑动时收起顶部栏", "在详情页收起顶部信息栏", key = "expendAppBar"),
                                RowSpec("高亮楼主回复", "突出显示楼主发布的回复", key = "highlightOp"),
                            ))
                        }
                        item {
                            SettingsGroup("存储", listOf(
                                RowSpec("清除缓存", "图片及网络缓存 ${snapshot["cacheSize"] ?: ""}", action = "clearCache"),
                            ))
                        }
                        if (snapshot["loginStatus"] == true) item {
                            SettingsGroup("账号", listOf(RowSpec("退出登录", action = "logout")))
                        }
                        item { Spacer(Modifier.height(24.dp)) }
                    }
                }
                SingleChoiceDialog(
                    visible = showReplyMode,
                    title = "评论显示方式",
                    items = listOf(CouiSingleChoiceItem(false, "平铺"), CouiSingleChoiceItem(true, "树形")),
                    selectedValue = snapshot["replyTreeMode"] == true,
                    onItemSelected = {
                        showReplyMode = false
                        change("replyTreeMode", it)
                    },
                    onDismissRequest = { showReplyMode = false },
                )
            }
        }
    }

    @Composable
    private fun SettingsGroup(title: String, rows: List<RowSpec>) {
        Group(title = title) {
            rows.forEachIndexed { index, row ->
                SettingsRow(row, index == 0 && rows.size > 1, index == rows.lastIndex && rows.size > 1)
                if (index < rows.lastIndex) Divider()
            }
        }
    }

    @Composable
    private fun SettingsRow(row: RowSpec, first: Boolean, last: Boolean) {
        val key = row.key
        val checked = snapshot[key] == true
        val saving = busy[key ?: "action:${row.action}"] == true
        val source = remember { MutableInteractionSource() }
        val localView = LocalView.current
        val dark = CouiTheme.isDark
        val contentPadding = PaddingValues(
            start = CouiPageDefaults.rowPadding, end = CouiPageDefaults.rowPadding,
            top = CouiPageDefaults.contentPadding + if (first) 2.dp else 0.dp,
            bottom = CouiPageDefaults.contentPadding + if (last) 2.dp else 0.dp,
        )
        var modifier = Modifier.defaultMinSize(
            minHeight = CouiPageDefaults.rowMinHeight + if (first || last) 2.dp else 0.dp)
        if (key != null) {
            modifier = modifier.couiButtonFeedback(dark, source, !saving, list = true)
                .toggleable(checked, source, null, !saving, Role.Switch) {
                    localView.performCouiHapticFeedback(CouiHapticFeedback.Switch)
                    change(key, it)
                }
        }
        Item(
            modifier = modifier,
            contentPadding = contentPadding,
            enabled = !saving,
            onClick = if (key == null) ({ row.onClick?.invoke() ?: row.action?.let { action(it) } }) else null,
            title = { Text(text = row.title, kind = CouiTextKind.ItemTitle) },
            summary = row.summary?.let { summary -> { Text(text = summary, kind = CouiTextKind.ItemSummary, color = CouiTheme.colorScheme.onSurfaceVariant) } },
            trailing = {
                if (key != null) Switch(
                    checked = checked, onCheckedChange = null,
                    onDragCheckedChange = { change(key, it) },
                    interactionSource = source,
                    loading = saving, loadingDescription = "正在保存${row.title}",
                ) else Text(text = "›", kind = CouiTextKind.ItemValue, color = CouiTheme.colorScheme.onSurfaceVariant)
            },
        )
    }

    override fun getView(): View = view
    override fun dispose() {
        disposed = true
        channel.setMethodCallHandler(null)
        view.disposeComposition()
    }
}

private data class RowSpec(
    val title: String,
    val summary: String? = null,
    val key: String? = null,
    val action: String? = null,
    val onClick: (() -> Unit)? = null,
)
