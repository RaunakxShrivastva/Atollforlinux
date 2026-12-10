#!/usr/bin/env python3
import subprocess, json, os, sys
from datetime import datetime, date

def fetch():
    cache_dir = os.path.expanduser("~/.config/atoll")
    os.makedirs(cache_dir, exist_ok=True)
    cache_file = os.path.join(cache_dir, "github_streak.json")

    # GraphQL query for authenticated viewer
    query = """
    query {
      viewer {
        login
        avatarUrl
        name
        contributionsCollection {
          contributionCalendar {
            totalContributions
            weeks {
              contributionDays {
                contributionCount
                date
                color
              }
            }
          }
        }
      }
    }
    """
    try:
        r = subprocess.run(["gh", "api", "graphql", "-f", f"query={query}"], capture_output=True, text=True, timeout=12)
        if r.returncode == 0:
            data = json.loads(r.stdout)
            viewer = data.get("data", {}).get("viewer")
            if viewer:
                cal = viewer["contributionsCollection"]["contributionCalendar"]
                res = parse_calendar(viewer.get("login", "RaunakxShrivastva"), viewer.get("avatarUrl", ""), cal)
                with open(cache_file, "w") as f:
                    json.dump(res, f, indent=2)
                return res
    except Exception as e:
        pass

    # If gh failed or offline, return existing cache if present
    if os.path.exists(cache_file):
        try:
            with open(cache_file, "r") as f:
                return json.load(f)
        except Exception:
            pass

    return get_fallback()

def parse_calendar(username, avatar_url, cal):
    days = []
    for w in cal.get("weeks", []):
        for d in w.get("contributionDays", []):
            days.append(d)

    today_str = str(date.today())
    today_contrib = 0
    for d in days:
        if d.get("date") == today_str:
            today_contrib = d.get("contributionCount", 0)

    # Last 7 days
    this_week_contrib = sum(d.get("contributionCount", 0) for d in days[-7:]) if len(days) >= 7 else 0

    # Streak calculation
    current_streak = 0
    for d in reversed(days):
        cnt = d.get("contributionCount", 0)
        if d.get("date") == today_str and cnt == 0:
            continue
        if cnt > 0:
            current_streak += 1
        else:
            break

    # Longest streak
    longest_streak = 0
    temp_streak = 0
    for d in days:
        cnt = d.get("contributionCount", 0)
        if cnt > 0:
            temp_streak += 1
            if temp_streak > longest_streak:
                longest_streak = temp_streak
        else:
            temp_streak = 0

    # 4 rows x 13 cols = 52 days for recent grid
    recent = days[-52:] if len(days) >= 52 else days
    recent_grid = []
    for d in recent:
        cnt = d.get("contributionCount", 0)
        if cnt == 0:
            lvl = 0
            col = "#1b2028"
        elif cnt <= 2:
            lvl = 1
            col = "#0e4429"
        elif cnt <= 5:
            lvl = 2
            col = "#006d32"
        elif cnt <= 9:
            lvl = 3
            col = "#26a641"
        else:
            lvl = 4
            col = "#39d353"
        recent_grid.append({
            "date": d.get("date", ""),
            "count": cnt,
            "level": lvl,
            "color": col
        })

    return {
        "username": username,
        "avatarUrl": avatar_url,
        "today": today_contrib,
        "week": this_week_contrib,
        "streak": current_streak,
        "longestStreak": longest_streak,
        "total": cal.get("totalContributions", 0),
        "recentDays": recent_grid,
        "updatedAt": datetime.now().isoformat()
    }

def get_fallback():
    recent_grid = []
    for i in range(52):
        lvl = (i % 5) if (i % 3 != 0) else 0
        cols = ["#1b2028", "#0e4429", "#006d32", "#26a641", "#39d353"]
        recent_grid.append({
            "date": "2026-11-01",
            "count": lvl * 2,
            "level": lvl,
            "color": cols[lvl]
        })
    return {
        "username": "RaunakxShrivastva",
        "avatarUrl": "",
        "today": 5,
        "week": 23,
        "streak": 12,
        "longestStreak": 28,
        "total": 364,
        "recentDays": recent_grid,
        "updatedAt": datetime.now().isoformat()
    }

if __name__ == "__main__":
    res = fetch()
    print(json.dumps(res))
