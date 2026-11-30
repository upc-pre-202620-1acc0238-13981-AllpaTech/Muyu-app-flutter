import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/designsystem/components/auth_components.dart';
import '../../../../core/theme/muyu_colors.dart';
import '../../../../core/theme/muyu_theme.dart';

/// Kotlin `SafetyPinScreen`: unlock with a 4-digit PIN.
class SafetyPinScreen extends StatefulWidget {
  const SafetyPinScreen({super.key, this.onUnlocked});

  final VoidCallback? onUnlocked;

  @override
  State<SafetyPinScreen> createState() => _SafetyPinScreenState();
}

class _SafetyPinScreenState extends State<SafetyPinScreen> {
  final _digits = List<TextEditingController>.generate(4, (_) => TextEditingController());
  final _focus = List<FocusNode>.generate(4, (_) => FocusNode());
  var _error = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.first.requestFocus());
  }

  @override
  void dispose() {
    for (final controller in _digits) {
      controller.dispose();
    }
    for (final node in _focus) {
      node.dispose();
    }
    super.dispose();
  }

  bool get _filled => _digits.every((item) => item.text.length == 1);

  void _onChanged(int index, String value) {
    if (value.length == 1 && index < 3) _focus[index + 1].requestFocus();
    if (value.isEmpty && index > 0) _focus[index - 1].requestFocus();
    setState(() => _error = false);
  }

  void _accept() {
    if (!_filled) {
      setState(() => _error = true);
      return;
    }
    widget.onUnlocked?.call();
    if (widget.onUnlocked == null && mounted) Navigator.pop(context, true);
  }

  void _tryAgain() {
    for (final controller in _digits) {
      controller.clear();
    }
    setState(() => _error = false);
    _focus.first.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: SafeArea(
        child: Column(
          children: [
            AuthHeader(
              title: es ? 'PIN de seguridad' : 'Safety PIN',
              onBack: () => Navigator.maybePop(context),
            ),
            const SizedBox(height: 12),
            Image.asset('assets/images/pin_hero.png', height: 160),
            const SizedBox(height: 16),
            Expanded(
              child: AuthSheet(
                child: Column(
                  children: [
                    Text(
                      es ? 'Ingresa tu PIN de 4 dígitos' : 'Enter your 4-digit PIN',
                      textAlign: TextAlign.center,
                      style: MuyuTextStyles.headerTitle,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 4; i++) ...[
                          if (i > 0) const SizedBox(width: 12),
                          SizedBox(
                            width: 52,
                            child: TextField(
                              controller: _digits[i],
                              focusNode: _focus[i],
                              textAlign: TextAlign.center,
                              obscureText: true,
                              maxLength: 1,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              onChanged: (value) => _onChanged(i, value),
                              decoration: InputDecoration(
                                counterText: '',
                                filled: true,
                                fillColor: const Color(0xFFEDF8EE),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_error)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          es ? 'PIN incompleto' : 'Incomplete PIN',
                          style: const TextStyle(color: MuyuColors.errorBorder),
                        ),
                      ),
                    const SizedBox(height: 28),
                    AuthPrimaryButton(
                      text: es ? 'Aceptar' : 'Accept',
                      onPressed: _filled ? _accept : null,
                    ),
                    const SizedBox(height: 12),
                    AuthPrimaryButton(
                      text: es ? 'Volver a intentar' : 'Try again',
                      onPressed: _tryAgain,
                      background: MuyuColors.olive,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
