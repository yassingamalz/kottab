/// How the app compares what was typed with a name: lower case, without
/// tashkeel, one form of alef, taa marbuta and yaa, Western digits. So
/// "الفاتحه" finds "الفاتحة" and "٣٦" finds surah 36.
String normalizeForSearch(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[ً-ْٰ]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAllMapped(RegExp('[٠-٩]'), (m) => (m[0]!.codeUnitAt(0) - 0x0660).toString())
    .trim();
