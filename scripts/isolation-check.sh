#!/usr/bin/env bash
# Static confirmation of the ten isolation fixes (build #49 / 43.0).
# Each check reads the source; no device and no Xcode are needed.
cd "$(dirname "$0")/.." || exit 2
fail=0
check() { # name, command
  if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; else echo "FAIL  $1"; fail=1; fi
}

# 1. Plain page carries the X-Silo's own canvas and audio.
check "1a plainScript adds canvas and audio" \
  "sed -n '/static func plainScript/,/^    }/p' X-Silo/Web/Fingerprint.swift | grep -q 'canvasPatch(phone)' && sed -n '/static func plainScript/,/^    }/p' X-Silo/Web/Fingerprint.swift | grep -q 'audioPatch(phone)' && sed -n '/static func plainScript/,/^    }/p' X-Silo/Web/Fingerprint.swift | grep -q 'textPatch(phone)' && sed -n '/static func plainScript/,/^    }/p' X-Silo/Web/Fingerprint.swift | grep -q 'let claims'"
check "1b plain presentation still keeps the phone's agent" \
  "grep -q 'case .plain: return Fingerprint.plainScript' X-Silo/Web/BrowserModel.swift"

# 2. A pulled shelf is repaired before use.
check "2  apply(snapshot) repairs stores and identities" \
  "sed -n '/func apply(_ snapshot/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'separateStores()' && sed -n '/func apply(_ snapshot/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'repairWornIdentities()' && sed -n '/func apply(_ snapshot/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'seedVariantsForExistingSilos()'"

# 3. A duplicate starts with an empty store.
check "3  duplicate copies no cookies and no cache" \
  "! sed -n '/func duplicate(_ silo/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -qE 'writeCookies|copyCache|cookies\\(for:'"

# 4. Identifiers are never reused.
check "4a no recycled identifier is handed out" \
  "! grep -rq 'takeRecycledStore' Silo"
check "4b a deleted identifier is purged, not kept" \
  "! grep -q 'recycledStores.append' X-Silo/Store/X-SiloStore.swift"
check "4c new books take freshStore()" \
  "test \$(grep -c 'freshStore()' X-Silo/Store/X-SiloStore.swift) -ge 4"

# 5. Canvas and audio strengths follow the variant.
check "5a strengths read the variant, not the slot" \
  "grep -q 'canvasDensityPercent: density(forVariant: id)' X-Silo/Models/UserAgentPool.swift && ! grep -q 'forSlot:' X-Silo/Models/UserAgentPool.swift"
check "5b the pool holds 26 variants per phone, each strength different" \
  "grep -q 'static let variantsPerEntry = 26' X-Silo/Models/UserAgentPool.swift && ! grep -q 'func mix' X-Silo/Models/UserAgentPool.swift"
check "5c every variant has its own density and drift" \
  "grep -qF '4 + (id * 19) % 13' X-Silo/Models/UserAgentPool.swift && grep -qF '(id * 17) % 40' X-Silo/Models/UserAgentPool.swift"

# 6. The phone record is never cleared.
check "6  used phone record is never reset" \
  "! grep -q 'usedUserAgentIndices.removeAll()' X-Silo/Store/X-SiloStore.swift"

# 7. WebRTC is closed everywhere.
check "7a every script blocks WebRTC" \
  "! grep -q 'if silo.disableWebRTC' X-Silo/Web/Fingerprint.swift"
check "7b an old book is repaired, a new one is set" \
  "test \$(grep -c 'disableWebRTC = true' X-Silo/Store/X-SiloStore.swift) -ge 3"
check "7c the switch shows as always on" \
  "grep -q 'Toggle(\"Block WebRTC leaks\", isOn: .constant(true))' X-Silo/Views/FingerprintSettingsView.swift && grep -q 'Toggle(\"Block WebRTC leaks\", isOn: .constant(true))' X-Silo/Views/X-SiloEditorView.swift"

# 8. An evicted page is blanked.
check "8a retire() blanks the page" \
  "grep -q 'about:blank' X-Silo/Web/BrowserModel.swift"
check "8b sessions retire instead of stopping" \
  "! grep -q 'model.stop()' X-Silo/Web/BrowserSessions.swift && test \$(grep -c 'model.retire()' X-Silo/Web/BrowserSessions.swift) -ge 2"

# 9 and 10. What the app cannot close is written down, not left silent.
check "9a clipboard reads stay refused" \
  "grep -q 'Read permission denied' X-Silo/Web/Fingerprint.swift"
check "9b the clipboard channel is written down" \
  "grep -q 'clipboard-channel' ISOLATION-AUDIT.md"
check "9c the clipboard is emptied when X-Silo leaves" \
  "grep -q 'ClipboardGuard.clearIfChanged' X-Silo/App/X-SiloApp.swift && grep -q 'board.items = \[\]' X-Silo/App/X-SiloApp.swift"
check "9d no clipboard read is ever served" \
  "! grep -q 'var written = null' X-Silo/Web/Fingerprint.swift && grep -q 'var readText = deny' X-Silo/Web/Fingerprint.swift && grep -q 'if (String(command).toLowerCase() === \"paste\") { return false; }' X-Silo/Web/Fingerprint.swift"
check "10 the shared TLS stack is written down" \
  "grep -q 'TLS fingerprint' ISOLATION-AUDIT.md"

# ---- Build #50: one check for every detail, a small pool, and a shelf of 20.
check "20a the check compares canvas, audio, variant and device" \
  "grep -q 'sameCanvas: canvas.flatMap' X-Silo/Web/SelfCheck.swift && grep -q 'sameAudio: audio.flatMap' X-Silo/Web/SelfCheck.swift && grep -q 'sameVariant: others.first' X-Silo/Web/SelfCheck.swift && grep -q 'sameDevice: others.first' X-Silo/Web/SelfCheck.swift"
check "20b the record keeps every detail" \
  "grep -q 'var canvas: String? = nil' X-Silo/Web/SelfCheck.swift && grep -q 'var audio: String? = nil' X-Silo/Web/SelfCheck.swift && grep -q 'var deviceID: String? = nil' X-Silo/Web/SelfCheck.swift && grep -q 'var phone: String? = nil' X-Silo/Web/SelfCheck.swift"
check "20c a new X-Silo is tested before it exists" \
  "grep -q 'while !sharedDetails(of: draft).isEmpty' X-Silo/Store/X-SiloStore.swift"
check "20d a new X-Silo is checked by itself after it is saved" \
  "grep -q 'checkNewCellu(silo)' X-Silo/Store/X-SiloStore.swift && grep -q 'func checkNewCellu' X-Silo/Store/X-SiloStore.swift"
check "20e the shelf holds 20 X-Silo at most" \
  "grep -q 'static let maxCellus = 20' X-Silo/Store/X-SiloStore.swift && grep -q 'guard silo.isTemporary || !cellusFull' X-Silo/Store/X-SiloStore.swift && grep -q 'guard !cellusFull else { return nil }' X-Silo/Store/X-SiloStore.swift"
check "20f the screen says so" \
  "grep -q '20 X-Silo is the limit' X-Silo/Views/X-SiloListView.swift"
check "20g the shelf check names the shared detail" \
  "grep -q 'case sharedDetail' X-Silo/Web/SelfCheck.swift && grep -q 'sharedDetail' X-Silo/Views/ShelfCheckView.swift"

# ---- Build #51: the web view's own tells are removed, and the surface is a tab.
check "21a the app bridge is hidden from every page" \
  "grep -q 'window.webkit.messageHandlers && location.protocol' X-Silo/Web/Surface.swift"
check "21b the globals an iPhone Safari has are given back" \
  "grep -q \"'ApplePaySession'\" X-Silo/Web/Surface.swift && grep -q \"'WebKitMediaKeys'\" X-Silo/Web/Surface.swift"
check "21c a tab is not an installed app" \
  "grep -q \"'standalone' in navigator\" X-Silo/Web/Surface.swift && grep -q \"'(display-mode: browser)': true\" X-Silo/Web/Surface.swift"
check "21d the APIs a web view adds are taken away" \
  "grep -q \"'mediaCapabilities'\" X-Silo/Web/Surface.swift && grep -q \"'userAgentData'\" X-Silo/Web/Surface.swift && grep -q \"'PushManager'\" X-Silo/Web/Surface.swift"
check "21e the window has no border the page can read" \
  "grep -q \"live(W, 'outerWidth'\" X-Silo/Web/Surface.swift && grep -q \"'availWidth'\" X-Silo/Web/Surface.swift"
check "21f a phone answers the pointer and hover queries" \
  "grep -q \"'(pointer: coarse)': true\" X-Silo/Web/Surface.swift && grep -q \"'(hover: none)': true\" X-Silo/Web/Surface.swift"
check "21g the touch screen reports five points" \
  "grep -q 'maxTouchPoints !== 5' X-Silo/Web/Surface.swift"
check "21h the cameras an iPhone has are listed" \
  "test \$(grep -c \"kind: 'videoinput'\" X-Silo/Web/Surface.swift) -ge 2 && grep -q \"kind: 'audioinput'\" X-Silo/Web/Surface.swift"
check "21i WebGPU names no chip" \
  "grep -q \"requestAdapter'\" X-Silo/Web/Surface.swift"
check "21j the bridge is hidden in every script the app builds" \
  "test \$(grep -c 'Surface.bridge()' X-Silo/Web/Fingerprint.swift) -ge 3"
check "21k the surface travels with the page and the check" \
  "test \$(grep -c 'Surface.tells(darkScheme' X-Silo/Web/Fingerprint.swift) -ge 3"
check "21l the colour habit is the X-Silo's own" \
  "grep -q 'darkScheme: silo.variant % 2 == 0' X-Silo/Web/Fingerprint.swift"
check "21m a patched function still reads as native" \
  "grep -q 'function ' + name + '() { \[native code\] }' X-Silo/Web/Surface.swift"

# ---- Build #52: the exit is read from this account's own server.
check "22a the Worker answers where the caller leaves from" \
  "grep -q 'path === \"/v1/ip\"' Backend/src/worker.js && grep -q 'function exitEcho' Backend/src/worker.js"
check "22b the answer is the shape the probe parses" \
  "grep -q 'country_code:' Backend/src/worker.js && grep -q 'timezone: zone ? { id: zone }' Backend/src/worker.js"
check "22c the answer is never cached" \
  "sed -n '/function exitEcho/,/^}/p' Backend/src/worker.js | grep -q 'no-store'"
check "22d the probe asks this server first" \
  "grep -q 'URL(string: ProxyProbe.ownServer + \"/v1/ip\")' X-Silo/Web/ProxyConfigurator.swift"
check "22e the server is the account server this build is set to" \
  "grep -q 'static var ownServer: String { SyncEngine.suggestedServer }' X-Silo/Web/ProxyConfigurator.swift"
check "22f the probe asks no third party (build #78)" \
  "! grep -q 'ipwho.is' X-Silo/Web/ProxyConfigurator.swift && ! grep -q 'ipapi.co' X-Silo/Web/ProxyConfigurator.swift"

# ---- Build #53: bigger data, not more code.
check "23a the rule file carries all three lists" \
  "test \$(grep -c '^!domains' X-Silo/Resources/easylist-rules.txt) -eq 1 && test \$(sed -n 's/^!domains //p' X-Silo/Resources/easylist-rules.txt) -ge 80000"
check "23b the generator reads EasyList, EasyPrivacy and Peter Lowe" \
  "grep -q 'EasyPrivacy' Tools/lists.mjs && grep -q 'Peter Lowe' Tools/lists.mjs && test -f Tools/lists.mjs"
check "23c every list keeps its rules in the file" \
  "grep -q '^\*|' X-Silo/Resources/easylist-rules.txt && grep -q '^s|' X-Silo/Resources/easylist-rules.txt"
check "23d the persona table covers the world" \
  "test \$(grep -c '^        \"[A-Z][A-Z]\": (' X-Silo/Models/ProxySettings.swift) -ge 150"
check "23e the catalogue names real releases from 18 on" \
  "grep -q 'os: \"18_0\"' X-Silo/Models/UserAgentPool.swift && grep -q 'os: \"27_2_1\"' X-Silo/Models/UserAgentPool.swift"
check "23f three languages ship beside English" \
  "test \$(grep -c '^\"' X-Silo/Resources/de.lproj/Localizable.strings) -ge 40 && test \$(grep -c '^\"' X-Silo/Resources/fr.lproj/Localizable.strings) -ge 40 && test \$(grep -c '^\"' X-Silo/Resources/es.lproj/Localizable.strings) -ge 40"
check "23g every language file has the same keys" \
  "test \$(diff <(sed -n 's/^\\("[^\"]*"\\) = .*/\\1/p' X-Silo/Resources/de.lproj/Localizable.strings) <(sed -n 's/^\\("[^\"]*"\\) = .*/\\1/p' X-Silo/Resources/es.lproj/Localizable.strings) | wc -l) -eq 0"

# ---- Build #54: a rule that names a path is dropped, never widened.
check "24a the generator drops a rule that names a path" \
  "grep -q 'Nothing may follow the host but' Tools/lists.mjs && grep -q 'rest !== \"\" && rest !== \"^\"' Tools/lists.mjs && grep -q \"rest !== '' && rest !== '^'\" Tools/easylist.mjs"
check "24b the bare-host reader drops a caret or a slash" \
  "grep -qF 'A bare-host source names no path' Tools/lists.mjs && grep -qF 'host.includes(\"^\") || host.includes(\"/\")' Tools/lists.mjs"
check "24c no widened host ships in the rule file" \
  "! grep -qE '(^|[ |])(github\\.com|jsdelivr\\.net|googleapis\\.com|gstatic\\.com|amazon\\.com|microsoft\\.com|linkedin\\.com|chatgpt\\.com)([ |]\$)' X-Silo/Resources/easylist-rules.txt"
check "24d the shipped file stays inside its budget" \
  "test \$(sed -n 's/^!domains //p' X-Silo/Resources/easylist-rules.txt) -ge 80000 && test \$(sed -n 's/^!domains //p' X-Silo/Resources/easylist-rules.txt) -le 107970"
check "24e the rule self-test ships with the tools" \
  "test -f Tools/lists.test.mjs && grep -q 'Tools/lists.test.mjs' .github/workflows/ios.yml"

# ---- Build #55: every variant answers with its own audio reading.
check "25a the audio patch shapes the render a page hashes" \
  "grep -q 'OfflineAudioContext' X-Silo/Web/Fingerprint.swift && grep -q 'startRendering' X-Silo/Web/Fingerprint.swift"
check "25b the render is shaped however the page waits for it" \
  "grep -q 'oncomplete' X-Silo/Web/Fingerprint.swift && grep -q 'type === \"complete\"' X-Silo/Web/Fingerprint.swift"
check "25c the audio gain stays inside a phone's range" \
  "grep -qF -- '-100 + (id * 11) % 201' X-Silo/Models/UserAgentPool.swift && grep -q 'audioGainMillionths' X-Silo/Models/UserAgentPool.swift"
check "25d variants are far apart in the audio sequence" \
  "grep -q 'id \* 21_241' X-Silo/Models/UserAgentPool.swift"
check "25e the audio self-test ships and runs in CI" \
  "test -f Tools/audio.test.mjs && grep -q 'Tools/audio.test.mjs' .github/workflows/ios.yml"

# ---- Build #56: every variant paints a different canvas, not just a different hash.
check "26a the canvas sequence is a 32-bit xorshift" \
  "grep -q 'state ^= state << 13' X-Silo/Web/Fingerprint.swift && grep -q 'Math.imul(x, 0x7feb352d)' X-Silo/Web/Fingerprint.swift"
check "26b the old double-width linear step is gone" \
  "! grep -qF 'state = (state * 1103515245' X-Silo/Web/Fingerprint.swift"
check "26c a canvas step moves up or down, clamped at both ends" \
  "grep -q 'move = function (value, sign, amount)' X-Silo/Web/Fingerprint.swift && grep -q 'sign < 0 ? 255 - amount : 255' X-Silo/Web/Fingerprint.swift"
check "26d every variant has its own density and step" \
  "grep -qF '4 + (id * 19) % 13' X-Silo/Models/UserAgentPool.swift && grep -qF '1 + (id * 17) % 3' X-Silo/Models/UserAgentPool.swift"

# ---- Build #57: 650 variants, each a brand new phone.
check "27a the pool holds 38 phones at 26 variants, 988 in all" \
  "test \$(grep -c 'entry(\"iPhone' X-Silo/Models/UserAgentPool.swift) -eq 38 && grep -q 'variantsPerEntry = 26' X-Silo/Models/UserAgentPool.swift"
check "27b one variant is a light haze and the next a heavy one" \
  "grep -qF '4 + (id * 19) % 13' X-Silo/Models/UserAgentPool.swift && grep -qF '1 + (id * 17) % 3' X-Silo/Models/UserAgentPool.swift"
check "27c every variant shifts colour by its own tint" \
  "grep -qF '(id * 29) % 3' X-Silo/Models/UserAgentPool.swift && grep -q 'canvasTint' X-Silo/Web/Fingerprint.swift && grep -qF 'delta + (next() < 0.5 ? 0 : tint)' X-Silo/Web/Fingerprint.swift && ! grep -qF 'delta + tint' X-Silo/Web/Fingerprint.swift"
check "27d the audio gain is a hundredth of a percent either way" \
  "grep -qF -- '-100 + (id * 11) % 201' X-Silo/Models/UserAgentPool.swift && ! grep -q -- '-300_000' X-Silo/Models/UserAgentPool.swift"
check "27e the shared-detail check compares the tint too" \
  "grep -q 'worn.canvasTint == profile.canvasTint' X-Silo/Store/X-SiloStore.swift"

# ---- Build #58: the 17 and the 18 Pro Max get the depth the 16 Pro Max has.
check "28a the 17 Pro Max has fifteen releases" \
  "test \$(grep -c 'entry(\"iPhone 17 Pro Max\"' X-Silo/Models/UserAgentPool.swift) -eq 15"
check "28b the 18 Pro Max has seven releases" \
  "test \$(grep -c 'entry(\"iPhone 18 Pro Max\"' X-Silo/Models/UserAgentPool.swift) -eq 7"
check "28c the canvas step reaches three" \
  "grep -qF '1 + (id * 17) % 3' X-Silo/Models/UserAgentPool.swift"
check "28d every variant has one of three tints" \
  "grep -qF '(id * 29) % 3' X-Silo/Models/UserAgentPool.swift"
check "28e the self-tests agree on 988 variants" \
  "grep -q 'const entries = 38' Tools/canvas.test.mjs && grep -q 'const entries = 38' Tools/audio.test.mjs"
check "26e the canvas self-test ships and runs in CI" \
  "test -f Tools/canvas.test.mjs && grep -q 'Tools/canvas.test.mjs' .github/workflows/ios.yml"

# ---- Build #73: the clock follows the persona through every clock a page can read.
check "9e the local getters, the constructor, the parser and Temporal follow it" \
  "grep -q 'var getters = ' X-Silo/Web/Fingerprint.swift && grep -q 'var moved = wall(this) || this' X-Silo/Web/Fingerprint.swift && grep -q 'new Proxy(NativeDate' X-Silo/Web/Fingerprint.swift && grep -q 'isLocalText' X-Silo/Web/Fingerprint.swift && grep -q 'Temporal.Now' X-Silo/Web/Fingerprint.swift"
check "9f the check page reads every clock in one row" \
  "grep -q 'function clockText' X-Silo/Resources/SelfCheck/self-check.html && grep -q 'add(.Clock., clockText())' X-Silo/Resources/SelfCheck/self-check.html"

# ---- Build #74: the clock follows the exit through a proxy or a VPN too.
check "9g a proxied X-Silo never borrows the phone's own region" \
  "grep -q 'if let proxy = usableProxy {' X-Silo/Models/X-Silo.swift && ! grep -q 'proxy.region ?? directRegion' X-Silo/Models/X-Silo.swift"
check "9h a proxy that never answered is asked when the page waits for its exit" \
  "grep -q 'func detectRegion(for proxyID: UUID, force: Bool = false, required: Bool = false,' X-Silo/Store/X-SiloStore.swift && grep -q 'store.detectRegion(for: proxy.id, force: force, required: true)' X-Silo/Views/BrowserScreen.swift"
check "9i the open page is built again when the persona moves" \
  "grep -q 'onChange(of: persona)' X-Silo/Views/BrowserScreen.swift"
check "9j a changed tunnel beats the trust window" \
  "grep -q '!force, !required, !tunnelChanged, !tunnelMoved, !pathChanged' X-Silo/Store/X-SiloStore.swift"
check "9k the check reads the persona, not the stored book" \
  "grep -q 'silo.matched(to: proxy, directRegion: directRegion)' X-Silo/Web/SelfCheck.swift"

# ---- Build #75: the check page names a clock that disagrees with the exit.
check "9l the check compares the clock zone with the exit country" \
  "grep -q 'struct ClockExitComparison' X-Silo/Web/SelfCheck.swift && grep -q 'MISMATCH: the clock says' X-Silo/Web/SelfCheck.swift"
check "9m both check screens show the MISMATCH flag" \
  "grep -q 'clockVsExitRow(comparison)' X-Silo/Views/SelfCheckView.swift && grep -q 'Clock vs exit' X-Silo/Views/ShelfCheckView.swift && grep -q 'MISMATCH' X-Silo/Views/SelfCheckView.swift"

# ---- Build #76: a moved exit, a waiting first page, and the language line.
check "9n a moved proxy exit is asked again and saved to its own file" \
  "grep -q 'proxyTrustWindow' X-Silo/Store/X-SiloStore.swift && grep -q 'lastProbed' X-Silo/Models/ProxySettings.swift && grep -q 'self.persistProxies()' X-Silo/Store/X-SiloStore.swift"
check "9o a check that disagrees saves the exit it measured" \
  "grep -q 'func adoptMeasuredExit' X-Silo/Store/X-SiloStore.swift && grep -q 'onDisagreement' X-Silo/Web/SelfCheck.swift && grep -q 'adoptMeasuredExit' X-Silo/Views/SelfCheckView.swift && grep -q 'adoptMeasuredExit' X-Silo/Views/ShelfCheckView.swift"
check "9p the first page waits for a proxy's exit" \
  "grep -q 'exitUnknown' X-Silo/Views/BrowserScreen.swift && grep -q 'proxyProbeWaiters' X-Silo/Store/X-SiloStore.swift"
check "9q a plain connection is trusted for an hour and a path change asks again" \
  "grep -q 'tunnel.isActive ? 60 : 3600' X-Silo/Store/X-SiloStore.swift && grep -q 'NWPathMonitor' X-Silo/Store/X-SiloStore.swift && grep -q 'refreshDirectSilos' X-Silo/Store/X-SiloStore.swift"
check "9r the check compares the language with the exit country" \
  "grep -q 'struct LanguageExitComparison' X-Silo/Web/SelfCheck.swift && grep -q 'Language vs exit' X-Silo/Views/SelfCheckView.swift && grep -q 'Language vs exit' X-Silo/Views/ShelfCheckView.swift"
check "9s a Card says when its proxy's exit is not known" \
  "grep -q 'Exit not detected' X-Silo/Views/X-SiloListView.swift && grep -q 'secondaryLanguages' X-Silo/Models/ProxySettings.swift"

# ---- Build #77: a VPN move is followed faster and a corrected check is read again.
check "9t coming back to the app no longer searches the exit again" \
  "grep -q 'store.detectDirectRegion()' X-Silo/App/X-SiloApp.swift && ! grep -q 'foreground' X-Silo/App/X-SiloApp.swift && ! grep -q 'foreground: Bool' X-Silo/Store/X-SiloStore.swift"
check "9u the tunnel state is saved with the direct region" \
  "grep -q 'directRegionTunnelKey' X-Silo/Store/X-SiloStore.swift && grep -q 'tunnelMoved' X-Silo/Store/X-SiloStore.swift && grep -q 'var signature: String' X-Silo/Web/PhoneTunnel.swift"
check "9v a proxy with a missing or unusable exit never borrows the phone's zone" \
  "grep -q 'usableProxy' X-Silo/Models/X-Silo.swift && grep -q 'proxy?.isUsable == true' X-Silo/Models/X-Silo.swift"
check "9w a check that disagrees runs once more with the measured exit" \
  "grep -q 'func retry(with region: ProxyRegion)' X-Silo/Web/SelfCheck.swift && grep -q 'retry(with: exit)' X-Silo/Web/SelfCheck.swift && grep -q 'retries == 0' X-Silo/Web/SelfCheck.swift"
check "9x the app version is 2.0" \
  "grep -q 'MARKETING_VERSION: \"2.0\"' project.yml"

# ---- Build #78: no page falls back to the real phone.
check "9y no browsing persona falls back to the phone" \
  "! sed -n '/func matched(to proxy/,/^    }/p' X-Silo/Models/X-Silo.swift | grep -q 'devicePersona' && grep -q 'neutralPersona' X-Silo/Models/X-Silo.swift && grep -q 'static let neutralPersona' X-Silo/Models/ProxySettings.swift"
check "9z the probe asks this account's server only" \
  "! grep -q 'ipwho.is' X-Silo/Web/ProxyConfigurator.swift && ! grep -q 'ipapi.co' X-Silo/Web/ProxyConfigurator.swift && grep -q 'ProxyProbe.ownServer + \"/v1/ip\"' X-Silo/Web/ProxyConfigurator.swift"
check "9aa an unusable proxy refuses to open the X-Silo" \
  "grep -q 'refusedProxy' X-Silo/Views/BrowserScreen.swift && grep -q 'Proxy is not usable' X-Silo/Views/BrowserScreen.swift && grep -q 'guard !refusedProxy else' X-Silo/Views/BrowserScreen.swift"
check "9ab the page is held until the exit is known" \
  "grep -q 'exitUnknown' X-Silo/Views/BrowserScreen.swift && grep -q 'Checking exit region' X-Silo/Views/BrowserScreen.swift && ! grep -q 'waitingForExit' X-Silo/Views/BrowserScreen.swift && ! grep -q 'deadline: .now() + 2' X-Silo/Views/BrowserScreen.swift"
check "9ac the persona table covers every ISO country and Kosovo" \
  "test \$(grep -c '^        \"[A-Z][A-Z]\": (' X-Silo/Models/ProxySettings.swift) -ge 250"
check "9ad the leak patches run with the privacy layer off" \
  "grep -q 'let claims = silo.antiFingerprinting || silo.deviceMode' X-Silo/Web/Fingerprint.swift && ! grep -q 'return clockScript' X-Silo/Web/Fingerprint.swift && test \$(grep -c 'Surface.bridge()' X-Silo/Web/Fingerprint.swift) -ge 3 && test \$(grep -c 'webRTCPatch()' X-Silo/Web/Fingerprint.swift) -ge 3"

# ---- Build #79: nearby exits are kept and compared.
check "9ae the probe keeps the exit ASN and the address in one form" \
  "grep -q 'var asn: Int? = nil' X-Silo/Models/ProxySettings.swift && grep -q 'ExitNetwork.normalized(object' X-Silo/Web/ProxyConfigurator.swift && grep -q 'ip: address, asn: asn' X-Silo/Web/ProxyConfigurator.swift"
check "9af exits are compared by /24, /64 and ASN" \
  "grep -q 'sameNetwork' X-Silo/Web/SelfCheck.swift && grep -q '0/24' X-Silo/Models/ProxySettings.swift && grep -q '::/64' X-Silo/Models/ProxySettings.swift && grep -q 'row.asn == asn' X-Silo/Models/ProxySettings.swift && grep -q 'ExitNetwork.match(exit, among: fresh)' X-Silo/Web/SelfCheck.swift && grep -q 'ExitNetwork.normalized(\$0.ip)' X-Silo/Web/SelfCheck.swift"
check "9ag both check screens show the nearby-network warning" \
  "grep -q 'New visitor, same network' X-Silo/Views/SelfCheckView.swift && grep -q 'sameNetwork' X-Silo/Views/ShelfCheckView.swift && grep -q 'case sameNetwork(String, String)' X-Silo/Web/SelfCheck.swift && ! grep -q 'sameNetwork == nil' X-Silo/Web/SelfCheck.swift"

# ---- Build #80: seven leaks and flaws from the build 79 audit are closed.
check "9ah the hidden export/import view carries the X-Silo's script and agent" \
  "grep -qF 'CelluSiteStorageRunner(silo: silo.matched(to: proxy(for: silo), directRegion: directRegion), dataStore:' X-Silo/Store/X-SiloStore.swift && grep -q 'Fingerprint.script(for: silo)' X-Silo/Store/X-SiloSiteStorageRunner.swift && grep -q 'view.customUserAgent' X-Silo/Store/X-SiloSiteStorageRunner.swift"
check "9ai a non-web scheme opens only from a tapped link" \
  "grep -q 'navigationType == .linkActivated' X-Silo/Web/BrowserModel.swift"
check "9aj blob and data workers are patched, modules are rewritten, service workers are refused" \
  "grep -q 'resolved.protocol === \"blob:\" || resolved.protocol === \"data:\"' X-Silo/Web/Fingerprint.swift && grep -q 'absolutize(body, url)' X-Silo/Web/Fingerprint.swift && grep -q 'isModule = !!(options && options.type === \"module\")' X-Silo/Web/Fingerprint.swift && grep -q 'Service worker registration is not available' X-Silo/Web/Fingerprint.swift"
check "9ak the agent presentation claims the phone's core count" \
  "sed -n '/static func agentScript/,/private static func workerPatch/p' X-Silo/Web/Fingerprint.swift | grep -q 'hardwarePatch(phone)'"
check "9al IPv6 exits are canonicalized before comparison" \
  "grep -q 'canonicalIPv6' X-Silo/Models/ProxySettings.swift && grep -q 'inet_pton(AF_INET6' X-Silo/Models/ProxySettings.swift && grep -q 'inet_ntop(AF_INET6' X-Silo/Models/ProxySettings.swift"
check "9am the self-check page reads its own folder only" \
  "grep -q 'subdirectory: \"SelfCheck\"' X-Silo/Web/SelfCheck.swift && test -f X-Silo/Resources/SelfCheck/self-check.html && test -f X-Silo/Resources/SelfCheck/fingerprintjs-5.3.0.min.js && ! test -f X-Silo/Resources/self-check.html && grep -q 'type: folder' project.yml"
check "9an rule-list identifiers hold a hash, not the store UUID" \
  "grep -q 'var hash: UInt64 = 0xcbf29ce484222325' X-Silo/Web/RuleBuilder.swift && grep -q 'return \"silo-\" + String(hash, radix: 16)' X-Silo/Web/RuleBuilder.swift"

# ---- Build #81: workers carry the phone, Intl answers the persona, CSS matches.
check "9ao worker canvas, GPU and audio patches travel with the X-Silo" \
  "sed -n '/var workerParts/,/let workerScript/p' X-Silo/Web/Fingerprint.swift | grep -q 'canvasPatch(phone)' && sed -n '/var workerParts/,/let workerScript/p' X-Silo/Web/Fingerprint.swift | grep -q 'gpuPatch(phone)' && sed -n '/var workerParts/,/let workerScript/p' X-Silo/Web/Fingerprint.swift | grep -q 'audioPatch(phone)' && grep -q 'workerParts.append(canvasPatch(phone))' X-Silo/Web/Fingerprint.swift"
check "9ap every Intl constructor and locale method takes the X-Silo's locale" \
  "grep -q 'DateTimeFormat.*NumberFormat.*Collator.*PluralRules' X-Silo/Web/Fingerprint.swift && grep -q 'var Native = I && I' X-Silo/Web/Fingerprint.swift && grep -q 'options.locale = tag' X-Silo/Web/Fingerprint.swift && grep -q 'toLocaleLowerCase' X-Silo/Web/Fingerprint.swift && grep -q 'localize(window.Number' X-Silo/Web/Fingerprint.swift"
check "9aq the web views answer the X-Silo's colour scheme in CSS too" \
  "grep -q 'overrideUserInterfaceStyle = silo.variant % 2 == 0 ? .dark : .light' X-Silo/Web/BrowserModel.swift && grep -q 'overrideUserInterfaceStyle = silo.variant % 2 == 0 ? .dark : .light' X-Silo/Store/X-SiloSiteStorageRunner.swift && grep -q 'overrideUserInterfaceStyle = silo.variant % 2 == 0 ? .dark : .light' X-Silo/Web/SelfCheck.swift"
check "9ar the hidden export view has the phone's screen size" \
  "grep -q 'let screen = UserAgentPool.profile(at: silo.userAgentIndex, variant: silo.variant)' X-Silo/Store/X-SiloSiteStorageRunner.swift && ! grep -q 'width: 390, height: 844' X-Silo/Store/X-SiloSiteStorageRunner.swift"

# ---- Build #82: the Persona Detect now button reads the store, reports, and frees its probe.
check "9as the X-Silo editor reads the proxy list and direct region from the store" \
  "grep -q '@ObservedObject private var store: SiloStore' X-Silo/Views/X-SiloEditorView.swift && ! grep -q '@State private var proxies' X-Silo/Views/X-SiloEditorView.swift && grep -q 'return store.proxies.first { \$0.id == id }' X-Silo/Views/X-SiloEditorView.swift && grep -q 'private var directRegion: ProxyRegion? { store.directRegion }' X-Silo/Views/X-SiloEditorView.swift"
check "9at a direct probe shows its spinner, answer and error" \
  "grep -q 'detectingDirect' X-Silo/Views/X-SiloEditorView.swift && grep -q 'directNote' X-Silo/Views/X-SiloEditorView.swift && grep -q 'store.detectDirectRegion(force: true)' X-Silo/Views/X-SiloEditorView.swift && grep -q 'completion: ((ProxyProbeError?) -> Void)? = nil' X-Silo/Store/X-SiloStore.swift && grep -q 'outcome = error' X-Silo/Store/X-SiloStore.swift && grep -q 'waiter(outcome)' X-Silo/Store/X-SiloStore.swift"
check "9au probe errors fit a proxy or a direct connection" \
  "grep -q 'The connection did not answer' X-Silo/Web/ProxyConfigurator.swift && grep -q 'The server answered, but not with a location' X-Silo/Web/ProxyConfigurator.swift && grep -q 'noAnswerMessage' X-Silo/Web/ProxyConfigurator.swift && grep -q 'badAnswerMessage' X-Silo/Web/ProxyConfigurator.swift && ! grep -q 'The proxy did not answer. Check the host, port and protocol.\"))' X-Silo/Web/ProxyConfigurator.swift"
check "9av each probe session is freed when it settles" \
  "grep -q 'private static var sessions: \[UUID: ProxyProbeSession\] = \[:\]' X-Silo/Web/ProxyConfigurator.swift && grep -q 'sessions.removeValue(forKey: id)' X-Silo/Web/ProxyConfigurator.swift && grep -q 'sessions\[id\] = session' X-Silo/Web/ProxyConfigurator.swift && ! grep -q 'sessions.removeAll { \$0 === session }' X-Silo/Web/ProxyConfigurator.swift"

# ---- Build #83: the built-in Mullvad proxies are removed.
check "9aw the built-in Mullvad list is gone" \
  "! test -f X-Silo/Models/ProxyDefaults.swift && ! grep -rq 'ProxyDefaults' Silo && ! grep -rq 'mullvadHosts' Silo"
check "9ax saved and synced Mullvad proxies are dropped and X-Silo are cleaned" \
  "grep -q 'removeMullvadProxies()' X-Silo/Store/X-SiloStore.swift && grep -q 'private static func isMullvad' X-Silo/Store/X-SiloStore.swift && grep -q 'relays.mullvad.net' X-Silo/Store/X-SiloStore.swift && grep -q 'proxies.filter { !SiloStore.isMullvad(\$0) }' X-Silo/Store/X-SiloStore.swift && ! grep -q 'seedBuiltInProxies' X-Silo/Store/X-SiloStore.swift"
check "9ay both proxy screens have no MULLVAD section" \
  "! grep -q 'mullvadEntries' X-Silo/Views/ProxyListView.swift && ! grep -q 'mullvadEntries' X-Silo/Views/X-SiloProxiesView.swift && ! grep -q 'MULLVAD' X-Silo/Views/ProxyListView.swift && ! grep -q 'MULLVAD' X-Silo/Views/X-SiloProxiesView.swift"

# ---- Build #85: the audit fixes.
check "9bd apply repairs phones from the account" \
  "sed -n '/func apply(_ snapshot/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'normalizeUserAgents()'"
check "9be update marks the new variant used when a phone is replaced" \
  "grep -A5 'if wornAgents.contains' X-Silo/Store/X-SiloStore.swift | grep -q 'assignVariant(to: &silo)'"
check "9bf a session ends only on the account server's code" \
  "grep -q 'session_invalid' Backend/src/worker.js && grep -q 'session_invalid' X-Silo/Sync/SyncEngine.swift && ! grep -q 'reason != nil' X-Silo/Sync/SyncEngine.swift"
check "9bg the account clamps the saved time" \
  "grep -q 'server - 300' Backend/src/worker.js && grep -q 'server + 300' Backend/src/worker.js"
check "9bh the exported origin comes from the app, not the page" \
  "grep -q 'let origin = fallbackOrigin' X-Silo/Models/X-SiloSiteStorage.swift && ! grep -q '?? fallbackOrigin' X-Silo/Models/X-SiloSiteStorage.swift"
check "9bi history strips query and fragment" \
  "sed -n '/func recordVisit/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'pageWithoutSecrets'"
check "9bj deleting or clearing a X-Silo forgets its tabs" \
  "sed -n '/private func discardStore/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'BrowserTabs.forget' && sed -n '/func clearAllData/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'BrowserTabs.forget'"
check "9bk an imported origin is a real public name" \
  "grep -q 'parts.count >= 2, parts.allSatisfy' X-Silo/Models/X-SiloSiteStorage.swift && grep -qF 'octets[0] >= 224' X-Silo/Models/X-SiloSiteStorage.swift && grep -qF '(64...127)' X-Silo/Models/X-SiloSiteStorage.swift"
check "9bl a popup opens only from a tap and links use known schemes" \
  "grep -q 'allowedSchemes' X-Silo/Web/BrowserModel.swift && grep -q 'mailto' X-Silo/Web/BrowserModel.swift && sed -n '/createWebViewWith configuration/,/return nil/p' X-Silo/Web/BrowserModel.swift | grep -q 'navigationType == .linkActivated'"
check "9bm a retired X-Silo's phone is compared too" \
  "test \$(grep -c 'phone == value' X-Silo/Web/SelfCheck.swift) -ge 2 && grep -q 'isRetired && ' X-Silo/Web/SelfCheck.swift"
check "9bn a dialog drops its background observer when answered" \
  "test \$(sed -n '/private func panel/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -c 'stopObserving') -ge 3"

# ---- Build #84: the hidden export/import page follows the exit, storage uses the whole variant,
# and no two X-Silo report the same user agent.
check "9bb shared details and the check page compare the user agent" \
  "grep -q 'if other.userAgent == silo.userAgent' X-Silo/Store/X-SiloStore.swift && grep -q 'var sameUserAgent: Entry?' X-Silo/Web/SelfCheck.swift && grep -q 'sameUserAgent: agent.flatMap' X-Silo/Web/SelfCheck.swift && grep -q 'sameDevice == nil && sameUserAgent == nil' X-Silo/Web/SelfCheck.swift && grep -q 'sameUserAgent { return (' X-Silo/Web/SelfCheck.swift"
check "9bc a picked phone another X-Silo reports is never kept" \
  "grep -q 'if silos\[index\].userAgentChosen { silos\[index\].userAgentChosen = false }' X-Silo/Store/X-SiloStore.swift && grep -q 'let wornAgents = Set(silos.filter' X-Silo/Store/X-SiloStore.swift && grep -q 'let heldAgents = Set(silos.map' X-Silo/Store/X-SiloStore.swift && grep -q 'private var phoneChoices: \[Int\]' X-Silo/Views/X-SiloEditorView.swift && grep -q 'ForEach(phoneChoices' X-Silo/Views/X-SiloEditorView.swift"
check "9az the hidden export/import page uses the exit-matched persona" \
  "grep -qF 'CelluSiteStorageRunner(silo: silo.matched(to: proxy(for: silo), directRegion: directRegion)' X-Silo/Store/X-SiloStore.swift && test \$(grep -cF 'CelluSiteStorageRunner(silo: silo.matched(to: proxy(for: silo), directRegion: directRegion)' X-Silo/Store/X-SiloStore.swift) -ge 2 && ! grep -q 'CelluSiteStorageRunner(silo: silo, dataStore' X-Silo/Store/X-SiloStore.swift"
check "9ba the storage offset and fill come from the whole variant ID" \
  "grep -qF '6 + (id * 11) % 38' X-Silo/Models/UserAgentPool.swift && grep -qF '12 + (id * 17) % 19' X-Silo/Models/UserAgentPool.swift && ! grep -q 'slot(ofVariantID: id) * 2' X-Silo/Models/UserAgentPool.swift && ! grep -q '10 + slot(ofVariantID: id)' X-Silo/Models/UserAgentPool.swift"

# ---- Build #86: a minimized X-Silo is frozen and its internet is cut.
check "9bo minimizing a X-Silo freezes its pages and blocks its store" \
  "sed -n '/func freeze(_ id: UUID)/,/^    }/p' X-Silo/Web/BrowserSessions.swift | grep -q 'model.freeze()' && sed -n '/func freeze(_ id: UUID)/,/^    }/p' X-Silo/Web/BrowserSessions.swift | grep -q 'ProxyConfigurator.block(dataStore)'"
check "9bp opening a X-Silo restores its proxy and thaws its pages" \
  "sed -n '/func thaw(_ id: UUID)/,/^    }/p' X-Silo/Web/BrowserSessions.swift | grep -q 'ProxyConfigurator.apply(store?.proxy(for: model.silo)' && sed -n '/func thaw(_ id: UUID)/,/^    }/p' X-Silo/Web/BrowserSessions.swift | grep -q 'model.thaw()'"
check "9bq freeze suspends media, stops loading and leaves the window" \
  "sed -n '/func freeze()/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'webView.stopLoading()' && sed -n '/func freeze()/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'setAllMediaPlaybackSuspended(true' && sed -n '/func freeze()/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'removeFromSuperview()' && grep -q 'inactiveSchedulingPolicy = .suspend' X-Silo/Web/BrowserModel.swift"
check "9br the dead proxy goes nowhere and never fails over" \
  "grep -q '127.0.0.1' X-Silo/Web/ProxyConfigurator.swift && grep -q 'allowFailover = false' X-Silo/Web/ProxyConfigurator.swift && grep -q 'static func block(_ store: WKWebsiteDataStore)' X-Silo/Web/ProxyConfigurator.swift"
check "9bs BrowserScreen freezes on minimize and background and thaws on open" \
  "grep -q 'store.sessions.freeze(silo.id)' X-Silo/Views/BrowserScreen.swift && grep -q 'store.sessions.thaw(silo.id)' X-Silo/Views/BrowserScreen.swift && grep -q 'phase == .background' X-Silo/Views/BrowserScreen.swift && grep -q 'phase == .active' X-Silo/Views/BrowserScreen.swift"

# ---- Build #89: a retired variant, and its canvas and audio, is never used again.
check "9by no variant the check record holds or the shelf wears is ever handed out" \
  "sed -n '/private func claimVariant(forAgent index: Int)/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'VisitorLedger.holds(variantID: id, excluding: nil)' && sed -n '/private func claimVariant(forAgent index: Int)/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'silos.contains(where: {' && sed -n '/private func claimVariant(forAgent index: Int)/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'usedVariantIDs.insert(id).inserted'"
check "9bz every X-Silo's variant is marked used and an old seed slot that is not free is replaced" \
  "sed -n '/private func seedVariantsForExistingSilos/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'usedVariantIDs.insert(silos\\[index\\].variantID).inserted' && sed -n '/private func seedVariantsForExistingSilos/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'if !identityIsFree(silos\\[index\\])'"
check "9c0 a kept, synced or link book never keeps a worn or retired slot" \
  "sed -n '/func add(_ silo: Silo)/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'let worn = silos.contains' && sed -n '/func add(_ silo: Silo)/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'VisitorLedger.holds(variantID: id, excluding: silo.id)' && sed -n '/func book(for url: URL)/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'assignVariant(to: &draft)'"
check "9c1 an edited X-Silo replaces a variant another X-Silo wears or the record retired" \
  "sed -n '/func update(_ silo: Silo)/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q '!identityIsFree(silo) {' && sed -n '/func update(_ silo: Silo)/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'assignVariant(to: &silo)'"

# ---- Build #98: the X-Silo button on the Notes screen is an invisible clear overlay that still works.
check "9c2 the X-Silo button on the Notes screen is an invisible overlay that still opens the shelf" \
  "sed -n '/overlay(alignment: .topLeading)/,/accessibilityLabel(\"X-Silo\")/p' X-Silo/Views/NotesView.swift | grep -q 'section = .books' && sed -n '/overlay(alignment: .topLeading)/,/accessibilityLabel(\"X-Silo\")/p' X-Silo/Views/NotesView.swift | grep -q 'Color.clear' && sed -n '/overlay(alignment: .topLeading)/,/accessibilityLabel(\"X-Silo\")/p' X-Silo/Views/NotesView.swift | grep -q '.contentShape(Rectangle())' && sed -n '/overlay(alignment: .topLeading)/,/accessibilityLabel(\"X-Silo\")/p' X-Silo/Views/NotesView.swift | grep -q '.buttonStyle(.plain)' && ! grep -qE '^[[:space:]]*\.opacity\(0\)' X-Silo/Views/NotesView.swift && ! grep -q 'ToolbarItem(placement: .cancellationAction)' X-Silo/Views/NotesView.swift"

# ---- Build #91: a minimized X-Silo is completely dead, sockets included.
check "9c3 freezing a X-Silo blanks its page and thawing loads the saved page again" \
  "sed -n '/func freeze()/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'frozenURL = webView.url' && sed -n '/func freeze()/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'about:blank' && sed -n '/func thaw()/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'webView.load(URLRequest(url: page))'"
check "9c4 a frozen X-Silo whose process dies is not reloaded" \
  "sed -n '/func webViewWebContentProcessDidTerminate/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'guard !isFrozen else { return }'"

# ---- Build #92: the fingerprint agrees with the real phone and with itself.
check "9c5 hiding the app bridge removes the whole webkit object" \
  "sed -n '/static func bridge()/,/^    }/p' X-Silo/Web/Surface.swift | grep -q 'delete window.webkit;' && ! sed -n '/static func bridge()/,/^    }/p' X-Silo/Web/Surface.swift | grep -q \"value: {}\""
check "9c6 media queries the phone's owner set are left to the engine" \
  "! grep -q \"'(prefers-reduced-motion: reduce)'\" X-Silo/Web/Surface.swift && ! grep -q \"'(prefers-contrast: more)'\" X-Silo/Web/Surface.swift && ! grep -q \"'(inverted-colors: inverted)'\" X-Silo/Web/Surface.swift && ! grep -q \"'(forced-colors: active)'\" X-Silo/Web/Surface.swift && ! grep -q \"'(prefers-reduced-transparency: reduce)'\" X-Silo/Web/Surface.swift"
check "9c7 the GPU patch keeps the engine's own answer" \
  "sed -n '/private static func gpuPatch/,/^    }/p' X-Silo/Web/Fingerprint.swift | grep -q 'keep(getParameter.call(this, parameter)' && sed -n '/private static func gpuPatch/,/^    }/p' X-Silo/Web/Fingerprint.swift | grep -q 'native !== \"WebKit WebGL\"'"
check "9c8 the audio gain is realistic and the self-test mirrors it" \
  "sed -n '/private static func audioGain/,/^    }/p' X-Silo/Models/UserAgentPool.swift | grep -qF -- '-100 + (id * 11) % 201' && grep -qF 'const gainOf = (id) => -100 + ((id * 11) % 201)' Tools/audio.test.mjs"

# ---- Build #93: a proxy shared by two X-Silo is warned about, and so is a shared exit.
check "9c9 SiloStore names the X-Silo that share a proxy" \
  "sed -n '/func proxySharers(of proxyID: UUID/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q '\$0.proxyIDs.contains(proxyID)' && sed -n '/func sharedProxyWarnings(for silo: Silo)/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'Two X-Silos on one proxy' && sed -n '/func sharedActiveProxyWarning(for silo: Silo)/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'guard let id = silo.activeProxyID'"
check "9ca the Proxies screen and the editor show the shared-proxy warning" \
  "grep -q 'store.sharedProxyWarnings(for: silo)' X-Silo/Views/X-SiloProxiesView.swift && grep -q 'store.sharedProxyWarnings(for: silo)' X-Silo/Views/X-SiloEditorView.swift && grep -q 'Shared proxy' X-Silo/Views/X-SiloProxiesView.swift"
check "9cb SelfCheck warns about a shared proxy, a shared IP and a shared ASN" \
  "grep -q 'store.sharedActiveProxyWarning(for: silo)' X-Silo/Views/SelfCheckView.swift && grep -q 'Shared exit:' X-Silo/Views/SelfCheckView.swift && grep -q 'Shared network:' X-Silo/Views/SelfCheckView.swift && grep -q 'network.shared' X-Silo/Views/SelfCheckView.swift"
check "9cc the shelf check names a X-Silo whose proxy is shared" \
  "grep -q 'store.sharedProxyWarnings(for: silo)' X-Silo/Views/ShelfCheckView.swift && grep -q 'sharedProxyLine(for: row.id)' X-Silo/Views/ShelfCheckView.swift"

# ---- Build #94: ad blocking stays on when a click leads to another page.
check "9cd swapping the presentation no longer drops the rule lists" \
  "! sed -n '/private func present(_ next: Presentation)/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'removeAllContentRuleLists' && ! sed -n '/private func presentationFits/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'compileRules'"
check "9ce a passed or failed check turns blocking back on" \
  "grep -q 'private func resumeBlocking' X-Silo/Web/BrowserModel.swift && sed -n '/private func resolveChallengeIfCleared/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'resumeBlocking()' && sed -n '/private func failChallenge/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'resumeBlocking()'"
check "9cf a clicked link resumes blocking before the new page loads" \
  "sed -n '/decidePolicyFor navigationAction: WKNavigationAction/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'if blockingPaused, !silo.compatibilityMode' && sed -n '/decidePolicyFor navigationAction: WKNavigationAction/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'self?.webView.load(navigationAction.request)'"
check "9cg the page after a check loads with the ad lists again" \
  "sed -n '/decidePolicyFor navigationResponse/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'response.statusCode < 400' && sed -n '/decidePolicyFor navigationResponse/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'compileRules(blocking: true)'"
check "9ch rule lists are swapped in one step after every list compiles" \
  "sed -n '/private func install(_ sets/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'group.notify(queue: .main)' && sed -n '/private func install(_ sets/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'removeAllContentRuleLists()' && sed -n '/private func install(_ sets/,/^    }/p' X-Silo/Web/BrowserModel.swift | grep -q 'for list in lists { controller.add(list) }'"

# ---- Build #95: the exit region is searched once and never while a X-Silo is on screen.
check "9ci no automatic exit search runs while a X-Silo is on screen" \
  "grep -q 'if !force, !required {' X-Silo/Store/X-SiloStore.swift && grep -q 'guard !isInsideCellu, !directExitSearched else {' X-Silo/Store/X-SiloStore.swift && grep -q 'func enterCellu()' X-Silo/Store/X-SiloStore.swift && grep -q 'store.enterCellu()' X-Silo/Views/BrowserScreen.swift && grep -q 'store.leaveCellu()' X-Silo/Views/BrowserScreen.swift"
check "9cj opening a X-Silo does not ask for the exit region" \
  "! sed -n '/onAppear {/,/restore()/p' X-Silo/Views/BrowserScreen.swift | grep -q 'detectDirectRegion' && ! sed -n '/private func open(_ tab/,/^    }/p' X-Silo/Views/BrowserScreen.swift | grep -q 'detectRegion'"
check "9ck a direct exit search is made once in a launch" \
  "grep -q 'private var directExitSearched = false' X-Silo/Store/X-SiloStore.swift && grep -q 'if !force, !required { directExitSearched = true }' X-Silo/Store/X-SiloStore.swift && grep -q '!directExitSearched' X-Silo/Store/X-SiloStore.swift"
check "9cl a changed direct exit waits until the X-Silo closes" \
  "grep -q 'private func recordDirectRegion' X-Silo/Store/X-SiloStore.swift && grep -q 'pendingDirectRegion' X-Silo/Store/X-SiloStore.swift && grep -q 'func leaveCellu()' X-Silo/Store/X-SiloStore.swift && sed -n '/func leaveCellu/,/^    }/p' X-Silo/Store/X-SiloStore.swift | grep -q 'applyDirectRegion'"
check "9cm a waiting page can still ask once for its exit" \
  "grep -q 'func detectDirectRegion(force: Bool = false, required: Bool = false,' X-Silo/Store/X-SiloStore.swift && grep -q 'store.detectDirectRegion(force: force, required: true)' X-Silo/Views/BrowserScreen.swift && ! sed -n '/private func open(_ tab/,/^    }/p' X-Silo/Views/BrowserScreen.swift | grep -q 'detectDirectRegion'"

# ---- X-Silo 1.0: the app is named X-Silo and carries its own variant batch.
check "9cn every variant detail comes from the X-Silo batch" \
  "grep -qF '3_000 + id' X-Silo/Models/UserAgentPool.swift && grep -qF '4 + (id * 19) % 13' X-Silo/Models/UserAgentPool.swift && grep -qF '1 + (id * 17) % 3' X-Silo/Models/UserAgentPool.swift && grep -qF '(id * 29) % 3' X-Silo/Models/UserAgentPool.swift && grep -qF '6 + (id * 17) % 40' X-Silo/Models/UserAgentPool.swift && grep -qF -- '-100 + (id * 11) % 201' X-Silo/Models/UserAgentPool.swift && grep -qF '6 + (id * 11) % 38' X-Silo/Models/UserAgentPool.swift && grep -qF '12 + (id * 17) % 19' X-Silo/Models/UserAgentPool.swift && grep -qF '(id * 21_241) % 4_000_000' X-Silo/Models/UserAgentPool.swift && grep -qF -- '-200000 + (id * 415) % 400001' X-Silo/Models/UserAgentPool.swift && grep -q 'textShiftBillionths' X-Silo/Web/Fingerprint.swift"
check "9co no value of Cellu's batch is left in the pool" \
  "! grep -qF '2_000 + id' X-Silo/Models/UserAgentPool.swift && ! grep -qF '42 + (id * 47) % 54' X-Silo/Models/UserAgentPool.swift && ! grep -qF '7 + (id * 23) % 18' X-Silo/Models/UserAgentPool.swift && ! grep -qF '(id * 37) % 7' X-Silo/Models/UserAgentPool.swift && ! grep -qF '5 + (id * 13) % 40' X-Silo/Models/UserAgentPool.swift && ! grep -qF -- '-100 + (id * 7) % 201' X-Silo/Models/UserAgentPool.swift && ! grep -qF '5 + (id * 9) % 38' X-Silo/Models/UserAgentPool.swift && ! grep -qF '11 + (id * 13) % 19' X-Silo/Models/UserAgentPool.swift && ! grep -qF '18_913' X-Silo/Models/UserAgentPool.swift && ! grep -qF '41 + (id * 43) % 55' X-Silo/Models/UserAgentPool.swift && ! grep -qF '8 + (id * 19) % 17' X-Silo/Models/UserAgentPool.swift && ! grep -qF '(id * 31) % 7' X-Silo/Models/UserAgentPool.swift && ! grep -qF 'delta + tint' X-Silo/Web/Fingerprint.swift && ! grep -qF '4 + (id * 47) % 13' X-Silo/Models/UserAgentPool.swift && ! grep -qF '1 + (id * 23) % 3' X-Silo/Models/UserAgentPool.swift && ! grep -qF '(id * 37) % 3' X-Silo/Models/UserAgentPool.swift"
check "9cp the canvas and audio self-tests mirror the X-Silo batch" \
  "grep -qF 'const seedOf = (id) => 3_000 + id' Tools/canvas.test.mjs && grep -qF 'const densityOf = (id) => 4 + (id * 19) % 13' Tools/canvas.test.mjs && grep -qF 'const stepOf = (id) => 1 + (id * 17) % 3' Tools/canvas.test.mjs && grep -qF 'const tintOf = (id) => (id * 29) % 3' Tools/canvas.test.mjs && grep -qF 'const seedOf = (id) => 4_000_000 + ((id * 21_241) % 4_000_000)' Tools/audio.test.mjs && grep -qF 'const gainOf = (id) => -100 + ((id * 11) % 201)' Tools/audio.test.mjs && grep -qF 'const driftOf = (id) => 6 + ((id * 17) % 40)' Tools/audio.test.mjs && grep -qF 'const shiftOf = (id) => -200000 + (id * 415) % 400001' Tools/text.test.mjs && grep -q 'Tools/text.test.mjs' .github/workflows/ios.yml"
check "9cq the app is named X-Silo in the project and the workflow" \
  "grep -q 'CFBundleDisplayName: X-Silo' project.yml && grep -q 'PRODUCT_BUNDLE_IDENTIFIER: org.iadvocacy.xsilo' project.yml && grep -q 'PRODUCT_NAME: X-Silo' project.yml && grep -q 'X-Silo-unsigned.ipa' .github/workflows/ios.yml && ! grep -q 'org.iadvocacy.silo' project.yml"

check "9cr X-Silo has its own app icon" \
  "test -f X-Silo/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png && grep -q 'AppIcon-1024.png' X-Silo/Assets.xcassets/AppIcon.appiconset/Contents.json && grep -q 'ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon' project.yml"

# ---- Build #100: text metrics are per unit, and canvas noise is small like a phone's.
check "9cs every page script carries this unit's text patch" \
  "sed -n '/static func textPatch/,/^    }/p' X-Silo/Web/Fingerprint.swift | grep -q 'TextMetrics' && test \$(grep -c 'textPatch(phone))' X-Silo/Web/Fingerprint.swift) -eq 7 && sed -n '/static func plainScript/,/^    }/p' X-Silo/Web/Fingerprint.swift | grep -q 'textPatch(phone)' && sed -n '/var workerParts/,/let workerScript/p' X-Silo/Web/Fingerprint.swift | grep -q 'textPatch(phone)'"
check "9ct the canvas channels choose their own move" \
  "grep -q 'green = next() < 0.5' X-Silo/Web/Fingerprint.swift && grep -q 'blue = next() < 0.5' X-Silo/Web/Fingerprint.swift && ! grep -qF 'delta + tint' X-Silo/Web/Fingerprint.swift && grep -qF '4 + (id * 19) % 13' X-Silo/Models/UserAgentPool.swift && grep -qF '1 + (id * 17) % 3' X-Silo/Models/UserAgentPool.swift"
check "9cu the text self-test ships and runs in CI" \
  "test -f Tools/text.test.mjs && grep -q 'Tools/text.test.mjs' .github/workflows/ios.yml && grep -qF 'const shiftOf = (id) => -200000 + (id * 415) % 400001' Tools/text.test.mjs && grep -q 'worn.textShiftBillionths == profile.textShiftBillionths' X-Silo/Store/X-SiloStore.swift"

echo
if [ "$fail" -eq 0 ]; then echo "ALL CHECKS PASS"; else echo "SOME CHECKS FAILED"; fi
exit "$fail"
