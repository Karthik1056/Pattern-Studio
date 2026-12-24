package dev.karthik.pattern_studio

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.net.Uri
import android.os.Bundle
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import org.json.JSONObject
import org.json.JSONTokener

class ProblemWebViewActivity : Activity() {
    private lateinit var webView: WebView
    private lateinit var progressBar: ProgressBar
    private var currentUrl: String = ""

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val rawUrl = intent.getStringExtra(EXTRA_URL).orEmpty()
        val parsed = Uri.parse(rawUrl)
        if (parsed.scheme != "https" || parsed.host.isNullOrBlank() || parsed.userInfo != null) {
            finish()
            return
        }
        currentUrl = parsed.toString()
        val pageTitle = intent.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() } ?: parsed.host.orEmpty()

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#FBF7EE"))
            fitsSystemWindows = true
        }

        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setBackgroundColor(Color.parseColor("#FBF7EE"))
            val pad = dp(8)
            setPadding(pad, dp(6), pad, dp(6))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        }

        val closeButton = Button(this).apply {
            text = "Back"
            isAllCaps = false
            setTextColor(Color.parseColor("#0F5143"))
            setBackgroundColor(Color.TRANSPARENT)
            setOnClickListener { handleBack() }
        }

        val titleView = TextView(this).apply {
            text = pageTitle
            setTextColor(Color.parseColor("#2A2622"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            typeface = Typeface.DEFAULT_BOLD
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            setPadding(dp(8), 0, dp(8), 0)
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }

        val externalButton = Button(this).apply {
            text = "Browser"
            isAllCaps = false
            setTextColor(Color.parseColor("#0F5143"))
            setBackgroundColor(Color.TRANSPARENT)
            setOnClickListener { openExternal() }
        }

        bar.addView(closeButton)
        bar.addView(titleView)
        if (intent.getBooleanExtra(EXTRA_ALLOW_IMPORT, false)) {
            bar.addView(Button(this).apply {
                text = "Import"
                contentDescription = "Import problem statement"
                isAllCaps = false
                setTextColor(Color.parseColor("#0F5143"))
                setBackgroundColor(Color.TRANSPARENT)
                setOnClickListener { importStatement(parsed, this) }
            })
        }
        bar.addView(externalButton)

        val divider = View(this).apply {
            setBackgroundColor(Color.parseColor("#2A2622"))
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(1).coerceAtLeast(1))
        }

        progressBar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(3))
        }

        webView = WebView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
            settings.apply {
                javaScriptEnabled = true
                domStorageEnabled = true
                allowFileAccess = false
                allowContentAccess = false
                builtInZoomControls = true
                displayZoomControls = false
                useWideViewPort = true
                loadWithOverviewMode = true
                mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
            }
            webChromeClient = object : WebChromeClient() {
                override fun onProgressChanged(view: WebView?, newProgress: Int) {
                    progressBar.progress = newProgress
                    progressBar.visibility = if (newProgress >= 100) View.GONE else View.VISIBLE
                }

                override fun onReceivedTitle(view: WebView?, title: String?) {
                    if (!title.isNullOrBlank() && intent.getStringExtra(EXTRA_TITLE).isNullOrBlank()) {
                        titleView.text = title
                    }
                }
            }
            webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(
                    view: WebView?,
                    request: WebResourceRequest?
                ): Boolean {
                    val target = request?.url ?: return true
                    if (target.scheme != "https" || target.host.isNullOrBlank()) {
                        return true
                    }
                    currentUrl = target.toString()
                    return false
                }
            }
        }

        root.addView(bar)
        root.addView(divider)
        root.addView(progressBar)
        root.addView(webView)
        setContentView(root)

        if (savedInstanceState != null) {
            webView.restoreState(savedInstanceState)
        } else {
            webView.loadUrl(currentUrl)
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        if (::webView.isInitialized) webView.saveState(outState)
    }

    @Deprecated("Handled for native Activity back navigation")
    override fun onBackPressed() {
        handleBack()
    }

    override fun onDestroy() {
        if (::webView.isInitialized) {
            webView.stopLoading()
            webView.destroy()
        }
        super.onDestroy()
    }

    private fun handleBack() {
        if (::webView.isInitialized && webView.canGoBack()) {
            webView.goBack()
        } else {
            finish()
        }
    }

    private fun openExternal() {
        val target = Uri.parse(if (::webView.isInitialized) webView.url ?: currentUrl else currentUrl)
        if (target.scheme == "https" && !target.host.isNullOrBlank()) {
            startActivity(Intent(Intent.ACTION_VIEW, target))
        }
    }

    private fun importStatement(original: Uri, button: Button) {
        val page = Uri.parse(webView.url.orEmpty())
        if (!isSameProblem(original, page)) {
            showMessage("Return to the problem’s original page to import it.")
            return
        }

        button.isEnabled = false
        val expectedPage = JSONObject.quote(page.toString().substringBefore('#'))
        val script = """
            (() => {
              if (location.href.split('#')[0] !== $expectedPage) return null;

              const selectors = [
                '[data-track-load="description_content"]',
                '[data-testid="question-content"]',
                'div.elfjS',
                '[class*="problems_problem_content"]',
                '[class*="problems_problemContent"]',
                '.problem-statement',
                '#problem-statement',
                '[data-testid="problem-statement"]',
                '#task-statement',
                '#task-content',
                '.problem-description',
                '.challenge-body-html',
                'main article',
                '.content',
                'main',
                '[role="main"]',
                'article'
              ];
              const marker = /(?:^|\n)\s*(?:Examples?(?:\s*\d+)?|Sample(?:\s+(?:Input|Output))?(?:\s*\d+)?|Constraints|Input(?:\s+Format)?|Output(?:\s+Format)?)\s*(?::|\n|$)/i;
              function statementText(element) {
                if (!element.querySelector('sup, sub')) return element.innerText?.trim();
                const clone = element.cloneNode(true);
                const superscripts = '⁰¹²³⁴⁵⁶⁷⁸⁹';
                const subscripts = '₀₁₂₃₄₅₆₇₈₉';
                for (const script of clone.querySelectorAll('sup, sub')) {
                  const value = script.textContent.trim();
                  const isPower = script.tagName === 'SUP';
                  const digits = isPower ? superscripts : subscripts;
                  const text = /^\d+$/.test(value)
                    ? value.replace(/\d/g, digit => digits[Number(digit)])
                    : (isPower ? '^(' : '_(') + value + ')';
                  script.replaceWith(document.createTextNode(text));
                }
                clone.style.cssText += ';position:fixed;left:-200vw;top:0;pointer-events:none;';
                clone.setAttribute('aria-hidden', 'true');
                element.after(clone);
                try { return clone.innerText?.trim(); } finally { clone.remove(); }
              }
              for (const selector of selectors) {
                for (const element of document.querySelectorAll(selector)) {
                  if (!element.getClientRects().length ||
                      getComputedStyle(element).visibility !== 'visible') continue;
                  const text = statementText(element);
                  if (text && text.length <= 50000 && marker.test(text)) return text;
                }
              }
              return null;
            })()
        """.trimIndent()
        webView.evaluateJavascript(script) { response ->
            if (isFinishing || isDestroyed) return@evaluateJavascript
            button.isEnabled = true
            if (webView.url?.substringBefore('#') != page.toString().substringBefore('#')) {
                showMessage("The page changed. Try importing again after it loads.")
                return@evaluateJavascript
            }
            val statement = runCatching { JSONTokener(response).nextValue() as? String }
                .getOrNull()
                ?.takeIf { it.isNotBlank() && it.length <= 50000 }
            if (statement == null) {
                showMessage("No statement found. Open the problem description and try again after it loads.")
                return@evaluateJavascript
            }
            setResult(RESULT_OK, Intent().putExtra(EXTRA_STATEMENT, statement))
            finish()
        }
    }

    private fun showMessage(message: String) {
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
    }

    private fun isSameProblem(original: Uri, page: Uri): Boolean {
        if (page.scheme != "https" || page.userInfo != null || page.host.isNullOrBlank()) return false
        val originalHost = original.host.orEmpty().lowercase().removePrefix("www.")
        val pageHost = page.host.orEmpty().lowercase().removePrefix("www.")
        val gfgHosts = setOf("geeksforgeeks.org", "practice.geeksforgeeks.org")
        if (originalHost != pageHost && !(originalHost in gfgHosts && pageHost in gfgHosts)) return false
        if (original.port.coerceDefaultHttpsPort() != page.port.coerceDefaultHttpsPort()) return false

        fun problemPath(uri: Uri): String {
            val path = uri.encodedPath.orEmpty().trimEnd('/')
            return when {
                originalHost == "leetcode.com" -> path.removeSuffix("/description")
                originalHost in gfgHosts -> path.removeSuffix("/1")
                else -> path
            }
        }

        return problemPath(original) == problemPath(page) && original.encodedQuery == page.encodedQuery
    }

    private fun Int.coerceDefaultHttpsPort(): Int = if (this == -1) 443 else this

    private fun dp(value: Int): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            resources.displayMetrics
        ).toInt()

    companion object {
        const val EXTRA_URL = "url"
        const val EXTRA_TITLE = "title"
        const val EXTRA_ALLOW_IMPORT = "allowImport"
        const val EXTRA_STATEMENT = "statement"
    }
}
