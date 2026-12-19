# Phone app 1.1.0+5: Gym edits + Diet tab (his words, 19 Dec)
Same app (phone/, com.ahmed.phone), same design (lib/ui/theme.dart, glass.dart). Run `. /opt/sdk/env.sh` before flutter. No em dashes in any text.

## 1. Tabs
- Bottom tabs: `Gym`, `Money`, `Diet` (text only, same _tabBtn style, PageView swipe). Money tab and CaptureBar stay exactly as they are (his words: don't change anything).

## 2. Gym edits (assets/gym.json already updated: Day 1 incline chest, goal adds walking)
- Under the day strip: small muted centered line `اليوم ١ · اليوم ٢ · راحة · اليوم ٣ · اليوم ٤ · راحة`.
- Rest card: after Day 2 or Day 4 of the current cycle is done (cycleState last==1 or 3 and done[last]), show a card above the exercise list: `راحة: مشي ٣٠ لـ ٤٥ دقيقة` and second line `النهارده: من غير بطاطا بعد الجيم، والبيض زي ما هو`.
- Food target defaults (lib/domain/gym.dart ~319): protein 160, kcal text `2200 لـ 2250 سعرة`.

## 3. Diet tab (Arabic, RTL)
Data: collection `diet` (add to syncCols in lib/data/sync.dart; written with store.write as a whole doc, not safeCols). Doc id `m_<yyyy-mm-dd>`:
`{fast: bool, meals: {<key>: {note: String, photo: String? (storage path), local: String? (local file path until uploaded), at: int ms}}}`
Keys: normal day `breakfast, lunch, dinner`; fasting day `suhoor, iftar`.
- Top: date (today, with < > to move days) and a toggle `يوم عادي | يوم صيام`. Default: fasting on Monday and Thursday unless the doc says otherwise. Toggling saves `fast`.
- One card per meal (glass card): title + time line, then the plan for that meal as short lines (text in section 5), then:
  - Not logged: a big button `صوّر الوجبة` -> camera (image_picker, source camera, maxWidth 1280, imageQuality 70) -> sheet with the photo preview, a notes field `ملاحظاتك`, and `حفظ`.
  - Logged: photo thumbnail (tap to view large), the note, the time saved, and `تعديل` (retake or edit note).
- Photo upload: Supabase Storage bucket `meals` (private), path `<uid>/<date>_<key>_<ms>.jpg`. Save the doc at once with `local` path; upload in background; on success set `photo` and clear `local`. Retry pending uploads on app start and when connectivity returns. Show the photo from local file if present, else a signed URL (1 hour, cached in memory).
- `التقرير` button at the bottom -> report screen: range chips `الأسبوع | الشهر`; totals: days logged, meals logged of meals expected (3 per normal day, 2 per fasting day, only days up to today), fasting days count, completion percent; then a list of days, newest first, each row with the date, `صيام` tag if fast, and the meal thumbnails with their notes.
- Add packages: image_picker. Android: camera permission not needed for image_picker intent; keep manifest minimal.

## 4. Release
- pubspec version 1.1.0+5. Keep applicationId com.ahmed.phone. Signing: phone/android/key.properties pointing to the keystore given by the runner (never commit key files; key.properties and *.jks must be git-ignored).
- `flutter analyze` clean, existing tests pass, add widget tests for: Diet tab shows 3 cards on a normal day and 2 on a fasting day; saving a meal writes `diet/m_<date>` with the note; report counts.

## 5. Plan text per meal (copy exactly)
breakfast `الفطار · بعد الفجر`: `٣ بيضات مسلوقين` / `٢٠٠ جرام بطاطا مسلوقة` / `فاكهة واحدة` / muted: `بدل البطاطا: ٥٠ جرام شوفان · بدل البيض: ١٧٠ جرام قريش · لو جعان: ٢٠ جرام سوداني`
lunch `الغدا · ١ الضهر · طبق واحد`: `١. ٢٠٠ جرام فراخ نيّة، ٧٠ جرام رز ني، سلطة ومعلقة زيت زيتون` / `٢. ٢٠٠ جرام فراخ نيّة، ٨٠ جرام مكرونة نيّة بالصلصة، سلطة` / `٣. ٣٠٠ جرام لحمة مطبوخة، ٥٠ جرام رز ني، سلطة (يومين في الأسبوع)` / muted: `بدل الرز: ٢٥٠ جرام بطاطا أو رغيف بلدي · بدل الفراخ: ٤ بيضات و١٠٠ جرام قريش · يوم المحشي: ١٢ لـ ١٦ صابع وسلطة`
dinner `العشا · بعد الجيم`: `٣ بيضات` / `٢٠٠ جرام قريش` / `خضار أو سلطة` / `١٥٠ جرام بطاطا (يوم الجيم بس)` / muted: `يوم الراحة: من غير بطاطا ومشي ٣٠ لـ ٤٥ دقيقة · يوم لحمة أو محشي: ٣ بيضات وخضار بس`
suhoor `السحور · قبل الفجر`: `٣ بيضات` / `٢٠٠ جرام بطاطا أو ٥٠ جرام شوفان` / `١٠٠ جرام قريش وخيار` / `مية كتير`
iftar `الفطار · المغرب مع الأسرة`: `تمرتين ومية وشوربة` / `طبق واحد: ٣٠٠ جرام لحمة مطبوخة و٥٠ جرام رز ني، أو ١٢ لـ ١٦ صابع محشي، أو ٢٠٠ جرام فراخ نيّة و٨٠ جرام مكرونة نيّة` / `سلطة كبيرة، وفاكهة في الآخر` / muted: `من غير زيت سلطة ولا سوداني ولا سمنة زيادة · جيم: راحة أو الساعة ٨ بالليل`
