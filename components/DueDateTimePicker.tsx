import React, { useEffect, useMemo, useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import {
  CalendarDays,
  ChevronLeft,
  ChevronRight,
  Clock,
  Minus,
  Plus,
} from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';
import { formatRemainingDetailed } from '@/utils/time';

const WEEKDAYS = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'] as const;
const MONTH_NAMES = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
] as const;

const TIME_PRESETS = [
  { label: '9:00 AM', hour24: 9, minute: 0 },
  { label: '1:00 PM', hour24: 13, minute: 0 },
  { label: '5:00 PM', hour24: 17, minute: 0 },
  { label: '11:59 PM', hour24: 23, minute: 59 },
] as const;

interface DueDateTimePickerProps {
  valueMs: number;
  onChangeMs: (nextMs: number) => void;
  label?: string;
}

export function DueDateTimePicker({
  valueMs,
  onChangeMs,
  label = 'Due Date & Time (Calendar)',
}: DueDateTimePickerProps) {
  const { tokens } = useApp();
  const [nowMs, setNowMs] = useState(() => Date.now());

  useEffect(() => {
    const id = setInterval(() => setNowMs(Date.now()), 15_000);
    return () => clearInterval(id);
  }, []);

  const selectedDate = useMemo(() => new Date(valueMs), [valueMs]);
  const [viewYear, setViewYear] = useState(() => selectedDate.getFullYear());
  const [viewMonth, setViewMonth] = useState(() => selectedDate.getMonth());

  useEffect(() => {
    setViewYear(selectedDate.getFullYear());
    setViewMonth(selectedDate.getMonth());
  }, [selectedDate]);

  const today = useMemo(() => new Date(nowMs), [nowMs]);
  const todayStartMs = useMemo(
    () =>
      new Date(
        today.getFullYear(),
        today.getMonth(),
        today.getDate()
      ).getTime(),
    [today]
  );

  const selectedYear = selectedDate.getFullYear();
  const selectedMonth = selectedDate.getMonth();
  const selectedDay = selectedDate.getDate();
  const hour24 = selectedDate.getHours();
  const minute = selectedDate.getMinutes();
  const isPm = hour24 >= 12;
  const hour12 = hour24 % 12 === 0 ? 12 : hour24 % 12;

  const calendarCells = useMemo(() => {
    const firstWeekday = new Date(viewYear, viewMonth, 1).getDay();
    const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
    const cells: (number | null)[] = [];
    for (let i = 0; i < firstWeekday; i += 1) cells.push(null);
    for (let d = 1; d <= daysInMonth; d += 1) cells.push(d);
    while (cells.length % 7 !== 0) cells.push(null);
    return cells;
  }, [viewMonth, viewYear]);

  const updateParts = (
    nextYear: number,
    nextMonth: number,
    nextDay: number,
    nextHour24: number,
    nextMinute: number
  ) => {
    const next = new Date(
      nextYear,
      nextMonth,
      nextDay,
      nextHour24,
      nextMinute,
      0,
      0
    ).getTime();
    onChangeMs(next);
  };

  const shiftMonth = (delta: number) => {
    triggerSelectionHaptic();
    const d = new Date(viewYear, viewMonth + delta, 1);
    setViewYear(d.getFullYear());
    setViewMonth(d.getMonth());
  };

  const adjustHour12 = (delta: number) => {
    triggerSelectionHaptic();
    const nextHour24 = (hour24 + delta + 24) % 24;
    updateParts(selectedYear, selectedMonth, selectedDay, nextHour24, minute);
  };

  const adjustMinute = (delta: number) => {
    triggerSelectionHaptic();
    const nextMinute = (minute + delta + 60) % 60;
    updateParts(selectedYear, selectedMonth, selectedDay, hour24, nextMinute);
  };

  const toggleAmPm = (targetPm: boolean) => {
    triggerSelectionHaptic();
    if (targetPm === isPm) return;
    const nextHour24 = targetPm ? hour24 + 12 : hour24 - 12;
    updateParts(selectedYear, selectedMonth, selectedDay, nextHour24, minute);
  };

  const isFuture = valueMs > nowMs;
  const remainingLabel = formatRemainingDetailed(valueMs, nowMs);

  const formattedSelected = selectedDate.toLocaleString([], {
    weekday: 'short',
    day: 'numeric',
    month: 'short',
    year: 'numeric',
    hour: 'numeric',
    minute: '2-digit',
  });

  return (
    <View style={{ gap: 8 }}>
      <Text
        style={{
          fontFamily: fonts.bodyBold,
          fontSize: 12,
          color: tokens.inkSecondary,
        }}
      >
        {label}
      </Text>

      <View
        style={{
          backgroundColor: tokens.inputFill,
          borderRadius: 14,
          borderWidth: 1,
          borderColor: isFuture
            ? tokens.surfaceBorder
            : tokens.status.urgent.border,
          padding: 12,
          gap: 10,
        }}
      >
        {/* Selected Date + Auto-Calculated Time Remaining */}
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: 8,
            paddingBottom: 8,
            borderBottomWidth: 1,
            borderBottomColor: tokens.divider,
          }}
        >
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              gap: 6,
              flexShrink: 1,
            }}
          >
            <CalendarDays size={15} color={tokens.accent} />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 12.5,
                color: tokens.inkPrimary,
              }}
            >
              {formattedSelected}
            </Text>
          </View>

          <View
            style={{
              backgroundColor: isFuture
                ? tokens.accentSoft
                : tokens.status.urgent.bg,
              borderRadius: 999,
              borderWidth: 1,
              borderColor: isFuture
                ? tokens.accentBorder
                : tokens.status.urgent.border,
              paddingHorizontal: 9,
              paddingVertical: 3,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 11,
                color: isFuture ? tokens.accent : tokens.status.urgent.text,
              }}
            >
              {remainingLabel}
            </Text>
          </View>
        </View>

        {/* Calendar Month Navigation */}
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'space-between',
          }}
        >
          <Pressable
            onPress={() => shiftMonth(-1)}
            accessibilityLabel="Previous month"
            style={({ pressed }) => ({
              width: 32,
              height: 32,
              borderRadius: 9,
              backgroundColor: tokens.surface,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              alignItems: 'center',
              justifyContent: 'center',
              opacity: pressed ? 0.7 : 1,
            })}
          >
            <ChevronLeft size={16} color={tokens.inkPrimary} />
          </Pressable>

          <Text
            style={{
              fontFamily: fonts.displayBold,
              fontSize: 13.5,
              color: tokens.inkPrimary,
            }}
          >
            {MONTH_NAMES[viewMonth]} {viewYear}
          </Text>

          <Pressable
            onPress={() => shiftMonth(1)}
            accessibilityLabel="Next month"
            style={({ pressed }) => ({
              width: 32,
              height: 32,
              borderRadius: 9,
              backgroundColor: tokens.surface,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              alignItems: 'center',
              justifyContent: 'center',
              opacity: pressed ? 0.7 : 1,
            })}
          >
            <ChevronRight size={16} color={tokens.inkPrimary} />
          </Pressable>
        </View>

        {/* Weekday Labels */}
        <View style={{ flexDirection: 'row' }}>
          {WEEKDAYS.map((dayName) => (
            <View
              key={dayName}
              style={{ width: '14.285%', alignItems: 'center', paddingVertical: 2 }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 10,
                  color: tokens.inkMuted,
                }}
              >
                {dayName}
              </Text>
            </View>
          ))}
        </View>

        {/* Day Grid */}
        <View style={{ flexDirection: 'row', flexWrap: 'wrap' }}>
          {calendarCells.map((dayNum, idx) => {
            if (dayNum === null) {
              return (
                <View
                  key={`empty-${idx}`}
                  style={{ width: '14.285%', height: 36 }}
                />
              );
            }

            const cellMs = new Date(viewYear, viewMonth, dayNum).getTime();
            const isPastDay = cellMs < todayStartMs;
            const isToday = cellMs === todayStartMs;
            const isSelected =
              viewYear === selectedYear &&
              viewMonth === selectedMonth &&
              dayNum === selectedDay;

            return (
              <View
                key={`day-${viewYear}-${viewMonth}-${dayNum}`}
                style={{
                  width: '14.285%',
                  height: 36,
                  alignItems: 'center',
                  justifyContent: 'center',
                  padding: 1,
                }}
              >
                <Pressable
                  disabled={isPastDay}
                  onPress={() => {
                    triggerSelectionHaptic();
                    updateParts(viewYear, viewMonth, dayNum, hour24, minute);
                  }}
                  style={({ pressed }) => ({
                    width: 34,
                    height: 34,
                    borderRadius: 10,
                    alignItems: 'center',
                    justifyContent: 'center',
                    backgroundColor: isSelected
                      ? tokens.accent
                      : isToday
                        ? tokens.accentSoft
                        : 'transparent',
                    borderWidth: isToday && !isSelected ? 1 : 0,
                    borderColor: tokens.accentBorder,
                    opacity: isPastDay ? 0.28 : pressed ? 0.72 : 1,
                  })}
                >
                  <Text
                    style={{
                      fontFamily: isSelected ? fonts.bodyBold : fonts.bodyMedium,
                      fontSize: 12.5,
                      color: isSelected
                        ? tokens.accentInk
                        : isToday
                          ? tokens.accent
                          : tokens.inkPrimary,
                    }}
                  >
                    {dayNum}
                  </Text>
                </Pressable>
              </View>
            );
          })}
        </View>

        {/* Time Picker Row */}
        <View
          style={{
            borderTopWidth: 1,
            borderTopColor: tokens.divider,
            paddingTop: 10,
            gap: 8,
          }}
        >
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              flexWrap: 'wrap',
              gap: 8,
            }}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
              <Clock size={14} color={tokens.accent} />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                Time
              </Text>
            </View>

            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                gap: 6,
                flexWrap: 'wrap',
              }}
            >
              {/* Hour stepper */}
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  backgroundColor: tokens.surface,
                  borderRadius: 10,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  paddingHorizontal: 4,
                  height: 38,
                  gap: 4,
                }}
              >
                <Pressable
                  onPress={() => adjustHour12(-1)}
                  style={{ padding: 4 }}
                >
                  <Minus size={13} color={tokens.inkSecondary} />
                </Pressable>
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 13,
                    color: tokens.inkPrimary,
                    minWidth: 26,
                    textAlign: 'center',
                  }}
                >
                  {String(hour12).padStart(2, '0')}
                </Text>
                <Pressable
                  onPress={() => adjustHour12(1)}
                  style={{ padding: 4 }}
                >
                  <Plus size={13} color={tokens.inkSecondary} />
                </Pressable>
              </View>

              <Text
                style={{
                  fontFamily: fonts.displayBold,
                  fontSize: 14,
                  color: tokens.inkMuted,
                }}
              >
                :
              </Text>

              {/* Minute stepper */}
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  backgroundColor: tokens.surface,
                  borderRadius: 10,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  paddingHorizontal: 4,
                  height: 38,
                  gap: 4,
                }}
              >
                <Pressable
                  onPress={() => adjustMinute(-5)}
                  onLongPress={() => adjustMinute(-1)}
                  style={{ padding: 4 }}
                >
                  <Minus size={13} color={tokens.inkSecondary} />
                </Pressable>
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 13,
                    color: tokens.inkPrimary,
                    minWidth: 26,
                    textAlign: 'center',
                  }}
                >
                  {String(minute).padStart(2, '0')}
                </Text>
                <Pressable
                  onPress={() => adjustMinute(5)}
                  onLongPress={() => adjustMinute(1)}
                  style={{ padding: 4 }}
                >
                  <Plus size={13} color={tokens.inkSecondary} />
                </Pressable>
              </View>

              {/* AM / PM toggle */}
              <View
                style={{
                  flexDirection: 'row',
                  backgroundColor: tokens.surface,
                  borderRadius: 10,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  overflow: 'hidden',
                  height: 38,
                }}
              >
                {(['AM', 'PM'] as const).map((period) => {
                  const active = (period === 'PM') === isPm;
                  return (
                    <Pressable
                      key={period}
                      onPress={() => toggleAmPm(period === 'PM')}
                      style={{
                        paddingHorizontal: 10,
                        justifyContent: 'center',
                        backgroundColor: active ? tokens.accent : 'transparent',
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 11.5,
                          color: active ? tokens.accentInk : tokens.inkSecondary,
                        }}
                      >
                        {period}
                      </Text>
                    </Pressable>
                  );
                })}
              </View>
            </View>
          </View>

          {/* Quick time presets */}
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
            {TIME_PRESETS.map((preset) => {
              const active =
                hour24 === preset.hour24 && minute === preset.minute;
              return (
                <Pressable
                  key={preset.label}
                  onPress={() => {
                    triggerSelectionHaptic();
                    updateParts(
                      selectedYear,
                      selectedMonth,
                      selectedDay,
                      preset.hour24,
                      preset.minute
                    );
                  }}
                  style={{
                    paddingHorizontal: 9,
                    paddingVertical: 5,
                    borderRadius: 8,
                    backgroundColor: active
                      ? tokens.accentSoft
                      : tokens.surface,
                    borderWidth: 1,
                    borderColor: active
                      ? tokens.accentBorder
                      : tokens.surfaceBorder,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11,
                      color: active ? tokens.accent : tokens.inkSecondary,
                    }}
                  >
                    {preset.label}
                  </Text>
                </Pressable>
              );
            })}
          </View>
        </View>
      </View>
    </View>
  );
}
