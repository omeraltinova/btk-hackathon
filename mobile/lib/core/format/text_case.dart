/// Uppercases Turkish text. Dart's default mapping turns `i` into `I`, but Turkish
/// uses dotted `İ` for uppercase `i` and dotless `I` for `ı`, so the web's uppercase
/// labels (`text-transform: uppercase` with `lang="tr"`) are reproduced here.
String upperTr(String text) => text.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
