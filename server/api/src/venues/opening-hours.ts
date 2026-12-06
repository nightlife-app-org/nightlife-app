export interface OpeningWindow {
  dayOfWeek: number;
  opensAt: string;
  closesAt: string;
}

const minutes = (hhmm: string) => {
  const [h, m] = hhmm.split(':').map(Number);
  return h * 60 + m;
};

/** Local weekday (0 = Sunday) and minute-of-day for `now` in `timeZone`. */
function localClock(now: Date, timeZone: string) {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone,
    weekday: 'short',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(now);
  const get = (t: string) => parts.find((p) => p.type === t)?.value ?? '';
  const day = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'].indexOf(
    get('weekday'),
  );
  return { day, minute: Number(get('hour')) * 60 + Number(get('minute')) };
}

/**
 * True when `now` falls in any window. A window whose close time is at or
 * before its open time runs past midnight into the next day.
 */
export function isOpenAt(
  windows: OpeningWindow[],
  timeZone: string,
  now: Date = new Date(),
): boolean {
  const { day, minute } = localClock(now, timeZone);
  const yesterday = (day + 6) % 7;
  return windows.some((w) => {
    const open = minutes(w.opensAt);
    const close = minutes(w.closesAt);
    const overnight = close <= open;
    if (w.dayOfWeek === day) {
      return overnight ? minute >= open : minute >= open && minute < close;
    }
    return overnight && w.dayOfWeek === yesterday && minute < close;
  });
}
