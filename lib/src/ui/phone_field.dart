import 'package:flutter/material.dart';

import 'package:tmessage/src/ui/vx.dart';

/// Международное поле телефона с выбором кода страны (шаблоны масок).
///
/// Страны с масками вида «+7 (123) 123 12 33». Код можно выбрать из списка
/// (с поиском) или ввести руками. Возвращает полный номер «+79991234567».
class VxPhoneField extends StatefulWidget {
  /// Колбэк с нормализованным номером (+код…числа) или null, если неполный.
  final ValueChanged<String?> onChanged;
  final bool autofocus;

  const VxPhoneField(
      {super.key, required this.onChanged, this.autofocus = false});

  @override
  State<VxPhoneField> createState() => _VxPhoneFieldState();
}

/// Страна: iso, флаг, имя, телефонный код, маска национального номера.
/// Маска НЕ содержит '(' и кода: '(' ставится в начале, ')' — по первому ')'.
class VxCountry {
  final String iso;
  final String flag;
  final String name;
  final String code;
  final String mask;

  const VxCountry(this.iso, this.flag, this.name, this.code, this.mask);
}

/// Страны СНГ (из Countries.txt, там полный список — здесь включены СНГ).
/// СНГ + Ближний Восток + Азия + другие регионы.
const List<VxCountry> vxCountries = <VxCountry>[
  // ===== СНГ =====
  VxCountry('RU', '🇷🇺', 'Россия',        '7',   '(###) ###-##-##'),
  VxCountry('BY', '🇧🇾', 'Беларусь',      '375', '(##) ###-##-##'),
  VxCountry('KZ', '🇰🇿', 'Казахстан',     '7',   '(###) ###-##-##'),
  VxCountry('UZ', '🇺🇿', 'Узбекистан',    '998', '(##) ###-##-##'),
  VxCountry('KG', '🇰🇬', 'Кыргызстан',    '996', '(###) ###-###'),
  VxCountry('TJ', '🇹🇯', 'Таджикистан',   '992', '(##) ###-####'),
  VxCountry('AM', '🇦🇲', 'Армения',       '374', '(##) ######'),
  VxCountry('AZ', '🇦🇿', 'Азербайджан',   '994', '(##) ###-##-##'),
  VxCountry('MD', '🇲🇩', 'Молдова',       '373', '(##) ###-###'),
  VxCountry('TM', '🇹🇲', 'Туркменистан',  '993', '(##) ######'),

  // ===== Постсоветское (формально не СНГ, но рядом) =====
  VxCountry('UA', '🇺🇦', 'Украина',       '380', '(##) ###-####'),
  VxCountry('GE', '🇬🇪', 'Грузия',        '995', '(###) ###-###'),

  // ===== Ближний Восток =====
  VxCountry('AE', '🇦🇪', 'ОАЭ',           '971', '(##) ###-####'),
  VxCountry('TR', '🇹🇷', 'Турция',        '90',  '(###) ###-##-##'),
  VxCountry('IQ', '🇮🇶', 'Ирак',          '964', '(###) ###-####'),

  // ===== Азия =====
  VxCountry('VN', '🇻🇳', 'Вьетнам',       '84',  '(###) ###-###'),
  VxCountry('ID', '🇮🇩', 'Индонезия',     '62',  '(###) ###-####'),
  VxCountry('TH', '🇹🇭', 'Таиланд',       '66',  '(##) ###-####'),

  // ===== Африка =====
  VxCountry('CU', '🇨🇺', 'Куба',          '53',  '(#) ###-####'),

  // ===== Латинская Америка =====
  VxCountry('VE', '🇻🇪', 'Венесуэла',     '58',  '(###) ###-####'),
];

/// Число цифр национального номера по маске.
int vxMaskDigits(String mask) => mask.split('#').length - 1;

/// Фантомная подсказка: '+7 (***) ***-**-**'.
String vxPhantomHint(VxCountry c) {
  final phantom = c.mask.replaceAll('#', '*');
  return phantom.startsWith('(') ? '+${c.code} $phantom' : '+${c.code} ($phantom';
}


class _VxPhoneFieldState extends State<VxPhoneField> {
  VxCountry _country = vxCountries.first;
  String _digits = '';
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// Форматирует цифры по маске: '123' + '###) ###-##-##' → '(123) '.
  /// Разделители никогда не «съедают» цифры: идём по маске и подставляем
  /// следующую цифру на каждый '#', разделители выводим как есть.
  String _format() {
    final d = _digits;
    if (d.isEmpty) return '';
    final buf = StringBuffer();
    var di = 0;
    var mi = 0;
    if (!_country.mask.startsWith('(')) buf.write('(');
    while (mi < _country.mask.length && di < d.length) {
      final ch = _country.mask[mi];
      if (ch == '#') {
        buf.write(d[di]);
        di++;
      } else {
        buf.write(ch);
      }
      mi++;
    }
    return buf.toString();
  }

  void _rebuild(String raw) {
    var text = raw.replaceAll(RegExp(r'[^0-9]'), '');
    // '+' или код в начале: определяем страну по префиксу.
    if (raw.trimLeft().startsWith('+')) {
      VxCountry? match;
      for (final c in vxCountries) {
        if (raw.trimLeft().startsWith('+${c.code}')) {
          if (match == null || c.code.length > match.code.length) match = c;
        }
      }
      if (match != null) {
        _country = match;
        text = text.substring(match.code.length);
      }
    } else if (text.startsWith('8') && text.length >= 11) {
      // Транк-восьмёрка → Россия.
      _country = vxCountries.first;
      text = text.substring(1);
    }
    final maxDigits = vxMaskDigits(_country.mask);
    if (text.length > maxDigits) text = text.substring(0, maxDigits);
    _digits = text;
    final masked = _format();
    _ctrl.value = TextEditingValue(
      text: masked,
      selection: TextSelection.collapsed(offset: masked.length),
    );
    final complete = _digits.length >= maxDigits;
    widget.onChanged(complete ? '+${_country.code}$_digits' : null);
  }

  Future<void> _pickCountry() async {
    final picked = await showDialog<VxCountry>(
      context: context,
      builder: (context) => _CountryPickerDialog(current: _country),
    );
    if (picked != null && picked.iso != _country.iso) {
      setState(() {
        _country = picked;
        // Если есть цифры — переформатируем под новую маску (лишние обрежутся).
        _digits = _digits.length > vxMaskDigits(picked.mask)
            ? _digits.substring(0, vxMaskDigits(picked.mask))
            : _digits;
        final masked = _format();
        _ctrl.value = TextEditingValue(
          text: masked,
          selection: TextSelection.collapsed(offset: masked.length),
        );
        widget.onChanged(
            _digits.length >= vxMaskDigits(picked.mask)
                ? '+${picked.code}$_digits'
                : null);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(Vx.rMd),
        border: Border.all(color: Vx.borderLight),
      ),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: _pickCountry,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(Vx.rSm),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(_country.flag, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 6),
                  Text('+${_country.code}',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Vx.white)),
                  const Icon(Icons.expand_more, size: 14, color: Vx.zinc500),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _ctrl,
              autofocus: widget.autofocus,
              keyboardType: TextInputType.phone,
              style: const TextStyle(
                  fontSize: 16, color: Vx.white, letterSpacing: 0.5),
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                hintText: vxPhantomHint(_country),
                hintStyle: const TextStyle(fontSize: 15, color: Vx.zinc600),
              ),
              onChanged: (v) {
                _rebuild(v);
                setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Диалог выбора страны с поиском (весь список шаблонов).
class _CountryPickerDialog extends StatefulWidget {
  final VxCountry current;
  const _CountryPickerDialog({required this.current});

  @override
  State<_CountryPickerDialog> createState() => _CountryPickerDialogState();
}

class _CountryPickerDialogState extends State<_CountryPickerDialog> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final list = vxCountries
        .where((c) =>
            _q.isEmpty ||
            c.name.toLowerCase().contains(_q) ||
            c.code.contains(_q) ||
            c.iso.toLowerCase().contains(_q))
        .toList();
    return Dialog(
      backgroundColor: Vx.surfaceSecondary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Vx.rLg),
        side: const BorderSide(color: Vx.borderLight),
      ),
      child: Container(
        width: 320,
        height: 420,
        padding: const EdgeInsets.all(12),
        child: Column(
          children: <Widget>[
            TextField(
              autofocus: true,
              style: const TextStyle(fontSize: 14, color: Vx.white),
              decoration: const InputDecoration(
                hintText: 'Страна или код',
                prefixIcon: Icon(Icons.search, size: 18, color: Vx.zinc500),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide(color: Vx.border),
                ),
                hintStyle: TextStyle(fontSize: 13, color: Vx.zinc600),
              ),
              onChanged: (v) => setState(() => _q = v.toLowerCase()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final c = list[i];
                  final active = c.iso == widget.current.iso;
                  return GestureDetector(
                    onTap: () => Navigator.pop(context, c),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      margin: const EdgeInsets.only(bottom: 2),
                      decoration: BoxDecoration(
                        color: active
                            ? Vx.accentLight
                            : Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(Vx.rSm),
                      ),
                      child: Row(
                        children: <Widget>[
                          Text(c.flag, style: const TextStyle(fontSize: 18)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(c.name,
                                style: const TextStyle(
                                    fontSize: 13.5, color: Vx.zinc200)),
                          ),
                          Text('+${c.code}',
                              style: const TextStyle(
                                  fontSize: 13, color: Vx.zinc500)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
