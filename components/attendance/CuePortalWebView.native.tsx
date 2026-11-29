import React, {
  forwardRef,
  useEffect,
  useImperativeHandle,
  useRef,
} from 'react';
import { View } from 'react-native';
import {
  WebView,
  type WebViewMessageEvent,
  type WebViewNavigation,
} from 'react-native-webview';
import { normalizeAttendanceSnapshot } from '@/lib/attendance';
import {
  CUE_ATTENDANCE_URL,
  CUE_EXTRACTOR_SCRIPT,
  type CueWebViewBridgeMessage,
} from '@/lib/cueExtractor';
import type {
  CuePortalWebViewHandle,
  CuePortalWebViewProps,
} from './CuePortalWebView.types';

const STOP_SCANNER_SCRIPT = `
  if (typeof window.__samayStopScanner === 'function') {
    window.__samayStopScanner();
  }
  true;
`;

export const CuePortalWebView = forwardRef<
  CuePortalWebViewHandle,
  CuePortalWebViewProps
>(function CuePortalWebView(
  {
    url,
    silent = false,
    savedCredentials,
    onStatusChange,
    onUrlChange,
    onAttendanceExtracted,
    onCredentialsCaptured,
    onAutoLoginFailed,
    onDomInspect,
    onLoadError,
    userId,
  },
  ref
) {
  const webViewRef = useRef<WebView<object> | null>(null);
  const mountedRef = useRef(true);
  const hasLoadedOnceRef = useRef(false);
  const capturedCredsRef = useRef<{ username: string; password: string } | null>(null);
  const autoLoginSubmittedAtRef = useRef<number | null>(null);
  const autoLoginFailureEmittedRef = useRef(false);
  const fieldsFilledRef = useRef(false);
  const lastInjectedUrlRef = useRef<string | null>(null);

  useEffect(() => {
    mountedRef.current = true;
    return () => {
      mountedRef.current = false;
      try {
        webViewRef.current?.injectJavaScript(STOP_SCANNER_SCRIPT);
      } catch {
        // ignore if WebView already torn down
      }
      webViewRef.current = null;
    };
  }, []);

  useImperativeHandle(ref, () => ({
    reload: () => {
      if (!mountedRef.current) return;
      hasLoadedOnceRef.current = false;
      autoLoginSubmittedAtRef.current = null;
      autoLoginFailureEmittedRef.current = false;
      fieldsFilledRef.current = false;
      lastInjectedUrlRef.current = null;
      onStatusChange?.('loading');
      webViewRef.current?.reload();
    },
    goBack: () => {
      if (!mountedRef.current) return;
      webViewRef.current?.goBack();
    },
    navigateToAttendance: () => {
      if (!mountedRef.current) return;
      webViewRef.current?.injectJavaScript(`
        window.location.href = '${CUE_ATTENDANCE_URL}';
        true;
      `);
    },
    scanNow: () => {
      if (!mountedRef.current) return;
      webViewRef.current?.injectJavaScript(CUE_EXTRACTOR_SCRIPT);
    },
    inspectDom: () => {
      if (!mountedRef.current) return;
      webViewRef.current?.injectJavaScript(`
        if (typeof window.__samayInspectDom === 'function') {
          window.__samayInspectDom();
        }
        true;
      `);
    },
  }));

  const isCuePortalOrigin = (rawUrl?: string | null): boolean => {
    if (!rawUrl || typeof rawUrl !== 'string') return false;
    try {
      const parsed = new URL(rawUrl);
      const host = parsed.hostname.toLowerCase();
      return (
        parsed.protocol === 'https:' &&
        (host === 'cue.christuniversity.in' || host.endsWith('.christuniversity.in'))
      );
    } catch {
      return false;
    }
  };

  const handleMessage = (event: WebViewMessageEvent) => {
    if (!mountedRef.current) return;
    try {
      const sourceUrl = event.nativeEvent?.url || '';
      const onTrustedCueOrigin = isCuePortalOrigin(sourceUrl);
      const parsed = JSON.parse(
        event.nativeEvent.data
      ) as CueWebViewBridgeMessage;

      if (!parsed || typeof parsed !== 'object') return;

      if (parsed.type === 'CUE_CREDENTIAL_CAPTURE') {
        if (onTrustedCueOrigin && parsed.username?.trim() && parsed.password) {
          capturedCredsRef.current = {
            username: parsed.username.trim(),
            password: parsed.password,
          };
        }
        return;
      }

      if (parsed.type === 'AUTO_LOGIN_FAILED') {
        if (!autoLoginFailureEmittedRef.current) {
          autoLoginFailureEmittedRef.current = true;
          onAutoLoginFailed?.(parsed.reason);
        }
        return;
      }

      if (parsed.type === 'PORTAL_STATUS') {
        hasLoadedOnceRef.current = true;
        if (parsed.status === 'cloudflare_check') {
          if (
            onTrustedCueOrigin &&
            !silent &&
            savedCredentials?.username &&
            savedCredentials?.password &&
            !fieldsFilledRef.current
          ) {
            fieldsFilledRef.current = true;
            const u = JSON.stringify(savedCredentials.username);
            const p = JSON.stringify(savedCredentials.password);
            webViewRef.current?.injectJavaScript(`
              if (typeof window.__samayFillCueCredentials === 'function') {
                window.__samayFillCueCredentials(${u}, ${p}, false);
              }
              true;
            `);
          }
        } else if (parsed.status === 'auth_required') {
          if (
            onTrustedCueOrigin &&
            savedCredentials?.username &&
            savedCredentials?.password &&
            autoLoginSubmittedAtRef.current === null
          ) {
            fieldsFilledRef.current = true;
            autoLoginSubmittedAtRef.current = Date.now();
            const u = JSON.stringify(savedCredentials.username);
            const p = JSON.stringify(savedCredentials.password);
            webViewRef.current?.injectJavaScript(`
              if (typeof window.__samayFillCueCredentials === 'function') {
                window.__samayFillCueCredentials(${u}, ${p}, true);
              }
              true;
            `);
          } else if (
            autoLoginSubmittedAtRef.current !== null &&
            !autoLoginFailureEmittedRef.current &&
            Date.now() - autoLoginSubmittedAtRef.current >= 8_000
          ) {
            // Only fall back to manual login if the portal stays on login >8s after submit
            autoLoginFailureEmittedRef.current = true;
            onAutoLoginFailed?.();
          }
        } else if (parsed.status === 'authenticated_browsing') {
          if (capturedCredsRef.current) {
            onCredentialsCaptured?.(capturedCredsRef.current);
            capturedCredsRef.current = null;
          }
        }
        onStatusChange?.(parsed.status);
        if (parsed.url) onUrlChange?.(parsed.url);
        return;
      }

      if (parsed.type === 'DOM_INSPECT') {
        onDomInspect?.(parsed);
        return;
      }

      if (parsed.type === 'ATTENDANCE_DATA') {
        if (!onTrustedCueOrigin) return;
        hasLoadedOnceRef.current = true;
        if (silent) {
          try {
            webViewRef.current?.injectJavaScript(STOP_SCANNER_SCRIPT);
          } catch {
            // ignore
          }
        }
        if (capturedCredsRef.current) {
          onCredentialsCaptured?.(capturedCredsRef.current);
          capturedCredsRef.current = null;
        }
        const normalized = normalizeAttendanceSnapshot(parsed.payload, userId);
        if (normalized) {
          onAttendanceExtracted(normalized);
        }
      }
    } catch {
      // ignore malformed messages from page scripts
    }
  };

  return (
    <View
      style={
        silent
          ? {
              width: 1,
              height: 1,
              opacity: 0.01,
              position: 'absolute',
              left: 0,
              top: 0,
              overflow: 'hidden',
            }
          : { flex: 1 }
      }
      pointerEvents={silent ? 'none' : 'auto'}
    >
      <WebView<object>
        ref={webViewRef}
        source={{ uri: url }}
        javaScriptEnabled
        domStorageEnabled
        sharedCookiesEnabled
        thirdPartyCookiesEnabled
        cacheEnabled
        incognito={false}
        startInLoadingState={false}
        setSupportMultipleWindows={false}
        javaScriptCanOpenWindowsAutomatically
        androidLayerType={silent ? 'software' : 'hardware'}
        mixedContentMode="never"
        originWhitelist={['https://*']}
        onShouldStartLoadWithRequest={(request) =>
          /^https:\/\//i.test(request.url) || request.url === 'about:blank'
        }
        injectedJavaScript={CUE_EXTRACTOR_SCRIPT}
        onLoadStart={() => {
          if (!mountedRef.current) return;
          if (!hasLoadedOnceRef.current) {
            onStatusChange?.('loading');
          }
        }}
        onLoadEnd={(syntheticEvent) => {
          if (!mountedRef.current) return;
          hasLoadedOnceRef.current = true;
          const endedUrl = syntheticEvent.nativeEvent?.url || url;
          lastInjectedUrlRef.current = endedUrl;
          webViewRef.current?.injectJavaScript(CUE_EXTRACTOR_SCRIPT);
        }}
        onNavigationStateChange={(navState: WebViewNavigation) => {
          if (!mountedRef.current) return;
          if (navState.url) {
            onUrlChange?.(navState.url);
          }
          if (
            !navState.loading &&
            navState.url &&
            navState.url !== lastInjectedUrlRef.current
          ) {
            lastInjectedUrlRef.current = navState.url;
            webViewRef.current?.injectJavaScript(CUE_EXTRACTOR_SCRIPT);
          }
        }}
        onMessage={handleMessage}
        onRenderProcessGone={() => {
          if (!mountedRef.current) return;
          onLoadError?.('Portal session reset cleanly. Tap Retry to continue.');
        }}
        onContentProcessDidTerminate={() => {
          if (!mountedRef.current) return;
          onLoadError?.('Portal session reset cleanly. Tap Retry to continue.');
        }}
        onHttpError={(syntheticEvent: { nativeEvent?: { statusCode?: number } }) => {
          if (!mountedRef.current) return;
          const code = syntheticEvent.nativeEvent?.statusCode;
          if (code && code >= 500) {
            onLoadError?.(`CUE portal returned HTTP ${code}. Try reloading.`);
          }
        }}
        onError={(syntheticEvent: { nativeEvent?: { description?: string } }) => {
          if (!mountedRef.current) return;
          const desc =
            syntheticEvent.nativeEvent?.description ||
            'Unable to reach CUE portal.';
          onLoadError?.(desc);
        }}
        style={{ flex: 1 }}
      />
    </View>
  );
});
