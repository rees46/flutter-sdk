package com.rees46.rees46_flutter_sdk

import android.telephony.TelephonyManager
import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

internal class StoriesNetworkTest {

    @Test
    fun `data saver on a metered network is slow`() {
        assertTrue(StoriesNetwork.isSlow(metered = true, dataSaver = true, mobileSubtype = null))
    }

    @Test
    fun `data saver on wi-fi is not`() {
        assertFalse(StoriesNetwork.isSlow(metered = false, dataSaver = true, mobileSubtype = null))
    }

    @Test
    fun `2G is slow, 3G and LTE are not`() {
        for (type in listOf(
            TelephonyManager.NETWORK_TYPE_GPRS,
            TelephonyManager.NETWORK_TYPE_EDGE,
            TelephonyManager.NETWORK_TYPE_CDMA,
            TelephonyManager.NETWORK_TYPE_1xRTT,
            TelephonyManager.NETWORK_TYPE_IDEN,
            TelephonyManager.NETWORK_TYPE_GSM,
        )) {
            assertTrue(StoriesNetwork.isSlow(metered = true, dataSaver = false, mobileSubtype = type))
        }
        assertFalse(
            StoriesNetwork.isSlow(true, false, TelephonyManager.NETWORK_TYPE_UMTS),
        )
        assertFalse(
            StoriesNetwork.isSlow(true, false, TelephonyManager.NETWORK_TYPE_LTE),
        )
        assertFalse(StoriesNetwork.isSlow(metered = false, dataSaver = false, mobileSubtype = null))
    }

    @Test
    fun `3G is slow for the feed previews only`() {
        for (type in listOf(
            TelephonyManager.NETWORK_TYPE_UMTS,
            TelephonyManager.NETWORK_TYPE_HSDPA,
            TelephonyManager.NETWORK_TYPE_HSPA,
            TelephonyManager.NETWORK_TYPE_HSPAP,
            TelephonyManager.NETWORK_TYPE_EVDO_A,
            TelephonyManager.NETWORK_TYPE_TD_SCDMA,
        )) {
            assertTrue(StoriesNetwork.isSlow(true, false, type, preview = true))
            assertFalse(StoriesNetwork.isSlow(true, false, type, preview = false))
        }
        assertTrue(StoriesNetwork.isSlow(true, false, TelephonyManager.NETWORK_TYPE_EDGE, preview = true))
        assertTrue(StoriesNetwork.isSlow(metered = true, dataSaver = true, mobileSubtype = null, preview = true))
        assertFalse(StoriesNetwork.isSlow(true, false, TelephonyManager.NETWORK_TYPE_LTE, preview = true))
        assertFalse(StoriesNetwork.isSlow(true, false, TelephonyManager.NETWORK_TYPE_NR, preview = true))
        assertFalse(StoriesNetwork.isSlow(metered = false, dataSaver = false, mobileSubtype = null, preview = true))
    }
}
