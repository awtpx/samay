import AsyncStorage from '@react-native-async-storage/async-storage';
import { createClient } from '@supabase/supabase-js';
import { Platform } from 'react-native';

const DEFAULT_SUPABASE_URL = 'https://ynqykzhfetywtfekjgri.supabase.co';
const DEFAULT_SUPABASE_PUBLISHABLE_KEY =
  'sb_publishable_qjn7Xm1fa-Wo6SamiwUMow_KiT0cJsQ';

export const supabaseUrl =
  process.env.EXPO_PUBLIC_SUPABASE_URL?.trim() || DEFAULT_SUPABASE_URL;
export const supabasePublishableKey =
  process.env.EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY?.trim() ||
  DEFAULT_SUPABASE_PUBLISHABLE_KEY;

export const isSupabaseConfigured =
  Boolean(supabaseUrl) && Boolean(supabasePublishableKey);

const webStorageAdapter = {
  getItem: (key: string) => {
    if (typeof window === 'undefined') return Promise.resolve(null);
    return Promise.resolve(window.localStorage.getItem(key));
  },
  setItem: (key: string, value: string) => {
    if (typeof window !== 'undefined') {
      window.localStorage.setItem(key, value);
    }
    return Promise.resolve();
  },
  removeItem: (key: string) => {
    if (typeof window !== 'undefined') {
      window.localStorage.removeItem(key);
    }
    return Promise.resolve();
  },
};

const fetchWithTimeout: typeof fetch = async (input, init) => {
  const url =
    typeof input === 'string'
      ? input
      : input instanceof URL
      ? input.toString()
      : input.url;
  const timeoutMs = url.includes('/storage/v1/object') ? 60_000 : 20_000;
  const method = (init?.method || 'GET').toUpperCase();
  const canRetryOnNetworkSwitch =
    !url.includes('/storage/v1/object') &&
    (method === 'GET' || url.includes('/auth/v1/'));

  const attemptFetch = async (): Promise<Response> => {
    const controller = new AbortController();
    const externalSignal = init?.signal;

    if (externalSignal?.aborted) {
      controller.abort();
    } else if (externalSignal) {
      externalSignal.addEventListener('abort', () => controller.abort(), {
        once: true,
      });
    }

    const timer = setTimeout(() => {
      controller.abort();
    }, timeoutMs);

    try {
      return await fetch(input, {
        ...init,
        signal: controller.signal,
      });
    } finally {
      clearTimeout(timer);
    }
  };

  try {
    return await attemptFetch();
  } catch (err) {
    if (canRetryOnNetworkSwitch && !init?.signal?.aborted) {
      await new Promise((resolve) => setTimeout(resolve, 450));
      return await attemptFetch();
    }
    throw err;
  }
};

export const supabase = createClient(
  supabaseUrl || 'https://placeholder.supabase.co',
  supabasePublishableKey || 'placeholder-key',
  {
    global: {
      fetch: fetchWithTimeout,
    },
    auth: {
      storage: Platform.OS === 'web' ? webStorageAdapter : AsyncStorage,
      autoRefreshToken: true,
      persistSession: true,
      detectSessionInUrl: Platform.OS === 'web',
    },
  }
);
