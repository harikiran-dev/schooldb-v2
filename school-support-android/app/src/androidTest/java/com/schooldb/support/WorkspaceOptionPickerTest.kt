package com.schooldb.support

import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.schooldb.mobile.ui.WorkspaceOptionPicker
import com.schooldb.mobile.ui.theme.SchoolDbTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class WorkspaceOptionPickerTest {
    @get:Rule val composeRule = createComposeRule()

    @Test fun searchSelectAndCancelInLightTheme() = exercisePicker(false)
    @Test fun searchSelectAndCancelInDarkTheme() = exercisePicker(true)

    private fun exercisePicker(dark: Boolean) {
        val selected = mutableStateOf("1")
        val options = (1..8).map { it.toString() to "Subject $it" }
        composeRule.setContent {
            SchoolDbTheme(darkTheme = dark) {
                WorkspaceOptionPicker("Subject", selected.value, options, { selected.value = it })
            }
        }
        composeRule.onNodeWithContentDescription("Subject: Subject 1").performClick()
        composeRule.onNodeWithText("Search Subject…").performTextInput("Subject 8")
        composeRule.onNodeWithText("Subject 2").assertDoesNotExist()
        composeRule.onNode(hasText("Subject 8") and SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.RadioButton)).performClick()
        composeRule.runOnIdle { assertEquals("8", selected.value) }
        composeRule.onNodeWithContentDescription("Subject: Subject 8").performClick()
        composeRule.onNodeWithText("Search Subject…").performTextInput("not available")
        composeRule.onNodeWithText("No matching options").assertExists()
        composeRule.onNodeWithContentDescription("Close").performClick()
        composeRule.runOnIdle { assertEquals("8", selected.value) }
    }

    @Test fun emptyOptionsDisablePicker() {
        composeRule.setContent {
            SchoolDbTheme {
                WorkspaceOptionPicker("Subject", null, emptyList(), {})
            }
        }
        composeRule.onNodeWithContentDescription("Subject: Not available").assertIsNotEnabled()
    }
}
