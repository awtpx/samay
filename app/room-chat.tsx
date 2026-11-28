import React, { useCallback, useEffect, useRef, useState } from 'react';
import {
  ActivityIndicator,
  FlatList,
  KeyboardAvoidingView,
  Modal,
  Platform,
  Pressable,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { router } from 'expo-router';
import {
  ArrowLeft,
  Crown,
  MessageCircle,
  RefreshCw,
  RotateCcw,
  Send,
  ShieldCheck,
  Trash2,
} from 'lucide-react-native';
import { RoomMessage } from '@/constants/mockData';
import { useApp } from '@/context/AppContext';
import {
  deleteRoomMessageRemote,
  fetchRoomMessagesRemote,
  resetRoomMessagesRemote,
  sendRoomMessageRemote,
} from '@/lib/academicService';
import { isSupabaseConfigured, supabase } from '@/lib/supabase';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';

function formatMessageTime(iso: string): string {
  const d = new Date(iso);
  if (!Number.isFinite(d.getTime())) return '';
  return d.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
}

export default function RoomChatScreen() {
  const {
    tokens,
    role,
    profile,
    rooms,
    roomMembers,
    showErrorPopup,
    showToast,
  } = useApp();

  const [selectedAdminRoomId, setSelectedAdminRoomId] = useState<string>(
    profile.roomId || rooms[0]?.id || ''
  );
  const activeRoomId =
    role === 'admin'
      ? selectedAdminRoomId || profile.roomId || rooms[0]?.id || ''
      : profile.roomId || '';

  const activeRoom =
    rooms.find((r) => r.id === activeRoomId) ??
    (profile.roomName
      ? {
          id: activeRoomId,
          roomName: profile.roomName,
          secretCode: profile.roomCode || '',
          semesterBadge: profile.semesterBadge,
        }
      : undefined);

  const [messages, setMessages] = useState<RoomMessage[]>([]);
  const [loading, setLoading] = useState(true);
  const [schemaReady, setSchemaReady] = useState(true);
  const [draft, setDraft] = useState('');
  const [sending, setSending] = useState(false);
  const [resetConfirmOpen, setResetConfirmOpen] = useState(false);
  const [resetting, setResetting] = useState(false);

  const listRef = useRef<FlatList<RoomMessage>>(null);
  const channelRef = useRef<ReturnType<typeof supabase.channel> | null>(null);

  const loadMessages = useCallback(async () => {
    await Promise.resolve();
    if (!activeRoomId || !isSupabaseConfigured) {
      setMessages([]);
      setLoading(false);
      return;
    }
    try {
      const res = await fetchRoomMessagesRemote(activeRoomId);
      setMessages(res.messages);
      setSchemaReady(res.schemaReady);
    } catch (err) {
      showErrorPopup(
        'Chat Unavailable',
        err instanceof Error ? err.message : 'Unable to load room messages.'
      );
    } finally {
      setLoading(false);
    }
  }, [activeRoomId, showErrorPopup]);

  useEffect(() => {
    let active = true;
    if (!activeRoomId || !isSupabaseConfigured) {
      void Promise.resolve().then(() => {
        if (!active) return;
        setMessages([]);
        setLoading(false);
      });
      return () => {
        active = false;
      };
    }
    void Promise.resolve()
      .then(() => {
        if (!active) return null;
        setLoading(true);
        setMessages([]);
        return fetchRoomMessagesRemote(activeRoomId);
      })
      .then((res) => {
        if (!active || !res) return;
        setMessages(res.messages);
        setSchemaReady(res.schemaReady);
      })
      .catch((err) => {
        if (!active) return;
        showErrorPopup(
          'Chat Unavailable',
          err instanceof Error ? err.message : 'Unable to load room messages.'
        );
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, [activeRoomId, showErrorPopup]);

  useEffect(() => {
    if (!activeRoomId || !isSupabaseConfigured) return;

    const channel = supabase
      .channel(`room-chat-${activeRoomId}`)
      .on(
        'postgres_changes',
        {
          event: '*',
          schema: 'public',
          table: 'room_messages',
          filter: `room_id=eq.${activeRoomId}`,
        },
        (payload) => {
          if (payload.eventType === 'INSERT' && payload.new) {
            const row = payload.new as Record<string, any>;
            const incoming: RoomMessage = {
              id: String(row.id),
              roomId: String(row.room_id),
              senderId: String(row.sender_id),
              senderName: String(row.sender_name || 'Member'),
              senderRole:
                row.sender_role === 'admin' || row.sender_role === 'cr_faculty'
                  ? row.sender_role
                  : 'student',
              body: String(row.body || ''),
              createdAt: String(row.created_at || new Date().toISOString()),
            };
            setMessages((prev) =>
              prev.some((m) => m.id === incoming.id)
                ? prev
                : [...prev.slice(-199), incoming]
            );
          } else if (payload.eventType === 'DELETE' && payload.old) {
            const oldId = String((payload.old as { id?: string }).id || '');
            if (oldId) {
              setMessages((prev) => prev.filter((m) => m.id !== oldId));
            }
          }
        }
      )
      .on('broadcast', { event: 'room_reset' }, () => {
        setMessages([]);
      })
      .subscribe();

    channelRef.current = channel;

    return () => {
      if (channelRef.current === channel) {
        channelRef.current = null;
      }
      void supabase.removeChannel(channel);
    };
  }, [activeRoomId]);

  const handleSend = async () => {
    const clean = draft.trim();
    if (!clean || !activeRoomId || sending) return;
    setSending(true);
    setDraft('');
    try {
      const sent = await sendRoomMessageRemote({
        roomId: activeRoomId,
        senderId: profile.id,
        senderName: profile.fullName || 'Student',
        senderRole: role,
        body: clean,
      });
      setMessages((prev) =>
        prev.some((m) => m.id === sent.id) ? prev : [...prev.slice(-199), sent]
      );
      setTimeout(() => {
        listRef.current?.scrollToEnd({ animated: true });
      }, 60);
    } catch (err) {
      setDraft(clean);
      showErrorPopup(
        'Send Failed',
        err instanceof Error ? err.message : 'Unable to send message.'
      );
    } finally {
      setSending(false);
    }
  };

  const handleDelete = async (msg: RoomMessage) => {
    const canDelete =
      role === 'admin' ||
      msg.senderId === profile.id ||
      (role === 'cr_faculty' && msg.roomId === profile.roomId);
    if (!canDelete) return;
    triggerSelectionHaptic();
    setMessages((prev) => prev.filter((m) => m.id !== msg.id));
    try {
      await deleteRoomMessageRemote(msg.id);
      showToast('Message removed.');
    } catch {
      void loadMessages();
    }
  };

  const handleResetConversation = async () => {
    if (role !== 'admin' || !activeRoomId || resetting) return;
    setResetting(true);
    try {
      await resetRoomMessagesRemote(activeRoomId);
      setMessages([]);
      setResetConfirmOpen(false);
      await channelRef.current
        ?.send({
          type: 'broadcast',
          event: 'room_reset',
          payload: { roomId: activeRoomId },
        })
        .catch(() => {});
      showToast('Conversation reset.');
    } catch (err) {
      showErrorPopup(
        'Reset Failed',
        err instanceof Error ? err.message : 'Unable to reset room conversation.'
      );
    } finally {
      setResetting(false);
    }
  };

  return (
    <SafeAreaView
      edges={['top', 'bottom']}
      style={{ flex: 1, backgroundColor: tokens.canvas }}
    >
      {/* Top Bar */}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
          paddingHorizontal: 14,
          paddingVertical: 11,
          backgroundColor: tokens.surface,
          borderBottomWidth: 1,
          borderBottomColor: tokens.divider,
          gap: 10,
        }}
      >
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
          <Pressable
            onPress={() => router.back()}
            accessibilityLabel="Back to members"
            style={({ pressed }) => ({
              width: 36,
              height: 36,
              borderRadius: 11,
              backgroundColor: tokens.chipFill,
              borderWidth: 1,
              borderColor: tokens.chipBorder,
              alignItems: 'center',
              justifyContent: 'center',
              opacity: pressed ? 0.78 : 1,
            })}
          >
            <ArrowLeft size={18} color={tokens.inkPrimary} />
          </Pressable>
          <View style={{ flex: 1 }}>
            <Text
              numberOfLines={1}
              style={{
                fontFamily: fonts.displayBold,
                fontSize: 16,
                color: tokens.inkPrimary,
              }}
            >
              {activeRoom?.roomName || 'Room Chat'}
            </Text>
            <Text
              numberOfLines={1}
              style={{
                fontFamily: fonts.bodyMedium,
                fontSize: 11,
                color: tokens.inkMuted,
              }}
            >
              {activeRoom?.secretCode
                ? `${activeRoom.secretCode} • `
                : ''}
              {activeRoomId === profile.roomId
                ? `${roomMembers.length} members`
                : `${messages.length} messages`}
            </Text>
          </View>
        </View>

        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
          {role === 'admin' && activeRoomId ? (
            <Pressable
              onPress={() => {
                triggerSelectionHaptic();
                setResetConfirmOpen(true);
              }}
              disabled={resetting}
              accessibilityLabel="Reset room conversation"
              style={({ pressed }) => ({
                height: 36,
                paddingHorizontal: 10,
                borderRadius: 11,
                backgroundColor: tokens.status.urgent.bg,
                borderWidth: 1,
                borderColor: tokens.status.urgent.border,
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 5,
                opacity: pressed || resetting ? 0.78 : 1,
              })}
            >
              <RotateCcw size={14} color={tokens.status.urgent.text} />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 11.5,
                  color: tokens.status.urgent.text,
                }}
              >
                Reset
              </Text>
            </Pressable>
          ) : null}

          <Pressable
            onPress={() => {
              triggerSelectionHaptic();
              setLoading(true);
              void loadMessages();
            }}
            accessibilityLabel="Refresh room chat"
            style={({ pressed }) => ({
              width: 36,
              height: 36,
              borderRadius: 11,
              backgroundColor: tokens.chipFill,
              borderWidth: 1,
              borderColor: tokens.chipBorder,
              alignItems: 'center',
              justifyContent: 'center',
              opacity: pressed ? 0.78 : 1,
            })}
          >
            <RefreshCw size={16} color={tokens.inkPrimary} />
          </Pressable>
        </View>
      </View>

      {/* Admin Room Switcher */}
      {role === 'admin' && rooms.length > 1 ? (
        <View
          style={{
            flexDirection: 'row',
            flexWrap: 'wrap',
            gap: 6,
            paddingHorizontal: 14,
            paddingVertical: 8,
            backgroundColor: tokens.surface,
            borderBottomWidth: 1,
            borderBottomColor: tokens.divider,
          }}
        >
          {rooms.map((rm) => {
            const active = rm.id === activeRoomId;
            return (
              <Pressable
                key={rm.id}
                onPress={() => {
                  triggerSelectionHaptic();
                  setSelectedAdminRoomId(rm.id);
                }}
                style={{
                  paddingHorizontal: 10,
                  paddingVertical: 4,
                  borderRadius: 999,
                  backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                  borderWidth: 1,
                  borderColor: active ? tokens.accentBorder : tokens.chipBorder,
                }}
              >
                <Text
                  style={{
                    fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                    fontSize: 11,
                    color: active ? tokens.accentText : tokens.inkSecondary,
                  }}
                >
                  {rm.roomName}
                </Text>
              </Pressable>
            );
          })}
        </View>
      ) : null}

      <KeyboardAvoidingView
        style={{ flex: 1 }}
        behavior={Platform.OS === 'ios' ? 'padding' : 'height'}
        keyboardVerticalOffset={Platform.OS === 'ios' ? 8 : 0}
      >
        {!schemaReady ? (
          <View
            style={{
              margin: 16,
              padding: 14,
              borderRadius: 14,
              backgroundColor: tokens.status.dueSoon.bg,
              borderWidth: 1,
              borderColor: tokens.status.dueSoon.border,
              gap: 4,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 13,
                color: tokens.status.dueSoon.text,
              }}
            >
              Chat Database Setup Needed
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 12,
                color: tokens.status.dueSoon.text,
              }}
            >
              Run upgrade_v25.sql in Supabase SQL Editor to enable live room chat.
            </Text>
          </View>
        ) : null}

        {loading ? (
          <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center' }}>
            <ActivityIndicator size="large" color={tokens.accent} />
          </View>
        ) : (
          <FlatList
            ref={listRef}
            data={messages}
            keyExtractor={(item) => item.id}
            contentContainerStyle={{
              paddingHorizontal: 14,
              paddingVertical: 14,
              gap: 10,
              flexGrow: 1,
              justifyContent: messages.length === 0 ? 'center' : undefined,
            }}
            onContentSizeChange={() => {
              if (messages.length > 0) {
                listRef.current?.scrollToEnd({ animated: false });
              }
            }}
            ListEmptyComponent={
              <View style={{ alignItems: 'center', gap: 8, paddingHorizontal: 24 }}>
                <View
                  style={{
                    width: 48,
                    height: 48,
                    borderRadius: 16,
                    backgroundColor: tokens.accentSoft,
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <MessageCircle size={22} color={tokens.accentText} />
                </View>
                <Text
                  style={{
                    fontFamily: fonts.displaySemiBold,
                    fontSize: 15,
                    color: tokens.inkPrimary,
                    textAlign: 'center',
                  }}
                >
                  Start the conversation
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 12.5,
                    color: tokens.inkMuted,
                    textAlign: 'center',
                  }}
                >
                  Ask questions, share reminders, or coordinate with your class room members.
                </Text>
              </View>
            }
            renderItem={({ item }) => {
              const isMine = item.senderId === profile.id;
              const canDelete =
                role === 'admin' ||
                isMine ||
                (role === 'cr_faculty' && item.roomId === profile.roomId);

              return (
                <View
                  style={{
                    alignSelf: isMine ? 'flex-end' : 'flex-start',
                    maxWidth: '84%',
                    gap: 4,
                  }}
                >
                  <View
                    style={{
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: isMine ? 'flex-end' : 'flex-start',
                      gap: 5,
                    }}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 11,
                        color: tokens.inkSecondary,
                      }}
                    >
                      {isMine ? 'You' : item.senderName}
                    </Text>
                    {item.senderRole === 'admin' ? (
                      <ShieldCheck size={11} color={tokens.accent} />
                    ) : item.senderRole === 'cr_faculty' ? (
                      <Crown size={11} color={tokens.status.dueSoon.text} />
                    ) : null}
                    <Text
                      style={{
                        fontFamily: fonts.bodyRegular,
                        fontSize: 10,
                        color: tokens.inkMuted,
                      }}
                    >
                      {formatMessageTime(item.createdAt)}
                    </Text>
                  </View>

                  <View
                    style={{
                      flexDirection: 'row',
                      alignItems: 'flex-end',
                      gap: 6,
                      backgroundColor: isMine ? tokens.accent : tokens.surface,
                      borderColor: isMine ? tokens.accent : tokens.surfaceBorder,
                      borderWidth: 1,
                      borderRadius: 15,
                      borderBottomRightRadius: isMine ? 4 : 15,
                      borderBottomLeftRadius: isMine ? 15 : 4,
                      paddingHorizontal: 13,
                      paddingVertical: 9,
                    }}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.bodyRegular,
                        fontSize: 13.5,
                        lineHeight: 19,
                        color: isMine ? tokens.accentInk : tokens.inkPrimary,
                        flexShrink: 1,
                      }}
                    >
                      {item.body}
                    </Text>
                    {canDelete ? (
                      <Pressable
                        onPress={() => void handleDelete(item)}
                        hitSlop={8}
                        accessibilityLabel="Delete message"
                        style={{ opacity: 0.7, paddingLeft: 4 }}
                      >
                        <Trash2
                          size={12}
                          color={
                            isMine ? tokens.accentInk : tokens.inkMuted
                          }
                        />
                      </Pressable>
                    ) : null}
                  </View>
                </View>
              );
            }}
          />
        )}

        {/* Composer */}
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'flex-end',
            gap: 8,
            paddingHorizontal: 12,
            paddingVertical: 10,
            backgroundColor: tokens.surface,
            borderTopWidth: 1,
            borderTopColor: tokens.divider,
          }}
        >
          <TextInput
            value={draft}
            onChangeText={setDraft}
            placeholder={
              activeRoomId
                ? 'Message room members...'
                : 'Join a class room to chat'
            }
            placeholderTextColor={tokens.inkMuted}
            editable={Boolean(activeRoomId) && !sending}
            multiline
            maxLength={2000}
            onKeyPress={(e) => {
              if (
                Platform.OS === 'web' &&
                e.nativeEvent.key === 'Enter' &&
                !(e.nativeEvent as unknown as { shiftKey?: boolean }).shiftKey
              ) {
                e.preventDefault?.();
                void handleSend();
              }
            }}
            style={{
              flex: 1,
              minHeight: 42,
              maxHeight: 110,
              backgroundColor: tokens.inputFill,
              borderRadius: 14,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              paddingHorizontal: 13,
              paddingVertical: 9,
              fontFamily: fonts.bodyRegular,
              fontSize: 13.5,
              color: tokens.inkPrimary,
            }}
          />
          <Pressable
            onPress={() => void handleSend()}
            disabled={!draft.trim() || !activeRoomId || sending}
            accessibilityLabel="Send message"
            style={({ pressed }) => ({
              width: 42,
              height: 42,
              borderRadius: 14,
              backgroundColor:
                draft.trim() && activeRoomId ? tokens.accent : tokens.chipFill,
              alignItems: 'center',
              justifyContent: 'center',
              opacity: pressed ? 0.82 : 1,
            })}
          >
            {sending ? (
              <ActivityIndicator size="small" color={tokens.accentInk} />
            ) : (
              <Send
                size={17}
                color={
                  draft.trim() && activeRoomId
                    ? tokens.accentInk
                    : tokens.inkMuted
                }
              />
            )}
          </Pressable>
        </View>
      </KeyboardAvoidingView>

      <Modal
        visible={resetConfirmOpen}
        transparent
        animationType="fade"
        statusBarTranslucent
        onRequestClose={() => {
          if (!resetting) setResetConfirmOpen(false);
        }}
      >
        <View
          style={{
            flex: 1,
            backgroundColor: 'rgba(0,0,0,0.65)',
            alignItems: 'center',
            justifyContent: 'center',
            padding: 22,
          }}
        >
          <View
            style={{
              width: '100%',
              maxWidth: 360,
              backgroundColor: tokens.surface,
              borderRadius: 20,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              padding: 18,
              gap: 12,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.displayBold,
                fontSize: 16,
                color: tokens.inkPrimary,
              }}
            >
              Reset Room Chat?
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 13,
                color: tokens.inkSecondary,
                lineHeight: 19,
              }}
            >
              Clear all messages in {activeRoom?.roomName || 'this room'} for all members?
            </Text>
            <View style={{ flexDirection: 'row', gap: 10, marginTop: 4 }}>
              <Pressable
                onPress={() => setResetConfirmOpen(false)}
                disabled={resetting}
                style={({ pressed }) => ({
                  flex: 1,
                  height: 42,
                  borderRadius: 12,
                  backgroundColor: tokens.chipFill,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                  opacity: pressed || resetting ? 0.75 : 1,
                })}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13,
                    color: tokens.inkPrimary,
                  }}
                >
                  Cancel
                </Text>
              </Pressable>
              <Pressable
                onPress={() => void handleResetConversation()}
                disabled={resetting}
                style={({ pressed }) => ({
                  flex: 1,
                  height: 42,
                  borderRadius: 12,
                  backgroundColor: tokens.status.urgent.text,
                  alignItems: 'center',
                  justifyContent: 'center',
                  opacity: pressed || resetting ? 0.8 : 1,
                })}
              >
                {resetting ? (
                  <ActivityIndicator size="small" color="#FFFFFF" />
                ) : (
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 13,
                      color: '#FFFFFF',
                    }}
                  >
                    Reset Chat
                  </Text>
                )}
              </Pressable>
            </View>
          </View>
        </View>
      </Modal>
    </SafeAreaView>
  );
}
