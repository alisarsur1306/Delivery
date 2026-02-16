# RTL (Right-to-Left) – כללים לממשק עברי

אפליקציות הפרויקט תומכות RTL (עברית). יש להשתמש ב-**כיווניות לוגית** (Start/End) ולא בערכים אבסולוטיים (Left/Right).

## כללים

- **Padding / Margin:** השתמשו ב-`EdgeInsetsDirectional.only(start: ..., end: ...)` או `EdgeInsetsDirectional.fromSTEB`. אין להשתמש ב-`EdgeInsets.only(left: ...)` או `right: ...` עבור ריווח אופקי.
- **Alignment:** השתמשו ב-`AlignmentDirectional.centerStart` / `centerEnd` במקום `Alignment.centerLeft` / `centerRight`.
- **אייקונים כיווניים:** חץ חזרה, חץ קדימה, רשימת תבליטים – יש לשקף ב-RTL (Flutter עושה זאת אוטומטית עבור `BackButton` ו-`Icons.arrow_back` כשהכיוון RTL). אייקונים סימטריים (בית, משתמש, עגלה, מצלמה) ואייקוני מדיה (Play, Pause) – **לא** לשקף.
- **Drawer:** מגירת ניווט חייבת להיפתח מ**ימין** בממשק עברי; Flutter `Drawer` מתהפך אוטומטית עם `Directionality`.

## יישום

- כל אפליקציה מגדירה `Directionality(textDirection: TextDirection.rtl)` ו-`locale: Locale('he', 'IL')` ב-`MaterialApp.builder` / `locale`.
- ב-widgets השתמשו תמיד ב-`EdgeInsetsDirectional` ו-`AlignmentDirectional` כדי שהממשק יישקף נכון כשהשפה/כיוון משתנים.
