package com.waitylyou.keep_accounts_app

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import java.math.BigDecimal
import java.math.RoundingMode
import java.util.Locale

/**
 * Receives notifications from payment apps after the user grants notification
 * access in Android system settings.
 *
 * The service deliberately keeps parsing local and conservative. A notification
 * becomes a payment candidate only when it comes from a supported app and its
 * text contains a payment-related keyword. The candidate is then persisted
 * locally as an automatic entry or a pending review item according to the
 * user's setting.
 */
class PaymentNotificationListener : NotificationListenerService() {

    companion object {
        @Volatile
        var isConnected: Boolean = false
            private set
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        isConnected = true
        PaymentNotificationStore.recordListenerConnection(this, connected = true)
    }

    override fun onListenerDisconnected() {
        isConnected = false
        PaymentNotificationStore.recordListenerConnection(this, connected = false)
        super.onListenerDisconnected()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val candidate = PaymentNotificationParser.parse(
            packageName = sbn.packageName,
            notification = sbn.notification,
            postedAt = sbn.postTime,
            notificationKey = sbn.key,
        ) ?: return

        // Persist locally so automatic recording works even when Flutter is not
        // running. No notification text is written to Android logs.
        PaymentNotificationStore.recordCandidateReceived(this, sbn.postTime)
        PaymentNotificationStore.save(this, candidate)
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        // Payment records are created from posted notifications. Removing a
        // notification should not remove a ledger entry that the user may have
        // already confirmed.
    }
}

enum class PaymentDirection {
    EXPENSE,
    INCOME,
    REFUND,
    UNKNOWN,
}

data class ParsedPaymentNotification(
    val sourcePackage: String,
    val title: String,
    val text: String,
    val amountCents: Long?,
    val direction: PaymentDirection,
    val postedAt: Long,
    val notificationKey: String,
    val dedupeKey: String,
)

/** Pure parser so notification fixtures can be tested without an Android device. */
object PaymentNotificationParser {
    const val WECHAT_PACKAGE = "com.tencent.mm"
    const val ALIPAY_PACKAGE = "com.eg.android.AlipayGphone"

    private val supportedPackages = mapOf(
        WECHAT_PACKAGE to "微信支付",
        ALIPAY_PACKAGE to "支付宝",
        "com.meituan.android.takeout" to "美团外卖",
        "com.sankuai.meituan" to "美团",
        "me.ele" to "饿了么",
        "com.jingdong.app.mall" to "京东",
        "com.taobao.taobao" to "淘宝",
        "com.xunmeng.pinduoduo" to "拼多多",
        "com.ss.android.ugc.aweme" to "抖音",
        "com.suning.mobile.ebuy" to "苏宁易购",
    )

    fun sourceName(packageName: String): String? = supportedPackages[packageName]
    private val paymentKeywords = listOf(
        "支付",
        "付款",
        "扣款",
        "消费",
        "收款",
        "到账",
        "退款",
        "转账",
        "红包",
    )
    private val receivedRedPacketPhrases = listOf("收到红包", "收到一个红包", "红包到账")
    private val nonSuccessfulPaymentPhrases = listOf(
        "支付失败", "付款失败", "扣款失败", "退款失败", "支付取消", "付款取消",
        "已取消", "交易关闭", "退款处理中", "支付处理中", "等待付款",
    )
    private val amountPattern = Regex(
        """(?<![\d.,])((?:¥|￥|CNY)\s*)?((?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d{1,2})?)(\s*(?:元|人民币|CNY))?(?![\d.,])""",
        RegexOption.IGNORE_CASE,
    )
    private val preferredAmountLabels = listOf(
        "实际支付金额", "实际付款金额", "本次支付金额", "交易金额", "付款金额", "支付金额",
        "消费金额", "扣款金额", "收款金额", "到账金额", "实付金额", "成交价", "现价",
        "实付", "实际支付", "实际付款", "本次支付",
    )
    private val amountLabels = listOf("金额", "支付", "付款", "扣款", "消费", "收款", "到账", "转账")
    private val excludedAmountLabels = listOf(
        "订单编号", "交易编号", "订单号", "交易号", "支付时间", "付款时间", "交易时间",
        "余额", "优惠", "原价", "折扣", "立减", "返现", "时间", "尾号", "卡号",
    )

    private data class AmountLabelMatch(
        val endIndex: Int,
        val priority: Int,
        val excluded: Boolean,
    )

    private data class AmountCandidate(
        val amountCents: Long,
        val priority: Int,
    )

    fun parse(
        packageName: String,
        notification: Notification,
        postedAt: Long,
        notificationKey: String,
    ): ParsedPaymentNotification? {
        if (packageName !in supportedPackages) return null

        val extras = notification.extras ?: return null
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val textParts = linkedSetOf<String>()
        extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim()?.let(textParts::add)
        extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim()?.let(textParts::add)
        extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString()?.trim()?.let(textParts::add)
        extras.getCharSequence(Notification.EXTRA_SUMMARY_TEXT)?.toString()?.trim()?.let(textParts::add)
        extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES)
            ?.mapNotNull { it?.toString()?.trim() }
            ?.filter { it.isNotEmpty() }
            ?.forEach(textParts::add)

        val body = textParts.joinToString(" ")
        val searchableText = "$title $body".trim()
        if (searchableText.isEmpty() || !containsPaymentKeyword(searchableText)) {
            return null
        }
        if (nonSuccessfulPaymentPhrases.any(searchableText::contains)) return null

        val amountCents = extractAmountCents(searchableText)
        val direction = detectDirection(searchableText)
        if (amountCents == null || direction == PaymentDirection.UNKNOWN) return null
        val normalizedText = searchableText.lowercase(Locale.ROOT)
            .replace(Regex("\\s+"), " ")
            .trim()
        val dedupeKey = listOf(
            packageName,
            amountCents.toString(),
            normalizedText,
            postedAt.toString(),
        ).joinToString("|")

        return ParsedPaymentNotification(
            sourcePackage = packageName,
            title = title,
            text = body,
            amountCents = amountCents,
            direction = direction,
            postedAt = postedAt,
            notificationKey = notificationKey,
            dedupeKey = dedupeKey,
        )
    }

    private fun containsPaymentKeyword(text: String): Boolean {
        return paymentKeywords.any(text::contains)
    }

    private fun detectDirection(text: String): PaymentDirection {
        return when {
            text.contains("退款") || text.contains("退回") -> PaymentDirection.REFUND
            text.contains("收款") || text.contains("到账") || text.contains("入账") ->
                PaymentDirection.INCOME
            receivedRedPacketPhrases.any(text::contains) -> PaymentDirection.INCOME
            text.contains("支付") || text.contains("付款") || text.contains("扣款") ||
                text.contains("消费") || text.contains("转账") || text.contains("红包") ->
                PaymentDirection.EXPENSE
            else -> PaymentDirection.UNKNOWN
        }
    }

    private fun extractAmountCents(text: String): Long? {
        val candidates = amountPattern.findAll(text).mapNotNull { match ->
            val rawAmount = match.groups[2]?.value ?: return@mapNotNull null
            val hasCurrencyMarker = match.groups[1] != null || match.groups[3] != null
            val label = nearestAmountLabel(text, match.range.first) ?: return@mapNotNull null
            if (label.excluded) return@mapNotNull null

            if (!hasCurrencyMarker && !rawAmount.contains('.') && label.priority == 0) {
                return@mapNotNull null
            }

            val amountCents = parseAmountCents(rawAmount) ?: return@mapNotNull null
            AmountCandidate(amountCents, label.priority)
        }.toList()
        if (candidates.isEmpty()) return null

        val highestPriority = candidates.maxOf { it.priority }
        val highestPriorityAmounts = candidates
            .filter { it.priority == highestPriority }
            .map { it.amountCents }
            .distinct()
        return highestPriorityAmounts.singleOrNull()
    }

    private fun nearestAmountLabel(text: String, amountStart: Int): AmountLabelMatch? {
        val contextStart = maxOf(0, amountStart - 32)
        val context = text.substring(contextStart, amountStart).substringAfterLastBoundary()
        val matches = buildList {
            preferredAmountLabels.forEach { label ->
                val index = context.lastIndexOf(label, ignoreCase = true)
                if (index >= 0) add(AmountLabelMatch(index + label.length, 2, excluded = false))
            }
            amountLabels.forEach { label ->
                val index = context.lastIndexOf(label, ignoreCase = true)
                if (index >= 0) add(AmountLabelMatch(index + label.length, 1, excluded = false))
            }
            excludedAmountLabels.forEach { label ->
                val index = context.lastIndexOf(label, ignoreCase = true)
                if (index >= 0) add(AmountLabelMatch(index + label.length, 0, excluded = true))
            }
        }
        return matches.maxWithOrNull(
            compareBy<AmountLabelMatch> { it.endIndex }.thenBy { it.priority },
        )
    }

    private fun String.substringAfterLastBoundary(): String {
        val boundaryPattern = Regex("[,，;；\\n。|]")
        val boundary = boundaryPattern.findAll(this).lastOrNull() ?: return this
        return substring(boundary.range.last + 1)
    }

    private fun parseAmountCents(rawAmount: String): Long? = runCatching {
        BigDecimal(rawAmount.replace(",", ""))
            .movePointRight(2)
            .setScale(0, RoundingMode.HALF_UP)
            .longValueExact()
    }.getOrNull()?.takeIf { it > 0 }
}
