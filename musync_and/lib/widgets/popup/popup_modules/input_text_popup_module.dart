import 'package:flutter/material.dart';
import 'package:musync_and/database/database_helper.dart';
import 'popup_module.dart';

class InputTextModule extends PopupModule<String> {
  InputTextModule({
    this.title = '',
    this.placeholder = '',
    this.maxLength,
    this.initialValue = '',
    this.maxLines = 1,
    this.required = false,
    this.isTitle = false,
  });

  final String title;
  final String placeholder;
  final int? maxLength;
  final String initialValue;
  final int maxLines;
  final bool required;
  final bool isTitle;
  TextEditingController? _controller;

  @override
  String get value => _controller?.text ?? initialValue;

  @override
  bool validate() => !(required || isTitle) || value.trim().isNotEmpty;

  @override
  Future<bool> validateAsync() async {
    if (!validate()) {
      return false;
    }
    final text = value.trim();
    if (!isTitle) {
      return true;
    }
    final availableTitle = await DatabaseHelper.instance.verifyPlaylistTitle(
      text,
    );
    return text == availableTitle.trim();
  }

  @override
  String? get errorMessage {
    if (isTitle) return 'Título inválido ou já utilizado';
    return required ? 'Campo obrigatório' : null;
  }

  @override
  Widget build(BuildContext context, {required bool hasError}) =>
      _InputTextField(module: this, hasError: hasError);

}

class _InputTextField extends StatefulWidget {
  const _InputTextField({required this.module, required this.hasError});

  final InputTextModule module;
  final bool hasError;

  @override
  State<_InputTextField> createState() => _InputTextFieldState();
}

class _InputTextFieldState extends State<_InputTextField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.module.initialValue);
    widget.module._controller = _controller;
  }

  @override
  void dispose() {
    if (identical(widget.module._controller, _controller)) {
      widget.module._controller = null;
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    maxLength: widget.module.maxLength,
    maxLines: widget.module.maxLines,
    keyboardType: widget.module.maxLines > 1
        ? TextInputType.multiline
        : TextInputType.text,
    decoration: InputDecoration(
      labelText: widget.module.title,
      hintText: widget.module.placeholder,
      errorText: widget.hasError ? widget.module.errorMessage : null,
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(
          color: widget.hasError ? Colors.red : Colors.grey.shade400,
        ),
      ),
    ),
  );
}
