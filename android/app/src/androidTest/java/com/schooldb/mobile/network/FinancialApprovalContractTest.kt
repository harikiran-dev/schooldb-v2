package com.schooldb.mobile.network

import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/** Verify finance envelopes using Android's platform JSON implementation, not the JVM test jar. */
@RunWith(AndroidJUnit4::class)
class FinancialApprovalContractTest {
    @Test
    fun acceptedAdjustmentRetainsPendingRequestWithoutClaimingPaymentExecution() {
        val data = ApiResponseParser.parse(
            """{"success":true,"data":{"approvalRequired":true,"requestId":"demo-contract-request"},"message":"Payment adjustment submitted for independent approval."}""",
            202,
            "application/json",
        )
        assertTrue(data.getBoolean("approvalRequired"))
        assertEquals("demo-contract-request", data.getString("requestId"))
        assertFalse(data.has("refundStatus"))
    }

    @Test
    fun deniedApprovalRemainsForbiddenAndCannotBeRetriedAsTransientFailure() {
        val error = runCatching {
            ApiResponseParser.parse(
                """{"success":false,"message":"Independent school administrator required."}""",
                403,
                "application/json",
            )
        }.exceptionOrNull() as ApiException
        assertEquals(403, error.statusCode)
        assertFalse(error.isRetryable)
    }

    @Test
    fun competingDecisionConflictRemainsAConflictInsteadOfACompletedRefund() {
        val error = runCatching {
            ApiResponseParser.parse(
                """{"success":false,"message":"Request already resolved."}""",
                409,
                "application/json",
            )
        }.exceptionOrNull() as ApiException
        assertEquals(409, error.statusCode)
        assertFalse(error.isRetryable)
    }
}
