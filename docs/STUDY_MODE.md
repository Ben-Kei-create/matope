# Study mode

Opened from the stacked-cards button at the top of the viewer.

## What the big apps do, and what MATOPE takes

| App | Mainstream pattern | In MATOPE |
| --- | --- | --- |
| Anki | Spaced repetition; four grades Again / Hard / Good / Easy with the next interval shown under each button; learning steps 1 min → 10 min → 1 day | Same grades and labels on recall cards; SM-2 based scheduler with Anki's default steps (`StudyScheduler.swift`) |
| Quizlet Learn | Recognition first (multiple choice), recall later; missed terms come back in the same session; trickier wrong answers from related terms | Young words get 4-choice questions, settled words (7+ days) get recall cards; wrong answers drawn from the same category first |
| Duolingo | Progress bar on top, answer banner sliding up from the bottom with the right answer and Continue, listening questions with a "can't listen now" switch | Same layout; "Sound and listening" switch in Study options |
| Memrise / Drops | A new word is presented before it is tested; short sessions (about 5 minutes) | Intro card, then a question straight after; sessions of 10 / 15 / 25 cards |

Left out on purpose (from the original brief): streaks, XP, leagues, hearts, reminders.

## How a session is built

1. Due reviews first (oldest first), up to the session size.
2. New words fill the rest, up to "new words per session" (default 5). Words the person has already looked at in the viewer come first.
3. Each new word: intro card → "What does it mean?" (4 choices).
4. Reviews: learning words get a random choice question (meaning, reverse, listening); graduated words get recall cards (always once the interval is 7+ days).
5. A miss is recorded as Again and the word comes back about four cards later (at most twice).

Only open words take part (free, earned by day or reward video, or bought). Locked words join by themselves once opened. Scope can be all open words or Your Collection.

"Practice anyway" (when nothing is due) runs choice questions over studied words, weakest first, without changing the schedule.

## Files

- `Models/StudyScheduler.swift` — ratings, card state, intervals
- `Services/StudyStore.swift` — progress and options in UserDefaults (`matope.study.*`)
- `ViewModels/AppModel+Study.swift` — pool, due/new lists, forecast, wrong-answer picking
- `ViewModels/StudySession.swift` — one session's queue and answers
- `Views/Study/` — home, session screens, summary

## Sources

- Anki manual, deck options (FSRS, default desired retention 90%, Again/Hard/Good/Easy): https://docs.ankiweb.net/deck-options.html
- Quizlet Help, Learn: https://help.quizlet.com/hc/articles/360030986971
- Drops review (5-minute sessions, Review Dojo, swipe to discard known words): https://www.fluentu.com/blog/reviews/drops-language-app-review/
