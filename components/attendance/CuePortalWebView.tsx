import React, { forwardRef, useImperativeHandle, useState } from 'react';
import {
  Linking,
  Pressable,
  Text,
  TextInput,
  View,
} from 'react-native';
import { ExternalLink, FileSpreadsheet } from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import { parseManualAttendanceInput } from '@/lib/attendance';
import { CUE_PORTAL_URL } from '@/lib/cueExtractor';
import { fonts } from '@/theme/tokens';
import type {
  CuePortalWebViewHandle,
  CuePortalWebViewProps,
} from './CuePortalWebView.types';

/**
 * Web fallback for CuePortalWebView.
 * Embedded iframes to cue.christuniversity.in are blocked by Cloudflare / CSP,
 * so on Web users can open the portal in a new tab and paste their copied table.
 */
export const CuePortalWebView = forwardRef<
  CuePortalWebViewHandle,
  CuePortalWebViewProps
>(function CuePortalWebView(
  { silent = false, onAttendanceExtracted, onLoadError, userId },
  ref
) {
  const { tokens } = useApp();
  const [rawText, setRawText] = useState('');
  const [parseError, setParseError] = useState<string | null>(null);

  useImperativeHandle(ref, () => ({
    reload: () => {},
    goBack: () => {},
    navigateToAttendance: () => {},
    scanNow: () => {},
    inspectDom: () => {},
  }));

  if (silent) {
    return null;
  }

  const handleImport = () => {
    const parsed = parseManualAttendanceInput(rawText, userId);
    if (!parsed) {
      const msg =
        'Could not parse rows. Paste lines like "CS101 | Data Structures | 34 | 40" or JSON.';
      setParseError(msg);
      onLoadError?.(msg);
      return;
    }
    setParseError(null);
    onAttendanceExtracted(parsed);
  };

  return (
    <View style={{ flex: 1, padding: 16, gap: 14, backgroundColor: tokens.canvas }}>
      <View
        style={{
          backgroundColor: tokens.surface,
          borderRadius: 16,
          borderWidth: 1,
          borderColor: tokens.surfaceBorder,
          padding: 16,
          gap: 10,
        }}
      >
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
          <View
            style={{
              width: 34,
              height: 34,
              borderRadius: 10,
              backgroundColor: tokens.accentSoft,
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <FileSpreadsheet size={18} color={tokens.accentText} />
          </View>
          <View style={{ flex: 1 }}>
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 14,
                color: tokens.inkPrimary,
              }}
            >
              Web Browser Import
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 12,
                color: tokens.inkMuted,
              }}
            >
              In-app WebView sync runs natively on Android & iOS. On Web, open CUE in a tab and paste your attendance rows below.
            </Text>
          </View>
        </View>

        <Pressable
          onPress={() => {
            void Linking.openURL(CUE_PORTAL_URL);
          }}
          style={({ pressed }) => ({
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 8,
            backgroundColor: tokens.accentSoft,
            borderColor: tokens.accentBorder,
            borderWidth: 1,
            borderRadius: 12,
            paddingVertical: 10,
            opacity: pressed ? 0.8 : 1,
          })}
        >
          <ExternalLink size={15} color={tokens.accentText} />
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 13,
              color: tokens.accentText,
            }}
          >
            Open cue.christuniversity.in
          </Text>
        </Pressable>
      </View>

      <TextInput
        multiline
        value={rawText}
        onChangeText={setRawText}
        placeholder={'Paste attendance rows (e.g. CS301, Algorithms, 34, 40)\nor JSON array'}
        placeholderTextColor={tokens.inkMuted}
        style={{
          flex: 1,
          minHeight: 160,
          textAlignVertical: 'top',
          backgroundColor: tokens.surface,
          borderRadius: 14,
          borderWidth: 1,
          borderColor: parseError ? tokens.status.urgent.border : tokens.surfaceBorder,
          padding: 14,
          fontFamily: fonts.bodyRegular,
          fontSize: 13,
          color: tokens.inkPrimary,
        }}
      />

      {parseError ? (
        <Text
          style={{
            fontFamily: fonts.bodyMedium,
            fontSize: 12,
            color: tokens.status.urgent.text,
          }}
        >
          {parseError}
        </Text>
      ) : null}

      <Pressable
        onPress={handleImport}
        style={({ pressed }) => ({
          backgroundColor: tokens.accent,
          borderRadius: 14,
          paddingVertical: 13,
          alignItems: 'center',
          opacity: pressed ? 0.85 : 1,
        })}
      >
        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 14,
            color: tokens.accentInk,
          }}
        >
          Parse & Save Attendance
        </Text>
      </Pressable>
    </View>
  );
});
