"""Compile the upstream pure evaluation path without the Android DB/Coroutine facade."""
import os
import re
import sys
from pathlib import Path
import subprocess
import tempfile

root = Path('Upstream/Android/app/src/main/java/com/miss/ga')
with tempfile.TemporaryDirectory() as temp:
    directory = Path(temp)
    for name in ('FilterRule','FilterAction','SenderPreference','PredefinedRules'):
        text = (root / f'data/model/{name}.kt').read_text().replace('import kotlinx.serialization.Serializable','').replace('@Serializable','').replace('PreferredSimMode.AUTO','-1')
        (directory / f'{name}.kt').write_text(text)
    engine = (root / 'engine/SmsFilterEngine.kt').read_text()
    for imp in ('data.db.MisgaDatabaseHelper','data.util.UserPreferences'):
        engine = engine.replace('import com.miss.ga.'+imp,'')
    engine = engine[:engine.index('class SmsFilterEngine(')] + 'class SmsFilterEngine {\n' + engine[engine.index('    companion object {'):]
    (directory / 'Engine.kt').write_text(engine)
    # Only external Android IO and the serialization annotations are excluded.
    (directory / 'Main.kt').write_text("""
import com.miss.ga.engine.SmsFilterEngine
import com.miss.ga.data.model.PredefinedRules
import java.io.File
fun main() {
    val rules = SmsFilterEngine.prepareRules(PredefinedRules.getDefaultRules())
    File("Tests/Differential/cases.tsv").forEachLine {
        val (sender, body) = it.split("\\t", limit=2)
        println(SmsFilterEngine.evaluateMessage(sender, body, rules).action.name)
    }
}
""")
    if os.environ.get("MISGA_TRACE"):
        trace = Path(os.environ["MISGA_TRACE"])
        trace.write_text("")
        suite = Path("Upstream/Android/app/src/test/java/com/miss/ga/SmsFilterEngineTest.kt").read_text()
        methods = re.findall(r"@Test\s+fun (\w+)\(\)", suite)
        suite = re.sub(r"^import org.junit.*$", "", suite, flags=re.M).replace("@Test", "")
        suite = suite.replace("SmsFilterEngine.", "Trace.")
        # Keep the original test bodies; implement their three JUnit assertions with Kotlin's check.
        suite += """
private fun assertTrue(value: Boolean) = check(value)
private fun assertTrue(message: String, value: Boolean) = check(value) { message }
private fun assertFalse(value: Boolean) = check(!value)
private fun assertFalse(message: String, value: Boolean) = check(!value) { message }
private fun assertEquals(expected: Any?, actual: Any?) = check(expected == actual)
private fun assertEquals(message: String, expected: Any?, actual: Any?) = check(expected == actual) { message }
"""
        (directory/'Suite.kt').write_text(suite)
        (directory/'Trace.kt').write_text(Path("Tests/Differential/Trace.kt").read_text())
        main = directory/'Main.kt'
        main.write_text(main.read_text().replace('    val rules', '\n'.join('    com.miss.ga.SmsFilterEngineTest().'+name+'()' for name in methods) + '\n    val rules'))
        print(f"Running {len(methods)} retained upstream engine tests",file=sys.stderr)
    jar = directory / 'oracle.jar' 
    subprocess.run([os.environ.get('KOTLINC','kotlinc'), *sorted(directory.glob('*.kt')), root/'data/util/PhoneNumberKeys.kt', '-include-runtime','-d',jar],check=True)
    subprocess.run(['java','-jar',jar],check=True)
