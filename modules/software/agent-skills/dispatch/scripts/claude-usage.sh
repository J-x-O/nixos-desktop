#!/usr/bin/env bash
# Print the Claude account's measured usage, read from T3 Code's provider logs.
# Output: "5h=<pct> 5h_resets=<HH:MM> 7d=<pct> age=<minutes since the reading>", or "unknown".
# The reading is as fresh as the newest Claude turn that any T3 thread ran.
exec python3 -I - <<'P'
import glob, os, re, time
pat = re.compile(r'"rate_limit_info":\{.{0,400}?"five_hour":\{"utilization":([\d.]+),"resetsAt":(\d+)[^}]*\},"seven_day":\{"utilization":([\d.]+)')
best = None  # (file mtime, five_hour, reset, seven_day)
for f in glob.glob(os.path.expanduser('~/.t3/userdata/logs/provider/*.log*')):
    mtime = os.path.getmtime(f)
    if best and mtime <= best[0]:
        continue
    with open(f, 'rb') as h:
        h.seek(max(0, os.path.getsize(f) - 4_000_000))
        hits = pat.findall(h.read().decode('utf8', 'ignore'))
    if hits:
        u5, reset, u7 = hits[-1]
        best = (mtime, float(u5), int(reset), float(u7))
if not best:
    print("unknown"); raise SystemExit
mtime, u5, reset, u7 = best
now = time.time()
if reset < now:
    u5 = 0.0  # the window reset since the reading
print(f"5h={round(u5*100)} 5h_resets={time.strftime('%H:%M', time.localtime(reset))} "
      f"7d={round(u7*100)} age={round((now-mtime)/60)}")
P
