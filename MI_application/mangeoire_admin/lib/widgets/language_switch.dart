import 'package:flutter/material.dart';

import '../core/sa_strings.dart';
import '../core/theme.dart';

/// Small segmented switch: English | العربية. Persisted by SaLang.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListenableBuilder(
      listenable: SaLang.instance,
      builder: (context, _) {
        final code = SaLang.instance.code;
        Widget seg(String label, String c) => Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => SaLang.instance.setLang(c),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: code == c ? p.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: code == c ? context.onPrimary : p.textGrey,
                    ),
                  ),
                ),
              ),
            );
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              border: Border.all(color: p.line),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(width: 78, child: Row(children: [seg('English', 'en')])),
                SizedBox(width: 78, child: Row(children: [seg('Français', 'fr')])),
                SizedBox(width: 78, child: Row(children: [seg('العربية', 'ar')])),
              ],
            ),
          ),
        );
      },
    );
  }
}