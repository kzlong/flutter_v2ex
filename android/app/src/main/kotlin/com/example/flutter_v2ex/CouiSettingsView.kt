package com.guozhigq.vvex

import android.content.Context
import android.content.ContextWrapper
import android.view.View
import android.widget.Toast
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.core.view.WindowCompat
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.KeyboardArrowRight
import com.itos.coui.dialog.Dialog
import com.itos.coui.dialog.CouiDialogAction
import com.itos.coui.dialog.CouiDialogActionStyle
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
import com.itos.coui.menu.ProvideCouiMenuBackdrop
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
import com.itos.coui.topappbar.LargeTopAppBar
import com.itos.coui.topappbar.CouiTopAppBarDefaults
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

private fun Context.activityOwner(): FragmentActivity? {
    var current: Context = this
    while (current is ContextWrapper) {
        if (current is FragmentActivity) return current
        current = current.baseContext
    }
    return current as? FragmentActivity
}

internal class CouiSettingsContent(
    context: Context, messenger: BinaryMessenger, id: Int, initial: Map<*, *>,
    private val onNavigate: (String) -> Unit,
) {
    private val channel = MethodChannel(messenger, "vvex/coui_settings/$id")
    private var snapshot by mutableStateOf(initial)
    private val busy = mutableStateMapOf<String, Boolean>()
    private var disposed = false
    private var showConfirmation by mutableStateOf(false)
    private var confirmationAction by mutableStateOf("clearCache")
    private val view = ComposeView(context).apply {
        this.id = View.generateViewId()
        val owner = requireNotNull(context.activityOwner()) { "Settings require FragmentActivity" }
        setViewTreeLifecycleOwner(owner)
        setViewTreeSavedStateRegistryOwner(owner)
        setViewCompositionStrategy(ViewCompositionStrategy.DisposeOnViewTreeLifecycleDestroyed)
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
                val dark = if (snapshot["themeMode"] == "system") isSystemInDarkTheme()
                    else snapshot["dark"] == true
                SideEffect {
                    context.activityOwner()?.let { activity ->
                        val bars = WindowCompat.getInsetsController(activity.window, activity.window.decorView)
                        bars.isAppearanceLightStatusBars = !dark
                        bars.isAppearanceLightNavigationBars = !dark
                    }
                }
                CouiTheme(darkTheme = dark) {
                    SettingsContent()
                }
            }
        }
        view.post { request("ready", null, "ready") }
    }

    private fun request(method: String, args: Any?, key: String, onSuccess: (() -> Unit)? = null) {
        if (disposed || busy[key] == true) return
        busy[key] = true
        channel.invokeMethod(method, args, object : MethodChannel.Result {
            override fun success(result: Any?) {
                if (disposed) return
                busy.remove(key)
                (result as? Map<*, *>)?.let { snapshot = it }
                onSuccess?.invoke()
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

    private fun action(key: String) {
        when (key) {
            "back", "nodesSort", "font", "displayMode" -> onNavigate(key)
            "linkSettings" -> {
                try {
                    view.context.startActivity(Intent(Settings.ACTION_APP_OPEN_BY_DEFAULT_SETTINGS,
                        Uri.parse("package:${view.context.packageName}")))
                } catch (_: Exception) {
                    Toast.makeText(view.context, "无法打开系统设置", Toast.LENGTH_SHORT).show()
                }
            }
            "clearCache", "logout" -> {
                confirmationAction = key
                showConfirmation = true
            }
        }
    }

    @Composable
    private fun SettingsContent() {
        var showReplyMode by remember { mutableStateOf(false) }
        val listState = rememberLazyListState()
        val density = LocalDensity.current
        val behavior = CouiTopAppBarDefaults.exitUntilCollapsedScrollBehavior(
            canScroll = { listState.canScrollForward || listState.canScrollBackward })
        // The page is opaque and no longer transformed by Flutter. Avoid an
        // always-on full-window offscreen buffer while no dialog is visible.
        ProvideCouiMenuBackdrop(isolateContent = false) { windowSource ->
            Box(Modifier.fillMaxSize().then(windowSource)) {
                Scaffold(
                    modifier = Modifier.nestedScroll(behavior.nestedScrollConnection),
                    topBar = {
                        LargeTopAppBar(
                            scrollBehavior = behavior,
                            title = { BasicText("设置", style = LocalCouiTextStyle.current) },
                            navigationIcon = {
                                Box(
                                    Modifier.size(48.dp)
                                        .semantics { contentDescription = "返回" }
                                        .clickable(role = Role.Button) { action("back") },
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Image(Icons.AutoMirrored.Outlined.ArrowBack, null,
                                        Modifier.size(24.dp),
                                        colorFilter = ColorFilter.tint(CouiTheme.colorScheme.onSurface))
                                }
                            },
                        )
                    },
                ) { padding ->
                    val contentPadding = remember(behavior.state, padding, density) {
                        behavior.state.contentPadding(padding, density)
                    }
                    LazyColumn(
                        state = listState,
                        modifier = Modifier.fillMaxSize().consumeWindowInsets(padding),
                        contentPadding = contentPadding,
                    ) {
                        item {
                            SettingsGroup("阅读与显示", listOf(
                                RowSpec("评论显示方式", if (snapshot["replyTreeMode"] == true) "树形" else "平铺", onClick = { showReplyMode = true }),
                                RowSpec("字体大小", "调整应用与正文的文字大小", action = "font"),
                                RowSpec("高亮楼主回复", "让楼主的回复更醒目", key = "highlightOp"),
                                RowSpec("滑动时收起顶部栏", "为阅读留出更多空间", key = "expendAppBar"),
                                RowSpec("屏幕帧率", action = "displayMode"),
                            ))
                        }
                        item {
                            SettingsGroup("浏览与通知", listOf(
                                RowSpec("应用内浏览器", "在应用内查看外部链接", key = "linkOpenInApp"),
                                RowSpec("默认打开链接", "管理 V2EX 链接的打开方式", action = "linkSettings"),
                                RowSpec("消息通知", "收到新消息时提醒", key = "noticeOn"),
                            ))
                        }
                        item {
                            SettingsGroup("使用习惯", listOf(
                                RowSpec("节点顺序", "调整首页节点的排列", action = "nodesSort"),
                                RowSpec("自动签到", "领取每日登录奖励", key = "autoSign"),
                                RowSpec("侧滑返回", "页面内右滑返回，重启生效", key = "sideslip"),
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
                Dialog(
                    visible = showConfirmation,
                    title = if (confirmationAction == "logout") "退出登录" else "清除缓存",
                    message = if (confirmationAction == "logout") "确认退出当前账号？"
                        else "清除图片及网络缓存？应用设置将保留。",
                    onDismissRequest = { showConfirmation = false },
                    dismissAction = CouiDialogAction("取消", { showConfirmation = false }),
                    confirmAction = CouiDialogAction("确认", {
                        val logout = confirmationAction == "logout"
                        showConfirmation = false
                        request("action", if (logout) "logoutConfirmed" else "clearCacheConfirmed",
                            if (logout) "action:logout" else "action:clearCache") {
                            if (logout) onNavigate("loggedOut")
                            else Toast.makeText(view.context, "缓存已清除", Toast.LENGTH_SHORT).show()
                        }
                    }, style = CouiDialogActionStyle.Primary),
                )
        }
    }

    @Composable
    private fun SettingsGroup(title: String, rows: List<RowSpec>) {
        Group(title = title) {
            rows.forEachIndexed { index, row ->
                SettingsRow(row, index == 0 && rows.size > 1, index == rows.lastIndex && rows.size > 1)
                if (index < rows.lastIndex) Divider(startIndent = 64.dp)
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
            iconSize = 32.dp,
            icon = {
                val (image, color) = iconFor(row)
                Box(Modifier.size(32.dp).background(color, RoundedCornerShape(10.dp)),
                    contentAlignment = Alignment.Center) {
                    Image(image, null, Modifier.size(19.dp), colorFilter = ColorFilter.tint(Color.White))
                }
            },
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

    fun getView(): View = view
    fun dispose() {
        disposed = true
        channel.setMethodCallHandler(null)
        view.disposeComposition()
    }
}

private fun iconFor(row: RowSpec): Pair<ImageVector, Color> {
    val blue = Color(0xFF3287F7)
    val purple = Color(0xFF8862E8)
    val green = Color(0xFF28AD78)
    val orange = Color(0xFFF3A333)
    return when (row.key ?: row.action ?: "replyTreeMode") {
        "font" -> Icons.Outlined.TextFields to purple
        "replyTreeMode" -> Icons.Outlined.AccountTree to blue
        "highlightOp" -> Icons.Outlined.Person to orange
        "expendAppBar" -> Icons.Outlined.UnfoldLess to purple
        "displayMode" -> Icons.Outlined.Speed to green
        "linkOpenInApp" -> Icons.Outlined.Language to blue
        "linkSettings" -> Icons.Outlined.Link to blue
        "noticeOn" -> Icons.Outlined.Notifications to orange
        "nodesSort" -> Icons.Outlined.Sort to purple
        "autoSign" -> Icons.Outlined.CheckCircle to green
        "sideslip" -> Icons.Outlined.TouchApp to blue
        "clearCache" -> Icons.Outlined.DeleteOutline to orange
        "logout" -> Icons.Outlined.Logout to Color(0xFFE65B5B)
        else -> Icons.Outlined.Settings to blue
    }
}

private data class RowSpec(
    val title: String,
    val summary: String? = null,
    val key: String? = null,
    val action: String? = null,
    val onClick: (() -> Unit)? = null,
)
