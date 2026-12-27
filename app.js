/* ==========================================================================
   To-Do AI — Application State, Smart Quick-Add Parser & UI Renderer
   ========================================================================== */

(function () {
  "use strict";

  const STORAGE_KEY = "todo_ai_state_v1";
  const RING_CIRCUMFERENCE = 2 * Math.PI * 16; // r = 16 -> ~100.53

  const LIST_COLORS = [
    "#C84B31", // Terracotta
    "#3A7D5C", // Sage
    "#B7791F", // Ochre
    "#3B6E8C", // Slate Blue
    "#8C5A4A", // Umber
    "#6B7280", // Warm Gray
  ];

  const DEFAULT_LISTS = [
    { id: "inbox", name: "Inbox", color: "#6B7280", system: true },
    { id: "personal", name: "Personal", color: "#3A7D5C", system: false },
    { id: "work", name: "Work", color: "#C84B31", system: false },
    { id: "study", name: "Study", color: "#3B6E8C", system: false },
  ];

  // ========================================================================
  // Date Utilities (Local timezone safe)
  // ========================================================================
  function toDateKey(date) {
    const y = date.getFullYear();
    const m = String(date.getMonth() + 1).padStart(2, "0");
    const d = String(date.getDate()).padStart(2, "0");
    return `${y}-${m}-${d}`;
  }

  function todayKey() {
    return toDateKey(new Date());
  }

  function offsetDateKey(days) {
    const d = new Date();
    d.setHours(12, 0, 0, 0);
    d.setDate(d.getDate() + days);
    return toDateKey(d);
  }

  function parseDateKey(key) {
    if (!key || !/^\d{4}-\d{2}-\d{2}$/.test(key)) return null;
    const [y, m, d] = key.split("-").map(Number);
    return new Date(y, m - 1, d, 12, 0, 0, 0);
  }

  function formatDueLabel(key, time) {
    if (!key) return "";
    const today = todayKey();
    const tomorrow = offsetDateKey(1);
    const yesterday = offsetDateKey(-1);

    let label;
    if (key === today) label = "Today";
    else if (key === tomorrow) label = "Tomorrow";
    else if (key === yesterday) label = "Yesterday";
    else {
      const dt = parseDateKey(key);
      if (!dt) return key;
      const sameYear = dt.getFullYear() === new Date().getFullYear();
      label = dt.toLocaleDateString(undefined, {
        weekday: "short",
        month: "short",
        day: "numeric",
        ...(sameYear ? {} : { year: "numeric" }),
      });
    }

    if (time) {
      label += ` · ${formatTime12(time)}`;
    }
    return label;
  }

  function formatTime12(hhmm) {
    if (!hhmm || !/^\d{2}:\d{2}$/.test(hhmm)) return "";
    const [h, m] = hhmm.split(":").map(Number);
    const period = h >= 12 ? "PM" : "AM";
    const h12 = h % 12 || 12;
    return m === 0 ? `${h12} ${period}` : `${h12}:${String(m).padStart(2, "0")} ${period}`;
  }

  function formatTimestamp(iso) {
    if (!iso) return "";
    const dt = new Date(iso);
    if (Number.isNaN(dt.getTime())) return "";
    return dt.toLocaleString(undefined, {
      month: "short",
      day: "numeric",
      hour: "numeric",
      minute: "2-digit",
    });
  }

  function uid(prefix = "t") {
    return `${prefix}_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 7)}`;
  }

  // ========================================================================
  // Smart Quick-Add Natural Language Parser
  // Supports: !high / !med / !low / !p1 / !p2 / !p3, #listname,
  //           today, tomorrow, next week, weekday names, times like 4pm / 14:30
  // ========================================================================
  const WEEKDAYS = {
    sunday: 0, sun: 0,
    monday: 1, mon: 1,
    tuesday: 2, tue: 2, tues: 2,
    wednesday: 3, wed: 3,
    thursday: 4, thu: 4, thurs: 4,
    friday: 5, fri: 5,
    saturday: 6, sat: 6,
  };

  function nextWeekdayKey(targetDay) {
    const now = new Date();
    now.setHours(12, 0, 0, 0);
    let diff = (targetDay - now.getDay() + 7) % 7;
    if (diff === 0) diff = 7;
    now.setDate(now.getDate() + diff);
    return toDateKey(now);
  }

  function smartParseInput(rawText) {
    let text = rawText;
    const result = {
      title: "",
      priority: null,
      dueDate: null,
      dueTime: null,
      listId: null,
      important: false,
      tokens: [],
    };

    // Priority: !high, !med, !medium, !low, !p1, !p2, !p3
    text = text.replace(/(?:^|\s)!(high|med|medium|low|p1|p2|p3)(?=\s|$)/gi, (match, token) => {
      const t = token.toLowerCase();
      if (t === "high" || t === "p1") result.priority = "high";
      else if (t === "med" || t === "medium" || t === "p2") result.priority = "medium";
      else if (t === "low" || t === "p3") result.priority = "low";
      result.tokens.push(`Priority: ${result.priority}`);
      return " ";
    });

    // Important marker: *star or !important
    text = text.replace(/(?:^|\s)(!important|!star)(?=\s|$)/gi, () => {
      result.important = true;
      result.tokens.push("Important");
      return " ";
    });

    // List tag: #work, #personal, etc.
    text = text.replace(/(?:^|\s)#([a-z0-9_-]+)(?=\s|$)/gi, (match, name) => {
      const found = state.lists.find(
        (l) => l.name.toLowerCase() === name.toLowerCase() || l.id.toLowerCase() === name.toLowerCase()
      );
      if (found) {
        result.listId = found.id;
        result.tokens.push(`List: ${found.name}`);
        return " ";
      }
      return match;
    });

    // Relative dates
    text = text.replace(/(?:^|\s)(next\s+week|tomorrow|tmr|today|tod)(?=\s|$)/gi, (match, phrase) => {
      const p = phrase.toLowerCase().replace(/\s+/g, " ");
      if (p === "today" || p === "tod") {
        result.dueDate = todayKey();
        result.tokens.push("Due: Today");
      } else if (p === "tomorrow" || p === "tmr") {
        result.dueDate = offsetDateKey(1);
        result.tokens.push("Due: Tomorrow");
      } else if (p === "next week") {
        result.dueDate = offsetDateKey(7);
        result.tokens.push("Due: Next week");
      }
      return " ";
    });

    // Weekday names (only if no date detected yet)
    if (!result.dueDate) {
      text = text.replace(
        /(?:^|\s)(?:on\s+)?(monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tue|tues|wed|thu|thurs|fri|sat|sun)(?=\s|$)/i,
        (match, day) => {
          const idx = WEEKDAYS[day.toLowerCase()];
          if (idx !== undefined) {
            result.dueDate = nextWeekdayKey(idx);
            result.tokens.push(`Due: ${formatDueLabel(result.dueDate)}`);
            return " ";
          }
          return match;
        }
      );
    }

    // Time: 4pm, 4:30pm, 14:30, at 9am
    text = text.replace(/(?:^|\s)(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)(?=\s|$)/i, (match, hh, mm, ampm) => {
      let h = Number(hh);
      const m = mm ? Number(mm) : 0;
      if (h < 1 || h > 12 || m > 59) return match;
      const isPm = ampm.toLowerCase() === "pm";
      if (isPm && h !== 12) h += 12;
      if (!isPm && h === 12) h = 0;
      result.dueTime = `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}`;
      result.tokens.push(`Time: ${formatTime12(result.dueTime)}`);
      return " ";
    });

    if (!result.dueTime) {
      text = text.replace(/(?:^|\s)(?:at\s+)?([01]?\d|2[0-3]):([0-5]\d)(?=\s|$)/i, (match, hh, mm) => {
        result.dueTime = `${String(Number(hh)).padStart(2, "0")}:${mm}`;
        result.tokens.push(`Time: ${formatTime12(result.dueTime)}`);
        return " ";
      });
    }

    result.title = text.replace(/\s{2,}/g, " ").trim();
    return result;
  }

  // ========================================================================
  // Default Seed State
  // ========================================================================
  function createSeedState() {
    const now = new Date().toISOString();
    const today = todayKey();
    const tomorrow = offsetDateKey(1);
    const inThreeDays = offsetDateKey(3);

    return {
      theme: "light",
      activeView: "today",
      statusFilter: "all",
      sortBy: "manual",
      lists: DEFAULT_LISTS.map((l) => ({ ...l })),
      tasks: [
        {
          id: uid("t"),
          title: "Plan weekly priorities and top three goals",
          notes: "Keep the week focused—pick one deep-work milestone for each day.",
          completed: false,
          important: true,
          priority: "high",
          dueDate: today,
          dueTime: "09:30",
          listId: "work",
          subtasks: [
            { id: uid("s"), title: "Review last week's open tasks", completed: true },
            { id: uid("s"), title: "Block two focus sessions on calendar", completed: false },
          ],
          order: 0,
          createdAt: now,
          updatedAt: now,
        },
        {
          id: uid("t"),
          title: "Try smart quick-add: type \"Read chapter 4 tomorrow !low #study\"",
          notes: "Supports !high / !med / !low, #list tags, today, tomorrow, weekday names, and times like 4pm.",
          completed: false,
          important: false,
          priority: "medium",
          dueDate: today,
          dueTime: "",
          listId: "inbox",
          subtasks: [],
          order: 1,
          createdAt: now,
          updatedAt: now,
        },
        {
          id: uid("t"),
          title: "Morning walk & pick up coffee beans",
          notes: "Medium roast whole beans from the neighborhood roaster.",
          completed: true,
          important: false,
          priority: "low",
          dueDate: today,
          dueTime: "07:30",
          listId: "personal",
          subtasks: [],
          order: 2,
          createdAt: now,
          updatedAt: now,
        },
        {
          id: uid("t"),
          title: "Draft project README and polish screenshots",
          notes: "Highlight keyboard shortcuts and offline local storage support.",
          completed: false,
          important: true,
          priority: "high",
          dueDate: tomorrow,
          dueTime: "16:00",
          listId: "work",
          subtasks: [
            { id: uid("s"), title: "List smart quick-add examples", completed: false },
            { id: uid("s"), title: "Verify mobile responsive layout", completed: false },
          ],
          order: 3,
          createdAt: now,
          updatedAt: now,
        },
        {
          id: uid("t"),
          title: "Summarize notes from design systems article",
          notes: "",
          completed: false,
          important: false,
          priority: "low",
          dueDate: inThreeDays,
          dueTime: "",
          listId: "study",
          subtasks: [],
          order: 4,
          createdAt: now,
          updatedAt: now,
        },
      ],
    };
  }

  // ========================================================================
  // Persistence
  // ========================================================================
  function loadState() {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (!raw) return createSeedState();
      const parsed = JSON.parse(raw);
      if (!parsed || !Array.isArray(parsed.tasks) || !Array.isArray(parsed.lists)) {
        return createSeedState();
      }
      return {
        theme: parsed.theme === "dark" ? "dark" : "light",
        activeView: parsed.activeView || "today",
        statusFilter: parsed.statusFilter || "all",
        sortBy: parsed.sortBy || "manual",
        lists: parsed.lists.length ? parsed.lists : DEFAULT_LISTS.map((l) => ({ ...l })),
        tasks: parsed.tasks,
      };
    } catch {
      return createSeedState();
    }
  }

  let state = loadState();
  let searchQuery = "";
  let selectedTaskId = null;
  let newListColor = LIST_COLORS[0];
  let draggedTaskId = null;
  let undoTimer = null;

  function saveState() {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch {
      showToast("Could not save changes to local storage.");
    }
  }

  // ========================================================================
  // DOM References
  // ========================================================================
  const el = {
    sidebar: document.getElementById("sidebar"),
    sidebarBackdrop: document.getElementById("sidebar-backdrop"),
    mobileMenuBtn: document.getElementById("mobile-menu-btn"),
    sidebarCloseBtn: document.getElementById("sidebar-close-btn"),

    smartViewsList: document.getElementById("smart-views-list"),
    customListsNav: document.getElementById("custom-lists-nav"),
    addListToggleBtn: document.getElementById("add-list-toggle-btn"),
    newListForm: document.getElementById("new-list-form"),
    newListInput: document.getElementById("new-list-input"),
    newListColors: document.getElementById("new-list-colors"),
    newListCancelBtn: document.getElementById("new-list-cancel-btn"),

    countToday: document.getElementById("count-today"),
    countUpcoming: document.getElementById("count-upcoming"),
    countImportant: document.getElementById("count-important"),
    countAll: document.getElementById("count-all"),
    countCompleted: document.getElementById("count-completed"),

    themeToggleBtn: document.getElementById("theme-toggle-btn"),
    themeIconSun: document.getElementById("theme-icon-sun"),
    themeIconMoon: document.getElementById("theme-icon-moon"),
    themeLabel: document.getElementById("theme-label"),
    exportBtn: document.getElementById("export-btn"),
    importBtn: document.getElementById("import-btn"),
    importFileInput: document.getElementById("import-file-input"),

    viewTitle: document.getElementById("view-title"),
    viewSubtitle: document.getElementById("view-subtitle"),
    progressRingFill: document.getElementById("progress-ring-fill"),
    progressRatio: document.getElementById("progress-ratio"),

    composerForm: document.getElementById("task-composer-form"),
    taskTitleInput: document.getElementById("task-title-input"),
    smartPreview: document.getElementById("smart-parse-preview"),
    composerDateInput: document.getElementById("composer-date-input"),
    quickDateToday: document.getElementById("quick-date-today"),
    quickDateTomorrow: document.getElementById("quick-date-tomorrow"),
    composerPrioritySelect: document.getElementById("composer-priority-select"),
    composerPriorityDot: document.getElementById("composer-priority-dot"),
    composerListSelect: document.getElementById("composer-list-select"),
    composerExpandNotesBtn: document.getElementById("composer-expand-notes-btn"),
    composerNotesWrap: document.getElementById("composer-notes-wrap"),
    composerNotesInput: document.getElementById("composer-notes-input"),

    searchInput: document.getElementById("search-input"),
    sortSelect: document.getElementById("sort-select"),
    clearCompletedBtn: document.getElementById("clear-completed-btn"),
    statusButtons: document.querySelectorAll(".seg-btn[data-status]"),

    taskList: document.getElementById("task-list"),
    emptyState: document.getElementById("empty-state"),
    emptyTitle: document.getElementById("empty-title"),
    emptyDescription: document.getElementById("empty-description"),

    drawerBackdrop: document.getElementById("drawer-backdrop"),
    drawer: document.getElementById("task-drawer"),
    drawerCloseBtn: document.getElementById("drawer-close-btn"),
    drawerToggleComplete: document.getElementById("drawer-toggle-complete"),
    drawerTitleInput: document.getElementById("drawer-title-input"),
    drawerStarBtn: document.getElementById("drawer-star-btn"),
    drawerDateInput: document.getElementById("drawer-date-input"),
    drawerTimeInput: document.getElementById("drawer-time-input"),
    drawerPrioritySelect: document.getElementById("drawer-priority-select"),
    drawerListSelect: document.getElementById("drawer-list-select"),
    drawerNotesInput: document.getElementById("drawer-notes-input"),
    drawerSubtasksCount: document.getElementById("drawer-subtasks-count"),
    drawerSubtasksList: document.getElementById("drawer-subtasks-list"),
    drawerSubtaskInput: document.getElementById("drawer-subtask-input"),
    drawerSubtaskAddBtn: document.getElementById("drawer-subtask-add-btn"),
    drawerMetaTimestamps: document.getElementById("drawer-meta-timestamps"),
    drawerDeleteBtn: document.getElementById("drawer-delete-btn"),
    drawerSaveBtn: document.getElementById("drawer-save-btn"),

    toastContainer: document.getElementById("toast-container"),
  };

  // ========================================================================
  // Helpers
  // ========================================================================
  function escapeHtml(str) {
    return String(str ?? "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
  }

  function getListById(id) {
    return state.lists.find((l) => l.id === id) || state.lists[0];
  }

  function isViewList(view) {
    return view.startsWith("list:");
  }

  function getActiveListId() {
    return isViewList(state.activeView) ? state.activeView.slice(5) : null;
  }

  function taskMatchesView(task, view) {
    const today = todayKey();
    if (view === "today") {
      return Boolean(task.dueDate && task.dueDate <= today);
    }
    if (view === "upcoming") {
      return Boolean(task.dueDate && task.dueDate > today && !task.completed);
    }
    if (view === "important") {
      return Boolean(task.important && !task.completed);
    }
    if (view === "completed") {
      return Boolean(task.completed);
    }
    if (view === "all") {
      return true;
    }
    if (isViewList(view)) {
      return task.listId === view.slice(5);
    }
    return true;
  }

  const PRIORITY_WEIGHT = { high: 0, medium: 1, low: 2 };

  function sortTasks(tasks) {
    const copy = [...tasks];
    switch (state.sortBy) {
      case "due":
        copy.sort((a, b) => {
          if (a.completed !== b.completed) return a.completed ? 1 : -1;
          const ad = a.dueDate || "9999-99-99";
          const bd = b.dueDate || "9999-99-99";
          if (ad !== bd) return ad.localeCompare(bd);
          const at = a.dueTime || "99:99";
          const bt = b.dueTime || "99:99";
          return at.localeCompare(bt);
        });
        break;
      case "priority":
        copy.sort((a, b) => {
          if (a.completed !== b.completed) return a.completed ? 1 : -1;
          const pa = PRIORITY_WEIGHT[a.priority] ?? 1;
          const pb = PRIORITY_WEIGHT[b.priority] ?? 1;
          if (pa !== pb) return pa - pb;
          if (a.important !== b.important) return a.important ? -1 : 1;
          return (a.order ?? 0) - (b.order ?? 0);
        });
        break;
      case "newest":
        copy.sort((a, b) => (b.createdAt || "").localeCompare(a.createdAt || ""));
        break;
      case "alpha":
        copy.sort((a, b) => a.title.localeCompare(b.title));
        break;
      case "manual":
      default:
        copy.sort((a, b) => {
          if (a.completed !== b.completed) return a.completed ? 1 : -1;
          return (a.order ?? 0) - (b.order ?? 0);
        });
        break;
    }
    return copy;
  }

  function applyTheme() {
    document.documentElement.setAttribute("data-theme", state.theme);
    const isDark = state.theme === "dark";
    el.themeIconSun.hidden = isDark;
    el.themeIconMoon.hidden = !isDark;
    el.themeLabel.textContent = isDark ? "Light" : "Dark";
  }

  // ========================================================================
  // Toast Notifications (with Undo)
  // ========================================================================
  function showToast(message, undoCallback = null) {
    clearTimeout(undoTimer);
    el.toastContainer.innerHTML = "";

    const toast = document.createElement("div");
    toast.className = "toast";

    const msg = document.createElement("span");
    msg.textContent = message;
    toast.appendChild(msg);

    if (typeof undoCallback === "function") {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = "toast-undo-btn";
      btn.id = "toast-undo-btn";
      btn.textContent = "Undo";
      btn.addEventListener("click", () => {
        undoCallback();
        el.toastContainer.innerHTML = "";
        clearTimeout(undoTimer);
      });
      toast.appendChild(btn);
    }

    el.toastContainer.appendChild(toast);
    undoTimer = setTimeout(() => {
      el.toastContainer.innerHTML = "";
    }, undoCallback ? 5000 : 2800);
  }

  // ========================================================================
  // Rendering
  // ========================================================================
  function render() {
    applyTheme();
    renderSidebar();
    renderHeader();
    renderListSelects();
    renderToolbar();
    renderTasks();
    if (selectedTaskId) {
      const stillExists = state.tasks.some((t) => t.id === selectedTaskId);
      if (stillExists) renderDrawerContent();
      else closeDrawer();
    }
  }

  function renderSidebar() {
    const today = todayKey();
    el.countToday.textContent = state.tasks.filter((t) => !t.completed && t.dueDate && t.dueDate <= today).length;
    el.countUpcoming.textContent = state.tasks.filter((t) => !t.completed && t.dueDate && t.dueDate > today).length;
    el.countImportant.textContent = state.tasks.filter((t) => !t.completed && t.important).length;
    el.countAll.textContent = state.tasks.filter((t) => !t.completed).length;
    el.countCompleted.textContent = state.tasks.filter((t) => t.completed).length;

    el.smartViewsList.querySelectorAll(".nav-item").forEach((btn) => {
      btn.classList.toggle("active", btn.dataset.view === state.activeView);
    });

    el.customListsNav.innerHTML = "";
    state.lists.forEach((list) => {
      const li = document.createElement("li");
      li.className = "nav-item-row";

      const viewKey = `list:${list.id}`;
      const count = state.tasks.filter((t) => !t.completed && t.listId === list.id).length;

      const btn = document.createElement("button");
      btn.type = "button";
      btn.id = `nav-list-${list.id}`;
      btn.className = `nav-item${state.activeView === viewKey ? " active" : ""}`;
      btn.innerHTML = `
        <span class="nav-item-main">
          <span class="list-dot" style="background:${escapeHtml(list.color)}"></span>
          <span>${escapeHtml(list.name)}</span>
        </span>
        <span class="nav-count">${count}</span>
      `;
      btn.addEventListener("click", () => setView(viewKey));
      li.appendChild(btn);

      if (!list.system) {
        const delBtn = document.createElement("button");
        delBtn.type = "button";
        delBtn.className = "list-delete-btn";
        delBtn.setAttribute("aria-label", `Delete list ${list.name}`);
        delBtn.innerHTML = `
          <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round">
            <path d="M18 6L6 18M6 6l12 12" />
          </svg>
        `;
        delBtn.addEventListener("click", (e) => {
          e.stopPropagation();
          deleteList(list.id);
        });
        li.appendChild(delBtn);
      }

      el.customListsNav.appendChild(li);
    });
  }

  function renderHeader() {
    const view = state.activeView;
    const nowFormatted = new Date().toLocaleDateString(undefined, {
      weekday: "long",
      month: "long",
      day: "numeric",
    });

    let title = "Today";
    let subtitle = nowFormatted;

    if (view === "today") {
      title = "Today";
      subtitle = nowFormatted;
    } else if (view === "upcoming") {
      title = "Upcoming";
      subtitle = "Scheduled for tomorrow and beyond";
    } else if (view === "important") {
      title = "Important";
      subtitle = "Starred tasks that need your focus";
    } else if (view === "all") {
      title = "All Tasks";
      subtitle = `${state.tasks.filter((t) => !t.completed).length} active across ${state.lists.length} lists`;
    } else if (view === "completed") {
      title = "Completed";
      subtitle = "Everything you have wrapped up";
    } else if (isViewList(view)) {
      const list = getListById(view.slice(5));
      title = list ? list.name : "List";
      subtitle = `${state.tasks.filter((t) => !t.completed && t.listId === list?.id).length} remaining`;
    }

    el.viewTitle.textContent = title;
    el.viewSubtitle.textContent = subtitle;

    const viewTasks = state.tasks.filter((t) => taskMatchesView(t, view));
    const total = viewTasks.length;
    const done = viewTasks.filter((t) => t.completed).length;
    const pct = total > 0 ? done / total : 0;

    el.progressRatio.textContent = `${done}/${total}`;
    el.progressRingFill.style.strokeDasharray = String(RING_CIRCUMFERENCE);
    el.progressRingFill.style.strokeDashoffset = String(RING_CIRCUMFERENCE * (1 - pct));
  }

  function renderListSelects() {
    const optionsHtml = state.lists
      .map((l) => `<option value="${escapeHtml(l.id)}">${escapeHtml(l.name)}</option>`)
      .join("");

    const prevComposer = el.composerListSelect.value;
    el.composerListSelect.innerHTML = optionsHtml;
    const activeListId = getActiveListId();
    if (activeListId && state.lists.some((l) => l.id === activeListId)) {
      el.composerListSelect.value = activeListId;
    } else if (state.lists.some((l) => l.id === prevComposer)) {
      el.composerListSelect.value = prevComposer;
    }

    const prevDrawer = el.drawerListSelect.value;
    el.drawerListSelect.innerHTML = optionsHtml;
    if (state.lists.some((l) => l.id === prevDrawer)) {
      el.drawerListSelect.value = prevDrawer;
    }
  }

  function renderToolbar() {
    el.statusButtons.forEach((btn) => {
      const active = btn.dataset.status === state.statusFilter;
      btn.classList.toggle("active", active);
      btn.setAttribute("aria-selected", String(active));
    });
    el.sortSelect.value = state.sortBy;

    const hasCompletedInView = state.tasks.some((t) => t.completed && taskMatchesView(t, state.activeView));
    el.clearCompletedBtn.hidden = !hasCompletedInView;
  }

  function getVisibleTasks() {
    const q = searchQuery.trim().toLowerCase();
    let list = state.tasks.filter((t) => taskMatchesView(t, state.activeView));

    if (state.activeView !== "completed") {
      if (state.statusFilter === "active") list = list.filter((t) => !t.completed);
      if (state.statusFilter === "completed") list = list.filter((t) => t.completed);
    }

    if (q) {
      list = list.filter((t) => {
        const listObj = getListById(t.listId);
        return (
          t.title.toLowerCase().includes(q) ||
          (t.notes && t.notes.toLowerCase().includes(q)) ||
          (listObj && listObj.name.toLowerCase().includes(q)) ||
          (t.subtasks || []).some((s) => s.title.toLowerCase().includes(q))
        );
      });
    }

    return sortTasks(list);
  }

  function renderTasks() {
    const tasks = getVisibleTasks();
    const today = todayKey();
    const manualSort = state.sortBy === "manual";

    el.taskList.innerHTML = "";

    if (tasks.length === 0) {
      el.emptyState.hidden = false;
      if (searchQuery.trim()) {
        el.emptyTitle.textContent = "No matching tasks";
        el.emptyDescription.textContent = `Nothing matched "${searchQuery.trim()}". Try a different keyword or clear search.`;
      } else if (state.activeView === "today") {
        el.emptyTitle.textContent = "All clear for today";
        el.emptyDescription.textContent = "Enjoy the calm, or add your next priority above.";
      } else if (state.activeView === "completed") {
        el.emptyTitle.textContent = "Nothing completed yet";
        el.emptyDescription.textContent = "Check off a task and it will appear here.";
      } else {
        el.emptyTitle.textContent = "No tasks here";
        el.emptyDescription.textContent = "Use the quick-add bar above to capture your first task.";
      }
      return;
    }

    el.emptyState.hidden = true;

    tasks.forEach((task) => {
      const li = document.createElement("li");
      li.className = `task-item${task.completed ? " completed" : ""}${manualSort ? "" : " manual-sort-off"}`;
      li.dataset.id = task.id;
      li.draggable = manualSort && !task.completed;

      // Drag handle
      const dragHandle = document.createElement("span");
      dragHandle.className = "drag-handle";
      dragHandle.title = "Drag to reorder";
      dragHandle.setAttribute("aria-hidden", "true");
      dragHandle.innerHTML = `
        <svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor">
          <circle cx="9" cy="6" r="1.7" /><circle cx="15" cy="6" r="1.7" />
          <circle cx="9" cy="12" r="1.7" /><circle cx="15" cy="12" r="1.7" />
          <circle cx="9" cy="18" r="1.7" /><circle cx="15" cy="18" r="1.7" />
        </svg>
      `;

      // Checkbox
      const checkBtn = document.createElement("button");
      checkBtn.type = "button";
      checkBtn.className = `checkbox-btn priority-${task.priority}${task.completed ? " checked" : ""}`;
      checkBtn.setAttribute("aria-label", task.completed ? `Mark "${task.title}" active` : `Complete "${task.title}"`);
      checkBtn.innerHTML = `
        <svg viewBox="0 0 16 16" fill="none">
          <path d="M3.5 8.5l3 3 6-6.5" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" />
        </svg>
      `;
      checkBtn.addEventListener("click", (e) => {
        e.stopPropagation();
        toggleTaskComplete(task.id);
      });

      // Body
      const body = document.createElement("div");
      body.className = "task-body";
      body.addEventListener("click", () => openDrawer(task.id));

      const title = document.createElement("p");
      title.className = "task-title";
      title.textContent = task.title;
      body.appendChild(title);

      if (task.notes) {
        const notes = document.createElement("p");
        notes.className = "task-notes-preview";
        notes.textContent = task.notes;
        body.appendChild(notes);
      }

      const meta = document.createElement("div");
      meta.className = "task-meta";

      if (task.dueDate) {
        const badge = document.createElement("span");
        const isOverdue = !task.completed && task.dueDate < today;
        const isToday = !task.completed && task.dueDate === today;
        badge.className = `meta-badge${isOverdue ? " overdue" : isToday ? " due-today" : ""}`;
        badge.innerHTML = `
          <svg width="11" height="11" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
            <rect x="3" y="4" width="18" height="18" rx="3" />
            <path d="M16 2v4M8 2v4M3 10h18" />
          </svg>
          <span>${escapeHtml(formatDueLabel(task.dueDate, task.dueTime))}</span>
        `;
        meta.appendChild(badge);
      }

      const listObj = getListById(task.listId);
      if (listObj && state.activeView !== `list:${listObj.id}`) {
        const listBadge = document.createElement("span");
        listBadge.className = "meta-badge";
        listBadge.innerHTML = `<span class="list-dot" style="background:${escapeHtml(listObj.color)};width:6px;height:6px;"></span><span>${escapeHtml(listObj.name)}</span>`;
        meta.appendChild(listBadge);
      }

      if (task.priority === "high") {
        const pBadge = document.createElement("span");
        pBadge.className = "meta-badge priority-high";
        pBadge.textContent = "High";
        meta.appendChild(pBadge);
      } else if (task.priority === "low") {
        const pBadge = document.createElement("span");
        pBadge.className = "meta-badge priority-low";
        pBadge.textContent = "Low";
        meta.appendChild(pBadge);
      }

      const subtasks = task.subtasks || [];
      if (subtasks.length > 0) {
        const doneCount = subtasks.filter((s) => s.completed).length;
        const subBadge = document.createElement("span");
        subBadge.className = "meta-badge";
        subBadge.innerHTML = `
          <svg width="11" height="11" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
            <path d="M9 11l3 3L22 4" /><path d="M21 12v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11" />
          </svg>
          <span>${doneCount}/${subtasks.length}</span>
        `;
        meta.appendChild(subBadge);
      }

      if (meta.children.length > 0) {
        body.appendChild(meta);
      }

      // Row Actions
      const actions = document.createElement("div");
      actions.className = "task-actions";

      const starBtn = document.createElement("button");
      starBtn.type = "button";
      starBtn.className = `star-btn${task.important ? " active" : ""}`;
      starBtn.setAttribute("aria-label", task.important ? "Remove from important" : "Mark as important");
      starBtn.innerHTML = `
        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round">
          <polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2" />
        </svg>
      `;
      starBtn.addEventListener("click", (e) => {
        e.stopPropagation();
        toggleTaskImportant(task.id);
      });

      const editBtn = document.createElement("button");
      editBtn.type = "button";
      editBtn.className = "row-action-btn";
      editBtn.title = "Details";
      editBtn.setAttribute("aria-label", `Edit "${task.title}"`);
      editBtn.innerHTML = `
        <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">
          <path d="M12 20h9" /><path d="M16.5 3.5a2.12 2.12 0 0 1 3 3L7 19l-4 1 1-4Z" />
        </svg>
      `;
      editBtn.addEventListener("click", (e) => {
        e.stopPropagation();
        openDrawer(task.id);
      });

      const delBtn = document.createElement("button");
      delBtn.type = "button";
      delBtn.className = "row-action-btn delete";
      delBtn.title = "Delete";
      delBtn.setAttribute("aria-label", `Delete "${task.title}"`);
      delBtn.innerHTML = `
        <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">
          <path d="M3 6h18M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6M10 11v6M14 11v6M9 6V4a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2" />
        </svg>
      `;
      delBtn.addEventListener("click", (e) => {
        e.stopPropagation();
        deleteTask(task.id);
      });

      actions.append(starBtn, editBtn, delBtn);
      li.append(dragHandle, checkBtn, body, actions);

      // Drag-and-drop handlers
      if (manualSort && !task.completed) {
        li.addEventListener("dragstart", (e) => {
          draggedTaskId = task.id;
          li.classList.add("dragging");
          e.dataTransfer.effectAllowed = "move";
          e.dataTransfer.setData("text/plain", task.id);
        });
        li.addEventListener("dragend", () => {
          draggedTaskId = null;
          li.classList.remove("dragging");
          el.taskList.querySelectorAll(".drag-over").forEach((n) => n.classList.remove("drag-over"));
        });
        li.addEventListener("dragover", (e) => {
          if (!draggedTaskId || draggedTaskId === task.id) return;
          e.preventDefault();
          li.classList.add("drag-over");
        });
        li.addEventListener("dragleave", () => {
          li.classList.remove("drag-over");
        });
        li.addEventListener("drop", (e) => {
          e.preventDefault();
          li.classList.remove("drag-over");
          if (!draggedTaskId || draggedTaskId === task.id) return;
          reorderTasks(draggedTaskId, task.id);
        });
      }

      el.taskList.appendChild(li);
    });
  }

  // ========================================================================
  // Actions / Mutations
  // ========================================================================
  function setView(view) {
    state.activeView = view;
    saveState();
    closeMobileSidebar();
    syncQuickDateButtons();
    render();
  }

  function addTaskFromComposer(e) {
    e.preventDefault();
    const raw = el.taskTitleInput.value.trim();
    if (!raw) {
      el.taskTitleInput.focus();
      return;
    }

    const parsed = smartParseInput(raw);
    const title = parsed.title || raw;

    let dueDate = parsed.dueDate || el.composerDateInput.value || "";
    if (!dueDate && state.activeView === "today") {
      dueDate = todayKey();
    }

    const priority = parsed.priority || el.composerPrioritySelect.value || "medium";
    const listId = parsed.listId || el.composerListSelect.value || state.lists[0].id;
    const important = parsed.important || state.activeView === "important";
    const notes = el.composerNotesInput.value.trim();
    const now = new Date().toISOString();

    const minOrder = state.tasks.reduce((min, t) => Math.min(min, t.order ?? 0), 0);
    const newTask = {
      id: uid("t"),
      title,
      notes,
      completed: false,
      important,
      priority,
      dueDate,
      dueTime: parsed.dueTime || "",
      listId,
      subtasks: [],
      order: minOrder - 1,
      createdAt: now,
      updatedAt: now,
    };

    state.tasks.unshift(newTask);
    saveState();

    // Reset composer
    el.taskTitleInput.value = "";
    el.composerNotesInput.value = "";
    el.smartPreview.hidden = true;
    el.smartPreview.innerHTML = "";
    render();
    showToast("Task added");
  }

  function toggleTaskComplete(id) {
    const task = state.tasks.find((t) => t.id === id);
    if (!task) return;
    task.completed = !task.completed;
    task.updatedAt = new Date().toISOString();
    saveState();
    render();
  }

  function toggleTaskImportant(id) {
    const task = state.tasks.find((t) => t.id === id);
    if (!task) return;
    task.important = !task.important;
    task.updatedAt = new Date().toISOString();
    saveState();
    render();
  }

  function deleteTask(id) {
    const idx = state.tasks.findIndex((t) => t.id === id);
    if (idx === -1) return;
    const [removed] = state.tasks.splice(idx, 1);
    if (selectedTaskId === id) closeDrawer();
    saveState();
    render();

    showToast("Task deleted", () => {
      state.tasks.splice(idx, 0, removed);
      saveState();
      render();
    });
  }

  function clearCompletedInView() {
    const snapshot = [...state.tasks];
    const toRemove = state.tasks.filter((t) => t.completed && taskMatchesView(t, state.activeView));
    if (!toRemove.length) return;
    const ids = new Set(toRemove.map((t) => t.id));
    state.tasks = state.tasks.filter((t) => !ids.has(t.id));
    saveState();
    render();

    showToast(`Cleared ${toRemove.length} completed task${toRemove.length > 1 ? "s" : ""}`, () => {
      state.tasks = snapshot;
      saveState();
      render();
    });
  }

  function reorderTasks(fromId, toId) {
    const visible = getVisibleTasks().map((t) => t.id);
    const fromIdx = visible.indexOf(fromId);
    const toIdx = visible.indexOf(toId);
    if (fromIdx === -1 || toIdx === -1) return;

    visible.splice(fromIdx, 1);
    visible.splice(toIdx, 0, fromId);

    visible.forEach((id, idx) => {
      const task = state.tasks.find((t) => t.id === id);
      if (task) task.order = idx;
    });

    // Keep tasks outside current view after visible range
    let cursor = visible.length;
    state.tasks.forEach((t) => {
      if (!visible.includes(t.id)) {
        t.order = cursor++;
      }
    });

    saveState();
    render();
  }

  function addCustomList(e) {
    e.preventDefault();
    const name = el.newListInput.value.trim();
    if (!name) return;
    const id = name.toLowerCase().replace(/[^a-z0-9]+/g, "-") + "_" + Math.random().toString(36).slice(2, 5);
    state.lists.push({ id, name, color: newListColor, system: false });
    el.newListInput.value = "";
    el.newListForm.hidden = true;
    state.activeView = `list:${id}`;
    saveState();
    render();
    showToast(`Created list "${name}"`);
  }

  function deleteList(id) {
    const list = state.lists.find((l) => l.id === id);
    if (!list || list.system) return;
    const prevLists = [...state.lists];
    const prevTasks = state.tasks.map((t) => ({ ...t }));

    state.lists = state.lists.filter((l) => l.id !== id);
    state.tasks.forEach((t) => {
      if (t.listId === id) t.listId = "inbox";
    });
    if (state.activeView === `list:${id}`) state.activeView = "all";
    saveState();
    render();

    showToast(`Deleted "${list.name}"`, () => {
      state.lists = prevLists;
      state.tasks = prevTasks;
      saveState();
      render();
    });
  }

  // ========================================================================
  // Drawer (Task Details & Subtasks)
  // ========================================================================
  function autoSizeDrawerTitle() {
    el.drawerTitleInput.style.height = "auto";
    el.drawerTitleInput.style.height = `${el.drawerTitleInput.scrollHeight}px`;
  }

  function openDrawer(taskId) {
    selectedTaskId = taskId;
    el.drawer.removeAttribute("inert");
    el.drawerBackdrop.hidden = false;
    renderDrawerContent();
    requestAnimationFrame(() => {
      el.drawerBackdrop.classList.add("open");
      el.drawer.classList.add("open");
      el.drawer.setAttribute("aria-hidden", "false");
      autoSizeDrawerTitle();
    });
  }

  function closeDrawer() {
    selectedTaskId = null;
    el.drawer.classList.remove("open");
    el.drawer.setAttribute("aria-hidden", "true");
    el.drawer.setAttribute("inert", "");
    el.drawerBackdrop.classList.remove("open");
    setTimeout(() => {
      if (!selectedTaskId) el.drawerBackdrop.hidden = true;
    }, 280);
  }

  function renderDrawerContent() {
    const task = state.tasks.find((t) => t.id === selectedTaskId);
    if (!task) return;

    el.drawerToggleComplete.className = `checkbox-btn priority-${task.priority}${task.completed ? " checked" : ""}`;
    el.drawerTitleInput.value = task.title;
    autoSizeDrawerTitle();
    el.drawerStarBtn.classList.toggle("active", Boolean(task.important));
    el.drawerDateInput.value = task.dueDate || "";
    el.drawerTimeInput.value = task.dueTime || "";
    el.drawerPrioritySelect.value = task.priority || "medium";
    el.drawerListSelect.value = task.listId || "inbox";
    el.drawerNotesInput.value = task.notes || "";

    const subtasks = task.subtasks || [];
    const doneCount = subtasks.filter((s) => s.completed).length;
    el.drawerSubtasksCount.textContent = `${doneCount}/${subtasks.length}`;
    el.drawerSubtasksList.innerHTML = "";

    subtasks.forEach((sub) => {
      const li = document.createElement("li");
      li.className = `subtask-row${sub.completed ? " done" : ""}`;

      const check = document.createElement("button");
      check.type = "button";
      check.className = `subtask-check${sub.completed ? " checked" : ""}`;
      check.setAttribute("aria-label", sub.completed ? "Uncheck subtask" : "Check subtask");
      check.innerHTML = `
        <svg width="10" height="10" viewBox="0 0 16 16" fill="none">
          <path d="M3 8.5l3 3 7-7" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" />
        </svg>
      `;
      check.addEventListener("click", () => {
        sub.completed = !sub.completed;
        task.updatedAt = new Date().toISOString();
        saveState();
        render();
      });

      const span = document.createElement("span");
      span.className = "subtask-text";
      span.textContent = sub.title;

      const del = document.createElement("button");
      del.type = "button";
      del.className = "subtask-del";
      del.setAttribute("aria-label", `Remove subtask "${sub.title}"`);
      del.innerHTML = `
        <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round">
          <path d="M18 6L6 18M6 6l12 12" />
        </svg>
      `;
      del.addEventListener("click", () => {
        task.subtasks = task.subtasks.filter((s) => s.id !== sub.id);
        task.updatedAt = new Date().toISOString();
        saveState();
        render();
      });

      li.append(check, span, del);
      el.drawerSubtasksList.appendChild(li);
    });

    el.drawerMetaTimestamps.textContent = `Created ${formatTimestamp(task.createdAt)} · Updated ${formatTimestamp(task.updatedAt)}`;
  }

  function updateSelectedTask(patch) {
    const task = state.tasks.find((t) => t.id === selectedTaskId);
    if (!task) return;
    Object.assign(task, patch, { updatedAt: new Date().toISOString() });
    saveState();
    renderSidebar();
    renderHeader();
    renderToolbar();
    renderTasks();
  }

  function addSubtask() {
    const task = state.tasks.find((t) => t.id === selectedTaskId);
    const title = el.drawerSubtaskInput.value.trim();
    if (!task || !title) return;
    task.subtasks = task.subtasks || [];
    task.subtasks.push({ id: uid("s"), title, completed: false });
    task.updatedAt = new Date().toISOString();
    el.drawerSubtaskInput.value = "";
    saveState();
    render();
    el.drawerSubtaskInput.focus();
  }

  // ========================================================================
  // Import / Export JSON
  // ========================================================================
  function exportTasksJson() {
    const payload = {
      app: "to-do-ai",
      version: 1,
      exportedAt: new Date().toISOString(),
      lists: state.lists,
      tasks: state.tasks,
    };
    const blob = new Blob([JSON.stringify(payload, null, 2)], { type: "application/json" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `to-do-ai-backup-${todayKey()}.json`;
    a.click();
    URL.revokeObjectURL(url);
    showToast("Backup exported as JSON");
  }

  function importTasksJson(file) {
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      try {
        const data = JSON.parse(String(reader.result));
        if (!Array.isArray(data.tasks) || !Array.isArray(data.lists)) {
          showToast("Invalid backup file format.");
          return;
        }
        state.lists = data.lists.length ? data.lists : DEFAULT_LISTS.map((l) => ({ ...l }));
        state.tasks = data.tasks;
        saveState();
        render();
        showToast(`Imported ${data.tasks.length} tasks`);
      } catch {
        showToast("Could not read JSON file.");
      } finally {
        el.importFileInput.value = "";
      }
    };
    reader.readAsText(file);
  }

  // ========================================================================
  // Mobile Sidebar
  // ========================================================================
  function openMobileSidebar() {
    el.sidebar.classList.add("open");
    el.sidebarBackdrop.classList.add("open");
  }

  function closeMobileSidebar() {
    el.sidebar.classList.remove("open");
    el.sidebarBackdrop.classList.remove("open");
  }

  // ========================================================================
  // Composer Sync & Smart Preview
  // ========================================================================
  function syncQuickDateButtons() {
    const val = el.composerDateInput.value;
    el.quickDateToday.classList.toggle("active", val === todayKey());
    el.quickDateTomorrow.classList.toggle("active", val === offsetDateKey(1));
  }

  function syncPriorityDot() {
    el.composerPriorityDot.className = `priority-dot dot-${el.composerPrioritySelect.value}`;
  }

  function renderSmartPreview() {
    const val = el.taskTitleInput.value;
    if (!val.trim()) {
      el.smartPreview.hidden = true;
      el.smartPreview.innerHTML = "";
      return;
    }
    const parsed = smartParseInput(val);
    if (parsed.tokens.length === 0) {
      el.smartPreview.hidden = true;
      el.smartPreview.innerHTML = "";
      return;
    }
    el.smartPreview.hidden = false;
    el.smartPreview.innerHTML =
      `<span>Detected:</span>` +
      parsed.tokens.map((t) => `<span class="smart-pill">${escapeHtml(t)}</span>`).join("");
  }

  function renderColorSwatches() {
    el.newListColors.innerHTML = "";
    LIST_COLORS.forEach((color) => {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = `color-swatch${color === newListColor ? " selected" : ""}`;
      btn.style.background = color;
      btn.setAttribute("aria-label", `Select color ${color}`);
      btn.addEventListener("click", () => {
        newListColor = color;
        renderColorSwatches();
      });
      el.newListColors.appendChild(btn);
    });
  }

  // ========================================================================
  // Event Wiring
  // ========================================================================
  function bindEvents() {
    el.smartViewsList.querySelectorAll(".nav-item").forEach((btn) => {
      btn.addEventListener("click", () => setView(btn.dataset.view));
    });

    el.mobileMenuBtn.addEventListener("click", openMobileSidebar);
    el.sidebarCloseBtn.addEventListener("click", closeMobileSidebar);
    el.sidebarBackdrop.addEventListener("click", closeMobileSidebar);

    el.addListToggleBtn.addEventListener("click", () => {
      const show = el.newListForm.hidden;
      el.newListForm.hidden = !show;
      if (show) {
        renderColorSwatches();
        el.newListInput.focus();
      }
    });
    el.newListCancelBtn.addEventListener("click", () => {
      el.newListForm.hidden = true;
      el.newListInput.value = "";
    });
    el.newListForm.addEventListener("submit", addCustomList);

    el.themeToggleBtn.addEventListener("click", () => {
      state.theme = state.theme === "light" ? "dark" : "light";
      saveState();
      applyTheme();
    });

    el.exportBtn.addEventListener("click", exportTasksJson);
    el.importBtn.addEventListener("click", () => el.importFileInput.click());
    el.importFileInput.addEventListener("change", (e) => importTasksJson(e.target.files[0]));

    // Composer
    el.composerForm.addEventListener("submit", addTaskFromComposer);
    el.taskTitleInput.addEventListener("input", renderSmartPreview);
    el.composerDateInput.addEventListener("change", syncQuickDateButtons);
    el.composerPrioritySelect.addEventListener("change", syncPriorityDot);

    el.quickDateToday.addEventListener("click", () => {
      el.composerDateInput.value = el.composerDateInput.value === todayKey() ? "" : todayKey();
      syncQuickDateButtons();
    });
    el.quickDateTomorrow.addEventListener("click", () => {
      const tmr = offsetDateKey(1);
      el.composerDateInput.value = el.composerDateInput.value === tmr ? "" : tmr;
      syncQuickDateButtons();
    });

    el.composerExpandNotesBtn.addEventListener("click", () => {
      const show = el.composerNotesWrap.hidden;
      el.composerNotesWrap.hidden = !show;
      el.composerExpandNotesBtn.setAttribute("aria-expanded", String(show));
      el.composerExpandNotesBtn.textContent = show ? "− Hide notes" : "+ Add notes";
      if (show) el.composerNotesInput.focus();
    });

    // Toolbar
    el.searchInput.addEventListener("input", (e) => {
      searchQuery = e.target.value;
      renderTasks();
    });
    el.statusButtons.forEach((btn) => {
      btn.addEventListener("click", () => {
        state.statusFilter = btn.dataset.status;
        saveState();
        renderToolbar();
        renderTasks();
      });
    });
    el.sortSelect.addEventListener("change", (e) => {
      state.sortBy = e.target.value;
      saveState();
      renderTasks();
    });
    el.clearCompletedBtn.addEventListener("click", clearCompletedInView);

    // Drawer
    el.drawerCloseBtn.addEventListener("click", closeDrawer);
    el.drawerSaveBtn.addEventListener("click", closeDrawer);
    el.drawerBackdrop.addEventListener("click", closeDrawer);
    el.drawerToggleComplete.addEventListener("click", () => {
      if (!selectedTaskId) return;
      toggleTaskComplete(selectedTaskId);
    });
    el.drawerStarBtn.addEventListener("click", () => {
      if (!selectedTaskId) return;
      toggleTaskImportant(selectedTaskId);
    });
    el.drawerTitleInput.addEventListener("input", (e) => {
      autoSizeDrawerTitle();
      const val = e.target.value.replace(/\s+/g, " ").trim();
      if (val) updateSelectedTask({ title: val });
    });
    el.drawerTitleInput.addEventListener("keydown", (e) => {
      if (e.key === "Enter") {
        e.preventDefault();
        el.drawerTitleInput.blur();
      }
    });
    el.drawerDateInput.addEventListener("change", (e) => updateSelectedTask({ dueDate: e.target.value }));
    el.drawerTimeInput.addEventListener("change", (e) => updateSelectedTask({ dueTime: e.target.value }));
    el.drawerPrioritySelect.addEventListener("change", (e) => {
      updateSelectedTask({ priority: e.target.value });
      renderDrawerContent();
    });
    el.drawerListSelect.addEventListener("change", (e) => updateSelectedTask({ listId: e.target.value }));
    el.drawerNotesInput.addEventListener("input", (e) => updateSelectedTask({ notes: e.target.value }));
    el.drawerSubtaskAddBtn.addEventListener("click", addSubtask);
    el.drawerSubtaskInput.addEventListener("keydown", (e) => {
      if (e.key === "Enter") {
        e.preventDefault();
        addSubtask();
      }
    });
    el.drawerDeleteBtn.addEventListener("click", () => {
      if (selectedTaskId) deleteTask(selectedTaskId);
    });

    // Global Keyboard Shortcuts
    document.addEventListener("keydown", (e) => {
      const tag = (e.target.tagName || "").toLowerCase();
      const isTyping = tag === "input" || tag === "textarea" || tag === "select";

      if (e.key === "Escape") {
        if (selectedTaskId) closeDrawer();
        else if (!el.newListForm.hidden) el.newListForm.hidden = true;
        else if (searchQuery) {
          searchQuery = "";
          el.searchInput.value = "";
          renderTasks();
        }
        closeMobileSidebar();
        return;
      }

      if (isTyping || e.metaKey || e.ctrlKey || e.altKey) return;

      if (e.key.toLowerCase() === "n") {
        e.preventDefault();
        el.taskTitleInput.focus();
      } else if (e.key === "/") {
        e.preventDefault();
        el.searchInput.focus();
      }
    });
  }

  // Initialize
  el.composerDateInput.value = todayKey();
  syncQuickDateButtons();
  syncPriorityDot();
  bindEvents();
  render();
})();
