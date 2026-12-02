// Yanconorte: additional permanent passwords (see src/yanconorte.rs).
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/custom_password.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';

const List<String> kExtraPermanentPasswordKeys = [
  'extra-permanent-password-1',
  'extra-permanent-password-2',
];

Future<bool> _isExtraPasswordSet(String key) async =>
    (await bind.mainGetOption(key: key)).isNotEmpty;

void extraPasswordsDialog() async {
  final states = <bool>[];
  for (final key in kExtraPermanentPasswordKeys) {
    states.add(await _isExtraPasswordSet(key));
  }

  gFFI.dialogManager.show((setState, close, context) {
    Widget row(int index) {
      final key = kExtraPermanentPasswordKeys[index];
      final isSet = states[index];
      return Row(
        children: [
          Icon(Icons.key, color: isSet ? MyTheme.accent : Colors.grey)
              .marginOnly(right: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Senha adicional ${index + 1}'),
                Text(
                  isSet ? 'Definida' : 'Não definida',
                  style: TextStyle(
                      fontSize: 12, color: isSet ? Colors.green : Colors.grey),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              close();
              _setExtraPasswordDialog(index);
            },
            child: Text(isSet ? 'Alterar' : 'Definir'),
          ),
          if (isSet)
            TextButton(
              onPressed: () async {
                await bind.mainSetOption(key: key, value: '');
                final stillSet = await _isExtraPasswordSet(key);
                setState(() => states[index] = stillSet);
                if (stillSet) showToast(translate('Failed'));
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(translate('Remove')),
            ),
        ],
      ).marginSymmetric(vertical: 4);
    }

    return CustomAlertDialog(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.key, color: MyTheme.accent),
          Text('Senhas permanentes adicionais').paddingOnly(left: 10),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 400),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Além da senha permanente principal, qualquer uma destas senhas '
              'também libera o acesso a este dispositivo.',
              style: const TextStyle(fontSize: 13),
            ).marginOnly(bottom: 8),
            for (var i = 0; i < kExtraPermanentPasswordKeys.length; i++) row(i),
          ],
        ),
      ),
      actions: [
        dialogButton('Close', onPressed: close),
      ],
      onCancel: close,
    );
  });
}

void _setExtraPasswordDialog(int index) {
  final key = kExtraPermanentPasswordKeys[index];
  final p0 = TextEditingController();
  final p1 = TextEditingController();
  var errMsg0 = '';
  var errMsg1 = '';
  final RxString rxPass = ''.obs;
  final rules = [
    DigitValidationRule(),
    UppercaseValidationRule(),
    LowercaseValidationRule(),
    MinCharactersValidationRule(8),
  ];
  final maxLength = bind.mainMaxEncryptLen();

  gFFI.dialogManager.show((setState, close, context) {
    void back() {
      close();
      extraPasswordsDialog();
    }

    submit() async {
      final pass = p0.text.trim();
      final violations = rules.where((r) => !r.validate(pass));
      if (violations.isNotEmpty) {
        setState(() => errMsg0 =
            '${translate('Prompt')}: ${violations.map((r) => r.name).join(', ')}');
        return;
      }
      if (p1.text.trim() != pass) {
        setState(() => errMsg1 =
            '${translate('Prompt')}: ${translate("The confirmation is not identical.")}');
        return;
      }
      await bind.mainSetOption(key: key, value: pass);
      if (!await _isExtraPasswordSet(key)) {
        setState(
            () => errMsg0 = '${translate('Prompt')}: ${translate("Failed")}');
        return;
      }
      back();
    }

    return CustomAlertDialog(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.key, color: MyTheme.accent),
          Text('Senha adicional ${index + 1}').paddingOnly(left: 10),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 400),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              obscureText: true,
              autofocus: true,
              controller: p0,
              maxLength: maxLength,
              decoration: InputDecoration(
                  labelText: translate('Password'),
                  errorText: errMsg0.isNotEmpty ? errMsg0 : null),
              onChanged: (v) {
                rxPass.value = v.trim();
                setState(() => errMsg0 = '');
              },
            ),
            PasswordStrengthIndicator(password: rxPass)
                .marginOnly(top: 2, bottom: 8),
            TextField(
              obscureText: true,
              controller: p1,
              maxLength: maxLength,
              decoration: InputDecoration(
                  labelText: translate('Confirmation'),
                  errorText: errMsg1.isNotEmpty ? errMsg1 : null),
              onChanged: (_) => setState(() => errMsg1 = ''),
              onSubmitted: (_) => submit(),
            ),
            Obx(() => Wrap(
                  runSpacing: 8,
                  spacing: 4,
                  children: rules.map((e) {
                    final checked = e.validate(rxPass.value);
                    return Chip(
                        label: Text(
                          e.name,
                          style: TextStyle(
                              color: checked
                                  ? const Color(0xFF0A9471)
                                  : const Color.fromARGB(255, 198, 86, 157)),
                        ),
                        backgroundColor: checked
                            ? const Color(0xFFD0F7ED)
                            : const Color.fromARGB(255, 247, 205, 232));
                  }).toList(),
                )),
          ],
        ),
      ),
      actions: [
        dialogButton('Cancel',
            icon: const Icon(Icons.close_rounded),
            onPressed: back,
            isOutline: true),
        dialogButton('OK',
            icon: const Icon(Icons.done_rounded), onPressed: submit),
      ],
      onSubmit: submit,
      onCancel: back,
    );
  });
}
