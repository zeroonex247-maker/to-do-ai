import {
  dateRangeKeys,
  isoWeekday,
  monthKeyFromDateKey,
  shiftDateKey,
  todayDateKey,
  weekdayShortName,
} from "../utils/dates.js";
import { getEntitlements } from "./billingService.js";
import { uid } from "../utils/crypto.js";
import { HttpError } from "../utils/http.js";

function computeStreaks(today, activeDateSet, frozenDateSet) {
  // Current streak: count backwards from today (if today isn't completed yet, allow streak from yesterday)
  let current = 0;
  let cursor = activeDateSet.has(today) || frozenDateSet.has(today) ? today : shiftDateKey(today, -1);

  while (activeDateSet.has(cursor) || frozenDateSet.has(cursor)) {
    // Only count active days or frozen bridge days toward maintaining streak
    // Frozen days preserve streak without inflating completed-day count? Keep it intuitive: freeze keeps streak alive.
    current += 1;
    cursor = shiftDateKey(cursor, -1);
  }

  // Longest streak across all recorded dates
  const allDates = Array.from(new Set([...activeDateSet, ...frozenDateSet])).sort();
  let longest = 0;
  let run = 0;
  let prev = null;
  for (const key of allDates) {
    if (prev && shiftDateKey(prev, 1) === key) {
      run += 1;
    } else {
      run = 1;
    }
    if (run > longest) longest = run;
    prev = key;
  }

  return { currentStreak: current, longestStreak: Math.max(longest, current) };
}

export function getConsistencySummary(db, user, requestedDays = null) {
  const entitlements = getEntitlements(db, user.id);
  const maxDays = entitlements.limits.heatmapDays;
  const days = Math.max(7, Math.min(maxDays, requestedDays ? Number(requestedDays) : maxDays));
  const today = todayDateKey(user.timezone);
  const startKey = shiftDateKey(today, -(days - 1));

  const completionRows = db
    .prepare(
      `SELECT date_key, entity_type, COUNT(*) as cnt, SUM(duration_minutes) as mins
       FROM completion_events
       WHERE user_id = ?
       GROUP BY date_key, entity_type`
    )
    .all(user.id);

  const byDateTotal = new Map();
  const byDateTasks = new Map();
  const byDateHabits = new Map();
  const byDateFocusMins = new Map();
  const activeDateSet = new Set();

  for (const r of completionRows) {
    if (r.entity_type === "focus") {
      byDateFocusMins.set(r.date_key, (byDateFocusMins.get(r.date_key) || 0) + Number(r.mins || 0));
      continue;
    }
    const count = Number(r.cnt || 0);
    byDateTotal.set(r.date_key, (byDateTotal.get(r.date_key) || 0) + count);
    if (r.entity_type === "task") {
      byDateTasks.set(r.date_key, (byDateTasks.get(r.date_key) || 0) + count);
    } else if (r.entity_type === "habit") {
      byDateHabits.set(r.date_key, (byDateHabits.get(r.date_key) || 0) + count);
    }
    if (count > 0) activeDateSet.add(r.date_key);
  }

  const freezeRows = db
    .prepare(`SELECT date_key, month_key FROM streak_freezes WHERE user_id = ?`)
    .all(user.id);
  const frozenDateSet = new Set(freezeRows.map((f) => f.date_key));
  const currentMonth = monthKeyFromDateKey(today);
  const freezesUsedThisMonth = freezeRows.filter((f) => f.month_key === currentMonth).length;
  const freezesAllowed = entitlements.limits.monthlyStreakFreezes;

  const { currentStreak, longestStreak } = computeStreaks(today, activeDateSet, frozenDateSet);

  const heatmap = dateRangeKeys(today, days).map((dateKey) => {
    const count = byDateTotal.get(dateKey) || 0;
    const frozen = frozenDateSet.has(dateKey);
    const goalMet = count >= user.daily_goal;
    let level = 0;
    if (frozen && count === 0) level = -1; // freeze day marker
    else if (count >= user.daily_goal + 2) level = 4;
    else if (count >= user.daily_goal) level = 3;
    else if (count >= Math.max(1, Math.ceil(user.daily_goal / 2))) level = 2;
    else if (count >= 1) level = 1;

    return {
      dateKey,
      count,
      tasks: byDateTasks.get(dateKey) || 0,
      habits: byDateHabits.get(dateKey) || 0,
      focusMinutes: byDateFocusMins.get(dateKey) || 0,
      frozen,
      goalMet,
      level,
    };
  });

  // Last 7 days trend & weekly consistency score
  const last7Keys = dateRangeKeys(today, 7);
  const weeklyBars = last7Keys.map((dateKey) => ({
    dateKey,
    day: weekdayShortName(dateKey),
    count: byDateTotal.get(dateKey) || 0,
    goalMet: (byDateTotal.get(dateKey) || 0) >= user.daily_goal,
    frozen: frozenDateSet.has(dateKey),
  }));
  const consistentDaysLast7 = weeklyBars.filter(
    (d) => d.count > 0 || d.frozen
  ).length;
  const weeklyConsistencyPct = Math.round((consistentDaysLast7 / 7) * 100);

  // Best weekday insight
  const weekdayTotals = [0, 0, 0, 0, 0, 0, 0];
  for (const [key, cnt] of byDateTotal) {
    if (key >= startKey) {
      weekdayTotals[isoWeekday(key) - 1] += cnt;
    }
  }
  const dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
  let bestDayIdx = 0;
  for (let i = 1; i < 7; i += 1) {
    if (weekdayTotals[i] > weekdayTotals[bestDayIdx]) bestDayIdx = i;
  }

  const totalCompletedTasks = db
    .prepare(`SELECT COUNT(*) as cnt FROM tasks WHERE user_id = ? AND completed = 1 AND deleted_at IS NULL`)
    .get(user.id).cnt;
  const totalFocusMinutes = db
    .prepare(
      `SELECT COALESCE(SUM(duration_minutes), 0) as mins FROM completion_events WHERE user_id = ? AND entity_type = 'focus'`
    )
    .get(user.id).mins;

  return {
    todayKey: today,
    dailyGoal: user.daily_goal,
    completedToday: byDateTotal.get(today) || 0,
    currentStreak,
    longestStreak,
    weeklyConsistencyPct,
    consistentDaysLast7,
    totalCompletedTasks: Number(totalCompletedTasks),
    totalFocusMinutes: Number(totalFocusMinutes),
    bestDay: weekdayTotals[bestDayIdx] > 0 ? dayNames[bestDayIdx] : null,
    freezes: {
      usedThisMonth: freezesUsedThisMonth,
      allowedPerMonth: freezesAllowed,
      remainingThisMonth: Math.max(0, freezesAllowed - freezesUsedThisMonth),
      todayFrozen: frozenDateSet.has(today),
    },
    heatmapDaysReturned: days,
    isPro: entitlements.isPro,
    weeklyBars,
    heatmap,
  };
}

export function applyStreakFreeze(db, user, requestedDateKey) {
  const entitlements = getEntitlements(db, user.id);
  const targetDate = requestedDateKey || todayDateKey(user.timezone);
  const monthKey = monthKeyFromDateKey(targetDate);

  const alreadyFrozen = db
    .prepare(`SELECT id FROM streak_freezes WHERE user_id = ? AND date_key = ?`)
    .get(user.id, targetDate);
  if (alreadyFrozen) {
    return getConsistencySummary(db, user);
  }

  const usedCount = db
    .prepare(`SELECT COUNT(*) as cnt FROM streak_freezes WHERE user_id = ? AND month_key = ?`)
    .get(user.id, monthKey).cnt;
  const allowed = entitlements.limits.monthlyStreakFreezes;

  if (usedCount >= allowed) {
    throw new HttpError(
      403,
      "FREEZE_LIMIT_REACHED",
      entitlements.isPro
        ? `You have used all ${allowed} streak freezes this month.`
        : `Free accounts include ${allowed} streak freeze per month. Upgrade to Pro for 3 per month.`
    );
  }

  db.prepare(
    `INSERT INTO streak_freezes (id, user_id, date_key, month_key, created_at)
     VALUES (?, ?, ?, ?, ?)`
  ).run(uid("frz"), user.id, targetDate, monthKey, new Date().toISOString());

  return getConsistencySummary(db, user);
}

export function listHabitsWithStats(db, user) {
  const today = todayDateKey(user.timezone);
  const habits = db
    .prepare(`SELECT * FROM habits WHERE user_id = ? AND archived = 0 ORDER BY created_at ASC`)
    .all(user.id);

  const logs = db
    .prepare(`SELECT habit_id, date_key, count FROM habit_logs WHERE user_id = ?`)
    .all(user.id);

  const logsByHabit = new Map();
  for (const log of logs) {
    if (!logsByHabit.has(log.habit_id)) logsByHabit.set(log.habit_id, new Map());
    logsByHabit.get(log.habit_id).set(log.date_key, Number(log.count));
  }

  const last7 = dateRangeKeys(today, 7);

  return habits.map((h) => {
    const map = logsByHabit.get(h.id) || new Map();
    const completedTodayCount = map.get(today) || 0;
    const completedToday = completedTodayCount >= h.target_per_day;
    let streak = 0;
    let cursor = completedToday ? today : shiftDateKey(today, -1);
    while ((map.get(cursor) || 0) >= h.target_per_day) {
      streak += 1;
      cursor = shiftDateKey(cursor, -1);
    }

    return {
      id: h.id,
      title: h.title,
      color: h.color,
      icon: h.icon,
      frequency: h.frequency,
      targetDays: JSON.parse(h.target_days_json || "[1,2,3,4,5,6,7]"),
      targetPerDay: h.target_per_day,
      reminderTime: h.reminder_time,
      completedToday,
      todayCount: completedTodayCount,
      streak,
      last7: last7.map((d) => ({
        dateKey: d,
        done: (map.get(d) || 0) >= h.target_per_day,
      })),
    };
  });
}
