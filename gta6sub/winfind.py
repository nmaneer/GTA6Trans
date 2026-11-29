"""Find a window by (part of) its title and return its client area on screen.

Windows only (ctypes, no extra dependency). Used for `source: window`, so the
subtitle region follows the PS Remote Play window when it is moved.
"""
from __future__ import annotations

import sys


def pick_window(windows: list[tuple[int, str]], needle: str) -> int | None:
    """Choose the best match from (handle, title) pairs: exact title first,
    then the shortest title containing `needle` (case-insensitive)."""
    needle = needle.strip().lower()
    if not needle:
        return None
    matches = [(h, t) for h, t in windows if needle in t.lower()]
    if not matches:
        return None
    for h, t in matches:
        if t.strip().lower() == needle:
            return h
    return min(matches, key=lambda m: len(m[1]))[0]


class WindowFinder:
    def __init__(self, title: str):
        if sys.platform != "win32":
            raise RuntimeError(
                "source: window ใช้ได้เฉพาะ Windows — บน macOS/Linux ให้ใช้ source: screen แทน")
        import ctypes
        from ctypes import wintypes

        self._ct, self._wt = ctypes, wintypes
        self._user32 = ctypes.windll.user32
        try:  # per-monitor DPI aware, so coordinates are real pixels like mss uses
            ctypes.windll.shcore.SetProcessDpiAwareness(2)
        except Exception:
            pass
        self.title = title
        self._hwnd = None

    def _list_windows(self) -> list[tuple[int, str]]:
        ct, u = self._ct, self._user32
        out: list[tuple[int, str]] = []
        proto = ct.WINFUNCTYPE(ct.c_bool, self._wt.HWND, self._wt.LPARAM)

        def cb(hwnd, _lparam):
            if u.IsWindowVisible(hwnd):
                n = u.GetWindowTextLengthW(hwnd)
                if n:
                    buf = ct.create_unicode_buffer(n + 1)
                    u.GetWindowTextW(hwnd, buf, n + 1)
                    out.append((hwnd, buf.value))
            return True

        u.EnumWindows(proto(cb), 0)
        return out

    def titles(self) -> list[str]:
        return sorted({t for _, t in self._list_windows()})

    def rect(self) -> dict | None:
        """Client area as an mss monitor dict, or None if the window is
        missing or minimised."""
        ct, wt, u = self._ct, self._wt, self._user32
        if not self._hwnd or not u.IsWindow(self._hwnd):
            self._hwnd = pick_window(self._list_windows(), self.title)
            if not self._hwnd:
                return None
        if u.IsIconic(self._hwnd):
            return None
        r = wt.RECT()
        u.GetClientRect(self._hwnd, ct.byref(r))
        pt = wt.POINT(0, 0)
        u.ClientToScreen(self._hwnd, ct.byref(pt))
        w, h = r.right - r.left, r.bottom - r.top
        if w < 50 or h < 50:
            return None
        return {"left": pt.x, "top": pt.y, "width": w, "height": h}
