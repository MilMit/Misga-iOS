// Test adapter. Run the unmodified assertions in the retained Kotlin tests and
// capture their engine calls for replay by Swift. The trace stays in a temp file.
package com.miss.ga

import com.miss.ga.data.model.*
import com.miss.ga.engine.SmsFilterEngine
import java.io.File
import java.util.Base64

object Trace {
    private val file = File(System.getenv("MISGA_TRACE"))
    private fun record(vararg fields: String) = file.appendText(fields.joinToString("\t") {
        Base64.getEncoder().encodeToString(it.toByteArray(Charsets.UTF_8))
    } + "\n")
    fun testPattern(patternStr: String, isRegex: Boolean, sampleText: String) =
        SmsFilterEngine.testPattern(patternStr, isRegex, sampleText).also {
            record("pattern",patternStr,isRegex.toString(),sampleText,it.isValid.toString(),it.isMatch.toString())
        }
    fun evaluateMessage(sender: String, body: String, rules: List<FilterRule>, senderPreference: SenderPreference? = null,
                        isContact: Boolean = false, noSpamForContacts: Boolean = false) =
        SmsFilterEngine.evaluateMessage(sender,body,rules,senderPreference,isContact,noSpamForContacts).also {
            record("message",sender,body,(senderPreference?.isBlocked == true).toString(),isContact.toString(),noSpamForContacts.toString(),
                   it.action.name,it.isAllowlisted.toString())
        }
}
