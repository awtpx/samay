import { Href, router } from 'expo-router';

/**
 * Navigates back if a previous screen exists in the stack; otherwise replaces
 * the route with a safe fallback so direct reloads or deep links never trigger
 * an unhandled GO_BACK navigation error.
 */
export function safeGoBack(fallback: Href = '/(tabs)') {
  if (router.canGoBack()) {
    router.back();
  } else {
    router.replace(fallback);
  }
}
