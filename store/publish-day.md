# يوم النشر: كُتّاب 1.0.0

الفرع: `release/1.0.0`. النصوص في [listing.md](listing.md)، والصور في [images/](images/)، والخصوصية في [privacy-policy.md](privacy-policy.md).

## قبل يوم النشر

- [ ] **بياناتك أولًا.** صدّر نسخة احتياطية من «كتّاب» على موبايلك واحفظها خارج الموبايل. نسخة المتجر توقيعها مختلف، فلن تُثبَّت فوق القديمة: تصدير، ثم حذف القديمة، ثم تثبيت، ثم استيراد. جرّب استيراد الملف في «كتّاب تجربة» قبل الحذف.
- [ ] **جرّب على موبايل حقيقي** القائمة في `docs/05-TESTING.md` § 5.6، خصوصًا التذكير والتصدير والاستيراد، وعلى Android 16 إن أمكن.
- [ ] **مراجعة المحتوى:** قارن صفحات من الآيات بمصحف مطبوع، ومعلّم يراجع أنواع الأخطاء (`docs/04-WHAT-IS-MISSING.md`).
- [ ] **نوع حساب المطوّر.** الحساب الشخصي المُنشأ بعد ١٣ نوفمبر ٢٠٢٣ يحتاج اختبارًا مغلقًا فيه ١٢ مختبِرًا على الأقل لمدة ١٤ يومًا متصلة قبل طلب النشر للجميع. [صفحة Google](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)
- [ ] **ادمج الفرع في `main`** حتى يعمل رابط سياسة الخصوصية:
      `https://github.com/yassingamalz/kottab/blob/main/store/privacy-policy.md`

## مفتاح التوقيع (مرة واحدة، على جهازك فقط)

1. من مجلد المشروع:
   `keytool -genkey -v -keystore android/app/upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000`
2. أنشئ `android/key.properties`:
   ```
   storeFile=app/upload.jks
   storePassword=…
   keyAlias=upload
   keyPassword=…
   ```
3. احفظ نسخة من `upload.jks` وكلمة السر في مكان آمن خارج الجهاز. لا ترفعهما على GitHub (هما في `.gitignore`)، ولا ترسلهما لأحد.

## البناء

```
git checkout release/1.0.0
flutter pub get
flutter analyze
flutter test --exclude-tags golden
flutter build appbundle --release
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
```

آخر أمر يجب أن يُظهر الاسم الذي كتبته في مفتاحك. لو ظهر `CN=Android Debug` فملف `key.properties` لم يُقرأ، وGoogle Play سيرفض الملف.

الإصدار `1.0.0+1`. كل رفع جديد يحتاج رقمًا أكبر بعد `+` في `pubspec.yaml`.

## في Play Console

| الخانة | القيمة |
|---|---|
| اسم التطبيق والوصفان | من `listing.md` |
| اللغة الافتراضية | العربية |
| النوع والسعر | تطبيق، مجاني (لا يمكن تحويله إلى مدفوع لاحقًا) |
| الأيقونة | `images/icon-512.png` |
| صورة الواجهة | `images/feature-graphic.png` |
| صور الهاتف | `images/1-home.png` إلى `images/7-dark.png` بالترتيب |
| الفيديو (اختياري) | رابط YouTube: ارفع `kottab-store-video.mp4` عامًّا أو غير مدرج، بلا إعلانات ولا تقييد عمري، مع السماح بالتضمين |
| رابط الخصوصية | الرابط أعلاه |
| الإعلانات | لا |
| الوصول إلى التطبيق | كل الميزات متاحة دون تسجيل دخول |
| أمان البيانات | لا يجمع بيانات ولا يشاركها |
| معرّف الإعلانات | لا يُستخدم |

استبيان التصنيف العمري والفئة العمرية تجيبهما أنت. اختيار فئة تضم الأطفال يضيف شروطًا أخرى من Google.

ارفع الملف إلى **الاختبار الداخلي** أولًا، وثبّته من المتجر على موبايلك، واستورد نسختك، ثم انقله إلى المسار التالي.

## بعد النشر

- [ ] ضع وسمًا على النسخة: `git tag v1.0.0 && git push origin v1.0.0`
- [ ] حدّث «Steps to finish» في `docs/04-WHAT-IS-MISSING.md`.
