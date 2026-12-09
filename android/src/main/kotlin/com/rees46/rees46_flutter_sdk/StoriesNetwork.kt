package com.rees46.rees46_flutter_sdk

import android.content.Context
import android.net.ConnectivityManager
import android.telephony.TelephonyManager

/**
 * Whether the network is known to be slow for stories video: the viewer then shows video
 * slides by their posters and loads no video. Only Data Saver and 2G count, 3G does not: video
 * usually plays on it.
 *
 * - Data Saver: `restrictBackgroundStatus == ENABLED` on a metered network (on an unmetered
 *   one Data Saver restricts nothing).
 * - 2G: the subtype of the active mobile network (GPRS, EDGE, CDMA, 1xRTT, iDEN, GSM). The
 *   active network's info needs only `ACCESS_NETWORK_STATE`, which the native SDK declares;
 *   `TelephonyManager.dataNetworkType` would need `READ_PHONE_STATE`.
 *
 * Anything unreadable (no permission, no network) is "not slow": a false alarm would turn video
 * off for every visitor.
 */
internal object StoriesNetwork {

    /** Network subtypes of 2G. */
    private val SLOW_TYPES = setOf(
        TelephonyManager.NETWORK_TYPE_GPRS,
        TelephonyManager.NETWORK_TYPE_EDGE,
        TelephonyManager.NETWORK_TYPE_CDMA,
        TelephonyManager.NETWORK_TYPE_1xRTT,
        TelephonyManager.NETWORK_TYPE_IDEN,
        TelephonyManager.NETWORK_TYPE_GSM,
    )

    fun isSlow(context: Context): Boolean = try {
        val manager = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        manager != null && isSlow(
            metered = manager.isActiveNetworkMetered,
            dataSaver = manager.restrictBackgroundStatus ==
                ConnectivityManager.RESTRICT_BACKGROUND_STATUS_ENABLED,
            mobileSubtype = activeMobileSubtype(manager),
        )
    } catch (e: Exception) {
        false
    }

    /** The rule itself: [mobileSubtype] is the subtype of the active mobile network, null otherwise. */
    fun isSlow(metered: Boolean, dataSaver: Boolean, mobileSubtype: Int?): Boolean =
        (metered && dataSaver) || (mobileSubtype != null && mobileSubtype in SLOW_TYPES)

    @Suppress("DEPRECATION")
    private fun activeMobileSubtype(manager: ConnectivityManager): Int? {
        val info = manager.activeNetworkInfo ?: return null
        return if (info.type == ConnectivityManager.TYPE_MOBILE) info.subtype else null
    }
}
