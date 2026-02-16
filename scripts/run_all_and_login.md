# הרצת הכל + כניסה

## מה כבר הורץ עבורך

1. **אדמין** – `alisarsur1306@gmail.com` מעודכן עם role אדמין.
2. **משתמש בדיקה** – נוצר: **testflow-1771159396720@gmail.com** / **TestPass123!**
3. **כניסה ב-API** – אומתה (Sign-in OK).
4. **אפליקציית לקוח** – רצה ב-Chrome על **http://localhost:8082**

---

## כניסה באפליקציה (צעד אחד)

1. פתח בדפדפן: **http://localhost:8082**
2. אם מופיע מסך "Sign in":
   - **Email:** `testflow-1771159396720@gmail.com`
   - **Password:** `TestPass123!`
   - לחץ **Sign in**.

אחרי הכניסה אמור להופיע מסך הבית.

---

## אם האפליקציה לא פתוחה

הרץ:
```bash
cd apps/customer_app && flutter run -d chrome --web-port=8082
```
ואז פתח **http://localhost:8082** והתחבר עם הפרטים למעלה.
