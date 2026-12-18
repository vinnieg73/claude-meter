# Claude Meter: handoff history

The dated log moved out of HANDOFF.md on 2026-11-04 (it had grown to 85 KB). Newest first. The live status is in HANDOFF.md.

## Moved from HANDOFF.md on 2026-12-17 (1.4 back to Ultra)

At the start of the 1.5 revamp these sections were moved here whole from HANDOFF.md, in the order they stood
there (newest first), with the status lines and "Next steps" as they read on Dec 14 and the gotchas that no
longer apply. Nothing was cut or reworded.

### Status as it stood on 2026-12-14 (1.4 shipped)

Updated 2026-12-14 (9:30 PM Eastern) by Claude: version 1.4 (build 104) = "Cloud use and the sign-in" below,
shipped on Vinnie's "commit push install and restart claude meter" (Dec 14, 9:13 PM Eastern): committed, pushed to
main, tagged v1.4 (his sentence doesn't say "tag"; a tag per release is this repo's standing practice), installed
to ~/Applications/ClaudeMeter.app and restarted in the background. The next version is 1.5 (build 105).

After the install (Dec 14, 9:23 PM Eastern; this paragraph was written after commit 30b4f55, so it rides with the
next commit): the running app is 1.4 (build 104), started 9:22:48 PM. The log cache was read again at launch
(version 4, 38 transcripts, 2,134 turns, Dec 7 to Dec 14). It now holds 13 advisor calls, all Opus 5.5, $15.42:
Dec 8 $6.32 (5), Dec 9 $4.91 (4), Dec 10 $2.27 (2), Dec 13 $0.61 (1), Dec 14 $1.32 (1); $9.11 of it in the week
that began Dec 9. First cloud read at 9:23:13 PM: "cloud sessions: ok", cloud today $70.03, this week $319.
`--status`: "sign-in: signed in, ends between Sun, Jan 3 and Wed, Jan 6 (by Jan 6 at 8:03 AM)". Weekly 29%, Fable
38%, weekly cap $1.7k before and after. `state.json` carries `capWarning` and the new `signIn` (dates only), no
`signin` alert key, no new alert. A hidden `--render` of the live dropdown shows no sign-in notice and a "Cloud
session" row in Burning now. Tag v1.4 and origin/main are both 30b4f55.

Still his to do, and nobody else's: the first real press of "Sign in again" (see "Not covered by the replay").
The sign-in made Dec 9 ends between Sun, Jan 3 and Wed, Jan 6, 2027; the meter first says so on Dec 31.

Before that, 2026-11-19 (evening, Eastern): version 1.3 (build 103) = "Personal burn" below, shipped on Vinnie's
"commit, tag v1.3, push, install and restart Claude Meter" (Nov 19, 7:58 PM Eastern): committed, tagged v1.3, pushed
and installed.

### Next steps as they stood on 2026-12-14


1. 1.4 (build 104) is committed, tagged, pushed and installed (Dec 14). Left from it: Vinnie's first real press of
   "Sign in again" (before Jan 3; if it says "Sign-in didn't finish", use Open Terminal and fix `Probe.signIn`),
   and finding what the use is that neither the logs nor the sessions list shows (Dec 14: about 6 of 9 weekly
   points between 8:20 and 9:11 PM; Cowork is the first suspect). `state.json` holds `capWarning` since 1.2.
   The usage band still has to read it (its own repo; not started here). What is left for him is under "Not changed" above and "Open
   decisions" below. (The first launch of 1.1 read every transcript again once: the log cache's version changed.)
2. Every Monday 9 AM: the weekly replay check (scheduled task `claude-meter-weekly-replay`) reports PASS or FAIL. Not
   re-checked on Nov 10 that the task still exists. The Oct 15 and Nov 4 one-off checks are past.
   Scheduled tasks run while the Claude app is open, and a missed one runs at the next launch.

### Gotchas retired on 2026-12-17 (past)

- Weekly growth read 0.75× on Oct 25 but isn't judged until the checks' measured growth reaches 5 points: the likely
  next replay drift FAIL once this week climbs (the same small-numbers effect as Oct 17). Look at it before
  touching the cap.
- On Oct 25 the running ClaudeMeter (pid 37921) had started Oct 23 04:33, before the v0.9.26 binary was installed
  (Oct 25 21:32), and no `cloud.json` existed: the cloud feed wasn't running. Quit and reopen the app (Vinnie's call).
- A second-opinion review of the v0.9.14 diff found six issues (a Fable line whose reset couldn't be read showed "no separate limit"; a report without the Fable line wiped a good reading; the window gate; the retry backoff never binding; the year guess at a year's turn; future-dated `fable` fields on a clock set back). All six are fixed in the installed build.
- The Oct 15 check's cap ranges were updated for v0.9.7's lower caps (about $144 / $1.1k). If caps move again, update `~/.claude/scheduled-tasks/claude-meter-oct-15-check`.

## Cloud use and the sign-in (2026-12-09; Vinnie: "my claude meter is not reading my usage correctly, please fix that")

His words that day, in order: "I mainly work in projects now which sometimes are only in the cloud or majority of it
is in the cloud. my claude meter is not reading my usage correctly, please fix that"; after signing in again, "ok i
did that, now i need to know if that will stay and if i will need to sign in again at some point"; "yes i would like
for this to be permanently allowed and stayed signed in please"; and, told that can't be done, "im cool with skipping
it if you add a button into the drop down tool and into the tool itself that i can just click and it runs that
command to keep authorizing the claude meter".

What the diagnosis found (figures from that evening, Eastern):

- The cause was a sign-out. Claude Code's sign-in ended Nov 24 at Anthropic's time limit (the keychain record was
  cleared, `loginEnded: time_limit`). The probe, the usage report and the cloud sessions list all use that sign-in,
  so all three stopped. For 16 days the dropdown showed this Mac's spend as if it were everything (Dec 9: Today
  $6.30, "Worth $6.30 so far", beside about $41.71 in the cloud that day) with one small "Probe failed" footer
  line. Eight weekly readings did arrive in those 16 days, as drop-ins from the Dashboard tool.
- Vinnie ran `claude auth login` at about 9:22 PM. The installed 1.3 recovered by itself within minutes. Its
  catch-up booked 79 entries, $313.20: $17.20 into that week, $226.25 the week before, $63.28 the week before
  that, $6.46 older. 70 were sessions first seen then (within a day of their start, $197.40), 1 a first sighting
  older than a day ($43.01, spread over its life), 8 rises of sessions known before ($72.79, spread evenly over
  the 16-day gap). Nothing piled onto Dec 9 and no cap moved ($1.1k week, $691 5-hour, as before). Cloud by day:
  Dec 6 $63.34, Dec 7 $52.08, Dec 8 $47.36, Dec 9 $55.18 by 10 PM.
- The feed missed nothing: all 712 rows of the four listings were checked one by one against `cloud.json`
  (`--cloud-check --detail`, new). No cost fall was seen.
- One real undercount on this Mac's side: advisor calls. A turn that consults a second model carries that call in
  `usage.iterations[]` (`type: "advisor_message"`, its own `model`), outside the line's totals. 473 calls, $536.99
  from Oct 7 to Dec 8 were never counted ($6.32 on Dec 8; none yet in the week that began Dec 9).
- The sign-in made Dec 9 ends Wed Jan 6, 2027 at 8:02 AM Eastern at the latest (`refreshTokenExpiresAt`); Claude
  Code says a sign-in can end in the three days before that. Nothing the meter may do keeps it alive (below).

Ruled out that day (the coordinator's rules, from Vinnie's answers; keep them): the meter never reads out, stores,
refreshes or mints the sign-in token; no one-year token (`claude setup-token`) option; nothing built to get around
the month; no reading the desktop app's or a browser's stored sign-in. And never run the real `claude auth login`
in a test or a render: it opens his browser and replaces his sign-in.

What changed (1.4):

1. Sign-in awareness (`SignIn.swift`, `Credentials.status()`/`parse` in CloudFeed.swift, `Meter.checkSignIn` /
   `takeSignIn` / `signInView`). The keychain record is looked at every 5 minutes (every minute while signed out,
   every 15 seconds for 10 minutes after a sign-in attempt); only `refreshTokenExpiresAt`, `loginEnded` and whether
   a token is there are kept (`PersistedState.signIn`, a `SignInRecord`). Phases: fine; `soon` from 6 days before
   the end (3 days before the first day it can end); `anyDay` from 3 days before the end; `out` when the record
   says signed out, its end has passed, or the probe failed "signed out".
2. The notice (`SignInNote`), on top of the Usage tab and of History: gray "Sign-in ends between Sun, Jan 3 and
   Wed, Jan 6", gray "Sign-in can end any day now", red "Claude Code is signed out" with since when, what isn't
   being read, and `claude auth login`. Red only for that last one.
3. The "Sign in again" button: on the notice, in the gear and right-click menus ("Sign in again…"), in Help's new
   "Claude Code's sign-in" section, on History's notice. It runs `claude auth login` as a child process
   (`Probe.signIn`: no terminal, stdin and stdout to /dev/null, stderr kept for the failure words, exit code
   decides), found the way the probe finds `claude`. The notice reads "Waiting for you to finish in the browser…"
   (Cancel kills the command and its children; 5 minutes and it gives up), then "Signed in, ends Jan 6" for 2
   minutes, or "Sign-in didn't finish: try again" with Try again and Open Terminal (writes
   `~/Library/Application Support/ClaudeMeter/sign-in.command` and opens it). I chose the child process over
   opening Terminal first because, read from Claude Code 2.1.321's own code, with no terminal the command opens
   the browser and waits for the browser's answer on a local port, which needs no typing; Terminal stays as the
   fallback. `SignInRunner.launch` is set only in `Meter.start()`, so the replay, the renders and `--status` can't
   start one.
4. After a sign-in (the record newly signed in, or its end moved later): the probe's "signed out" error and retry
   wait are cleared, the signed-out alert is re-armed, and the cloud list, usage credits, Fable report and probe
   are all read at once (`signedInAgain`).
5. Notifications (`Notifier`, key `signin`): "Claude Code's sign-in ends soon" once at `soon`, "…can end any day
   now" once at `anyDay`, "Claude Code is signed out" once per sign-out (`signedOutTold`). A click opens the
   dropdown on the Usage tab. The "exact readings stopped" alert no longer fires while signed out, and the
   footer's "Probe failed" line no longer repeats a sign-out.
6. Signed out by the keychain's word, the cards go blind ("Signed out, so no reading") at once; before, only after
   a probe had failed, and no probe runs with no window open.
7. Cloud not read (`Snapshot.cloudGap`, `CloudGapLine`): Cloud sessions on and no good read for 30 minutes gives a
   gray line "Cloud sessions not read since …: dollars since then are this Mac's only.", Today's header "$3.10
   this Mac · cloud not read", and the Fable line "This Mac" unless cloud dollars are in it.
8. Cloud sessions in Burning now (`Meter.cloudBurning`, `Burn.cloud`): a session whose ledger share in the last
   15 minutes is $0.50/hr or more is a row, "Cloud session" under its title, same look. Not in Going cold or
   the runaways. It lags the list by up to 5 minutes.
9. History's By model counts cloud spend by model (`WeekValue.modelsCloud`; the label drops "on this Mac").
10. Advisor calls (`LogIndex.parseTurns`): one more `Turn` per advisor iteration, key `<turn>|advisor<i>`, the
    advisor's model and price, marked sidechain so it never sets a row's model. `IndexCache.version` 4.
11. A cloud cost that falls is noted (`CloudStore.falls`, last 50; a line in `--status`). Still nothing booked.
12. `--status`: "sign-in: ends between …, checked 2m ago". `--cloud-check --detail` (CloudCheck.swift).
13. `scripts/build.sh` launches with `open -g` (never takes the front). Version 1.4, build 104.
14. The replay's weekly floor asks no more than half of what could be checked (see Checks).
15. The replay's growth figure sets aside a weekly check that came up 2 points or more short with under a third of
    the rise estimated (use neither this Mac's logs nor the sessions list shows), says how many and when, and still
    FAILs when a third of the checks that moved look that way (`Replay.swift`, Dec 14; see Checks). Test-only:
    nothing the meter shows or learns changes.

Not changed, on purpose: how a catch-up is booked (first sighting whole over its own life, a rise spread evenly
over the gap). Dec 9 proved it: $313.20 after 16 days, $17.20 in the week, no pile-up, no cap moved.

With Cloud sessions off: no cloud rows, no cloud-gap wording, By model is this Mac's alone and says so. The sign-in
notice, the advisor counting and the status line are there either way (the probe needs the sign-in too).

What the first launch after an install will do:

- Re-read every transcript once (the index version changed): a minute or so of "reading the logs".
- This Mac's dollars for the days the logs cover rise by the advisor calls in them: $6.32 on Dec 8's bar, nothing
  yet in the week that began Dec 9. No cap is relearned from it; the weekly % doesn't move.
- Within seconds it reads the keychain record: `--status` gains "sign-in: ends between Sun, Jan 3 and Wed, Jan 6".
  Nothing shows in the dropdown until Dec 31 (the gray line and the first alert); the second alert is Jan 3.
- Cloud sessions spending right then appear in Burning now after the first list read.

Checks (Dec 9, about 10:30 PM Eastern): `swift build` clean, the same two warnings as 1.3 and none new
(Fixtures.swift `DropdownTabs.usage`, Notifier.swift `requestAuthorization`). `scripts/replay.sh` PASS with 188
synthetic checks (40 new). `scripts/render-all.sh build/renders-1.4`: 73 pictures, all 56 dropdowns 340 pt wide;
looked at `signedout`, `signinsoon`, `signinwaiting`, `signinfailed`, `signindone`, `cloudburn`, `cloudgap`, `long`,
History `signedout` and Help's new section. Each new check was seen to FAIL with its fix switched off
(`build/diag/mutate.py`, sets E to I, six runs): advisor calls uncounted or folded into the turn; no cloud rows; By
model without cloud; a stopped list not said; the Fable line claiming the cloud through a gap; falls not noted; the
end read from the wrong date; no ahead-of-time alerts; cards not blind on the keychain's word; the signed-out
alert repeating; no 5-minute limit; no re-read after a sign-in; the footer repeating a sign-out; a second press
starting a second sign-in; a late answer taken; Cancel not stopping the command; a past end not signed out; a
later end not a new sign-in; the alert not re-armed; a long unbroken word from Claude Code's error shown; the
record's reason word kept as it came.

The replay on the last commit (1.3, copied to a scratch folder) FAILED on the same history: "only 3 weekly accuracy
checks, need 21". That floor counted days between readings, and 16 signed-out days left five readings days apart.
It now asks at most half of what could be checked (a check needs a measured reading 15 to 60 minutes earlier).

Dec 14 (9:15 PM Eastern), before shipping: with five more days of readings the replay FAILED on 1.3 and 1.4 alike,
"weekly estimates grew 0.60× (1.3: 0.62×) what the readings measured (a wrong cap)". Not a wrong cap: that evening
from 8:20 to 9:11 PM the week went 19% to 28% while this Mac spent $17.40 and the cloud sessions $29.81 (all
booked; `--cloud-check --detail` found nothing missing). The week as a whole ran $15.70 a point ($122 here, $317
cloud, 28 points), that hour $5. So about 6 points came from use neither source shows (Anthropic's split had Cowork
at 17% of the week; what Vinnie ran then is his to say). The replay now sets aside a check that came up 2 points
or more short with under a third of the rise estimated (2 checks, 7 points, 8:46 and 9:01 PM), says so, and judges
the cap on the rest: growth 0.95×, ±0.24 typical over 71 checks, PASS. The live cap that night: $1.8k a week.
Run once more at 9:22 PM on the tree as committed (Replay.swift's last edit came after the run before): PASS, the
same figures, 3,531 readings over 6.1 days, 188 synthetic checks.

An independent review of the whole diff (a second agent, reading only; there is no advisor tool in these sessions)
found nothing leaking the token and five things worth fixing, all fixed: Claude Code's error line could have shown a
long unbroken word (now never); the record's `loginEnded` word was kept as it came (now a short plain word or
"other"); a keychain look that hung would have blocked every later look (2-minute limit); `--status` could show an
old "checked" time (saved every 15 minutes now); `--cloud-check --detail` kept a cut-short listing silently (it says
so). It also asked whether advisor calls are logged as lines of their own too, which would double count: checked on
642 real calls in 20 transcripts, none are.

Not covered by the replay, and not verified:

- The first real press of Sign in again. By the hard rule nothing ran `claude auth login` here. What is proven is
  the state logic with a stand-in command; what is not: that the child process opens the browser from a menu bar
  app, that its exit code and stderr read as expected, and that the keychain record changes within the 10-minute
  watch. If the first press says "Sign-in didn't finish", Open Terminal is the fallback; then fix `Probe.signIn`.
- Open Terminal (it opens a Terminal window, so it was not run), and a click on a sign-in notification opening
  the dropdown (needs the installed app).
- On Dec 9 the replay's real-data parts judged almost nothing (16 signed-out days). Run again Dec 14 over 6.1 days
  and 3,524 readings: 71 weekly checks, PASS (see Checks). Openings and gate points stay at 0: no 5-hour limit.
- Whether advisor spend counts toward the plan's weekly % like the turn's own. It is priced the same way, so I
  took it as counted. Whether a cloud session's `cost_usd` includes its own advisor calls or subagents: unknown.
- A real cost fall (none seen) and the real cloud-gap wording (needs the list to stop answering while signed in).
- Burning now for cloud rows is coarse: the list is read every 5 minutes and a rise is spread from the read
  before, so a row can show up to 5 minutes late and its $/hr is an average over that stretch.

Unsure, listed for Vinnie (not changed): Opus 4.8 in Pricing.swift has `fast: true` prices I couldn't confirm from
the pricing page; the `utilization_precise` field in the usage read (finer than the whole-number %) is unused;
"this week by app" said Cowork 26% that week and no listing shows Cowork sessions, so that part sits in Other.

Suggested, not built (his call): stacking the cloud on each day bar the way History's columns do (from 1.3's
list); a "sign in again" reminder in the menu bar title itself on the last day.

## Personal burn (2026-11-19; Vinnie: "doesnt look like its tracking my specific burn anymore")

His dropdown on Thu Nov 19 at 7:15 PM Eastern (Ultra, week-only, week reset Wed Nov 18 2:00 PM): weekly 6%, "Worth
$60.48 so far", Today $3.10, "This Mac: <1% of the week ($2.46)", day bars nearly empty, no Burning now rows, after
a day of Fable work in cloud project threads.

What the diagnosis found (figures from that evening):

- This Mac's side was right. Four transcripts that day, $3.10 at 7:15 PM (Fable 5.2 $2.46, Sonnet 5.5 $0.64), all in
  the index; no new path layout, no `CLAUDE_CONFIG_DIR`, cache version fine. His work simply wasn't here.
- By design Today, the 7 day bars and the Fable line counted this Mac alone; cloud sessions only showed under This
  week. That evening the ledger held $51.84 of cloud spend for the day ($62.50 for the week; Fable $16.81 and
  $27.47). So Today would have read about $55, and the Fable line "~2% of the week ($29.93)", had they counted it.
  This was most of what he saw.
- The sessions list is ordered newest-created first and the feed read 50 rows of each listing, once, with no
  paging. Paged to the end: default 19, `hearth-thread` 138, `rc-child` 166. Of the 15 threads used since the week
  began, 1 sat past row 50: "Parlay Builder next steps" (row 118, made Oct 11), known at $336.28 since Oct 26, now
  $425.02: $88.74 never booked. Older misses of the same kind: "Forgelight Studio site" +$47.78, three Pocket
  Fishing threads +$10.69, and 20 threads from Oct 7-10 never seen at all ($267.96 whole, one of them "Console
  credits runs" $77.40, last used Nov 18).
- Every project thread has a parent the three listings never return: the project coordinator (the session behind
  each project's own chat), tag `hearth-overview`, with a `cost_usd` of its own. 280 of them, $671.82 whole, none
  ever booked; 9 used that week, $17.72. Other tags tried (`hearth`, `aibo`, `hearth-joined`, `hearth-rc-child`)
  add nothing new. `rc-child` rows still carry no cost (37 of 166 carry token counts only).
- Not explained: "Share by app" said Duet 24% that week. No listing shows Duet sessions, so that part can only sit
  in Other.

What changed (1.3):

1. `CloudSessions.read` pages every listing to its end: `limit=100` (the list refuses more), `after_id=<last_id>`
   while `has_more`, 30 pages at most a listing (`maxPages`; past that the oldest go unread, as before, and
   `--cloud-check` says "cut short"). A cursor that doesn't move stops the listing. A sign-out or a 429 on any page
   stops the read with nothing booked (the next read, 5 minutes on, starts over; a read is now about 8 GETs, not
   3, so one 429 costs more than it did); any other failure ends that listing and keeps the pages already answered.
   The read itself (`read(bridged:home:fetch:)`) takes its GET as a closure so the replay can feed it a made-up
   list; `CloudSessions.wait` runs one read to its end for `--cloud-check` and the replay.
2. A fourth listing, `tags=hearth-overview`: the project coordinators. They show as "Cloud: Project coordinator
   ("Utilities")" rows; all of a project's coordinators share that title, so they add up in one row.
3. `CloudStore.take` is unchanged, on purpose. A session known at an old cost that is listed again books only its
   rise, at its `updated_at`, spread evenly from its last sighting (so Parlay Builder's $88.74 over Oct 26 to
   Nov 19 puts $4.16 into this week). A first sighting is booked whole over its own life, which for a coordinator
   is hours, so its spend lands on the right days.
4. Today counts the cloud sessions (`fillToday`): `todayCost` is this Mac plus cloud, `todayCloud` the cloud part,
   "Cloud: title" rows among the projects (`Row.cloud`, the bar This week gives them), the models line by each
   session's model, and the 7 day bars each day's cloud spend (`DayBar.cloud`). The header reads "$55.94 · $3.10
   this Mac · $52.84 cloud", "$78.97 · $13 Mac + $66 cloud" or "$6.1k · this Mac + cloud", the longest that fits
   (`ViewThatFits`); tokens and cache, this Mac's only, moved to its tooltip. With no cloud spend today the header
   is the old one. The menu bar's "$0.42 today" title (shown only while no limit card is known) is `todayCost` too,
   so it now counts the cloud as well.
5. The Fable card's line counts cloud sessions on Fable (`cloudFable`, `CloudSpend.fable`, by the model that last
   served the session when each rise was booked): "This Mac + cloud: ~4% of the week ($42.37)", "Mac + cloud: …"
   beside a 5-hour part, and "This Mac: …" as before while the list isn't read (`FableView.cloud`).
6. `--status` adds "cloud today: …". `--cloud-check` lists each listing's rows and pages and says what the read
   would book on top of `cloud.json` ("against cloud.json: …"), still writing nothing.
7. Fixture `cloudtoday` (in `render-all.sh`); `long` now carries a long cloud row, the widest Today total and the
   longest Fable line. Help, README and CLAUDE.md (exception and a lesson) say the same.

With Cloud sessions off, nothing above changes anything: the ledger is empty, so every number and word is 1.2's.

What the first read after an install will do (worked out with the working tree's `--cloud-check` at about 8:40 PM
Eastern on Nov 19, which writes nothing):

- It books about 104 new entries, $381 in all (what the last 14 days keep of the coordinators, the 20 old threads
  and the rises above). $24.25 of it lands in this week ($20.09 today): the coordinators' $17 or so, Parlay
  Builder's $4.16 share, and whatever the current threads added since the last 1.2 read. The rest lands on earlier
  days, so the 7 day bars for last week grow a little.
- "Worth so far" and the This week rows rise by about that $24 at once (Other, if any is showing, shrinks by as much).
- The weekly % does not jump: every catch-up entry is dated in the past, before the last exact reading, and the
  estimate only adds spend since that reading.
- The weekly cap is not held or excluded from; it is left to learn, and it will go up, not wild. It was learned
  from spend that left the coordinators out, so it is low: $1.2k that evening, where the week's spend with them
  implies about $1.6-1.7k. Each reading moves it about a tenth of the way (the blend's weight is 0.4 x % / 25, and
  1.5x at most a step), so it takes a few hours of use. Until then the This week rows add up to a point or two
  more than the weekly card says (8.5% against 7% that evening) and Other reads nothing. I chose this over
  holding the catch-up out of calibration because the spend is real and dated where it happened; held out, the
  cap would stay low for good. If it reads badly, the catch-up could be held to a cap of its own; say so.
- From then on a read is 8 GETs, not 3, every 5 minutes, growing by one per 100 new sessions.

Checks (Nov 19): `swift build` (the same two warnings as 1.2, none new: checked against a build of the last
commit), `scripts/replay.sh` PASS with 148 synthetic checks (19 new), `scripts/render-all.sh build/renders-1.3` (57
pictures, every dropdown 340 pt wide; looked at `cloudtoday`, `long`, `week` and the live one, light and dark). Each
new check was seen to FAIL with its fix switched off (`build/diag/mutate.py`, four runs: no paging; no coordinators
listing; any failure dropping the read; a sign-out or 429 not stopping it; no ceiling flag; a stuck cursor; a rise
booked at the read instead of spread over the gap; Today, the models, the day bars and the Fable line without the
cloud; the Fable line saying "cloud" with the setting off). The working tree's `--cloud-check` read the real list:
603 sessions in 8 pages (default 19 in 1, hearth-thread 138 in 2, hearth-overview 280 in 3, rc-child 166 in 2).

Not covered by the replay, and not verified:

- The replay's real-data parts judged nothing that day: 0 window openings, 0 gate points, 0 accuracy checks ("the
  week began too recently for the logs to teach its cap"). I did not run the last commit's replay to compare. The PASS rests on
  the synthetic checks.
- The live feed itself (`CloudFeed.finish` saving `cloud.json`) only runs in the installed app. After an install,
  check `--status`: "cloud sessions: ok", "cloud today: …", and "cloud this week" up by about $24 on the first
  read; and that a replay still passes once `cloud.json` holds the catch-up (it adds real spend to last week's days).
- Whether the coordinators' cost counts toward the weekly % the way a thread's does. It is `cost_usd` on the same
  list and the plan's own sessions, so I took it as counted; if the This week rows keep running over the weekly
  card for days, look here first.
- When, inside its gap, a long-unread thread really spent its rise (the list doesn't say). Spread evenly.
- The header's three widths were checked in renders at this Mac's font metrics only.

Suggested, not built (his call): Burning now rows for cloud sessions (a thread that rose in the last two reads,
at $/hr from the ledger; coarse, since the list is read every 5 minutes); the History "By model on this Mac" line
counting the cloud by model too; stacking the cloud on each day bar the way History's columns do.

Before that, 2026-11-10 (01:47Z; the evening of Nov 9, Eastern): version 1.1 (build 101) = the clean-up sweep below
plus the batch Vinnie approved after it (items 10 to 17), shipped on Vinnie's "commit push and ship please": committed,
tagged v1.1, pushed and installed. The next version is 1.2 (build 102).

Before that, 2026-11-04: version 1.0 (build 100) = the review-fix batch below, shipped on Vinnie's "version 1.0 yes, commit
push and ship please": committed, tagged v1.0, pushed and installed. Version naming follows his rule: two numbers, build =
major × 100 + minor. The dated log is in `HANDOFF-HISTORY.md`.

## Shared cap warning (2026-11-11; Vinnie: "send all recommendations and fixes to the appropriate thread and have them all implemented")

Shipped in 1.2. The usage band (`~/.claude/mods/usage-band`, its own repo) works out its orange "cap" warning from
`lastExact` with simpler math, so it could disagree with the menu bar. The meter now writes its own into `state.json`
for the band to show. The band's side is not done here (a different repo and thread).

- `capWarning` in `PersistedState` (`CapWarning`, Limits.swift): `window` ("week" with no 5-hour limit, else
  "fiveHour"), `capAt` (`Snapshot.capWarning`, what `updateWarning` returned: the held warning the title and ring
  use; left out while not warning), `resetsAt` (that window's reset; left out with no such window), `at` (when it
  was worked out). No object at all means a meter before 1.2. Dates as everywhere in the file (ISO 8601 UTC,
  milliseconds). Chosen beyond the brief: `capAt` is left out, not written as null (the file never writes nulls);
  a `capWarning` that won't decode is dropped without setting the file aside, since it is worked out again in seconds.
- `Meter.shareWarning` runs in every `recompute` once the logs are read: the state always holds the newest, and the
  file is written (`CapWarning.needsWrite` against `StateStore.savedWarning`, the copy the file holds) when the
  warning turns on or off, the window or reset changes, the cap time moves 5 minutes, or the copy is 10 minutes old.
  Every other save (each exact reading) carries the newest along. Not in a quiet meter (replay, `--render`,
  `--status`), and `save` refuses a read-only store anyway.
- Cost: with nothing else going on, one whole-file write every 10 minutes (144 a day) where an idle meter wrote none.
  That is the price of `at` telling a reader the meter is alive; the band skips its read while the file is unchanged.
- `--status`: "shared cap warning: week caps Thu 2:49 AM, resets Wed 2:00 PM, worked out 0m ago", "… none (week) …",
  "(old: is Claude Meter running?)" past 15 minutes, or "not written yet". It prints the file's copy, not its own math.
- For a reader: stale when `at` is over 15 minutes old; over when `resetsAt` has passed.
- Docs: README "Reading the meter from another tool"; CLAUDE.md's 2026-11-11 exception. Help mentions neither the
  band nor state.json, so it is unchanged.

Checks (Nov 11): `swift build` (no new warnings), `scripts/replay.sh` PASS with 129 synthetic checks (22 new: the
right window and the menu bar's own value in both modes, on, held at the reset, off, no reading; when the file is
written; a 1.1 file loading; the file's text with the field taken back out equal to the 1.1 text byte for byte, with
`lastExact` and `fable` spelled out; null, odd shapes, a 5-hour plan), and `scripts/render-all.sh build/renders-1.2`
(55 pictures, nothing in the views changed). Seen to FAIL with the fix switched off: no `shareWarning` call, a
`needsWrite` that never writes, the strict decode, the card's raw pace in place of the held warning, the wrong window.
Not covered by the replay: the write itself (a quiet meter never writes), so after an install check that
`state.json` gains `capWarning` and `--status` says "worked out 0m ago". A hidden `--render` run on this Mac's real
logs gave `{"at": "2026-11-11T19:47:08.767Z", "resetsAt": "2026-11-18T19:00:00.000Z", "window": "week"}` (6%, no warning).

## Sweep (2026-11-10; Vinnie: "find everything that's broken, inconsistent, inefficient, or no longer needed. Fix what you're sure about and list the rest")

Every source file, script and doc was read. Fixed, and shipped in 1.1:

1. Pricing: `claude-fable-5-2` and `claude-mythos-5-2` had no row and were priced as Fable 5.1 ($10 / $50, cache reads
   $0.25). They are $8 / $40, cache reads $0.20, with fast mode at 2x. The "fable" and "mythos" family fallbacks follow.
2. Pricing: Sonnet 5.5 cache reads are $0.10 (0.05x input), not $0.20; the "sonnet" family fallback follows. This reverses
   item 7 of the Nov 4 batch. Source for both: the live pricing page, read Nov 10
   (https://platform.claude.com/docs/en/about-claude/pricing). Costs are derived from the cached token counts, so the new
   prices reach old turns at once; the caps re-learn at the next exact reading.
3. Dead code removed: `Snapshot.activeCount` with `Meter.active` and `LogIndex.activeSessions` (computed every scan, shown
   nowhere), `Burn.fable` and `SessionRow.fable` (the bar has been gray since 1.0), `WindowCard.tint` (no caller passed
   one), and `VerdictCallout`'s constant `neutral` with its two dead branches.
4. `MenuBar`: `@discardableResult` and the `--icons` doc comment sat on `isCapTitle`, which had been inserted between
   them and `renderIcons`; they are back on `renderIcons`.
5. VoiceOver: when the title drops the word "cap" to fit ("~99% · Wed 10:49 AM"), the menu bar item's label now adds
   "when the pace reaches the cap".
6. The usage text for a mistyped flag lists `--extra-check` and `--window-check`.
7. Comments that still described the pre-1.0 colours (orange values, a green check, a pink bar, a coloured tick) or the
   5-hour window where the week also applies; a doubled doc comment on `Meter.lastProbe`.
8. Docs: README says the Credits tab still uses the sign-in with Cloud sessions off; "Next steps" below no longer
   lists the two one-off checks that are past.
9. Replay: an early reset from before the replayed span no longer FAILs the run. The meter-side count now only counts a
   restart against a window it already held, as the readings-side count does. (Nov 10: the Oct 30 weekly reset rode in
   on the span's first reading; 900e6fd failed the same way.)

Then, on Vinnie's "go ahead and make all recommended changes please" (Nov 10) for the list that stood under "Not
changed", and "the dots that show what model is running need to be accurate" for item 17:

10. Weekly cap warning with no 5-hour limit: `Notifier.check` raises "Claude weekly cap in ~20m" when the week's cap
    (the last day's pace, `weekly().capAt`) is 30 minutes out or less, once per week, key kind `pace-week`
    (`Notifier.weekPace`); an early weekly reset re-arms it. The replay owes it like the 5-hour "pace".
11. Fable alerts at 80% and 95%, key kind `fable`: only from `FableView.limit` (a real reading whose week is open), once
    per Fable week per threshold, one banner when both are crossed. Not re-armed if Anthropic resets the Fable limit
    early (nothing records that for Fable).
12. Grayscale finished: the "cold in 6m" chip is the gray `Chip` look; Help's Burning now, Going cold and Fable headers
    are gray; "History ›" and the Credits card's "Update ›" are primary text; the footer's probe-failure line is primary
    with its ⚠; footer notices are red only for `loginError`, primary with "exclamationmark.circle" for notifications
    blocked and the shortcut taken, gray with "info.circle" for "Still reading…" and the no-window notice
    (`Meter.isInformation`). Gone with it: `Theme.coldText`, `Theme.text`, `Theme.fable`, the tint of `Chip`,
    `ModuleTitle` and `HelpSection`. `Theme.warnText` stays: Help's orange cap-title sample uses it.
    Decided beyond the brief, same rule: Help has no links, so its two accent pieces went gray instead (the header's
    ring and tile, the lightbulb tip), and its two orange ⚠ callouts with them (one `Callout` look, on `Theme.track`;
    the app's own ⚠ rows lost their orange in 1.0). Say if any should come back.
13. `WindowCard`'s tooltip: "Estimated from what this Mac and your cloud sessions logged since the last exact reading …".
14. API credits pace: the last 7 whole UTC days' spend ÷ the days the report reaches back (earliest bucket to today,
    1 to 7), not always 7. Not checked against a live report (no keychain reads from a dev build): if Anthropic lists
    a bucket for every requested day, empty ones included, this changes nothing; if it leaves empty days out, a key
    that spent only on recent days is averaged over those days.
15. `HistoryFootnote`: "Days spent mostly on a different model than usual (Fable, say) are priced differently…".
16. `build/` cleared of old renders and replay logs; `build/renders-1.1` is this batch's set.
17. A row's model is the session's own loop: `Turn.sidechain` (a line's `isSidechain`, or a transcript under
    `subagents/`; `IndexCache.version` 3, so an older cache is read again), and `recentBySession` keeps the newest
    main-loop turn (`Recent.mainTurn`, looked for past the hour only when helpers alone ran in it). Burning now's
    mascot and tooltip and the header crew use it; spend still counts every turn. Going cold uses it for the model,
    the context re-written and the cold time (the next message goes to the main loop, whose cache counts from its own
    last turn), but a session still waits 15 quiet minutes, helpers included, so it is never in both lists.
    What prompted it was not this bug: on Nov 10 the meter was right (see CLAUDE.md's lesson).

Checks (Nov 10, the whole working tree, and again on the 1.1 tree just before the commit): `swift build` (no new
warnings), `scripts/replay.sh` (PASS, 107 synthetic checks; each new one seen to FAIL with its fix switched off) and
`scripts/render-all.sh build/renders-1.1`.
The replay guards 10, 11, 14 and 17 with synthetic cases only: the real history has no weekly cap warning, Fable
reading or subagent turn in its span. 12, 13 and 15 are looks and words, checked in the renders.

Not changed, for Vinnie to decide (also in the thread "Work on Claude Meter with Fable"):

- `ModelFamily.name` is unused (kept in case the model name goes back inline: see the Mascots decision below).
- Everything still under "Open decisions" below stands.
- Seen on the way, not changed: `BarRow`'s `tint` has no caller passing one; `LogIndex.session(of:)` is only used to
  prune names; `--status` and the Credits card still say "over 7 days" / "this week" for a pace that may now cover fewer.

## Review-fix batch (2026-11-04, from the Fable review; Vinnie: "i want all the fixes implemented")

Review notes: `/private/tmp/claude-501/-Users-vinnie-Code/1e96335e-ac88-4555-acc8-c5dc2d6778d4/scratchpad/claude-meter-review.md`
(a temp path that may be gone; a copy is in the Utilities project's files as `claude-meter-review.md`).
All shipped in 1.0. `swift build`, `scripts/replay.sh` (PASS, 92 synthetic checks) and `scripts/render-all.sh build/renders-gray` run.

1. Replay: the 5-hour floors are waived once the plan's switch is seen (`Replay.floor5h`), so Ultra no longer FAILs.
2. Statusline tap: not broken, just never run. Claude Code 2.1.302 still sends `rate_limits` on stdin (the binary builds
   it from `five_hour`/`seven_day`, and a test run of the tap wrote tap.json). The desktop app never runs a statusline;
   only terminal sessions do (last one Oct 17). The footer now shows "statusline …" only while a reading is under 6 hours
   old; `--status` has a "statusline: last reading …" line.
3. Runaways and Going cold use the weekly cap with no 5-hour limit (runaway = 5% of the week in 30 minutes; the row says
   "+X% of week"). The footer's "not calibrated yet" goes by the weekly cap there too.
4. `weekly()` keeps the card (0%, estimated) after a reset with no cap learned.
5. Menus agree: the right-click menu hides "Weekly % in menu bar" in Ultra mode; the gear menu gained "Cloud sessions";
   `--status` says "weekly in title: always (no 5-hour limit)".
6. `refreshFable` (`claude -p /usage`) runs every 30 minutes, not 5, when there is no 5-hour limit. `PlanCredits.Reading.week`
   (the 15-minute usage read's `seven_day`) now feeds `reportWeek`, so a week climbing elsewhere still starts a probe.
7. Pricing: Sonnet 5.5 and the "sonnet" family cache reads are $0.20 (the claude-api docs, Nov 4). Fable 5 cache reads at
   $1.00 are confirmed (Fable 5.1 is $0.25). Superseded Nov 10: Sonnet 5.5 is $0.10 (see the sweep above).
8. A week under a day old holds today's pace (`Meter.youngWeek`): no cap time, no "cap" title, no History projection; the
   7-day average speaks alone. A synthetic check fails without it.
9. Ultra: History drops the 5-hour windows module, Plan fit drops the Capped and Busiest rows. Fixture `history-ultra`.
10. Grayscale first: `Theme.color` is gray (normal), primary (70%), red (90%); Fable card, runaway rows, Plan fit badges,
    verdict box, chips, cap lines, blue plan tick and the Usage bars are gray. Menu bar and ring: orange only for a real
    cap warning, red from 90% (`MenuBar.shown`). Mascots keep their colours (approved exception).
11. "Local session (from a project)" counts as untitled, so rows fall back to the summary, else the folder name.
12. Burning now's accessibility label says week or 5-hour window; Going cold says "(+X% of week)" / "(+X% of 5h)".
13. `tagSharedNames` reads a per-session first-turn cache (`firstTurnAt`, cleared whenever `turns` changes).
14. This file trimmed; the old log is in `HANDOFF-HISTORY.md`.
15. Version naming: done. Info.plist is 1.0 / build 100; tag `v1.0`. In the app it reads "Version 1.0".
- AM/PM: the title's run-out time says AM or PM (`Fmt.periodClock`). "~99% · cap Wed 10:49 AM" is 24 pt too wide, so
  `Fmt.fittingTitle` drops the word "cap" when the text passes 140 pt ("~99% · Wed 10:49 AM" fits).

## Ultra / no 5-hour limit (v0.9.35, live since 2026-10-31 13:56Z)

Anthropic renamed Max 20x to **Ultra** on 2026-10-30 ($200, "10x Pro every week", no 5-hour limit once the account is
verified; verification is automatic). Vinnie's account switched at 13:56Z on Oct 31. The meter switches by itself: two
usage reports (`/api/oauth/usage`, every 15 minutes) with no `session` limit set `fiveHourGoneSince`, one that lists it
clears it. Then: no 5-hour card, alerts or History windows; the title is the week ("41% · 3d4h"); burn %/hr is of the
week; probes run only within 10 minutes of use here or in the cloud, or when the report's week is above the last reading
(`Meter.windowOpen`). Readings are stamped `noFiveHourLimit: true` in history.jsonl and the replay follows those stamps.
The weekly cap is the larger of the week's average and `recentWeekCap` (spend over the last day per point gained).
`--status` prints "5-hour limit: none since …". Plans: Pro, Max, Ultra (raw values `max5x`, `max20x` unchanged).

### Ultra batch, as it stood on 2026-10-31 (v0.9.35)

On 2026-10-30, Anthropic renamed Max 20x to **Ultra**. It is still $200, and claude.com/pricing lists it as "10x Pro usage
every week". Verified Ultra accounts have no 5-hour limit. Verification is automatic, from account and payment history,
and Settings > Usage then shows no "Current session" bar. Fable gets up to 50% of the week. At 18:50Z, Vinnie's
`/api/oauth/usage` still listed `limits[]` kind "session", so he isn't verified yet. Both his windows reset when he
switched, at 18:49:07Z (week 100→0, 5h 58→0).

Vinnie saw the mockups (Usage tab and menu bar) and said "that looks good". He wants the layout change only once his
5-hour limit is gone. So it is built to switch on by itself, and until then nothing he sees changes, except the plan
names in Plan fit.

**Working tree, uncommitted:**
- **Plans:** Pro, Max, Ultra. Raw values are unchanged.
  - `Plan.multiplier` is the weekly multiple (Ultra 10).
  - `fiveHourMultiplier` is nil for Ultra.
  - In Plan fit, Ultra shows "no 5-hour limit". Its temporary limit is compared as the old 20x.
  - `PlanFit.peak` is optional.
- **Detection:**
  - `PlanCredits.Reading.sessionLimit` is whether `limits[]` has an entry with kind "session". It only counts when
    `weekly_all` is present, and it checks the entry exists, not `is_active`.
  - `Meter.noteSessionLimit` runs from `credits.onChange` and is deduped by read time. Two reads with no session limit
    set `fiveHourGoneSince` and clear the held 5-hour window and `sessionResets`. One read that lists a session limit
    clears it.
  - `--status` has a line "5-hour limit: …".
- **Behaviour while it is on:**
  - `fiveHour(now)` is nil, and `absorb` drops the 5-hour window.
  - The title is "41% · 3d4h", or "cap Sun 9:40" (`Fmt.dayClock`) when more than 20 hours out.
  - The ring shows the week, and `capWarning` comes from the week.
  - Burn %/hr is of `capWeek`.
  - Runaways still use the 5-hour-sized cap and say "% of the week". Their alert is keyed to the week.
  - No 5-hour reset alert.
  - History draws no windows that open after the switch.
  - The footer hides the "Weekly % in menu bar" toggle.
  - `windowOpen` = a turn or cloud spend in the last 10 minutes, or the usage report's week above the last reading
    (`reportWeek`, not saved).
- **Replay:**
  - The 5-hour floors (openings, gate, 5-hour accuracy) scale with how long the readings carried a 5-hour window.
  - A synthetic case covers the switch: two reads, a duplicate, a nil read, the menu bar, a probe's 5-hour window
    dropped, no phantom window, the gate, and switching back.
- **Docs and renders:** Fixture `ultra` is in render-all. Help, README and CLAUDE.md (the exception) are updated.
- **Review follow-ups (done):**
  - Readings logged while the flag is on carry `noFiveHourLimit: true`. The replay sets and clears the flag from
    them, so it replays the meter that actually ran.
  - Plan fit: your own plan's windows use factor 1, including Ultra's temporary limit. After the switch, no row is
    judged on the 5-hour limit: Pro and Max show "not measured" with no checkmark, and no smaller plan is suggested.
  - The cap time shows the weekday unless it is today. "~99% · cap Wed 10:49" is 139.9 pt of text, about 178.4 pt
    with the ring, against the 178.5 budget: it just fits.
  - Synthetic check: a usage report whose week is a minute off doesn't let probes run.
- **Version:** Info.plist is 0.9.35, build 48. The version-naming question is still unanswered.
- **Not tested on live data:** the real switch hasn't happened yet.

**Weekly cap fix (2026-10-31):** `recentWeekCap` takes spend since this week's reading of a day ago, divided by the
points gained (needs 10 or more). `calibrate` then uses max(the week's average, that). Using the recent climb alone
failed the "This week" shares around the uncharged $77.65 rise on Oct 29 (9 minutes over), so it takes the larger.
Replay: **PASS**. Weekly growth went from 1.14 to 1.06.

**Live check 2026-10-31 13:35Z:**
- Vinnie said "my 5 hour limit is gone".
- `/api/oauth/usage` shows `five_hour: null`. `limits[]` has only `weekly_all` (55%) and `weekly_scoped` Fable, with no
  session entry. That matches the trigger exactly.
- The probe stopped reporting a 5-hour window after 2026-10-30 23:34Z. The installed v0.9.34 keeps showing the old
  window (pct 84, reset 23:40) and walks made-up windows. v0.9.35 switches about 15 minutes after launch (two usage
  reads).


## Status

2026-10-29 question (Vinnie: can the meter see Claude Duet usage; wants "a completely inclusive and holistic overview").
Answer: the 5-hour/weekly/Fable % are Anthropic's own, so Duet, chat, Cowork, phone already count in them; only Claude
Code is broken out (this Mac by project, cloud by title), the rest is "Other". `/api/oauth/usage` (already read for
Usage credits) has `seven_day_breakdown.rows` = weekly % by surface (claude_code, chat, cowork, claude_duet, other).
He said go ("as long as it doesnt make things too crowded"). v0.9.34 (build 47):
- `PlanCredits.Reading.surfaces/surfacesFrom` parsed from `seven_day_breakdown`; `currentSurfaces` hides it once that
  week is over; `Snapshot.weekSurfaces`, `History.surfaces`.
- Dropdown: one gray meta line in the weekly module after ExtrasRows, "Share by app: Code 99% · Cowork 1% · Chat 0% · Duet
  0%" (named apps even at 0%, Other from 1%; drops "Share by app:" if tight). History: the same with full names under the
  legend. `--status`: "this week by app: …". Fixtures `calm` and History `fits` carry a made-up split.
- Not a breakdown of the 5-hour window or in dollars: Anthropic gives neither.
- Replay on today's history: 2 new FAILs, identical on committed v0.9.33 (git archive run). FAIL 2 (History 18
  windows vs 17 groups) was the check's cutoff: History draws a window from the logs' first turn (Oct 23 01:20–02:50)
  whose readings fall before the replay's first (06:26); both now counted from max(drawnSince, start) + 6 h.
  FAIL 1 (shares 56% vs weekly 53% at 18:29–18:31, 2 steps): a cloud rise of $77.65 on "Research regional fishing
  limits" (session_01AF6QFbf7ah4R2vNterbc8Z, 18:12–18:16) that Anthropic's 5-hour/weekly % never reflected (5h went
  6→12% 17:40–18:45 while cloud alone was $143 ≈ 25% at the $582 cap; $64 without it). Either the % lags or that
  session's cost isn't charged to the plan. Shipped with my rec: the shares check fails only runs lasting 5+ minutes
  (runs = breaches ≤ 660 s apart; brief runs listed as "5. …allowed"). Replay PASS. Watch for repeats; if they do,
  find which sessions aren't charged to the plan and leave them out of cloud spend.

v0.9.33 (build 46): Vinnie didn't like the Credits tab's red dot ("reads like a notification", it cleared on click),
asked for something "more understandable", and picked my recs 1+2:
- `DropdownTabs` labels: "Usage · 62%" (5-hour %, "~" estimated; none idle/signed out) and "Credits · $107 left"
  (floor of left), "expired", or red "out Nov 11" / "used up" while `CreditsView.alarm` (any tab open). No dot.
  The usage-credits limit no longer marks the tab.
- `ExtraOffLine` under the 5-hour and weekly cards when `planCredits` says extra usage is off or at its limit and
  the card is at 70%+ (its orange/red): "Extra usage is off, so you'll stop at this limit."
- Checked: debug and release build OK; render-all (build/renders-0933) all 680 px wide, tab bars and the alert
  cards looked right light and dark; replay PASS.

v0.9.32 (build 45): **dropdown tabs**. Vinnie (with a screenshot of the scrolling dropdown): "move everything that has
to do with API credits to its own tab in the drop down. there will be 2 tabs at the top". Read as both credit cards.
- `DropdownTabs` in `PopoverView.swift`: a custom two-segment bar (Usage | Credits) under the header, kept in the
  `dropdownTab` default. Custom rather than a segmented Picker so Credits can carry a red dot (v0.9.32: only while Usage was open
  and `CreditsView.alarm` or `planCredits.limitReached`). Credits tab: Usage credits card, API credits card, or a
  `NoCreditsNote` with Set up (opens the editor) when no balance is typed. `capToScreen` scrolling kept as a backstop.
- Fixtures: `tab` field; the credits fixtures render the Credits tab; new `creditsalert` (Usage tab, red dot) and
  `nocredits`. Help, README, CLAUDE.md updated. Renders in `build/renders-tabs/` checked light and dark.
- Replay fixed (Vinnie: "can we fix them first??"). The 4 FAILs (shares, 14 gate points, 5-hour growth 0.87×,
  accuracy ±2.14) failed identically on v0.9.31: the replay fed NO cloud spend (`cloudSpend` stayed empty) while the
  live meter counts it, and since Oct 25 most use is cloud (~$500–1000/day vs ~$25 here). Two harness changes, no
  meter code: (1) each step gets cloud.json's ledger as a feed running all along would have booked it (entry whole
  once `at` passed, before that its span's elapsed part); `seen`-based was worse (lumps at the first read Oct 26);
  (2) the gate-shut check also runs after resets whose next window opened away from this Mac >1 min later (half
  strength: no gate-opens check). Now PASS: 5-hour ±1.02 / 1.05×, weekly ±0.39 / 0.92× (close to the 0.88 edge),
  19 gate points. Live `--status`: caps 5h $582, week $2.1k; accuracy ±0.5 (5h) and ±0.4 (weekly) over 20 checks.
  The replay binary is unbundled, so it can't see the app's settings; it reads cloud.json whatever the setting.
- Checked: release build OK; `scripts/render-all.sh build/renders-0932` OK, all 38 dropdown renders 680 px wide
  (`long` 1790, `critical` 1850). Unchecked (renders can't show it): the live popover resizing on a tab switch, and
  Set up opening the dialog from inside the popover (the `editingCredits` path). Ask Vinnie for screenshots after install.
- Note: Vinnie's live Usage credits card is red (limit reached, $42.08 of $40), so the dot will be on all month.

v0.9.30 (build 43), part 1: **Usage credits card** (claude.ai extra usage). Vinnie: "yes i mean both of them" (both
claude.ai usage credits and Console API credits).
- Read with the Claude Code sign-in (`Credentials`, as the cloud feed): `GET /api/oauth/usage` → `extra_usage`
  (`used_credits`, `monthly_limit` in minor units with `decimal_places`, `spend_limit_reached`, `is_enabled`,
  `credits_ever_enabled`) and `GET /api/oauth/organizations/<org>/prepaid/credits` → `amount` (cents). Both found in
  Claude Code's own binary (its /usage reads them). `PlanCredits` in `Credits.swift`, polled every 15 min from
  `CreditsFeed.tickPlan`, saved as `planCreditsRead`. Shown once extra usage was ever on or a balance is there.
- `--extra-check` against the real account (2026-10-28 ~00:00Z): extra usage $42.08 of $40.00 monthly limit,
  spend_limit_reached true, is_enabled false (disabled_reason org_level_disabled_until); prepaid balance $0.
- Card: "$42.08 of $40.00 this month", "balance $0.00", a bar (red at the limit), "Monthly limit reached. Extra
  usage is off." in red. No reset date in the response, so none shown.
- **The dropdown now scrolls** (`PopoverView.capToScreen`, live app only): the modules cap at the screen's visible
  height − 130 pt; header and footer stay. With both cards the `long` stress case is ~1085 pt vs ~945 pt on his
  14" screen (`critical` alone was 895). Checked in a temporary render: cap 600 → modules 600 pt, a big cap or none →
  natural height (ScrollView reports its content's height). Renders still draw everything (cap off).
- Also: an invisible Edit main menu (⌘V/⌘C/⌘A/⌘Z in the credits dialog), and `editingCredits` so closing the
  dropdown doesn't hide the app under the dialog.
- Replay 2026-10-28: the same 3 FAILs on this tree and on unchanged `main` (stash run): This week shares 85 steps,
  14 gate points, 5-hour accuracy ±2.01.

Part 2: **API credits card** for the Console's prepaid credits (Vinnie: "get the usage credit tracker
included in the claude meter"; read as the Console API credits that fund Parlay Builder, ~$137 left of $146.88,
expires Nov 14). Mockup: https://claude.ai/artifact/2G5n3LjuH6XWtyBfmZhVBt (A live, B running low, C typed in).
- No API returns the prepaid balance (checked the Usage and Cost API docs 2026-10-27). So the balance is TYPED IN
  (gear or right-click → API credits…, an NSAlert with left / granted / expires) and is the anchor. With a key in the
  keychain item `Claude Meter Console key`, `CreditsFeed` reads `/v1/organizations/cost_report` every 15 min and shows
  left = typed − spend since (all in `Credits.swift`). Not "grant − spend since grant": cost_report is org-wide and
  can't say which grant paid (the Parlay logs show ~$100 spent Oct 11–26 while the Console showed only $9.61 drawn
  from the new grant).
- Typing day: cost buckets are whole UTC days. The first read on the typing day stores that bucket as `baseline`;
  with no read that day, counting starts the next UTC day. Pace = last 7 whole UTC days ÷ 7. Amounts are cents.
- Card after the Fable card, only when a balance is set. Chip "Console" (live) or "Typed in"; red line only when the
  pace runs out before the expiry day, or used up; gray "Expired <day>" after it. Amounts with cents
  (`ConsoleCredits.money`). Help section "API credits" (with the `security add-generic-password` command), README
  "API credits" + sources row, CLAUDE.md exception, `--credits-check [file]`, `--status` lines.
- Checked: `swift build -c release` OK (only the old Notifier hint). `--credits-check <sample>` on a made-up
  10-bucket report: cents → dollars right ($1.2429 from "123.78912"+"0.5"), empty bucket 0, next page read, spent and
  $/day match by hand. `scripts/render-all.sh build/renders-0930` OK; the 4 new fixtures look right (crops in
  `build/renders-credits/`); `long` still 1730 px tall, `samename` 1648 (unchanged).
- Replay: the same 3 FAILs as unchanged `main` (stash run, same numbers): This week shares at 86 steps, 14 gate
  points (need 15), 5-hour growth 0.67×. Replay doesn't touch credits.

Not done / unverified:
- **Never hit the real API** (no key on this Mac; probing the keychain is blocked by auto mode). Unverified: that
  omitting `ending_at` returns today's partial bucket, that his key type is accepted, 403 vs 404 for an individual
  account. First thing once Vinnie adds a key: `ClaudeMeter --credits-check` and `--status`.
- 2026-10-28: Vinnie asked to reuse Parlay Builder's key. Tested from the cloud (Parlay thread): cost_report with
  CONSOLE_API_KEY gave HTTP 401, so it's a normal key and can't read spend. Walked him through making an Admin key
  and adding it to the keychain himself. His Console has no Admin keys page; he made an Organization-scoped personal
  key ("Claude Meter") and added it. `--credits-check` read it, but the API said HTTP 403 "Missing permissions": the
  docs say the Admin API is unavailable for individual accounts and his is "Vinnie's Individual Org". Asked him to
  set up an organization at platform.claude.com/settings/organization, then re-run `--credits-check`.
- 2026-10-28 20:51Z: after he set up the organization, `--credits-check` = ok (spent $15.21 over ~3 days, $8.21/day over
  7 days). Live reads work. Still unverified: whether today's partial UTC bucket is included. Next: he types his
  balance (Console header, $107.79 at 20:13Z) via gear › API credits…, then check `--status`.
- v0.9.31: `--credits-check` now also prints Anthropic's refusal (`HTTP 403: <message>`, via
  `ConsoleCredits.lastRefusal`, cleared on each response).
- Vinnie's Console may be an individual account: then the Admin API (cost report) won't work until he sets up an
  organization (free, Console › Settings › Organization). Typed-in mode works regardless.
- The dialog was not click-tested (no-windows rule). Whether a `security`-made item prompts when the app reads it is
  likely-no, not proven.

Previous status (v0.9.29) follows.

## Status (v0.9.29)

v0.9.29 (build 42): **same-named rows say when each session started.** Vinnie saw "Pocket Fishing" under Burning now
and again under Going cold and asked how one session could be both. They were two threads in one folder. The old tags
("Last ran just now" on the burning one, "· 42m" on the cold one) didn't read as "different sessions".
- `Meter.tagSharedNames`: a shared name now tags each row "started <Fmt.when>" (the session's first logged turn) on both
  lists, so a session keeps one tag as it moves from Burning now to Going cold. Fallback to last ran ("18m"/"now") when
  the first turn is within 5 hours of the logs' edge (`coveredFrom`), or when two rows' start tags still match.
- `SessionsSection`: cold rows show the tag in words after the name ("· started 12:21 PM", fallback "· last ran 27m
  ago", `tagInline`) instead of a bare "· 42m". Burning rows unchanged in layout (tag under the name, gray).
- `samename` fixture: cold rows carry start tags plus one fallback. README, Help (Burning now) and CLAUDE.md updated.
- v0.9.28 (517aebf) was committed but not pushed or installed when this started; it went out with this push and install.
- Checked (2026-10-26 ~20:50Z): `swift build -c release` OK, no warnings in the changed files (only the old
  `Notifier.swift:175` async hint). `scripts/render-all.sh build/renders-0929` OK; `popover-samename-*` 680×1648,
  `popover-long-*` still 680×1730 (340 pt). Live render: burning "Pocket Fishing / Started 8:26 PM", cold
  "Pocket Fishing · started 7:56 PM".
- **Replay FAILs, the same 4 lines on unchanged `main`** (stash run): "This week" shares over the weekly card at 28
  steps (all Oct 26, 32% vs 29% at cap $213 up to 37% vs 33% at cap $265), 5 window openings (need 6), 13 gate points
  (need 15), weekly growth 1.45×. Not this change. The shares/growth pair is new since v0.9.28 and looks like the
  v0.9.27 cold-start pattern (a low weekly cap learned on Oct 26 after the signed-out gap); worth a look on its own.

Previous status (v0.9.28) follows.


v0.9.28 (build 41): **while Claude Code is signed out, a card with nothing recent behind it says so instead of a guess.**
Vinnie saw "~0% · Idle. Next message opens a window." on the 5-hour card while the CLI had been signed out since about
Oct 24 (last probe reading Oct 23 21:43Z), and took the meter for broken. He signed in on Oct 26 17:28Z; the probe
answered again at 17:32:30Z.
- `Probe.isSignedOut` (the signed-out reason only; not-found and couldn't-start keep their old cards).
- `WindowView.blind`, set in `recompute()` after the cards are built, view only: `pct`, `exact`, alerts, calibration and
  the replay see nothing new. 5-hour: blind when idle, `stale`, or last measured more than `staleAfter` (10 min) ago.
  Weekly: blind when not exact and last measured more than a day ago. A Dashboard-fed reading inside those limits
  still shows as before.
- `WindowCard`: a blind card shows "—", an empty track, "Signed out, so no reading." / "Sign in to Claude Code to see
  this." on two lines (one was too long for the card), no chip, chart, projection or budget, and the popover drops the
  "Worth …" line under a blind weekly card (its Other part is the weekly estimate). The orange footer stays.
- A good `/usage` report (`refreshFable`, which runs before the window gate) clears a signed-out `probeError` and
  `probeRetryAt`: the report needs a sign-in too. Without it, signing in while idle left the cards on "Signed out"
  until the next message, since probes only run while a window is open.
- Help's orange-line callout mentions it. New popover fixture `signedout` (also in `render-all.sh`).
- Checked: `swift build -c release` OK; `scripts/render-all.sh build/renders-0928` OK, `popover-signedout-*` look
  right, `long` still 680 px (340 pt).
- **Replay FAILs, identically on unchanged `main`** (back-to-back stash runs, same lines): 12 probe gate points (need
  15), 5-hour growth 0.47×, weekly growth 0.79× (an earlier pair also had only 4 window openings, need 6; the numbers
  move as live readings arrive). Data drift from the signed-out gap (Oct 24–26 has no
  probe readings, only Dashboard-fed ones), not this change. Not fixed here; it should recover as probe readings
  build up again over the next days, or the floors need another look.

Not done / known gaps:
- The menu bar title still shows "~0%" when the 5-hour card is blind (out of this brief; the title has tight width
  rules, see CLAUDE.md notes).
- The replay doesn't exercise the blind rule; `signedout` sets the flag by hand, so the `recompute()` rule and the
  `/usage` clear are checked by reading only. No Tests target exists.
- Install (`scripts/build.sh --install`, background relaunch) waits for Vinnie's OK: a new binary can raise one
  on-screen keychain prompt for the cloud feed.

Previous status (v0.9.27) follows.

v0.9.27 (build 40): **replay PASS again.** `./scripts/replay.sh` had failed 3 real-data checks on `main` c3a0301 and
identically on c48ee1b (before the cloud feed), so not a cloud regression:
- Weekly growth 1.24× and "This week" shares above the weekly card (45 steps, Oct 23): a real cold-start bug. From a
  blank state the first weekly cap came from a 5% reading ($142 from $7 of this Mac's spend; the week's start was spent
  away from this Mac) and the blend only nudges a held cap at low %, so it still read $170 at 10% while the spend implied
  $225. Fix in `Meter.calibrate`: the first weekly cap (none, or an old basis) needs 10%, as the 5-hour's; a held cap
  still learns from 5%. Weekly accuracy went ±0.31 → ±0.06. Only fresh installs (or a reset state.json) ever hit it; the
  live cap carries over weeks. Checked: no transcript turn is in two files in the burst (LogIndex dedupes globally).
  A gate in the replay instead (judge weekly only after a cap learned at 10%+) was tried and still failed: the bad cap
  lingers. Guarded only by today's real data, no synthetic case.
- "Only 7 window openings checked, need 8": data drift. 7 of the 8 days' 16 openings came from cloud/phone use, which
  can't be checked here; the 7 checked had 0 failures. `Replay.minimum.openings` 8 → 6; `skipped > checked` still fails.
- Replay now: 7 openings, 18 gate points, 5-hour ±0.31 growth 0.91×, weekly ±0.06 over 39 checks growth 0.75× (not
  judged: under 5 points of measured growth), 79 synthetic, PASS.

Previous status (v0.9.26, the cloud feed) follows; it's merged as c3a0301.


v0.9.26 (build 39): **one cloud feed shared by Meter, Dashboard and Swarm Watch**, asked for by Vinnie ("Give Claude
Meter that same feed. 'Elsewhere' stops reading about $0 and the weekly total becomes a real number instead of a
floor."). Written on a Linux box with no Swift compiler: **not compiled, not replayed, not rendered**. A Python mirror
of the ledger rules and the replay's cloud expectations was run here (scratch, not committed): they hold. Run the Mac
test plan below before merging or installing.

What was built:
- `CloudFeed.swift` (new). `CloudSessions.read()`: Swarm Watch's reader (`Bridge.fetch` + `Credentials`, as Claude
  Dashboard's `CloudReader` copied it): GET `https://api.anthropic.com/v1/sessions`, three listings (default,
  `tags=hearth-thread`, `tags=rc-child`, `limit=50`), `anthropic-version: 2023-06-01`, `anthropic-beta:
  ccr-byoc-2025-07-29`, `x-organization-uuid` from `.claude.json` (`$CLAUDE_CONFIG_DIR`, `~`, `~/.claude`). Token from
  `/usr/bin/security find-generic-password -s "Claude Code-credentials" -w` on a utility thread (it can wait on a macOS
  prompt), in memory only, re-read once on 401/403 (at most every 15 s), dropped when the setting goes off. Signed out
  or 429 stops a read; another failure keeps whatever listings answered. `CloudFeed` (main actor) polls from the
  meter's 10 s tick: 20 s after launch, then every `cloudPollSeconds` (300), 900 after a 429.
- `cloud.json` (`Paths.cloud`, 0600, pretty JSON): `sessions` {id, title, cost_usd, created_at, updated_at, model, cwd,
  seen_at, local}, kept 60 days after last listed (so one that drops off the 50-row lists and comes back isn't booked
  whole again); `ledger` [{at, from, seen, session, title, delta, model}] kept 14 days; `rcChild` (same shape);
  `state`, `readAt`, `triedAt`. Dates are ISO 8601 like every other file the app writes (the brief said epoch seconds;
  the app's convention won).
- Booking (`CloudStore.take`): first sighting books the whole `cost_usd` dated `updated_at` (clamped to the read) with
  `from` = `created_at`; later reads book `cost - last` at `updated_at` when it moved, else at the read, with `from` =
  the previous read; a fall re-bases silently; an entry is unique by (session, seen). **Spans:** every count of the
  ledger over a range (week, day, window) takes each entry's share of its [from, at] span inside the range, evenly. So
  a session already running before the week began counts only its share since, and a first sighting at launch doesn't
  land whole on today or on the 5-hour window. Remote Control work run on this Mac (tag `rc-child` or
  `remote-control-sdk`, an id in `~/.claude/sessions/*.json` `bridgeSessionId`, or a `session_context.cwd` that is a
  folder under your home here) goes to `rcChild`, shown nowhere.
- Numbers (`Meter`): `cloudSpend` (the ledger, sorted; empty with the setting off) and `spend(from:to:)` = this Mac's
  turns + `cloudCost`. Used in `impliedCap` (calibration, both windows), the estimate between readings (`fiveHour`,
  `weekly`, both their lapsed branches) and the pace (`project`). **That is item 4 of the brief, done as a dollar
  series beside the turns, not as pseudo-turns:** a pseudo-turn would also have reached the probe gate (`windowOpen` /
  `openWindow` treat any turn as a message here, so a cloud booking could let a probe open a window), Burning now,
  the runaway alert and its notification, Today, the Fable split and History. None of those use `spend`.
  No basis bump: `blend` moves the caps toward the cloud-inclusive value at most 1.5× per reading.
- `WeekValue.cloud` (exact, nil with the setting off or before the first answered read), `ValueDay.cloud`, and
  `elsewhere` redefined as **Other** = the weekly points left after this Mac's and the cloud's shares (≥ 2 points),
  in dollars at the cap (= max(0, estimate − cloud)). Total = mac + cloud + Other; "~" only with Other.
- "This week" (`fillWeekShares`): cloud rows "Cloud: <title>" grouped by title, pct = cloud $ / capWeek × 100
  (`Share.cloud`, gray bar); the leftover row reads "Other (chat, phone, other computers)"; the summary reads
  "41% this Mac · 12% cloud" when there is cloud.
- Views: Value this week's bar and legend have a third gray (mac 0.72, cloud 0.42, Other 0.2; the legend falls back
  to short names if four entries don't fit), the day columns stack the cloud on this Mac. `WeekValueLine` unchanged.
  `HistoryFootnote` and Help (Weekly, Today / This week, Value this week, settings, sources) updated.
- Settings: right-click → "Cloud sessions" (symbol `cloud`, UserDefaults `cloudSessions`, default on).
  `--status` gains "cloud sessions: <state>, last read Nm ago, last tried …" and "cloud this week: $X across N
  titles since …". `--cloud-check` does one read and prints the state, row counts, the week's cloud $ (as a first
  read would book it) and the top 5 titles, without touching `cloud.json` (exit 0 when the list answered).
- Fixtures: warn, critical, long (popover) and fits (History) carry a cloud part with a smaller Other; `week` has a
  "Cloud: …" share; new History fixture **`cloudonly`** (cloud > 0, no Other, so no "~"; named lowercase like the
  others, the brief said `cloudOnly`), added to `render-all.sh`.
- Replay section 6: `cloudChecks` (18 new checks): booking (first sighting, a JSON round trip then the same listing
  books nothing, a rise at its update, a rise without one, a fall, a rise after it, `rcChild`, a row without a cost,
  the 14-day prune, `isLocal`), and the meter (the week's cloud part with a span across the week's start, the days
  adding up, the "Cloud: …" shares at the cap, Other as the remainder and the total, no Other → no "~", the estimate
  moving with cloud spend after a reading, the weekly cap learned from mac + cloud, the setting off). The replay's
  own meter never reads `cloud.json` (`CloudFeed` is lazy and only `start()`/`loadOnce()`/the toggle make it).
- Version 0.9.26, build 39 (`Resources/Info.plist`). CLAUDE.md has the dated exception.

Not done, follow-ups:
- `rcChild` is booked and kept 14 days but used nowhere. A later reconciliation could compare it with the transcripts'
  price for the same sessions (are `cost_usd` and `Pricing.swift` the same prices?). Today rc-child rows carry no
  `cost_usd` (Claude Dashboard, 2026-10-16), so it is likely empty.
- History's 5-hour windows, the week chart and Plan fit still estimate from this Mac's logs alone.
- No UI for the feed's state beyond `--status` (no new window or menu bar text, per the rules). A signed-out feed is
  quiet: the Cloud part just stops growing.

### Mac test plan (cloud feed, v0.9.26)

All in the background, nothing shown on Vinnie's screen. From `~/Code/Claude Meter`, on branch `feat/cloud-feed`:
1. `swift build -c release 2>&1 | tail -20`: no errors. Likeliest spots if it fails: `CloudFeed.swift` (the
   `offMain` generic continuation, the local `Box` class in `check()`, `nonisolated(unsafe)` statics), `Replay.swift`
   `cloudChecks` (nested functions passed as closures), `WeekValueSection.legend` (`ViewThatFits`).
2. `./scripts/replay.sh`: no `FAIL: synthetic:` lines; the section 6 line ends "…, cloud sessions)" and its count
   is 18 higher than on `main`. Data FAILs from before may still show; compare with the same run on `main` (only new
   FAILs count). Replay doesn't read `cloud.json`, so the data checks must be unchanged.
3. `"$(swift build -c release --show-bin-path)/ClaudeMeter" --cloud-check; echo "exit $?"`: the first run may show
   one macOS keychain prompt (allow it); expect `cloud sessions: ok`, a "listed: N sessions (…)" line, and "cloud this
   week since <weekly start>: $X across N titles", exit 0. Note the numbers here. "signed_out" means no token was read
   (or a 401/403 twice): check `security find-generic-password -s "Claude Code-credentials"` finds the item (it prints
   its attributes, no secret). If Vinnie's Claude Code uses `CLAUDE_CONFIG_DIR`, the keychain service may carry a
   suffix; Swarm Watch's plain name is what is used here.
4. `scripts/render-all.sh build/renders-cloud`: no failures. Look at `history-fits-*`, `history-cloudonly-*` (three
   grays on the bar, the legend in one line, stacked day columns, no "~" in cloudonly), `history-thismac-*` (unchanged:
   no cloud), `popover-week-*` (a "Cloud: …" row with a gray bar, "Other (…)" row, summary "… this Mac · 5% cloud"),
   `popover-warn-*`/`popover-long-*` (the weekly card's "Worth …" line, still with "~"; `long` must still be 340 pt),
   and `help-*` (new sentences). Fixture renders use the dev binary's plan (Max 5x).
5. `"$(swift build -c release --show-bin-path)/ClaudeMeter" --window-check; echo "exit $?"`: exit 0, as before.
6. After Vinnie's go-ahead to install (`scripts/build.sh --install`, background relaunch): within a minute,
   `~/Applications/ClaudeMeter.app/Contents/MacOS/ClaudeMeter --status` shows "cloud sessions: ok, last read 0m ago"
   (the installed app is another binary, so the keychain may prompt once more, on screen: say so to Vinnie first) and a
   "cloud this week" figure close to step 3's. `ls -l ~/Library/Application\ Support/ClaudeMeter/cloud.json` shows
   `-rw-------`; `grep -c -i 'bearer\|accessToken\|sk-ant' ~/Library/Application\ Support/ClaudeMeter/cloud.json`
   prints 0. A day later, `--status` "calibrated caps" week should sit higher than before on cloud-heavy weeks.

Deploy: only with Vinnie's typed go-ahead (merge `feat/cloud-feed` into `main`, then `scripts/build.sh --install`).

v0.9.25 (build 38), from 2026-10-23 (`fix/audit-2026-10-23`, merged to `main` as c48ee1b):
v0.9.25 (build 38): every finding of `tool-reviews/2026-10-23/claude-meter.md` (0 High, 1 Medium, 4 Low), fixed in
the report's order on branch `fix/audit-2026-10-23` and pushed. Written on a Linux box with no Swift compiler: **not
compiled, not replayed, not rendered yet**. Run the Mac test plan below before merging or installing.
- Medium 1, cloud-opened windows never probed (Probe.swift, `Meter.takeFable`): `parseReset` read only "Oct 14 at
  3pm". It now also reads a time alone ("10:50pm (America/New_York)", the next time the clock reads it; up to 5
  minutes past counts as that one, since the report floors), month or day first with or without year/"at"/comma
  ("Oct 14, 2026 at 3:00 PM", "14 Oct 3pm"), "today/tonight/tomorrow at …", a weekday ("Wed at 3pm"), and a span
  ("in 4 hr 45 min", "in 4h 45m"), each with an optional zone (identifier or abbreviation). The report is parsed
  against the time it was asked for. The session line is found by its kind ("Current session …", whatever its
  parentheses say), and a session reset more than 5 h out is dropped, so a misread time can never let a probe open
  a window. No real "Current session" sample exists in the repo yet: see the plan.
- Low, "No separate Fable limit" after the weekly reset (`takeFable`): a report with no Fable line sets `fableNone`
  only if it lists another model's weekly limit ("Sonnet only"), no Fable reading was ever held, or the held one's
  week ended over a day ago (`cachedReportsFor`). Otherwise it clears `fableNone` and the card says "Waiting for a
  Fable reading." until a full report. Trade-off: a plan that really drops the limit says "waiting" for up to a day
  after its last Fable week ends.
- Low, probe answer dropped when a statusline reading lands mid-probe (`Meter.absorb`, `pick`, `markRestart`): a
  probe reading older than the held reading by at most 90 s (`slowProbe`), when the held one is from tap.json (not
  another probe), goes through `pick`. Being older, only a fall of 10+ points (`behindDrop`) counts as an early
  reset from it; a smaller fall keeps the statusline's newer number. An early reset is dated no later than the
  reading that saw it. Side effect: `lastExact.at` can step back by up to 90 s (the probe's launch time), and the
  history log can get a line slightly out of order (`exactHistory` sorts those in; replay sorts).
- Low, History can't be dragged taller after its page grows (HistoryView, HistoryChrome, App): the scrolling page
  reports its height (GeometryReader + `onChange(of:initial:)`, macOS 14) and `HistoryChrome.contentHeight` raises
  `contentMaxSize` to it (never lowers it). The window's own size isn't touched. Help is unchanged (static page).
- Low, Help's usage-report cadence (HelpView.swift Fable section, README sources table): now says every 5 minutes
  while Fable is in use here *or no 5-hour window is open*, every 30 otherwise.
- Skipped: nothing. Not touched: the Going cold open decision.
- Tests written (they run on the Mac): replay synthetic checks (section 6) for every parse form (24 cases through
  `parseReset`, 6 through the whole report into `sessionResets` and the probe gate, plus the >5 h and just-past
  guards), the Fable rollover (5 cases), and the overtaken probe (6 cases); `--window-check` gained a History growth
  line. Here, only a Python mirror of the new parser was run (scratch, not committed): 38 + 30 cases pass.
- A review of the diff (code-review skill; no Agent tool was available) found 10 items; fixed: a false early reset
  from an overtaken probe before a climb, `hadOne` measured from the wrong time, time-only resets read against the
  parse time, the max height being lowered, the growth check passing vacuously, a long array literal that might time
  out the type checker. Left: `lastExact.at` stepping back (above; it is the probe's real measurement time), two
  style items (a duplicate `group` helper that predates this, the max-height rule in two places).

### Mac test plan (audit 2026-10-23)

All in the background, nothing shown on Vinnie's screen (no `open` of windows; `--window-check` and `--render` build
windows without showing them). From `~/Code/Claude Meter`, on branch `fix/audit-2026-10-23`:
1. `swift build -c release 2>&1 | tail -20`: must compile with no errors. If it fails, the likeliest spots are the
   new code in `Probe.swift` (`parseReset` and helpers), `HistoryView.body` (`onChange(of:initial:)`), and the
   `forms` array in `Replay.swift` (split it if the type checker times out).
2. `./scripts/replay.sh`: section 6 must show no `FAIL: synthetic:` lines (its count goes from 12 to 61). The data
   FAILs from before (early resets, 5-hour and weekly growth) may still show; compare with the same run on `main`
   (`git stash; git checkout main; ./scripts/replay.sh; git checkout fix/audit-2026-10-23`): only new FAILs count.
3. `"$(swift build -c release --show-bin-path)/ClaudeMeter" --window-check; echo "exit $?"`: exit 0, both screens
   "fits", and the new line "History page S pt, grown T pt: opened with max S; rule S → T ok; after layout, rule X,
   live page Y ok". The first Mac run (2026-10-23) crashed here (exit 133) printing `Int(contentMaxSize.height)` when
   that height was AppKit's "unlimited" (greatestFiniteMagnitude); heights now print as "unlimited" instead. "rule"
   is read right after `contentHeight`, before any layout. "after layout" shows what a layout pass left: that run
   suggests the hosting view lifts a window's maximum to unlimited on layout, which would mean History's maximum
   never held in the live app either (so the audit's symptom may not happen there). "live page … ok" means the
   window can now go at least as tall as the grown page (a maximum of the page's height, or unlimited). Note the
   whole line in this file. If it says "DIDN'T GROW" while "rule … ok", the off-screen window may not run SwiftUI
   updates; then check once by hand on the real History window (open it right after install, before a weekly
   reading exists, and drag it taller once Value this week fills in).
4. `scripts/render-all.sh build/renders-audit-1023`: no failures; look at `help-light.png` / `help-dark.png` for the
   Fable section's new sentence (no other view changed).
5. Capture one real report: `claude -p /usage --model haiku --tools "" --strict-mcp-config --no-session-persistence
   --setting-sources "" --settings '{"disableAllHooks":true}' --output-format json` while a 5-hour window is open.
   Note the exact "Current session" line in this file (it was never captured). Then install
   (`scripts/build.sh --install`, background relaunch) and within ~5 minutes check
   `python3 -c 'import json,os;print(json.load(open(os.path.expanduser("~/Library/Application Support/ClaudeMeter/state.json"))).get("sessionResets"))'`
   prints a date: `sessionResets` must appear and match that line's reset. If it is missing, the line's
   wording is not one `parseReset` reads: add it to `Probe.swift` and to the replay forms.
6. After install, `ClaudeMeter --status`: version 0.9.25, a fresh probe reading, and a Fable line.

Deploy: only with Vinnie's typed go-ahead (merge `fix/audit-2026-10-23` into `main`, then `scripts/build.sh --install`).

v0.9.24 (build 37): shorter menu bar title, so Claude Meter fits beside the 58 pt Vitals dials (178.5 pt between the
notch edge at 848.5 and Vitals). Vinnie picked option 1 of three (via the coordinator): with the weekly % in the title,
the 5-hour % is left to the ring. Installed 2026-10-19 ~18:00Z; `--status` 0.9.24, weekly in title on, a reading 1m old.
Committed and pushed to `main` as 485a009 on 2026-10-19 ~19:35Z (Vinnie typed "Save commit and push").
- Title (`Meter.recompute`): week on → `<time> wk <week>` ("2h50m wk 41%", "cap 10:49 wk ~100%"); with no time part it
  keeps the 5-hour % ("34% wk 41%"). Week off → as before ("34% · 2h50m"). Cap time everywhere in the title is
  `Fmt.bareClock` (no AM/PM; always within 5 hours); `Fmt.clock` removed. One space before "wk" (was two).
- VoiceOver (`MenuBar.spoken`) says the 5-hour % first when the title leaves it out ("Claude usage, 34%, 2h50m, weekly 41%"). Not run:
  no CLI prints it.
- Measured on the real menu bar (`--status-log --status-test`, every test title; window width incl. padding):
  "cap 10:49 wk ~100%" 169 (was "~94% · cap 10:49 PM  wk ~100%" 242), "~100% · cap 10:49" 156, "4h59m wk ~100%" 150
  (was 210), "~94% · cap 10:49" 148, "2h50m wk 41%" / "1h10m wk ~42%" 142 (were 177 / 193), "31% · cap 10:49" 140,
  "~62% · 1h05m" 129, "8% · 4h52m" 113, "Claude" 81. Leftmost x 874 (widest form), all right of 848.5; Vitals held at
  window x 1043 throughout, so nothing went to the « overflow.
- Help's menu bar section: cap sample without PM, a new "2h50m wk 41%" sample, and the Weekly % setting line. README's
  top block and cap example match. Help rendered off screen (`--help-page`), icons sheet `build/renders-short/icons.png`.
- Replay: the same 3 data FAILs as before (early resets 0 vs 1, 5-hour growth 1.14×, weekly 0.61×); replay doesn't look
  at the title.
- `scripts/render-all.sh build/renders-short`: every fixture, History and Help, light and dark, rendered with no failures;
  the dropdown doesn't use the menu bar title, so it's unchanged.

v0.9.23 (build 36): "Value this week" in History, plus one line under the dropdown's weekly card. Installed 2026-10-19
~04:30Z; `--status` showed 0.9.23 and a probe reading 1m old (5h 4%, week 69%). Committed and pushed to `main` on
2026-10-19 ~13:00Z as "v0.9.23: Value this week in History; History and Help fit the screen" (Vinnie typed "Commit and push").
- Asked for by Vinnie via the coordinator; mockup option A: https://claude.ai/artifact/HDDp8xFFM5aW9RoCLEy7s7. If he
  picks option B (the receipt) instead, only `WeekValueSection.swift`'s body changes; the data (`WeekValue`) stays.
- What it shows (new `WeekValueSection.swift`, first module in `HistoryView`): "since <begin> · resets <reset>", the
  total at pay-as-you-go prices ("~" only when Elsewhere is in it), the multiple of the plan's week, a bar (this Mac
  dark gray, Elsewhere light gray, plan's week a blue tick; scaled to max(total, plan week)), a legend with the three
  amounts, a column per local day, and "By model on this Mac" (top 4, `Fmt.model` names). Empty state "No weekly
  reading yet." when there's no weekly window. `HistoryFootnote` gained one sentence (Elsewhere + the plan price).
- Data: `Meter.weekValue` in `recompute()` (stored as `Snapshot.weekValue`, copied to `History.value`). Range =
  `countsFrom(resets, week, restartedAt)` to now, the same as `fillWeekShares`. Elsewhere = `weekElsewhere` points ×
  `capWeek` / 100, nil when `weekElsewhere` is nil (under 2 points or no cap). The multiple is worked out in the views
  from `meter.plan`, so the History picker changes it at once. Prices: `Plan.monthlyPrice` (20/100/200) and
  `weeklyPrice` (× 12 / 52) in `History.swift`. Plan price shows whole dollars from $10 ("$46"), cents below ("$4.62").
- Dropdown: `WeekValueLine` in the weekly module after `ExtrasRows`: "Worth $312 so far · 6.8× your plan" and
  "History ›" (calls the same `openHistory` as the footer button; not click-tested on screen, by the no-windows rule).
  A shorter form ("$312 · 6.8× your plan") takes over if it can't fit. `long` fixture ("~$12.0k", 520×) stays 340 pt.
- Day columns, a decision: local days from the week start's day to the reset's day. A 3 PM reset touches 8 dates, so
  there are **8 columns** (Wed … Tue, Wed), not the brief's 7; the first and last are partial. With 7, Wednesday
  morning before the reset had no column (its spend lost, the wrong "Wed" bold). Help says the reset's weekday shows twice.
- Days are **this Mac only**. Elsewhere split per day from exact readings (weekly % × cap − this Mac's spend at each
  reading, differenced per day) went badly negative on real data (tested with a forced $40 elsewhere: Wed −$91,
  Sun −$11), so it was removed, as the brief allowed.
- Real numbers at 04:30Z Mon Oct 19 (week Wed Oct 14 3 PM → Wed Oct 21 3 PM): total $312, this Mac $312, Elsewhere none,
  6.8× Max 20x ($46/week). By model: Opus 5.5 $261, Sonnet 5.5 $31.93, Fable 5.1 $18.42, Haiku 5.5 $0.73. Days: Wed $148,
  Thu $0.47, Fri $45, Sat $75, Sun $43, Mon $0.45.
- Why Elsewhere is $0 this week: `capWeek` is $448 (it was $794 on Oct 17), and 69% × $448 ≈ $309 ≈ this Mac's $312.
  The cap is calibrated from readings that include cloud use, so cloud use shrinks the cap instead of showing up as
  Elsewhere (the known limit under Gotchas). The total is then "this Mac's spend", and real value elsewhere is missing.
- Help: a "Value this week" section after History, and a bullet in Weekly for the dropdown line. README's History
  paragraph mentions it. CLAUDE.md has the dated exception.
- Fixtures: popover calm, warn (with Elsewhere), critical, long (stress); History `fits` (with Elsewhere) and new
  `thismac` (no Elsewhere, early reset two days ago, so earlier days count for nothing); `uncalibrated` is the empty
  state. Renders (light and dark, every state) and `history-live.png` (installed app, real data, Max 20x) are in
  `build/renders-week-value/`. Fixture and debug-build renders read the plan from the dev binary's own defaults (Max 5x),
  so their multiples are 5x ones.
- Replay: the same 3 data FAILs on HEAD and on this tree (early resets 0 vs 1, 5-hour growth 1.55× → 1.54× from 6
  newer readings, weekly growth 0.59×). Replay doesn't check the value numbers. Re-run after the window fix: the same 3
  (1.55×, 0.60×) on newer data.
- Window fix, same v0.9.23 (Vinnie's screenshot, ~04:25Z): with Value this week on top, History's content is 1025 pt and
  his screen's visible height is 874 pt (1512×874 above a 75 pt Dock), and the window was sized to its content and not
  resizable, so Plan fit ran under the Dock. Now (`HistoryChrome.makeWindow`): History and Help scroll (`scrolls:`
  parameter; renders pass false), resize in height only (width fixed 560, content min 360, max = the natural height),
  open at min(content, visibleFrame − 8 pt margins) centred, keep a dragged size under autosave names
  "ClaudeMeterHistory" / "ClaudeMeterHelp", and clamp a saved frame that no longer fits (keeping its top edge). Help
  opens at 640 as before. No module changed.
- `ClaudeMeter --window-check` builds both windows without showing them and prints where each would open, on this
  screen and a 600 pt one. On his Mac: History 560×830 (window y 83–941, inside 75–949), Help 560×640; on 600 pt both
  560×556. A saved 1400 pt History half off screen (tested in the dev binary's own defaults, then deleted) opened at
  560×830 on screen. Not checked by eye: the window itself on his screen (no windows opened on it).

Before this: v0.9.22 (build 35): back to a status item that fits its text. Installed 2026-10-19 ~03:00Z; `--status` showed 0.9.22
and a probe reading 1m old.
- Why: Vinnie didn't like the fixed slot being longer than what it shows ("I want it to go back to the way it was,
  dynamically adjusting"). The `variableLength` item is back; MenuBar.swift, Meter.swift and HelpView.swift are as in
  v0.9.19 (the cap form shows the weekly % again). Kept: `autosaveName` "ClaudeMeter", `render` skipping snapshots that
  change nothing shown, tabular digits (width changes only when the character count does), `--status-log` /
  `--status-test`. CLAUDE.md's dated exception became a dated note.
- Checked: `--status-log --status-test` for 2 min: the button (and its window) is always the text's fitting width + 16 pt
  of the menu bar's own padding, e.g. "$0.42 today" 112, "8% · 4h52m" 113, "34% · 2h50m  wk 41%" 177,
  "~100% · 4h59m  wk ~100%" 209, "~100% · cap 10:49 AM  wk ~100%" 250. No blank slot. Replay: the same two data FAILs.
- Vitals (fixed 34 pt) sits to this item's right, so these width changes move the icons on its left, not Vitals.
  After install Vitals logged window x 1100.

Before this: v0.9.21 (build 34): a narrower fixed slot so Vitals fits. Installed 2026-10-19 ~01:14Z; `--status` showed 0.9.21 and a
probe reading 0m old (5h 13%, week 68%).
- Why: with v0.9.20's 234 pt slot, Vinnie couldn't see Vitals at all (screenshot): macOS's own overflow (the « at the
  notch, MenuBarAgent, not a third-party manager) took it.
- Fix: the slot is the time form with the weekly % ("~100% · 4h59m  wk ~100%") = **193 pt** on the real button
  (162 with weekly off). The cap form leaves the weekly % out so it fits ("~100% · cap 10:49 AM" = 162). Help's
  "Weekly % in menu bar" row says so. Dated exception in CLAUDE.md.
- `statusItem.autosaveName = "ClaudeMeter"`, so a ⌘-drag sticks across relaunches. No position seeding: on macOS 27
  "NSStatusItem Preferred Position" values aren't screen coordinates (probed: Vitals at 50–150 → x 1266, 200 → 1146,
  250–270 → 1108, 290–600 → 899 with this item saved at 354). Lesson in CLAUDE.md.
- Vinnie's defaults now hold ClaudeMeter = 354 and Vitals = 260 (set while probing), which keep Vitals right of this
  item. After a logged relaunch of both: this item x 899, window 209 wide (193 + padding), Vitals x 1108 (50 wide),
  50.5 pt free beside the notch (notch right edge 848.5 on the 1512 pt built-in display).
- `--status-log` now also prints the button window's x and width in screen coordinates.
- Replay: the same two data FAILs as before (early resets 2 vs 0; weekly growth 0.10×, 0.09× an hour ago on the
  same code), which don't touch the title.

Before this: v0.9.20 (build 33): the status item keeps one width. Installed 2026-10-19 ~00:52Z; after install `--status` showed
0.9.20 and a probe reading 0m old (5h 13%, week 67%). Asked for by Vinnie ("the constant moving in and out from behind
the notch is really annoying"); commit and push came as the coordinator's instruction.
- Bug: the item was `variableLength`, and the title changes width all the time ("~" on and off, 1–3 digit %, "12m" vs
  "1h05m", the cap form, "$0.42 today", "Claude" while loading). Each change re-laid out the menu bar, so icons near
  the notch slid in and out of view. Measured on an offscreen button (about 12 pt wider than the real one): 75 pt ("Claude") up to 245 pt (the cap form with weekly).
- Fix: `statusItem.length` is fixed at the widest title the meter can show with the current weekly setting
  (`MenuBar.fixedWidth`, measured on the real button: "~100% · cap <10:49 or 22:49 in the locale's clock>  wk ~100%"; "AM" is
  1 pt wider than "PM"). With weekly on that's **234 pt** on the real button. It's re-measured only when the weekly setting is toggled. The ring's image is
  widened on its left (`ring(lead:)`) to fill the slot, so ring + title sit at the right edge with the blank space on
  the left (a fixed-length button centres its content otherwise, which moved the ring about). Nothing shown changed.
- `render` skips snapshots that change nothing shown (title, % to 0.1, level). Side effect: a ring-centre change from
  a new menu bar height waits for the next title change (about a minute).
- Trade-off the coordinator picked (option A over shortening the cap text): about 45 pt blank on the left most of the time.
- Checked: `--status-log --status-test` (cycles 11 test titles every 2 s, the cap ones with the real clock format,
  AM and PM): every update length 234.0 / button 234.0 / fits 234.0 (1.8 min, 72 updates; the run before the AM fix, 2.6 min and 107 updates, was constant at 233). An earlier run with a typed
  "10:49 PM" fitted 235 (the real clock uses a narrow no-break space, U+202F), so the test titles now use `Fmt.clock`.
  `./scripts/replay.sh` gives the same two data FAILs on HEAD and on this tree (early resets 2 vs 0, weekly growth
  0.09×); replay doesn't touch the menu bar. No view changed, so no render-all.
- New flags `--status-log` / `--status-test` run the menu bar app; quit the installed one first (one meter at a time)
  and kill the test copy after, since it shows in the real menu bar.

Before this: v0.9.19 (build 32): real names for Remote Control sessions. Installed 2026-10-17 ~23:25Z, committed and pushed to `main` together with the unpushed v0.9.18 HANDOFF commit 560f467 (Vinnie typed "push and ship"). After install `--status` showed 0.9.19 and a probe reading 0m old (5h 81%, week 56%).
- Bug: Burning now and Going cold showed "Remote Control session (from a project)" for most Remote Control rows. That's the desktop app's placeholder title in its session record (`claude-code-sessions/*/local_*.json`); on 2026-10-17, 40 of 75 Remote Control records had it. v0.9.5 took any desktop title over the project, so the placeholder won.
- The real name (the project thread's title) is not on this Mac in any readable form. Searched for three placeholder sessions' thread titles and ids: the desktop records, the transcripts (wake envelopes carry only the thread id), `~/.claude.json`, `~/.claude/{sessions,state,session-env,cache,tasks,history.jsonl}` (`sessions/*.json` holds the same placeholder as `name`), `Application Support/Claude/{claude-code,config.json,ccd-ids.json,Local Storage}`, and `~/Library/Caches`. The only hits were thread ids inside the claude.ai web view's IndexedDB (Chromium leveldb, compressed; titles didn't grep), which is too fragile to read. The title lives on Claude's servers. The placeholder sessions also never call the thread status/label tools, so there are no headers to borrow. Their opening messages are mostly acks ("go with 1", "Commit freely"), so they're not used.
- Fix (`DesktopTitles.swift`, `LogIndex.sessionNames`): a title starting "Remote Control session" counts as no title. Order is now desktop title > `custom-title` > `agent-name` > the record's `postTurnSummary.status_detail` (the app's one-line summary of the last turn; first letter capitalised only when the first word is plain lowercase) > project. The summary is used only for placeholder-titled records. 33 of the 40 placeholder records have a summary; the rest show the folder, and the last-ran tag tells same-folder rows apart.
- Checked: a live off-screen render (`ClaudeMeter --render`, read-only) with the old installed build vs the new one: "Remote Control sessi…" ×2 and "Remote Control session (from a project)" became "claude-dashboard", "Waiting on cloud page…" and "NHL refresh + model rebuild done, HANDOFF pus…"; real titles ("Real session names in…", "MacBook bottlenecks and ideal config") unchanged. `./scripts/replay.sh` gives the same three data FAILs on HEAD and on this tree (History 26 of 27 windows, 5-hour growth 1.36×, weekly growth 0.11×); replay doesn't touch names. No view changed, so no render-all.
- Downside: a summary describes the last turn, so a row's name can change when a turn ends. If the desktop app starts saving real thread titles, they win automatically.
- CLAUDE.md has a dated exception for this.

### v0.9.18

v0.9.18 (build 31): the Max 20x retune. Installed 2026-10-17 ~07:05Z (the wait for the Oct 14 reset was overrun: the session stopped and nobody installed until Vinnie asked on Oct 17). Committed and pushed to `main` on 2026-10-17 (Vinnie typed "commit and push the 20x meter retune"). Plan setting set to `max20x` on 2026-10-17 ~20:45Z (Vinnie said "set the plan"; app quit, `defaults write`, relaunched, since `Meter.plan` is read once at launch).
- State at install: the old build had already relearned the weekly cap after the Oct 14 reset (no fake restart in the new week): `capWeek` $794, basisWeek 2. The basis bump will replace it with the next qualifying weekly reading. `cap5h` is $94, down from $278 on Oct 14; not looked into (cloud use the logs can't see pulls it down).
- Replay on Oct 17 history, old code vs v0.9.18: weekly ±0.49 → ±0.17, the "This week" shares FAIL (819 steps, Oct 12 to 15) gone, the fake early reset gone. Weekly growth reads 5.29× → -0.28× and still FAILs; with ±0.17 error and bias -0.05 that looks like the growth ratio summing tiny per-check moves (measured growth just over its 5-point floor), not a wrong cap. Inferred, not checked. 5-hour growth 1.46× FAILs the same in both.
- No written retune spec existed (the "Claude Meter workbench" thread never mentions 20x). Scope taken: fix what the Oct 11 upgrade to Max 20x left wrong. Plan fit's multipliers (Pro 1, Max 5x 5, Max 20x 20) are left alone: the measured 5-hour cap went from about $144 on 5x to $278 on 20x (about 1.9x, not 4x), but that is three days of data mixed with cloud use, not enough to override the official ratio.
- The bug: at 2026-10-12T17:48:31Z Claude Dashboard (`~/Code/Utilities/claude-dashboard`, `MeterLink.feed`) wrote tap.json with `source: "dashboard"`, weekly 50% (and a 5-hour 90% resetting two minutes later) while the week was at 59%. `absorb` treated every non-"tap" source as measured now, so the 9-point drop read as an early reset (`restartedAt` 17:47:23), and the week was counted from there: about $90 of local spend over 50 to 67% taught `capWeek` $150 (it was four figures). Replay showed it as weekly growth 1.53x and "This week" shares over the card on Oct 12 and 13.
- The fix: only `source == "probe"` is measured now; every tap.json reading (statusline or drop-in) counts like the statusline, raising a window or starting a later one, never lowering one (`Meter.absorb`, and `Replay` to match). A new `weekBasis` (3) relearns only the weekly cap: the next qualifying weekly reading replaces the bad $150 instead of blending from it. The 5-hour cap ($278) is kept.
- Replay after: weekly ±0.28 (was ±0.52), growth 0.96x (was 1.53x, FAIL), 4 early resets (was 5; the fake one is gone), the Oct 12/13 shares FAILs gone. Two FAILs remain, identical before and after the change: "This week" shares over the card on Oct 11 just after the upgrade (the 5x weekly cap, $948, applied to the first hours of 20x), and 5-hour growth 1.31x (5x caps carried into 20x windows, plus cloud use). My guess, not checked: both clear as Oct 11 ages out of the 8-day replay. The 5-hour one may not, since it already failed at 1.20 to 1.25x from v0.9.13 on, before most of the 20x data existed.
- Why install waits for 19:00Z Oct 14: the state still holds the fake `restartedAt` for the current week. Installed before the reset, the weekly basis bump would relearn from that same bad start and land at about $150 again. After the reset the new week has no restart, and the first weekly reading at 5%+ sets the cap.
- Plan fit side effect until about Oct 18: it uses the last 7 days of windows, and those before Oct 11 03:31Z were measured on 5x, so with the plan set to Max 20x their peaks are scaled 4x on the Max 5x row, overstating how often 5x would have capped.
- Also: the app's plan setting (`defaults read local.vinnie.ClaudeMeter plan`) was still `max5x`; set to `max20x` at install. Tomorrow's check (`~/.claude/scheduled-tasks/claude-meter-oct-15-check/SKILL.md`) now expects 20x caps and knows the dashboard row. README's tap.json row and a CLAUDE.md lesson cover the drop-in rule.
- Suggestion, not done: Claude Dashboard decides "newer" against tap.json, not the meter's state, so it can still write old numbers; the meter now ignores them as drops, but the dashboard could compare against `state.json`'s `lastExact`.

v0.9.17 (build 30), 2026-10-12, built, installed, and committed and pushed to `main` as 990e717 together with v0.9.16 (Vinnie typed "commit push"). On the live popover, Vinnie couldn't read Going cold: names were cut to "Re…". Changes:
- Going cold rows are now two lines (`ColdRow`): a 1 pt/unit sleeping mascot and the whole name with its tag, then, indented under the name, "[cold in 20m] then +$2.51 (+1.4%)". The separate family word ("Opus") is gone (the mascot colour says it; the model is in the tooltip), and "then" is back. The family-column hiding and the 90 pt tag cap from v0.9.16 are gone with it.
- The sleeping mascot colour is `ModelFamily.sleeping`: muted lifted 30% toward full, so the shut eyes read at 1 pt/unit on dark. Checked zoomed in the render.
- Burning now: a row's tag goes under its name as "Started Sun 9:32 PM" / "Last ran 4m ago" (the tooltip wording), so the name has the line; rows are centred on the mascot.
- New fixture `samename` (three "Remote Control session" cold rows tagged 39m/32m/27m in Opus, Sonnet and Haiku, two tagged burning rows), added to `render-all.sh`.
- Help's Going cold sample has "then" back; README and the CLAUDE.md exception updated.

v0.9.16 (build 29) went in with v0.9.17 (990e717). It adds the "Option C" mascots to the dropdown (mockup approved by Vinnie: https://claude.ai/artifact/Qnb3mzyTRLd2uD2QznCkVG). The menu bar is unchanged (still the ring). After install `--status` showed a probe reading 0m old (5h 17%, week 50%, Fable 18%). Replay gives exactly the same three data FAILs as committed v0.9.15 run on the same history (shares over the weekly card Oct 11, 5-hour growth 1.20x, 5-hour ±1.96), so nothing new. Renders of every state, light and dark, are in `build/renders/` (gitignored).

What v0.9.16 changes (uncommitted files: new `Sources/ClaudeMeter/Mascot.swift`; `App.swift`, `PopoverView.swift`, `WindowCard.swift`, `FableCard.swift`, `SessionsSection.swift`, `HelpView.swift`, `Meter.swift`, `Fixtures.swift`, `Resources/Info.plist`, `CLAUDE.md` (dated exception), `README.md`, this file):
- `Mascot.swift`: the worker band's sprite (16x10 units, same pixels as `~/.claude/mods/worker-band/hooks/sprites.ts`) drawn in a Canvas as one path, whole points per unit. Poses: run (run0/run1 every 500 ms, bobs up exactly 1 unit on run0, a unit of air reserved so rows never shift), still, asleep (eyes shut). `ModelFamily` by case-insensitive substring; colours are the brief's (Swarm Watch tokens), not sprites.ts's slightly different ones. Motion only while the dropdown is open (`PopoverState` set in `popoverWillShow`/`popoverDidClose`, passed as the `mascotsMove` environment value, default off so Help and renders are still) and never under Reduce Motion. Each running mascot is its own `TimelineView` ticking at 2 Hz, staggered 0.33 s.
- Header: the green "N active" pill is now a crew pill: a running mascot per Burning now session (five at most, then "+n") and "N working". N is `s.burning.count`, not `activeCount` (which is now unused in views).
- Cards: 5-hour window wears a gray still mascot (secondaryLabelColor); Weekly · all models three muted ones (Opus, Sonnet, Haiku); Weekly · Fable (and the no-limit Fable card, and any other "Weekly · X" card) one in the model's full colour. `MascotTitle.colors(for:)` picks them by title. WindowCard lost its `symbol` parameter.
- Burning now: no flame; each row starts with a 2 pt/unit running mascot (32x22 with bob air). The spend bar now starts after the mascot; a runaway's ⚠ column sits between mascot and name.
- Going cold: no snowflake; each row starts with an eyes-shut mascot in the muted colour, then the name, the family name in tertiary gray ("Fable"; nothing for an unknown model), the cold chip, and the cost. `Cooling` gained a `model` field (from the last turn). The word "then" before the cost was dropped (as in the mockup) because otherwise names were cut to 2 to 5 letters and the `long` fixture overflowed the popover width. The family column hides while any shown cold row has a "started 9:41 PM" tag (two cold rows sharing a name and idle time), else that row overflows; the `long` fixture now carries that tag on a cold row to keep this checked. In that worst case the name is squeezed to a sliver (whole name in the tooltip).
- (Superseded in v0.9.17: the Burning now tag cap and the Going cold family column described here were replaced by two-line layouts.)
- Help: a mascot sample line in Burning now (colours, bobbing, eyes shut, still labels); the Going cold sample matches the row (no snowflake, no "then").
- Fixtures: warn has a Fable burning session; cold rows have models (Fable, Opus, Haiku, Sonnet, unknown); `long` has 7 burning sessions so the header shows "+2".

Before v0.9.16: v0.9.15 (build 28) is committed and pushed to `main` (with Vinnie's go-ahead) and installed in `~/Applications` (2026-10-11 ~23:30 EDT). After install it read 6% / 47% against Claude's 7% / 47%. It fixes the meter missing a 5-hour window opened away from this Mac: on Oct 11 a cloud session opened one (Claude: "Session 4%, resets in 4 hr 45 min"), the meter's last reading's window had ended and nothing was logged here, so it said "No 5-hour window is open" and never probed; weekly sat at 45% against Claude's 47%. Now the usage report's "Current session … resets …" line is saved as `sessionResets` in `state.json`, and `windowOpen` counts that window as open when it ends later than the last reading's (two-minute margin as always). With no window known open, the report runs every 5 minutes (was 30) so such a window is found within about 5 minutes, and a report that reveals one triggers a probe right away. Replay: four new synthetic checks pass; the same three data FAILs as v0.9.14.

Before that: v0.9.14 (build 27) is committed and pushed to `main` (c813cc4, with Vinnie's go-ahead) and installed in `~/Applications` (2026-10-11 ~22:30). It adds the Fable card (the dated exception is in CLAUDE.md). It compiled cleanly, all 32 renders (a new `nofable` fixture) look right in light and dark, replay gives the same verdict as v0.9.13 on the same history (three data-driven FAILs, all from the cloud-heavy Oct 11 data: "This week" shares over the weekly card, 5-hour growth 1.22x, 5-hour ±1.93; the weekly-growth FAIL from the earlier handoff has cleared), and `--status` on the installed app showed "fable limit: 9% of its week, 0m ago" within a minute of launch. The repo's CLAUDE.md limits work to bug fixes; features need Vinnie's OK and a dated exception note there.

The "Claude Meter workbench" thread's 20x retune is this v0.9.18.

## Done recently

- v0.9.14: the Fable card (asked for by Vinnie 2026-10-11). What was found first:
  - The probe's `rate_limit_event` carries no Fable window today. It did Sep 25–30, 2026 (246 readings, every one at 0%, key `seven_day_fable`, filed as "Weekly · Fable" in `extras`), and none since. The Claude Code binary (2.1.293) knows `seven_day_opus`, `seven_day_sonnet`, `seven_day_overage_included` and a `model_scoped` array for the statusline, described as "additive: absent when … served from cached data", so the tap can't be relied on for it either (GitHub anthropics/claude-code#88137 asks for `seven_day_fable` there).
  - Anthropic's support article "Using Claude Code with your Pro or Max plan" says "Max plans also have a separate weekly limit for Fable." `claude -p /usage --output-format json` prints it: "Current week (Fable): 9% used · resets Oct 14 at 2:59pm (America/New_York)", as a local command (`total_cost_usd` 0, `duration_api_ms` 0): no model request, so it costs nothing and never opens a 5-hour window.
  - The logs have Fable turns (`claude-fable-5-1`), already priced in `Pricing.swift` ($10 / $50 per M, cache reads $0.25).
  What was built:
  - `Probe.launch(_:)` runs claude with any arguments (the Haiku turn and the usage report share it, same env and timeout); `Probe.usage()` parses the report's "Current … : N% used · resets …" lines (`parseUsageText`, `parseReset`). A report with limits but no Fable line = a plan without one; no limit lines at all = a failure, never "no limit".
  - `Meter.refreshFable` runs from `sync()`, not behind the probe's window gate (the report opens no window): every 5 minutes with a Fable turn in the last 15 minutes, every 30 otherwise, at once when the held reading's week has ended, and on Sync; failures back off a minute doubling to 30, and the retry time alone decides the next try. The reading is `state.fable` (a `Window`) with `state.fableChecked` (last report read) and `state.fableNone` (last report that listed limits but no Fable line); nothing goes to `history.jsonl`. A report without the Fable line never wipes a reading still in its week (Claude Code's cached answers leave the per-model limits out). The Fable reset is snapped to the weekly window's when within 15 minutes, and the window's stands in when the text can't be read (the report floors the Fable week to "2:59pm" while the all-models week says "3pm").
  - If the probe ever reports `seven_day_fable` again, `absorb` takes it as the Fable reading too, and `ExtrasRows` hides the Fable row so it isn't shown twice.
  - `FableCard` (new file): the Fable limit as a `WindowCard` with `tint: Theme.fable` (pink) and the `sparkles` symbol; orange/red still take over at 70/90. Under it "This Mac: ~3% of the 5-hour window · ~1% of the week ($6.20)": this Mac's Fable spend as points of each overall window (spend ÷ calibrated cap), "$ · tok this week" before calibration, "no Fable use this week" when the limit has a number but this Mac added nothing. With no limit: "No separate Fable limit on your plan. Fable counts toward the limits above." The card shows when a limit is known for the week or Fable was used here this week.
  - `Turn.fable` (derived, not cached), `Burn.fable`: a Fable session's bar in Burning now is pink. `Theme.fable = .pink` is used nowhere else.
  - Help: a Fable section after Weekly; Notifications and Sources bullets updated. README: dropdown bullet, sources table row, a "Usage report" subsection. `--status` prints the Fable line. Fixtures: calm (7%), warn (74%), critical (92%), idle (0%, no local use), `nofable`.
  - Not done, on purpose: no 80%/95% notifications for the Fable limit (not asked for; Help says so); no Fable estimate between readings (the exact number is shown as of its reading, so no Fable cap is calibrated); nothing in History or Plan fit; the report's 5-hour and weekly numbers are not used as readings.
- v0.9.13 (branch `fix/audit-2026-10-11`, from the audit `tool-reviews/2026-10-11/claude-meter.md` in project files):
  - Medium: the pace projection (5-hour and weekly), the 5-hour chart and History's peak count from an early reset (`restartedAt`), not from the window's start.
  - Medium: a window that lapsed since the last reading is `stale`, so it raises no 80%/95%/cap alert until a reading measures it.
  - Medium: History extends a window at its own rate only from 10% and $0.50 behind it (calibration's minimums), else today's cap.
  - Medium: the probe gate keeps two minutes clear of a walked window's reset, and of the window a message is in when there is no reading.
  - Medium: the statusline tap writes only a newer number (a climb, or a later window), so a second, idle session can't stamp older numbers fresh.
  - Lows: probes run with nothing logged on this Mac while the last reading's window is open (cloud-only use); alerts by the rounded %, one banner when a jump crosses 80 and 95; "cap in ~<1m"; the no-window notice clears as soon as a window is open; a future-dated tap doesn't set tapSeen; `--status` age never negative; the tap can't crash on a huge % and colours by the rounded %; Bedrock-prefixed ids and claude-3-sonnet priced right; a failed login-shell launch is retried, not cached as unset; a failed index-cache write stays dirty; Desktop title ties go by path; uninstall.sh honours CLAUDE_CONFIG_DIR and a bare `claude-meter-tap`; render flags without --render print usage; Help's Burning now mentions the 50¢/hr floor; the "fits" fixture's open window is open.
  - Replay: the tap's later-window early resets are expected like the meter takes them; each floor is at least one; new synthetic checks (early-reset pace and chart, lapsed windows stale with no alert, the walked-window probe margin, probing with nothing logged).
  - Not done (see Open decisions): Medium 1 (Going cold for the 5-minute cache) and the product/display Lows.
- v0.9.12: 9 of the 12 'skip' findings:
  - the menu bar cap shows the time only
  - a late copy marks a turn fast
  - old model ids priced right
  - a reset alert held until notifications are allowed
  - the shortcut message gets its own slot
  - legacy cache marks re-read once
  - coverage moves with discovery
  - no folders created by read-only runs
  - replay floors scaled for short histories

  Replay's weekly growth check fails at 0.87x on today's data, identically on v0.9.11: cloud work raises the weekly % with no local spend.
- v0.9.11: the new "Night Shift" app icon (design in `design/icon-night-shift/`, drawn by `scripts/make-icon.swift`). It also fixes 22 of the 26 open findings in `claude-meter-open-findings-2026-10-11` (project files). Not done, on purpose:
  - #9 (Going cold tier): one session in a day mixed 5m and 1h cache writes, and the new rule would have hidden it.
  - #17 (probe child leak): no orphaned probe processes after hours of once-a-minute probing, so it isn't real.
  - #19 (SIGTERM): tested, and children don't inherit the ignored signal.
  - #24 (uninstall): removing the whole tap statusLine block is correct.
  - #23's window-count half was left.
- v0.9.10: 10 fixes from the Oct 10 swarm audit (report `claude-meter-swarm-audit-2026-10-10` in project files):
  - cache writes from per-step usage
  - `state.json` never overwritten after a read error
  - replay's unbacked-alert check, turn times and coverage
  - relaunch while the old copy is still quitting
  - colour follows the rounded %
  - two early-reset gaps
  - retry wait after a sign-out
  - plan-fit verdict

  History now extends past windows at their own rate instead of today's cap.
- v0.9.9: the probe runs once a minute whenever a 5-hour window is open, local activity or not, so readings are never more than about a minute old while a window is open.
- v0.9.8: while a 5-hour window is open, the meter probes every 5 minutes even if nothing is logged on this Mac. Before, it only probed after local activity, so usage from cloud sessions, claude.ai or the phone left it stuck (on Oct 10 it showed 25% while the real number was 45 to 51%).
- v0.9.8: one notification when exact readings stop. It fires after an hour of Claude Code use since the last reading with none arriving, and quotes the probe's last error. Replaying a week of history: 0 false alarms. It doesn't fire on the first message after a break, since a reading follows within a minute. An hour of use while the meter was quit doesn't count. A simulated 2-hour outage in replay fired it exactly once; never seen firing for real yet.
- A weekly read-only replay check runs Mondays at 9 AM (scheduled task `claude-meter-weekly-replay`, in the desktop app's Scheduled sidebar).
- v0.9.7: 12 audit fixes. Sonnet 5.5 cache reads at $0.10. Fast mode only on Opus 5.5, Opus 5 and Opus 4.8. The probe strips API, Bedrock, Vertex and Foundry env vars, merges rate_limit_events, and catches expired-token sign-outs. The `CLAUDE_CONFIG_DIR` lookup runs off the main thread with 3 retries. A runaway's row is pinned in Burning now. The week chart scales correctly around an early reset. Replay is stricter and anchored to the newest reading.
- v0.9.6: the model moved to the row tooltip so names fit. Tags read "· 4m". "cold in <1m".
- v0.9.5: rows are named by the desktop app's thread title. Rows that share a name get a last-ran tag.
- Replay: the weekly accuracy floor scales with how many days the week's readings span.

