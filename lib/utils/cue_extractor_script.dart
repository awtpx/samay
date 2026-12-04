const String cuePortalUrl = 'https://cue.christuniversity.in';
const String cueAttendanceUrl =
    'https://cue.christuniversity.in/main/attendence';

/// Client-side DOM extractor injected into the CUE WebView.
/// Bridges messages via `window.SamayCueBridge.postMessage(JSON.stringify(obj))`.
String buildCueExtractorScript() {
  return r'''
(function () {
  var TARGET_ATTENDANCE_URL = 'https://cue.christuniversity.in/main/attendence';

  if (window.__samayCueObserverInstalled) {
    if (typeof window.__samayScanCueAttendance === 'function') {
      window.__samayScanCueAttendance(true);
    }
    return true;
  }
  window.__samayCueObserverInstalled = true;

  var lastPostedSignature = '';
  var lastSeenUrl = String(window.location.href || '');
  var scanTimer = null;
  window.__samayScannerStopped = false;

  function postBridge(obj) {
    try {
      var payload = JSON.stringify(obj);
      if (window.SamayCueBridge && typeof window.SamayCueBridge.postMessage === 'function') {
        window.SamayCueBridge.postMessage(payload);
      } else if (window.ReactNativeWebView && typeof window.ReactNativeWebView.postMessage === 'function') {
        window.ReactNativeWebView.postMessage(payload);
      }
    } catch (e) {}
  }

  function emitPortalStatus(status, href, forceEmit) {
    if (window.__samayScannerStopped) return;
    var urlStr = String(href || window.location.href || '');
    var statusSig = 'status:' + status + ':' + urlStr;
    if (forceEmit || statusSig !== lastPostedSignature) {
      lastPostedSignature = statusSig;
      postBridge({
        type: 'PORTAL_STATUS',
        status: status,
        url: urlStr,
        title: String(document.title || ''),
      });
    }
  }

  function cleanText(el) {
    if (!el) return '';
    return String(el.innerText || el.textContent || '')
      .replace(/\s+/g, ' ')
      .trim();
  }

  function getLines(el) {
    if (!el) return [];
    var inner = String(el.innerText || '').trim();
    if (inner && inner.indexOf('\n') !== -1) {
      return inner
        .split(/\r?\n/)
        .map(function (s) { return s.replace(/\s+/g, ' ').trim(); })
        .filter(Boolean);
    }

    var lines = [];
    var current = '';
    var blockTags = {
      DIV: 1, P: 1, LI: 1, TR: 1, TD: 1, TH: 1, BR: 1,
      H1: 1, H2: 1, H3: 1, H4: 1, H5: 1, H6: 1,
      SECTION: 1, ARTICLE: 1, HEADER: 1, FOOTER: 1
    };

    function flush() {
      var trimmed = current.replace(/\s+/g, ' ').trim();
      if (trimmed) lines.push(trimmed);
      current = '';
    }

    function walk(node) {
      if (!node) return;
      if (node.nodeType === 3) {
        current += ' ' + String(node.nodeValue || '');
        return;
      }
      if (node.nodeType !== 1) return;
      var tag = String(node.tagName || '').toUpperCase();
      if (tag === 'SCRIPT' || tag === 'STYLE' || tag === 'SVG') return;
      var isBlock = Boolean(blockTags[tag]);
      if (isBlock) flush();
      var children = node.childNodes || [];
      for (var i = 0; i < children.length; i++) {
        walk(children[i]);
      }
      if (isBlock) flush();
    }

    walk(el);
    flush();

    if (lines.length === 0) {
      var fallback = String(el.innerText || el.textContent || '');
      return fallback
        .split(/\r?\n/)
        .map(function (s) { return s.replace(/\s+/g, ' ').trim(); })
        .filter(Boolean);
    }
    return lines;
  }

  function parseNum(str) {
    if (!str) return null;
    var match = String(str).match(/-?\d+(?:\.\d+)?/);
    if (!match) return null;
    var val = Number(match[0]);
    return Number.isFinite(val) ? val : null;
  }

  function parseRatio(str) {
    if (!str) return null;
    var m = String(str).match(/(\d+)\s*\/\s*(\d+)/);
    if (!m) return null;
    return {
      attended: Number(m[1]),
      conducted: Number(m[2]),
    };
  }

  function hasVerificationTokenPopulated() {
    try {
      var inputs = document.querySelectorAll(
        'input[name="cf-turnstile-response"], textarea[name="cf-turnstile-response"], input[name="cf_challenge_response"], textarea[name="g-recaptcha-response"], textarea[name="h-captcha-response"]'
      );
      for (var i = 0; i < inputs.length; i++) {
        if (String(inputs[i].value || '').trim().length > 0) {
          return true;
        }
      }
    } catch (e) {}
    return false;
  }

  function hasChallengeWidgetOrScript() {
    try {
      return Boolean(
        document.querySelector(
          'iframe[src*="challenges.cloudflare.com"], iframe[src*="recaptcha"], iframe[src*="hcaptcha"], script[src*="challenges.cloudflare.com"], script[src*="recaptcha"], script[src*="hcaptcha"], .cf-turnstile, #cf-turnstile, .cf-browser-verification, .g-recaptcha, .h-captcha, #challenge-form, [data-sitekey], input[name="cf-turnstile-response"], textarea[name="cf-turnstile-response"], input[name="cf_challenge_response"]'
        )
      );
    } catch (e) {
      return false;
    }
  }

  function getVerificationState() {
    var title = (document.title || '').toLowerCase();
    var bodyText = cleanText(document.body).slice(0, 1800).toLowerCase();
    var isInterstitial =
      Boolean(document.querySelector('#challenge-form, .cf-browser-verification')) ||
      title.indexOf('just a moment') !== -1 ||
      title.indexOf('attention required') !== -1 ||
      bodyText.indexOf('verify you are human') !== -1 ||
      bodyText.indexOf('checking your browser') !== -1;

    if (isInterstitial) {
      return { required: true, verified: false, reason: 'interstitial' };
    }

    var hasWidget = hasChallengeWidgetOrScript();
    var tokenReady = hasVerificationTokenPopulated();
    if (hasWidget) {
      return {
        required: true,
        verified: tokenReady,
        reason: tokenReady ? 'token_ready' : 'turnstile_pending',
      };
    }

    return { required: false, verified: true, reason: 'none' };
  }

  function hasChallengeOrAntiBot() {
    var v = getVerificationState();
    return v.required && !v.verified;
  }

  function isChristUniversityHost(hostLower) {
    var proto = String(window.location.protocol || '').toLowerCase();
    return (
      proto === 'https:' &&
      (hostLower === 'cue.christuniversity.in' ||
        hostLower.endsWith('.christuniversity.in'))
    );
  }

  function isCloudflareOrAuthPage() {
    var hostLower = String(window.location.hostname || '').toLowerCase();
    var urlLower = String(window.location.href || '').toLowerCase();
    var bodyText = cleanText(document.body).slice(0, 1800).toLowerCase();

    if (hasChallengeOrAntiBot()) {
      return 'cloudflare_check';
    }

    if (
      hostLower.indexOf('accounts.google.') !== -1 ||
      hostLower.indexOf('login.microsoftonline.') !== -1 ||
      !isChristUniversityHost(hostLower)
    ) {
      return 'auth_required';
    }

    var hasPasswordField = Boolean(document.querySelector('input[type="password"]'));
    var hasLoginInput = Boolean(
      document.querySelector('input[name*="email" i], input[name*="user" i], input[name*="reg" i], input[placeholder*="Register" i], input[placeholder*="Email" i]')
    );
    var hasLoginCopy =
      bodyText.indexOf('sign in with google') !== -1 ||
      bodyText.indexOf('continue with google') !== -1 ||
      bodyText.indexOf('student login') !== -1 ||
      bodyText.indexOf('forgot password') !== -1 ||
      bodyText.indexOf('enter your password') !== -1;

    if (
      hasPasswordField ||
      hasLoginInput ||
      hasLoginCopy ||
      urlLower.indexOf('login') !== -1 ||
      urlLower.indexOf('signin') !== -1 ||
      urlLower.indexOf('/auth') !== -1
    ) {
      return 'auth_required';
    }

    return null;
  }

  function isSpaBooting() {
    var bodyText = cleanText(document.body);
    var hasControls = Boolean(
      document.querySelector('input, button, table, a, iframe')
    );
    return bodyText.length < 30 && !hasControls;
  }

  function isAuthenticatedPortalVisible() {
    var pathLower = String(window.location.pathname || '').toLowerCase();
    if (pathLower.indexOf('/main') === 0) {
      return true;
    }
    var bodyText = cleanText(document.body).slice(0, 2500).toLowerCase();
    return (
      bodyText.indexOf('course overview') !== -1 ||
      bodyText.indexOf('overall attendance') !== -1 ||
      bodyText.indexOf('on roll') !== -1 ||
      bodyText.indexOf('daily log') !== -1 ||
      bodyText.indexOf('attendance') !== -1 ||
      bodyText.indexOf('semester') !== -1 ||
      bodyText.indexOf('logout') !== -1 ||
      bodyText.indexOf('sign out') !== -1
    );
  }

  function isOnAttendanceRoute() {
    var pathLower = String(window.location.pathname || '').toLowerCase();
    return (
      pathLower.indexOf('/main/attendence') !== -1 ||
      pathLower.indexOf('/main/attendance') !== -1
    );
  }

  function extractSummaryMeta(doc) {
    var meta = {
      semesterLabel: undefined,
      overallAttended: undefined,
      overallConducted: undefined,
      overallPercentage: undefined,
    };

    try {
      var fullText = String((doc.body && (doc.body.innerText || doc.body.textContent)) || '');
      var semMatch = fullText.match(/SEMESTER\s*[-–]?\s*[IVX0-9]+(?:\s*\[[^\]]+\])?/i);
      if (semMatch) {
        meta.semesterLabel = semMatch[0].replace(/\s+/g, ' ').trim();
      }

      var overallMatch = fullText.match(/Overall Attendance[\s\S]{0,160}?(\d+(?:\.\d+)?)\s*%[\s\S]{0,90}?(\d+)\s*\/\s*(\d+)/i);
      if (overallMatch) {
        meta.overallPercentage = Number(overallMatch[1]);
        meta.overallAttended = Number(overallMatch[2]);
        meta.overallConducted = Number(overallMatch[3]);
      }
    } catch (e) {}

    return meta;
  }

  function parseCourseLines(lines) {
    if (!lines || lines.length === 0) {
      return { name: '', code: '', courseType: '' };
    }

    var typeKeywords = ['multiple types', 'practical', 'theory', 'lab'];
    var courseType = '';
    var remaining = [];

    for (var i = 0; i < lines.length; i++) {
      var line = lines[i];
      var lower = line.toLowerCase();
      if (typeKeywords.indexOf(lower) !== -1) {
        courseType = line;
      } else {
        remaining.push(line);
      }
    }

    var name = remaining[0] || '';
    var code = '';
    if (remaining.length >= 2) {
      var second = remaining[1];
      if (/^[A-Z0-9\-]{3,14}$/i.test(second) && !/\s/.test(second)) {
        code = second;
      }
    }

    return {
      name: name,
      code: code,
      courseType: courseType,
    };
  }

  function detectChildComponentLabel(text) {
    var cleaned = String(text || '')
      .replace(/^[↳└├│─\->\s]+/, '')
      .replace(/\s+/g, ' ')
      .trim();
    var lower = cleaned.toLowerCase();

    var hasArrowPrefix = /^[↳└├]/.test(String(text || '').trim());
    var isExactComponent =
      lower === 'theory' ||
      lower === 'practical' ||
      lower === 'lab' ||
      lower === 'laboratory';

    if (!hasArrowPrefix && !isExactComponent) {
      return null;
    }

    if (lower.indexOf('practical') !== -1 || lower.indexOf('lab') !== -1) {
      return 'Practical';
    }
    if (lower.indexOf('theory') !== -1) {
      return 'Theory';
    }
    return cleaned || null;
  }

  function getHeaderColumnMap(headerCells) {
    var map = {
      code: -1,
      name: -1,
      ratio: -1,
      conducted: -1,
      attended: -1,
      absent: -1,
      dutyLeave: -1,
      percentage: -1,
    };

    for (var i = 0; i < headerCells.length; i++) {
      var h = cleanText(headerCells[i]).toLowerCase();
      if (!h) continue;

      if (map.code === -1 && (h.indexOf('code') !== -1 || h === 'course id' || h === 'subject id')) {
        map.code = i;
      } else if (
        map.name === -1 &&
        (h === 'course' || h.indexOf('subject') !== -1 || h.indexOf('course') !== -1 || h.indexOf('paper') !== -1)
      ) {
        map.name = i;
      } else if (
        map.ratio === -1 &&
        h.indexOf('attended') !== -1 &&
        (h.indexOf('scheduled') !== -1 || h.indexOf('conducted') !== -1 || h.indexOf('total') !== -1)
      ) {
        map.ratio = i;
      } else if (map.absent === -1 && h.indexOf('absent') !== -1) {
        map.absent = i;
      } else if (
        map.dutyLeave === -1 &&
        (h.indexOf('duty') !== -1 || h.indexOf('co-curricular') !== -1 || h === 'od' || h.indexOf('medical') !== -1)
      ) {
        map.dutyLeave = i;
      } else if (
        map.conducted === -1 &&
        (h.indexOf('conduct') !== -1 || h.indexOf('scheduled') !== -1 || h.indexOf('held') !== -1 || h.indexOf('total') !== -1)
      ) {
        map.conducted = i;
      } else if (
        map.attended === -1 &&
        (h.indexOf('attend') !== -1 || h.indexOf('present') !== -1)
      ) {
        map.attended = i;
      } else if (
        map.percentage === -1 &&
        (h.indexOf('%') !== -1 || h.indexOf('percent') !== -1)
      ) {
        map.percentage = i;
      }
    }

    return map;
  }

  function extractFromTables(doc, useAriaRows) {
    var containers = useAriaRows
      ? Array.prototype.slice.call(doc.querySelectorAll('[role="table"]'))
      : Array.prototype.slice.call(doc.querySelectorAll('table'));
    var bestSubjects = [];
    var overallFromSummary = null;

    for (var t = 0; t < containers.length; t++) {
      var table = containers[t];
      var rows = useAriaRows
        ? Array.prototype.slice.call(table.querySelectorAll('[role="row"]'))
        : Array.prototype.slice.call(table.querySelectorAll('tr'));
      if (rows.length < 2) continue;

      var headerRowIndex = -1;
      var colMap = null;

      for (var r = 0; r < Math.min(rows.length, 4); r++) {
        var ths = useAriaRows
          ? Array.prototype.slice.call(rows[r].querySelectorAll('[role="columnheader"], [role="cell"]'))
          : Array.prototype.slice.call(rows[r].querySelectorAll('th, td'));
        var candidate = getHeaderColumnMap(ths);
        if (
          (candidate.name !== -1 || candidate.code !== -1) &&
          (candidate.ratio !== -1 || candidate.conducted !== -1 || candidate.attended !== -1 || candidate.percentage !== -1)
        ) {
          headerRowIndex = r;
          colMap = candidate;
          break;
        }
      }

      if (headerRowIndex === -1 || !colMap) continue;

      var extracted = [];
      var lastParentSubject = null;

      for (var i = headerRowIndex + 1; i < rows.length; i++) {
        var cells = useAriaRows
          ? Array.prototype.slice.call(rows[i].querySelectorAll('[role="cell"], [role="columnheader"]'))
          : Array.prototype.slice.call(rows[i].querySelectorAll('td, th'));
        if (cells.length < 3) continue;

        var courseCell = colMap.name !== -1 ? cells[colMap.name] : cells[0];
        var rawCourseText = cleanText(courseCell);
        if (!rawCourseText) continue;

        var attended = null;
        var conducted = null;
        var ratioObj = null;

        if (colMap.ratio !== -1 && cells[colMap.ratio]) {
          ratioObj = parseRatio(cleanText(cells[colMap.ratio]));
        }
        if (!ratioObj) {
          for (var c = 0; c < cells.length; c++) {
            var maybeRatio = parseRatio(cleanText(cells[c]));
            if (maybeRatio) {
              ratioObj = maybeRatio;
              break;
            }
          }
        }

        if (ratioObj) {
          attended = ratioObj.attended;
          conducted = ratioObj.conducted;
        } else {
          attended = colMap.attended !== -1 && cells[colMap.attended] ? parseNum(cleanText(cells[colMap.attended])) : null;
          conducted = colMap.conducted !== -1 && cells[colMap.conducted] ? parseNum(cleanText(cells[colMap.conducted])) : null;
        }

        var absent = colMap.absent !== -1 && cells[colMap.absent] ? parseNum(cleanText(cells[colMap.absent])) : null;
        var dutyLeave = colMap.dutyLeave !== -1 && cells[colMap.dutyLeave] ? parseNum(cleanText(cells[colMap.dutyLeave])) : 0;
        var percentage = colMap.percentage !== -1 && cells[colMap.percentage] ? parseNum(cleanText(cells[colMap.percentage])) : null;

        if (conducted === null && attended === null && percentage === null) {
          continue;
        }

        var childLabel = detectChildComponentLabel(rawCourseText);
        if (childLabel && lastParentSubject) {
          if (!lastParentSubject.components) {
            lastParentSubject.components = [];
          }
          lastParentSubject.components.push({
            label: childLabel,
            attended: attended !== null ? attended : 0,
            conducted: conducted !== null ? conducted : 0,
            absent: absent !== null ? absent : Math.max(0, (conducted || 0) - (attended || 0)),
            percentage: percentage !== null ? percentage : undefined,
          });
          continue;
        }

        var rowTextLower = rawCourseText.toLowerCase();
        var isTotalRow =
          rowTextLower === 'total' ||
          rowTextLower.indexOf('overall') === 0 ||
          rowTextLower.indexOf('grand total') === 0;

        if (isTotalRow) {
          if (attended !== null && conducted !== null) {
            overallFromSummary = {
              overallAttended: attended + (dutyLeave || 0),
              overallConducted: conducted,
              overallPercentage: percentage !== null ? percentage : undefined,
            };
          }
          continue;
        }

        var parsedCourse = parseCourseLines(getLines(courseCell));
        var explicitCode = colMap.code !== -1 && cells[colMap.code] ? cleanText(cells[colMap.code]) : '';
        var code = explicitCode || parsedCourse.code || '';
        var name = parsedCourse.name || rawCourseText;

        if (!name || name.toLowerCase() === 'sl no' || name.toLowerCase() === 's.no') {
          continue;
        }

        var subjectEntry = {
          code: code || undefined,
          name: name,
          courseType: parsedCourse.courseType || undefined,
          attended: attended !== null ? attended : 0,
          conducted: conducted !== null ? conducted : 0,
          absent: absent !== null ? absent : Math.max(0, (conducted || 0) - (attended || 0)),
          dutyLeave: dutyLeave || 0,
          percentage: percentage !== null ? percentage : undefined,
          components: undefined,
        };

        extracted.push(subjectEntry);
        lastParentSubject = subjectEntry;
      }

      if (extracted.length > bestSubjects.length) {
        bestSubjects = extracted;
      }
    }

    return { subjects: bestSubjects, overallFromSummary: overallFromSummary };
  }

  function parseCardNode(card) {
    var lines = getLines(card).filter(function (l) {
      var low = l.toLowerCase();
      return (
        low !== 'view details' &&
        low !== 'details' &&
        low !== 'attended / scheduled' &&
        low !== 'attended/scheduled' &&
        low !== 'absent (hrs)' &&
        low !== 'absent' &&
        low !== 'present' &&
        low !== 'percentage' &&
        low !== 'course'
      );
    });

    var ratioMatches = [];
    var pctMatches = [];
    var labelLines = [];
    var compList = [];
    var pendingCompLabel = null;

    for (var li = 0; li < lines.length; li++) {
      var ln = lines[li];
      var childComp = detectChildComponentLabel(ln);
      if (childComp) {
        pendingCompLabel = childComp;
        continue;
      }
      var rm = parseRatio(ln);
      if (rm) {
        if (pendingCompLabel) {
          compList.push({
            label: pendingCompLabel,
            attended: rm.attended,
            conducted: rm.conducted,
            absent: Math.max(0, rm.conducted - rm.attended),
          });
          pendingCompLabel = null;
        } else {
          ratioMatches.push(rm);
        }
        continue;
      }
      var pm = ln.match(/^(\d+(?:\.\d+)?)\s*%$/);
      if (pm) {
        pctMatches.push(Number(pm[1]));
        continue;
      }
      if (/^\d+(?:\s*hrs?)?$/i.test(ln)) {
        continue;
      }
      labelLines.push(ln);
    }

    var parsedCourse = parseCourseLines(labelLines);
    if (!parsedCourse.name || ratioMatches.length === 0) return null;
    if (parsedCourse.name.toLowerCase().indexOf('overall attendance') !== -1) return null;

    var primaryRatio = ratioMatches[0];
    return {
      code: parsedCourse.code || undefined,
      name: parsedCourse.name,
      courseType: parsedCourse.courseType || undefined,
      attended: primaryRatio.attended,
      conducted: primaryRatio.conducted,
      absent: Math.max(0, primaryRatio.conducted - primaryRatio.attended),
      dutyLeave: 0,
      percentage: pctMatches.length > 0 ? pctMatches[0] : undefined,
      components: compList.length > 0 ? compList : undefined,
    };
  }

  function parseCueMobileCardElement(card) {
    var aria = String((card.getAttribute && card.getAttribute('aria-label')) || (card.attributes && card.attributes['aria-label']) || '');
    var ariaMatch = aria.match(/^(.+?)\s*\(([^)]+)\):\s*(?:(\d+(?:\.\d+)?)\s*%\s*attendance,\s*)?(\d+)\s+of\s+(\d+)\s+classes\s+attended/i);

    var lines = getLines(card);
    var name = ariaMatch ? ariaMatch[1].trim() : '';
    var code = ariaMatch ? ariaMatch[2].trim() : '';
    var courseType = '';
    var overallPct = ariaMatch && ariaMatch[3] ? Number(ariaMatch[3]) : null;
    var attended = ariaMatch ? Number(ariaMatch[4]) : null;
    var conducted = ariaMatch ? Number(ariaMatch[5]) : null;

    var headingEl = card.querySelector ? card.querySelector('[role="heading"]') : null;
    if (!name && headingEl) {
      name = cleanText(headingEl);
    }

    for (var i = 0; i < lines.length; i++) {
      var ln = lines[i];

      if (ln.indexOf('•') !== -1) {
        var bulletParts = ln.split('•').map(function (p) { return p.trim(); }).filter(Boolean);
        if (!code && bulletParts[0] && /^[A-Z0-9\-]{3,16}$/i.test(bulletParts[0])) {
          code = bulletParts[0];
        }
        if (!courseType && bulletParts[1]) {
          courseType = bulletParts[1];
        }
        continue;
      }

      var ofMatch = ln.match(/(\d+)\s+of\s+(\d+)\s+(?:total\s+)?hours?\s+attended/i);
      if (ofMatch) {
        if (attended === null) attended = Number(ofMatch[1]);
        if (conducted === null) conducted = Number(ofMatch[2]);
        continue;
      }

      if (overallPct === null) {
        var pctOnly = ln.match(/^(\d+(?:\.\d+)?)\s*%$/);
        if (pctOnly) {
          overallPct = Number(pctOnly[1]);
        }
      }
    }

    if (!name) {
      var fallbackParsed = parseCourseLines(lines);
      name = fallbackParsed.name;
      if (!code) code = fallbackParsed.code;
      if (!courseType) courseType = fallbackParsed.courseType;
    }

    if (!name || attended === null || conducted === null) {
      return null;
    }

    var components = [];
    var compLabels = ['Theory', 'Practical', 'Extra Curricular', 'Tutorial', 'Lab'];
    for (var c = 0; c < compLabels.length; c++) {
      var lbl = compLabels[c];
      for (var li = 0; li < lines.length; li++) {
        if (lines[li].toLowerCase() !== lbl.toLowerCase()) continue;
        var compAtt = null;
        var compCond = null;
        var compPct = null;
        for (var look = li + 1; look <= Math.min(lines.length - 1, li + 4); look++) {
          var subLn = lines[look];
          if (compLabels.some(function (other) { return other.toLowerCase() === subLn.toLowerCase(); })) {
            break;
          }
          var rm = parseRatio(subLn);
          if (rm && compAtt === null) {
            compAtt = rm.attended;
            compCond = rm.conducted;
          }
          var pm = subLn.match(/^(\d+(?:\.\d+)?)\s*%$/);
          if (pm && compPct === null) {
            compPct = Number(pm[1]);
          }
        }
        if (compAtt !== null && compCond !== null) {
          components.push({
            label: lbl === 'Lab' ? 'Practical' : lbl,
            attended: compAtt,
            conducted: compCond,
            absent: Math.max(0, compCond - compAtt),
            percentage: compPct !== null ? compPct : undefined,
          });
        }
      }
    }

    return {
      code: code || undefined,
      name: name,
      courseType: courseType || undefined,
      attended: attended,
      conducted: conducted,
      absent: Math.max(0, conducted - attended),
      dutyLeave: 0,
      percentage: overallPct !== null ? overallPct : undefined,
      components: components.length > 0 ? components : undefined,
    };
  }

  function extractFromCards(doc) {
    var subjects = [];
    var seenNames = {};

    var roleButtons = Array.prototype.slice.call(doc.querySelectorAll('[role="button"], button'));
    for (var rb = 0; rb < roleButtons.length; rb++) {
      var cardEl = roleButtons[rb];
      var cardTxt = cleanText(cardEl);
      var cardAria = String((cardEl.getAttribute && cardEl.getAttribute('aria-label')) || (cardEl.attributes && cardEl.attributes['aria-label']) || '');
      if (
        cardAria.toLowerCase().indexOf('classes attended') !== -1 ||
        /\d+\s+of\s+\d+\s+(?:total\s+)?hours?\s+attended/i.test(cardTxt)
      ) {
        var cueParsed = parseCueMobileCardElement(cardEl);
        if (cueParsed) {
          var cueKey = ((cueParsed.code || '') + '::' + cueParsed.name).toLowerCase();
          if (!seenNames[cueKey]) {
            seenNames[cueKey] = true;
            subjects.push(cueParsed);
          }
        }
      }
    }
    if (subjects.length > 0) return subjects;

    var allDivs = Array.prototype.slice.call(doc.querySelectorAll('div, section, article'));
    for (var dv = 0; dv < allDivs.length; dv++) {
      var dEl = allDivs[dv];
      var dTxt = cleanText(dEl);
      if (dTxt.length < 25 || dTxt.length > 900) continue;
      if (dTxt.toLowerCase().indexOf('overall attendance') !== -1) continue;
      if (/\d+\s+of\s+\d+\s+(?:total\s+)?hours?\s+attended/i.test(dTxt)) {
        var ofCount = (dTxt.match(/\d+\s+of\s+\d+\s+(?:total\s+)?hours?\s+attended/gi) || []).length;
        if (ofCount === 1) {
          var divParsed = parseCueMobileCardElement(dEl);
          if (divParsed) {
            var dKey = ((divParsed.code || '') + '::' + divParsed.name).toLowerCase();
            if (!seenNames[dKey]) {
              seenNames[dKey] = true;
              subjects.push(divParsed);
            }
          }
        }
      }
    }
    if (subjects.length > 0) return subjects;

    var buttons = Array.prototype.slice.call(doc.querySelectorAll('button, a'));
    var detailTriggers = [];

    for (var b = 0; b < buttons.length; b++) {
      var btnTxt = cleanText(buttons[b]).toLowerCase();
      if (btnTxt.indexOf('view details') !== -1 || btnTxt === 'details') {
        detailTriggers.push(buttons[b]);
      }
    }

    for (var i = 0; i < detailTriggers.length; i++) {
      var node = detailTriggers[i];
      var card = null;
      for (var depth = 0; depth < 7 && node && node.parentElement; depth++) {
        node = node.parentElement;
        var txt = cleanText(node);
        if (txt.length > 20 && txt.length < 1100 && /\d+\s*\/\s*\d+/.test(txt) && /\d+(?:\.\d+)?\s*%/.test(txt)) {
          var innerTriggers = node.querySelectorAll('button, a');
          var viewCount = 0;
          for (var k = 0; k < innerTriggers.length; k++) {
            var t = cleanText(innerTriggers[k]).toLowerCase();
            if (t.indexOf('view details') !== -1 || t === 'details') viewCount++;
          }
          if (viewCount === 1) {
            card = node;
          } else {
            break;
          }
        }
      }

      if (!card) continue;
      var parsed = parseCardNode(card);
      if (!parsed) continue;
      var key = ((parsed.code || '') + '::' + parsed.name).toLowerCase();
      if (seenNames[key]) continue;
      seenNames[key] = true;
      subjects.push(parsed);
    }

    if (subjects.length > 0) return subjects;

    var allCandidates = Array.prototype.slice.call(doc.querySelectorAll('div, section, article, li'));
    var leafRatioNodes = [];
    for (var ci = 0; ci < allCandidates.length; ci++) {
      var el = allCandidates[ci];
      if ((el.children || []).length > 0) continue;
      var tOnly = cleanText(el);
      if (/^\d+\s*\/\s*\d+(?:\s*hrs?)?$/i.test(tOnly)) {
        leafRatioNodes.push(el);
      }
    }

    for (var ri = 0; ri < leafRatioNodes.length; ri++) {
      var cur = leafRatioNodes[ri];
      var bestCard = null;
      for (var d = 0; d < 5 && cur && cur.parentElement; d++) {
        cur = cur.parentElement;
        var cTxt = cleanText(cur);
        if (
          cTxt.length >= 20 &&
          cTxt.length <= 700 &&
          cTxt.toLowerCase().indexOf('overall attendance') === -1 &&
          /\d+(?:\.\d+)?\s*%/.test(cTxt)
        ) {
          var ratioMatchesInCard = cTxt.match(/\d+\s*\/\s*\d+/g) || [];
          if (ratioMatchesInCard.length <= 4) {
            bestCard = cur;
          } else {
            break;
          }
        }
      }
      if (!bestCard) continue;
      var cardParsed = parseCardNode(bestCard);
      if (!cardParsed) continue;
      var cKey = ((cardParsed.code || '') + '::' + cardParsed.name).toLowerCase();
      if (seenNames[cKey]) continue;
      seenNames[cKey] = true;
      subjects.push(cardParsed);
    }

    return subjects;
  }

  function extractFromDocument(doc) {
    var pageMeta = extractSummaryMeta(doc);
    var tableResult = extractFromTables(doc, false);
    var bestSubjects = tableResult.subjects;
    var overallFromSummary = tableResult.overallFromSummary;

    if (bestSubjects.length === 0) {
      var ariaResult = extractFromTables(doc, true);
      bestSubjects = ariaResult.subjects;
      overallFromSummary = overallFromSummary || ariaResult.overallFromSummary;
    }

    if (bestSubjects.length === 0) {
      bestSubjects = extractFromCards(doc);
    }

    if (bestSubjects.length === 0) {
      var frames = Array.prototype.slice.call(doc.querySelectorAll('iframe'));
      for (var f = 0; f < frames.length; f++) {
        try {
          var frameDoc = frames[f].contentDocument || (frames[f].contentWindow && frames[f].contentWindow.document);
          if (frameDoc) {
            var nested = extractFromDocument(frameDoc);
            if (nested && nested.subjects && nested.subjects.length > 0) {
              return nested;
            }
          }
        } catch (err) {}
      }
      return null;
    }

    return {
      portalUrl: String(window.location.href || TARGET_ATTENDANCE_URL),
      semesterLabel: pageMeta.semesterLabel,
      subjects: bestSubjects,
      overallAttended:
        pageMeta.overallAttended !== undefined
          ? pageMeta.overallAttended
          : overallFromSummary
          ? overallFromSummary.overallAttended
          : undefined,
      overallConducted:
        pageMeta.overallConducted !== undefined
          ? pageMeta.overallConducted
          : overallFromSummary
          ? overallFromSummary.overallConducted
          : undefined,
      overallPercentage:
        pageMeta.overallPercentage !== undefined
          ? pageMeta.overallPercentage
          : overallFromSummary
          ? overallFromSummary.overallPercentage
          : undefined,
    };
  }

  window.__samayInspectDom = function () {
    var tables = Array.prototype.slice.call(document.querySelectorAll('table'));
    var tableHeaders = [];
    var sampleRows = [];
    for (var i = 0; i < Math.min(tables.length, 5); i++) {
      var rows = Array.prototype.slice.call(tables[i].querySelectorAll('tr'));
      if (rows[0]) {
        tableHeaders.push(Array.prototype.slice.call(rows[0].querySelectorAll('th, td')).map(cleanText));
      }
      if (rows[1]) {
        sampleRows.push(Array.prototype.slice.call(rows[1].querySelectorAll('th, td')).map(cleanText));
      }
    }
    var bodyPreview = cleanText(document.body).slice(0, 280);
    postBridge({
      type: 'DOM_INSPECT',
      url: String(window.location.href || ''),
      title: String(document.title || ''),
      viewport: String(window.innerWidth || 0) + 'x' + String(window.innerHeight || 0),
      tableCount: tables.length,
      tableHeaders: tableHeaders,
      sampleRows: sampleRows,
      bodyPreview: bodyPreview,
    });
  };

  function findSubmitButton(scope) {
    var direct = scope.querySelector('button[type="submit"], input[type="submit"]');
    if (direct) return direct;
    var allBtns = scope.querySelectorAll('button, input[type="button"]');
    for (var i = 0; i < allBtns.length; i++) {
      var label = String(allBtns[i].innerText || allBtns[i].textContent || allBtns[i].value || '')
        .replace(/\s+/g, ' ')
        .trim()
        .toLowerCase();
      if (/^(sign\s*in|log\s*in|login|submit|continue|verify)$/.test(label) ||
          label.indexOf('sign in') !== -1 ||
          label.indexOf('login') !== -1) {
        return allBtns[i];
      }
    }
    return scope.querySelector('button:not([type="button"])') || scope.querySelector('button');
  }

  function findLoginElements() {
    var pwd = document.querySelector('input[type="password"]');
    if (!pwd) return null;
    var scope = (pwd.form || pwd.closest('form') || document);
    var candidates = scope.querySelectorAll(
      'input[type="text"], input[type="email"], input[type="tel"], input:not([type])'
    );
    var userInput = null;
    for (var i = 0; i < candidates.length; i++) {
      var el = candidates[i];
      if (!el.disabled && el.type !== 'hidden') {
        userInput = el;
        break;
      }
    }
    if (!userInput) return null;
    var submitBtn = findSubmitButton(scope);
    return { userInput: userInput, pwdInput: pwd, submitBtn: submitBtn };
  }

  function setNativeInputValue(el, val) {
    try {
      var proto = window.HTMLInputElement && window.HTMLInputElement.prototype;
      var desc = proto ? Object.getOwnPropertyDescriptor(proto, 'value') : null;
      if (desc && typeof desc.set === 'function') {
        desc.set.call(el, val);
      } else {
        el.value = val;
      }
      el.dispatchEvent(new Event('input', { bubbles: true }));
      el.dispatchEvent(new Event('change', { bubbles: true }));
    } catch (e) {
      el.value = val;
    }
  }

  function installCredentialCaptureListeners() {
    if (window.__samayCredListenerInstalled) return;
    window.__samayCredListenerInstalled = true;

    function captureCurrentInputs() {
      try {
        var hostLower = String(window.location.hostname || '').toLowerCase();
        if (!isChristUniversityHost(hostLower)) return;
        var found = findLoginElements();
        if (!found) return;
        var u = String(found.userInput.value || '').trim();
        var p = String(found.pwdInput.value || '');
        if (u && p) {
          postBridge({
            type: 'CUE_CREDENTIAL_CAPTURE',
            username: u,
            password: p,
          });
        }
      } catch (e) {}
    }

    document.addEventListener('input', function (ev) {
      if (ev && ev.isTrusted) {
        window.__samayUserEdited = true;
      }
    }, true);
    document.addEventListener('submit', captureCurrentInputs, true);
    document.addEventListener('click', function (ev) {
      var t = ev.target;
      if (t && t.closest && t.closest('button, input[type="submit"]')) {
        captureCurrentInputs();
      }
    }, true);
    document.addEventListener('change', captureCurrentInputs, true);
  }

  installCredentialCaptureListeners();

  function trySubmitAfterVerification(found) {
    if (!found || !found.submitBtn) return false;
    var v = getVerificationState();
    if (v.required && !v.verified) return false;
    if (found.submitBtn.disabled) return false;

    var u = String(found.userInput.value || '').trim();
    var p = String(found.pwdInput.value || '');
    if (!u || !p) return false;
    if (window.__samayAutoLoginAttempted) return false;

    window.__samayAutoLoginAttempted = true;
    window.__samayWaitingVerification = false;
    if (window.__samayVerifyPollId) {
      clearInterval(window.__samayVerifyPollId);
      window.__samayVerifyPollId = null;
    }
    postBridge({
      type: 'PORTAL_STATUS',
      status: 'signing_in',
      url: String(window.location.href || ''),
      title: String(document.title || ''),
    });
    lastPostedSignature = 'status:signing_in:' + String(window.location.href || '');
    setTimeout(function () {
      try {
        var latest = findLoginElements();
        var latestState = getVerificationState();
        if (latest && latest.submitBtn && !latest.submitBtn.disabled && (!latestState.required || latestState.verified)) {
          latest.submitBtn.click();
        } else {
          window.__samayAutoLoginAttempted = false;
        }
      } catch (e) {
        window.__samayAutoLoginAttempted = false;
      }
    }, 180);
    return true;
  }

  function ensureVerificationWatcher() {
    if (window.__samayVerifyPollId || window.__samayScannerStopped) return;
    window.__samayVerifyPollId = setInterval(function () {
      try {
        if (window.__samayScannerStopped) {
          clearInterval(window.__samayVerifyPollId);
          window.__samayVerifyPollId = null;
          return;
        }
        var found = findLoginElements();
        if (!found || window.__samayAutoLoginAttempted) {
          clearInterval(window.__samayVerifyPollId);
          window.__samayVerifyPollId = null;
          return;
        }
        var v = getVerificationState();
        if ((!v.required || v.verified) && (!found.submitBtn || !found.submitBtn.disabled)) {
          trySubmitAfterVerification(found);
        }
      } catch (e) {}
    }, 450);
  }

  window.__samayGetVerificationState = getVerificationState;

  window.__samayFillCueCredentials = function (username, password, autoSubmit) {
    try {
      if (window.__samayScannerStopped) return false;
      var hostLower = String(window.location.hostname || '').toLowerCase();
      if (!isChristUniversityHost(hostLower)) return false;
      var v = getVerificationState();
      var found = findLoginElements();
      if (!found) {
        if (v.required && !v.verified) {
          emitPortalStatus('cloudflare_check', window.location.href, false);
        }
        return false;
      }

      var bodyLower = cleanText(document.body).slice(0, 1200).toLowerCase();
      if (
        window.__samayAutoLoginAttempted &&
        (bodyLower.indexOf('invalid') !== -1 ||
          bodyLower.indexOf('incorrect') !== -1 ||
          bodyLower.indexOf('wrong') !== -1 ||
          bodyLower.indexOf('failed') !== -1)
      ) {
        postBridge({
          type: 'AUTO_LOGIN_FAILED',
          reason: 'Portal rejected saved credentials.',
        });
        return false;
      }

      var targetUser = String(username || '');
      var targetPass = String(password || '');
      if (!window.__samayUserEdited && (!window.__samayFieldsFilled || found.userInput.value !== targetUser || found.pwdInput.value !== targetPass)) {
        window.__samayFieldsFilled = true;
        setNativeInputValue(found.userInput, targetUser);
        setNativeInputValue(found.pwdInput, targetPass);
      }

      if (!autoSubmit || window.__samayAutoLoginAttempted) {
        return true;
      }

      if (v.required && !v.verified) {
        window.__samayWaitingVerification = true;
        ensureVerificationWatcher();
        emitPortalStatus('cloudflare_check', window.location.href, false);
        return true;
      }

      // Brief settle window in case the login form mounts Turnstile async right after inputs appear.
      if (!window.__samaySubmitScheduled) {
        window.__samaySubmitScheduled = true;
        setTimeout(function () {
          window.__samaySubmitScheduled = false;
          if (window.__samayScannerStopped) return;
          var latest = findLoginElements();
          if (!latest) return;
          var latestV = getVerificationState();
          if ((latestV.required && !latestV.verified) || (latest.submitBtn && latest.submitBtn.disabled)) {
            window.__samayWaitingVerification = true;
            ensureVerificationWatcher();
            emitPortalStatus('cloudflare_check', window.location.href, false);
            return;
          }
          trySubmitAfterVerification(latest);
        }, 650);
      }
      return true;
    } catch (e) {
      return false;
    }
  };

  var lastCourseOverviewPath = '';
  var courseOverviewClickCount = 0;
  var lastCourseOverviewClickAt = 0;

  function isElementVisible(el) {
    if (!el) return false;
    try {
      if (el.disabled || (el.getAttribute && el.getAttribute('aria-disabled') === 'true')) {
        return false;
      }
      var style = window.getComputedStyle ? window.getComputedStyle(el) : null;
      if (style && (style.display === 'none' || style.visibility === 'hidden' || style.opacity === '0')) {
        return false;
      }
      if (el.getClientRects && el.getClientRects().length === 0 && el.offsetParent === null) {
        return false;
      }
    } catch (e) {}
    return true;
  }

  function isTabSelected(el) {
    if (!el) return false;
    try {
      if (el.getAttribute && (
        el.getAttribute('aria-selected') === 'true' ||
        el.getAttribute('aria-pressed') === 'true' ||
        el.getAttribute('data-state') === 'active'
      )) {
        return true;
      }
      var cls = String(el.className || '').toLowerCase();
      if (/\bactive\b|\bselected\b/.test(cls)) return true;
    } catch (e) {}
    return false;
  }

  function findCourseOverviewTabInDoc(doc) {
    if (!doc) return null;

    var directOverviewTab = doc.querySelector(
      '[role="tab"][aria-controls="overview-panel"]'
    );
    if (directOverviewTab && isElementVisible(directOverviewTab)) {
      return directOverviewTab;
    }

    function matchesCourseOverview(el) {
      var txt = cleanText(el).toLowerCase();
      if (!txt || txt.length > 32) return false;
      if (txt.indexOf('calendar view') !== -1 || txt.indexOf('daily log') !== -1) {
        return false;
      }
      return txt === 'course overview' || txt.indexOf('course overview') !== -1;
    }

    var interactive = Array.prototype.slice.call(
      doc.querySelectorAll('button, [role="tab"], [role="button"], a')
    );
    var bestInteractive = null;
    for (var i = 0; i < interactive.length; i++) {
      var el = interactive[i];
      if (!isElementVisible(el) || !matchesCourseOverview(el)) continue;
      if (cleanText(el).toLowerCase() === 'course overview') {
        bestInteractive = el;
        break;
      }
      if (!bestInteractive) bestInteractive = el;
    }
    if (bestInteractive) return bestInteractive;

    var nodes = Array.prototype.slice.call(
      doc.querySelectorAll('div, span, p, label, li, h1, h2, h3, h4')
    );
    for (var j = nodes.length - 1; j >= 0; j--) {
      var node = nodes[j];
      if (!isElementVisible(node)) continue;
      if (cleanText(node).toLowerCase() !== 'course overview') continue;
      var cur = node;
      for (var up = 0; up < 3 && cur && cur.parentElement; up++) {
        var parent = cur.parentElement;
        if (cleanText(parent).toLowerCase() === 'course overview') {
          cur = parent;
        } else {
          break;
        }
      }
      return cur;
    }

    return null;
  }

  function findCourseOverviewTab(doc) {
    var direct = findCourseOverviewTabInDoc(doc);
    if (direct) return direct;
    try {
      var frames = Array.prototype.slice.call(doc.querySelectorAll('iframe'));
      for (var f = 0; f < frames.length; f++) {
        try {
          var frameDoc = frames[f].contentDocument || (frames[f].contentWindow && frames[f].contentWindow.document);
          var nested = findCourseOverviewTabInDoc(frameDoc);
          if (nested) return nested;
        } catch (err) {}
      }
    } catch (e) {}
    return null;
  }

  function triggerTabClick(el) {
    try {
      if (typeof el.scrollIntoView === 'function') {
        el.scrollIntoView({ block: 'nearest', inline: 'nearest' });
      }
    } catch (e) {}
    try {
      if (typeof PointerEvent === 'function') {
        el.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true, cancelable: true }));
        el.dispatchEvent(new PointerEvent('pointerup', { bubbles: true, cancelable: true }));
      }
    } catch (e) {}
    try {
      el.dispatchEvent(new MouseEvent('mousedown', { bubbles: true, cancelable: true }));
      el.dispatchEvent(new MouseEvent('mouseup', { bubbles: true, cancelable: true }));
    } catch (e) {}
    if (typeof el.click === 'function') {
      el.click();
    } else {
      el.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }));
    }
  }

  function maybeOpenCourseOverview(forceEmit) {
    var pathNow = String(window.location.pathname || '').toLowerCase();
    if (pathNow !== lastCourseOverviewPath) {
      lastCourseOverviewPath = pathNow;
      courseOverviewClickCount = 0;
      lastCourseOverviewClickAt = 0;
    }

    var tabEl = findCourseOverviewTab(document);
    if (!tabEl) return 'not_found';

    var now = Date.now();
    if (isTabSelected(tabEl)) {
      if (now - lastCourseOverviewClickAt < 3500) {
        return 'waiting';
      }
      return 'already_selected';
    }

    if (forceEmit) {
      courseOverviewClickCount = Math.min(courseOverviewClickCount, 2);
      lastCourseOverviewClickAt = 0;
    }

    if (courseOverviewClickCount >= 3) {
      return 'limit_reached';
    }

    if (lastCourseOverviewClickAt > 0 && now - lastCourseOverviewClickAt < 1800) {
      return 'waiting';
    }

    courseOverviewClickCount += 1;
    lastCourseOverviewClickAt = now;
    triggerTabClick(tabEl);

    setTimeout(function () {
      if (typeof window.__samayScanCueAttendance === 'function') {
        window.__samayScanCueAttendance(false);
      }
    }, 550);

    return 'clicked';
  }

  window.__samayOpenCourseOverview = function () {
    return maybeOpenCourseOverview(true);
  };

  window.__samayScanCueAttendance = function (forceEmit) {
    if (window.__samayScannerStopped) return;
    var currentHref = String(window.location.href || '');
    if (currentHref !== lastSeenUrl) {
      lastSeenUrl = currentHref;
      lastPostedSignature = '';
    }

    var authState = isCloudflareOrAuthPage();
    if (authState) {
      try {
        sessionStorage.removeItem('__samayRedirectAttempts');
      } catch (e) {}
      if (window.__samayAutoLoginAttempted && authState === 'auth_required') {
        var bodyLower = cleanText(document.body).slice(0, 1200).toLowerCase();
        if (
          bodyLower.indexOf('invalid') !== -1 ||
          bodyLower.indexOf('incorrect') !== -1 ||
          bodyLower.indexOf('wrong') !== -1 ||
          bodyLower.indexOf('failed') !== -1
        ) {
          postBridge({
            type: 'AUTO_LOGIN_FAILED',
            reason: 'Portal rejected saved credentials.',
          });
          return;
        }
        authState = 'signing_in';
      }
      var statusSig = 'status:' + authState + ':' + currentHref;
      if (forceEmit || statusSig !== lastPostedSignature) {
        lastPostedSignature = statusSig;
        postBridge({
          type: 'PORTAL_STATUS',
          status: authState,
          url: currentHref,
          title: String(document.title || ''),
        });
      }
      return;
    }

    if (isSpaBooting()) {
      var bootSig = 'status:loading:' + currentHref;
      if (forceEmit || bootSig !== lastPostedSignature) {
        lastPostedSignature = bootSig;
        postBridge({
          type: 'PORTAL_STATUS',
          status: 'loading',
          url: currentHref,
          title: String(document.title || ''),
        });
      }
      return;
    }

    var result = extractFromDocument(document);
    if (result && result.subjects && result.subjects.length > 0) {
      var sig = 'data:' + JSON.stringify(result.subjects);
      if (forceEmit || sig !== lastPostedSignature) {
        lastPostedSignature = sig;
        postBridge({
          type: 'ATTENDANCE_DATA',
          payload: result,
        });
      }
      return;
    }

    if (isOnAttendanceRoute()) {
      var tabAction = maybeOpenCourseOverview(forceEmit);
      if (tabAction === 'clicked' || tabAction === 'waiting') {
        var tabSig = 'status:opening_course_overview:' + currentHref;
        if (forceEmit || tabSig !== lastPostedSignature) {
          lastPostedSignature = tabSig;
          postBridge({
            type: 'PORTAL_STATUS',
            status: 'opening_course_overview',
            url: currentHref,
            title: String(document.title || ''),
          });
        }
        return;
      }
    }

    if (!isOnAttendanceRoute() && isAuthenticatedPortalVisible()) {
      var attempts = 0;
      try {
        attempts = Number(sessionStorage.getItem('__samayRedirectAttempts') || '0');
      } catch (e) {}

      if (attempts < 2) {
        try {
          sessionStorage.setItem('__samayRedirectAttempts', String(attempts + 1));
        } catch (e) {}
        postBridge({
          type: 'PORTAL_STATUS',
          status: 'redirecting_attendance',
          url: currentHref,
          title: String(document.title || ''),
        });
        window.location.replace(TARGET_ATTENDANCE_URL);
        return;
      }
    }

    var browsingSig = 'status:authenticated_browsing:' + currentHref;
    if (forceEmit || browsingSig !== lastPostedSignature) {
      lastPostedSignature = browsingSig;
      postBridge({
        type: 'PORTAL_STATUS',
        status: 'authenticated_browsing',
        url: currentHref,
        title: String(document.title || ''),
      });
    }

    if (forceEmit) {
      window.__samayInspectDom();
    }
  };

  window.__samayStopScanner = function () {
    window.__samayScannerStopped = true;
    try {
      if (scanTimer) {
        clearTimeout(scanTimer);
        scanTimer = null;
      }
      if (window.__samayCueIntervalId) {
        clearInterval(window.__samayCueIntervalId);
        window.__samayCueIntervalId = null;
      }
      if (window.__samayVerifyPollId) {
        clearInterval(window.__samayVerifyPollId);
        window.__samayVerifyPollId = null;
      }
      if (window.__samayCueObserver) {
        window.__samayCueObserver.disconnect();
        window.__samayCueObserver = null;
      }
    } catch (e) {}
  };

  function scheduleScan() {
    if (window.__samayScannerStopped) return;
    if (scanTimer) clearTimeout(scanTimer);
    scanTimer = setTimeout(function () {
      if (!window.__samayScannerStopped) {
        window.__samayScanCueAttendance(false);
      }
    }, 900);
  }

  try {
    if (window.__samayCueObserver) {
      window.__samayCueObserver.disconnect();
    }
    var observer = new MutationObserver(function () {
      scheduleScan();
    });
    window.__samayCueObserver = observer;
    if (document.body) {
      observer.observe(document.body, { childList: true, subtree: true });
    }
  } catch (e) {}

  scheduleScan();
  if (window.__samayCueIntervalId) {
    clearInterval(window.__samayCueIntervalId);
  }
  window.__samayCueIntervalId = setInterval(function () {
    window.__samayScanCueAttendance(false);
  }, 2200);
})();
true;
''';
}
