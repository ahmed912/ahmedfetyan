# Handoff: replace the gym routine in Sprint Board

For: Claude Code, working in the Sprint Board app source.
From: a Claude chat with Ahmed, 19 Dec 2026.
Ahmed approved adding this routine to the app and updating the app now.

## Goal

Replace the current gym routine (6 training days) with the 4-day routine below, then publish the app everywhere it runs.

## Why this routine

It follows a short video by Adham Mousa: https://www.youtube.com/watch?v=jwSAmvHurmo

- Split a muscle's 12 effective weekly sets into 6 + 6 on two separate days, with rest between.
- The name of the split does not matter. Volume and frequency do.

Chest and back get the full 6 + 6. The other muscles get less, to stay within Ahmed's limits: 5 exercises a day and 45 minutes a session, plus up to 10 minutes buffer.

## Cycle

A repeating 6-day cycle, not fixed weekdays:

| Cycle day | Session |
|---|---|
| 1 | Day 1: chest, back, shoulders |
| 2 | Day 2: legs, arms |
| 3 | Rest |
| 4 | Day 3: chest, back, shoulders |
| 5 | Day 4: legs, arms |
| 6 | Rest |

This gives 4 or 5 sessions in a calendar week.

## Routine data

Every exercise is 3 sets. The field names are only a suggestion: map them to the app's existing schema. Keep the Arabic text exactly as written.

```json
{
  "routineName": "تقسيمة ٤ أيام",
  "cycle": ["day1", "day2", "rest", "day3", "day4", "rest"],
  "maxSessionMinutes": 45,
  "bufferMinutes": 10,
  "days": [
    {
      "id": "day1",
      "title": "اليوم ١: صدر وضهر وكتف",
      "exercises": [
        {"name": "بنش بريس مستوي", "muscle": "chest", "sets": 3, "repsMin": 6, "repsMax": 10, "restSeconds": 120, "alternative": "بنش دمبل", "howTo": "https://www.youtube.com/results?search_query=flat+bench+press+proper+form"},
        {"name": "سحب علوي لاتس واسع", "muscle": "back", "sets": 3, "repsMin": 8, "repsMax": 12, "restSeconds": 120, "alternative": "عقلة", "howTo": "https://www.youtube.com/results?search_query=wide+grip+lat+pulldown+form"},
        {"name": "شيست علوي ماشين", "muscle": "chest", "sets": 3, "repsMin": 8, "repsMax": 12, "restSeconds": 90, "alternative": "دمبل مايل لفوق", "howTo": "https://www.youtube.com/results?search_query=incline+chest+press+machine+form"},
        {"name": "سحب أرضي هامر", "muscle": "back", "sets": 3, "repsMin": 8, "repsMax": 12, "restSeconds": 90, "alternative": "سحب أرضي كابل", "howTo": "https://www.youtube.com/results?search_query=hammer+strength+row+form"},
        {"name": "كتف جانبي كابل", "muscle": "side_shoulders", "sets": 3, "repsMin": 12, "repsMax": 15, "restSeconds": 60, "alternative": "كتف جانبي دمبل", "howTo": "https://www.youtube.com/results?search_query=cable+lateral+raise+form"}
      ]
    },
    {
      "id": "day2",
      "title": "اليوم ٢: رجل ودراع",
      "exercises": [
        {"name": "مكبس رجل", "muscle": "quads", "sets": 3, "repsMin": 8, "repsMax": 12, "restSeconds": 120, "alternative": "سكوات سميث", "howTo": "https://www.youtube.com/results?search_query=leg+press+proper+form"},
        {"name": "رجل خلفي ماشين", "muscle": "hamstrings", "sets": 3, "repsMin": 10, "repsMax": 12, "restSeconds": 90, "alternative": "رجل خلفي نايم", "howTo": "https://www.youtube.com/results?search_query=leg+curl+machine+form"},
        {"name": "سمانة ماشين", "muscle": "calves", "sets": 3, "repsMin": 12, "repsMax": 15, "restSeconds": 60, "alternative": "سمانة على المكبس", "howTo": "https://www.youtube.com/results?search_query=calf+raise+machine+form"},
        {"name": "برتشر كيرل بالدامبل", "muscle": "biceps", "sets": 3, "repsMin": 10, "repsMax": 12, "restSeconds": 60, "alternative": "باي كابل", "howTo": "https://www.youtube.com/results?search_query=dumbbell+preacher+curl+form"},
        {"name": "تراي بالحبل ووشك للجهاز", "muscle": "triceps", "sets": 3, "repsMin": 10, "repsMax": 15, "restSeconds": 60, "alternative": "تراي بالبار كابل", "howTo": "https://www.youtube.com/results?search_query=rope+triceps+pushdown+form"}
      ]
    },
    {
      "id": "day3",
      "title": "اليوم ٣: صدر وضهر وكتف",
      "exercises": [
        {"name": "دمبل مايل لفوق", "muscle": "chest", "sets": 3, "repsMin": 8, "repsMax": 12, "restSeconds": 120, "alternative": "شيست علوي ماشين", "howTo": "https://www.youtube.com/results?search_query=incline+dumbbell+press+form"},
        {"name": "سحب أرضي كابل", "muscle": "back", "sets": 3, "repsMin": 8, "repsMax": 12, "restSeconds": 120, "alternative": "سحب أرضي هامر", "howTo": "https://www.youtube.com/results?search_query=seated+cable+row+form"},
        {"name": "تفتيح فراشة", "muscle": "chest", "sets": 3, "repsMin": 10, "repsMax": 15, "restSeconds": 90, "alternative": "تفتيح كابل", "howTo": "https://www.youtube.com/results?search_query=pec+deck+fly+form"},
        {"name": "سحب علوي ضيق", "muscle": "back", "sets": 3, "repsMin": 8, "repsMax": 12, "restSeconds": 90, "alternative": "سحب علوي واسع", "howTo": "https://www.youtube.com/results?search_query=close+grip+lat+pulldown+form"},
        {"name": "كتف جانبي دمبل", "muscle": "side_shoulders", "sets": 3, "repsMin": 12, "repsMax": 15, "restSeconds": 60, "alternative": "كتف جانبي كابل", "howTo": "https://www.youtube.com/results?search_query=dumbbell+lateral+raise+form"}
      ]
    },
    {
      "id": "day4",
      "title": "اليوم ٤: رجل ودراع",
      "exercises": [
        {"name": "سكوات سميث", "muscle": "quads", "sets": 3, "repsMin": 8, "repsMax": 10, "restSeconds": 120, "alternative": "مكبس رجل", "howTo": "https://www.youtube.com/results?search_query=smith+machine+squat+form"},
        {"name": "ديدليفت روماني بالدمبل", "muscle": "hamstrings", "sets": 3, "repsMin": 8, "repsMax": 12, "restSeconds": 120, "alternative": "رجل خلفي ماشين", "howTo": "https://www.youtube.com/results?search_query=dumbbell+romanian+deadlift+form"},
        {"name": "رجل أمامي ماشين", "muscle": "quads", "sets": 3, "repsMin": 12, "repsMax": 15, "restSeconds": 90, "alternative": "مكبس رجل خفيف", "howTo": "https://www.youtube.com/results?search_query=leg+extension+form"},
        {"name": "باي بالبار ومسكة معكوسة", "muscle": "biceps", "sets": 3, "repsMin": 10, "repsMax": 12, "restSeconds": 60, "alternative": "باي شاكوش دمبل", "howTo": "https://www.youtube.com/results?search_query=reverse+grip+barbell+curl+form"},
        {"name": "تراي متوازي", "muscle": "triceps", "sets": 3, "repsMin": 8, "repsMax": 12, "restSeconds": 60, "alternative": "تراي ماشين", "howTo": "https://www.youtube.com/results?search_query=triceps+dips+form"}
      ]
    }
  ]
}
```

Direct sets per cycle, for checking the import: chest 12, back 12, quads 9, hamstrings 6, side shoulders 6, biceps 6, triceps 6, calves 3. Total 60.

## Behaviour

1. The next session follows the last one completed. A missed day pushes the cycle forward; it does not skip a session.
2. Never schedule more than 2 training days in a row.
3. Ahmed logs sets himself after each round. Do not add per-set or rest timers: his phone stays locked during sets. Show rest as plain text.
4. Show name, sets, reps and rest first. Keep the alternative and the how-to link behind the existing details control.
5. Two training rules, if the gym page has a place for notes:
   - وقف السيت وانت لسه قادر تعمل من عدة لـ ٣ عدات نضاف.
   - لما توصل لأعلى عدات في الـ ٣ سيتات، زود أقل وزن متاح.

## Constraints

- Keep all past gym logs and body weight entries. Archive the old routine; do not delete it.
- Change only the gym routine and what it needs. No redesign and no new pages.
- Keep it minimal and right-to-left. No stored images or video.
- Changes must sync across all his devices.

## Not known from the chat: check in the code first

- The routine's current schema, and where it is stored.
- Whether anything assumes 6 training days or fixed weekdays: the training reminder after 6 PM, Review stats, streaks or gym ranks.
- Which stores and copies are live. Earlier notes say the standalone app reads Supabase (`public.docs`) and the Claude artifact has its own database, and that both need the same data. Verify this is still true.

## Done when

- [ ] All 4 days show 5 exercises each, and the set totals match the list above.
- [ ] The cycle runs day 1, day 2, rest, day 3, day 4, rest, then repeats.
- [ ] Old logs still open, and a new set can be logged and appears on a second device.
- [ ] No reminder fires on a rest day.
- [ ] The standalone app and the Claude artifact copy are both published with the new routine.
- [ ] You tell Ahmed what changed, and how to roll back.
