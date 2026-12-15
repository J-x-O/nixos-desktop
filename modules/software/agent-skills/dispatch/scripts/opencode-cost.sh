#!/usr/bin/env bash
# Print OpenCode spend from its local database (read-only).
# Usage: opencode-cost.sh            -> today, this month, and the 10 newest sessions
#        opencode-cost.sh <title>    -> cost of sessions whose title contains <title>
exec python3 -I - "$@" <<'P'
import os, sqlite3, sys, time
db = sqlite3.connect('file:' + os.path.expanduser('~/.local/share/opencode/opencode.db') + '?mode=ro', uri=True)
c = db.cursor()
if len(sys.argv) > 1:
    for t, cost in c.execute("select title, round(coalesce(cost,0),3) from session_v2 where title like ? order by time_created desc limit 20", (f"%{sys.argv[1]}%",)):
        print(f"${cost:<7} {t}")
    raise SystemExit
lt = time.localtime()
day = time.mktime((lt.tm_year, lt.tm_mon, lt.tm_mday, 0, 0, 0, 0, 0, -1)) * 1000
month = time.mktime((lt.tm_year, lt.tm_mon, 1, 0, 0, 0, 0, 0, -1)) * 1000
q = "select round(coalesce(sum(cost),0),2) from session_v2 where time_created >= ?"
print(f"today ${c.execute(q, (day,)).fetchone()[0]}  month ${c.execute(q, (month,)).fetchone()[0]}")
for t, cost in c.execute("select title, round(coalesce(cost,0),3) from session_v2 order by time_created desc limit 10"):
    print(f"${cost:<7} {t}")
P
