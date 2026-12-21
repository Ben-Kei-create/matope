# Study mode

Opened from the stacked-cards button at the top of the viewer.

## What the big apps do, and what MATOPE takes

| App | Mainstream pattern | In MATOPE |
| --- | --- | --- |
| Anki | Spaced repetition; four grades Again / Hard / Good / Easy with the next interval shown under each button; learning steps 1 min → 10 min → 1 day | Same grades and labels on recall cards; SM-2 based scheduler with Anki's default steps (`StudyScheduler.swift`) |
| Quizlet Learn | Recognition first (multiple choice), recall later; missed terms come back at the end of the round; trickier wrong answers from related terms | Young words get 4-choice questions, settled words (7+ days) get recall cards; wrong answers drawn from the same category first |
| Duolingo | Progress bar on top, answer banner sliding up from the bottom with the right answer and Continue, listening questions with a "can't listen now" switch | Same layout; "Sound and listening" switch in Study options |
| Memrise / Drops / Quizlet Learn | New words are presented as a set before they are tested; short sessions | 10+ intro cards first, then the questions in mixed order |

Left out on purpose (from the original brief): streaks, XP, leagues, hearts, reminders.

## How a session is built (changed 2026-12-21 after the owner's feedback)

Owner: asking a word right after its intro card is pointless ("さっき見たやん"); show a list of words first, then ask; 5 is too few, at least 10.

1. **Meet:** the session's new words, 10 / 15 / 20 (setting, minimum 10), one card each: artwork, word, romaji, meaning, example, sound. "NEW WORD 3 / 10", Back allowed. Words already seen in the viewer come first.
2. **Checkpoint:** "10 new words met. Now N questions, in mixed order."
3. **Check:** every new word once + due reviews (up to 10 / 20 / 30, setting), shuffled together. The word shown last is never asked first, so each new word comes at least a few cards after its intro.
   - New and learning words: meaning choice, word choice (from English) or listening.
   - Graduated words: recall cards graded Again / Hard / Good / Easy (always from a 7-day interval).
4. A miss is recorded as Again and the word is added at the end in another form (at most twice).

Question count = new words + reviews due (capped). With the defaults: 10 new words → 10 questions when nothing is due, up to 20 when 10+ reviews are due. About 5–8 minutes.

Only open words take part (free, earned by reward video, or bought). Locked words join by themselves once opened. Scope can be all open words or Your Collection.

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
